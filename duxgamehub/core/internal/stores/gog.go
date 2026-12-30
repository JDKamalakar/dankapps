package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

const gogAuthURL = "https://auth.gog.com/auth?client_id=46899977096215655&redirect_uri=https%3A%2F%2Fembed.gog.com%2Fon_login_success%3Forigin%3Dclient&response_type=code&layout=client2"

func (m *Manager) gogAuthFile() string {
	return filepath.Join(m.storeDir(StoreGOG), "auth.json")
}

func extractQueryParam(raw, key string) string {
	s := strings.TrimSpace(raw)
	if u, err := url.Parse(s); err == nil {
		if v := u.Query().Get(key); v != "" {
			return v
		}
		if u.Fragment != "" {
			if q, err := url.ParseQuery(strings.TrimPrefix(u.Fragment, "?")); err == nil {
				if v := q.Get(key); v != "" {
					return v
				}
			}
		}
	}
	if idx := strings.Index(s, "?"); idx >= 0 {
		if q, err := url.ParseQuery(s[idx+1:]); err == nil {
			if v := q.Get(key); v != "" {
				return v
			}
		}
	}
	if q, err := url.ParseQuery(s); err == nil {
		if v := q.Get(key); v != "" {
			return v
		}
	}
	return s
}

func (m *Manager) gogLogin(input string) error {
	code := extractQueryParam(input, "code")
	if code == "" {
		return errors.New("GOG authorization code is required")
	}
	bin := m.ToolPath("gogdl")
	if bin == "" {
		return errors.New("gogdl is not installed — click Install tool on GOG.com")
	}
	cfgDir := m.storeDir(StoreGOG)
	if err := os.MkdirAll(cfgDir, 0o700); err != nil {
		return err
	}
	cmd := exec.Command(bin, "--auth-config-path", m.gogAuthFile(), "auth", "--code", code)
	out, err := cmd.CombinedOutput()
	if err != nil {
		return fmt.Errorf("gogdl login failed: %s", strings.TrimSpace(string(out)))
	}
	trimmedOut := strings.TrimSpace(string(out))
	if trimmedOut != "" {
		var check map[string]any
		if json.Unmarshal([]byte(trimmedOut), &check) == nil {
			if errVal, hasErr := check["error"]; hasErr && errVal != false && errVal != nil {
				return errors.New("GOG sign-in failed — invalid or expired code/URL. Click Open Sign-In and paste a fresh URL")
			}
			// If gogdl printed token JSON to stdout without writing auth.json, persist it.
			if _, statErr := os.Stat(m.gogAuthFile()); statErr != nil {
				if tok, ok := check["access_token"].(string); ok && tok != "" {
					_ = os.WriteFile(m.gogAuthFile(), []byte(trimmedOut), 0o600)
				}
			}
		}
	}
	creds, err := m.gogReadCreds()
	if err != nil || creds.AccessToken == "" {
		return errors.New("GOG sign-in failed — no auth token received. Click Open Sign-In and paste a fresh redirect URL")
	}
	username := ""
	if creds.UserID != "" {
		client := &http.Client{Timeout: 15 * time.Second}
		req, _ := http.NewRequest("GET", "https://users.gog.com/users/"+creds.UserID, nil)
		req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
		if resp, err := client.Do(req); err == nil {
			defer resp.Body.Close()
			var u struct {
				Username string `json:"username"`
			}
			if json.NewDecoder(resp.Body).Decode(&u) == nil {
				username = u.Username
			}
		}
	}
	return m.updateAccount(StoreGOG, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.LastError = ""
	})
}

func (m *Manager) gogLogout() error {
	return os.RemoveAll(m.storeDir(StoreGOG))
}

type gogCreds struct {
	AccessToken string `json:"access_token"`
	UserID      string `json:"user_id"`
}

func (m *Manager) gogReadCreds() (gogCreds, error) {
	data, err := os.ReadFile(m.gogAuthFile())
	if err != nil {
		return gogCreds{}, err
	}
	var wrapper map[string]gogCreds
	if err := json.Unmarshal(data, &wrapper); err == nil {
		for _, v := range wrapper {
			if v.AccessToken != "" {
				return v, nil
			}
		}
	}
	var direct gogCreds
	if err := json.Unmarshal(data, &direct); err != nil {
		return gogCreds{}, err
	}
	if direct.AccessToken == "" {
		return gogCreds{}, errors.New("missing GOG access token")
	}
	return direct, nil
}

func (m *Manager) gogSync() ([]StoreGame, error) {
	creds, err := m.gogReadCreds()
	if err != nil {
		return nil, fmt.Errorf("not signed in to GOG: %w", err)
	}
	client := &http.Client{Timeout: 25 * time.Second}
	var games []StoreGame
	for page := 1; page <= 50; page++ {
		req, _ := http.NewRequest("GET", fmt.Sprintf("https://embed.gog.com/account/getFilteredProducts?mediaType=1&page=%d", page), nil)
		req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
		resp, err := client.Do(req)
		if err != nil {
			return nil, err
		}
		var res struct {
			TotalPages int `json:"totalPages"`
			Products   []struct {
				ID    json.Number `json:"id"`
				Title string      `json:"title"`
				Image string      `json:"image"`
				Works struct {
					Linux   bool `json:"Linux"`
					Windows bool `json:"Windows"`
				} `json:"worksOn"`
			} `json:"products"`
		}
		err = json.NewDecoder(resp.Body).Decode(&res)
		resp.Body.Close()
		if err != nil {
			return nil, err
		}
		for _, p := range res.Products {
			if p.Title == "" {
				continue
			}
			cover := p.Image
			if strings.HasPrefix(cover, "//") {
				cover = "https:" + cover + ".jpg"
			}
			plat := ""
			if !p.Works.Linux && p.Works.Windows {
				plat = "windows"
			}
			games = append(games, StoreGame{
				Store:    StoreGOG,
				ID:       p.ID.String(),
				Name:     p.Title,
				Platform: plat,
				CoverURL: cover,
			})
		}
		if page >= res.TotalPages || len(res.Products) == 0 {
			break
		}
	}
	return games, nil
}
