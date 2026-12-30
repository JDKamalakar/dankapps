package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const (
	psnAuthURL     = "https://store.playstation.com/"
	psnClientID    = "09515159-7237-4370-9b40-3806e67c0891"
	psnBasicAuth = "MDk1MTUxNTktNzIzNy00MzcwLTliNDAtMzgwNmU2N2MwODkxOnVjUGprYTV0bnRCMktxc1A="
	psnRedirectURI = "com.scee.psxandroid.scecompcall://redirect"
	psnScope = "psn:mobile.v2.core psn:clientapp"
)

var (
	psnDurationRe = regexp.MustCompile(`^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$`)
	psnNpssoRe    = regexp.MustCompile(`[A-Za-z0-9]{64}`)
)

func extractNPSSO(input string) string {
	s := strings.TrimSpace(input)
	if s == "" {
		return ""
	}
	var obj struct {
		NPSSO string `json:"npsso"`
	}
	if json.Unmarshal([]byte(s), &obj) == nil && obj.NPSSO != "" {
		return strings.TrimSpace(obj.NPSSO)
	}
	if m := psnNpssoRe.FindString(s); m != "" {
		return m
	}
	return s
}

func parseISODuration(s string) int64 {
	m := psnDurationRe.FindStringSubmatch(strings.TrimSpace(s))
	if len(m) == 0 {
		return 0
	}
	var total int64
	if m[1] != "" {
		d, _ := strconv.ParseInt(m[1], 10, 64)
		total += d * 86400
	}
	if m[2] != "" {
		h, _ := strconv.ParseInt(m[2], 10, 64)
		total += h * 3600
	}
	if m[3] != "" {
		mn, _ := strconv.ParseInt(m[3], 10, 64)
		total += mn * 60
	}
	if m[4] != "" {
		sec, _ := strconv.ParseInt(m[4], 10, 64)
		total += sec
	}
	return total
}

func psnExchangeToken(npsso string) (string, error) {
	noRedirect := &http.Client{
		Timeout: 15 * time.Second,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	q := url.Values{
		"access_type":   {"offline"},
		"client_id":     {psnClientID},
		"redirect_uri":  {psnRedirectURI},
		"response_type": {"code"},
		"scope":         {psnScope},
	}
	req, err := http.NewRequest("GET", "https://ca.account.sony.com/api/authz/v3/oauth/authorize?"+q.Encode(), nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Cookie", "npsso="+npsso)
	resp, err := noRedirect.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	loc := resp.Header.Get("Location")
	if loc == "" {
		return "", errors.New("PSN rejected the npsso token — sign in to store.playstation.com again and copy a fresh token from ca.account.sony.com/api/v1/ssocookie")
	}
	code := extractQueryParam(loc, "code")
	if code == "" {
		return "", errors.New("PSN did not return an authorization code — your npsso token may be expired")
	}

	form := url.Values{
		"code":         {code},
		"redirect_uri": {psnRedirectURI},
		"grant_type":   {"authorization_code"},
		"token_format": {"jwt"},
	}
	treq, err := http.NewRequest("POST", "https://ca.account.sony.com/api/authz/v3/oauth/token", strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	treq.Header.Set("Authorization", "Basic "+psnBasicAuth)
	treq.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	client := &http.Client{Timeout: 15 * time.Second}
	tresp, err := client.Do(treq)
	if err != nil {
		return "", err
	}
	defer tresp.Body.Close()
	if tresp.StatusCode != http.StatusOK {
		body, _ := io.ReadAll(io.LimitReader(tresp.Body, 1024))
		return "", fmt.Errorf("PSN token exchange failed (HTTP %d): %s", tresp.StatusCode, strings.TrimSpace(string(body)))
	}
	var tok struct {
		AccessToken string `json:"access_token"`
	}
	if err := json.NewDecoder(tresp.Body).Decode(&tok); err != nil || tok.AccessToken == "" {
		return "", errors.New("PSN token response missing access_token")
	}
	return tok.AccessToken, nil
}

func psnFetchOnlineID(accessToken string) string {
	client := &http.Client{Timeout: 10 * time.Second}
	req, err := http.NewRequest("GET", "https://us-prof.np.community.playstation.net/userProfile/v1/users/me/profile2?fields=onlineId,accountId", nil)
	if err != nil {
		return ""
	}
	req.Header.Set("Authorization", "Bearer "+accessToken)
	resp, err := client.Do(req)
	if err != nil {
		return ""
	}
	defer resp.Body.Close()
	var p struct {
		Profile struct {
			OnlineID string `json:"onlineId"`
		} `json:"profile"`
	}
	if json.NewDecoder(resp.Body).Decode(&p) == nil {
		return strings.TrimSpace(p.Profile.OnlineID)
	}
	return ""
}

func (m *Manager) psnLogin(input string) error {
	npsso := extractNPSSO(input)
	if npsso == "" {
		return errors.New("paste your PSN npsso token (or the JSON from ca.account.sony.com/api/v1/ssocookie)")
	}
	accessToken, err := psnExchangeToken(npsso)
	if err != nil {
		return err
	}
	username := psnFetchOnlineID(accessToken)
	if username == "" {
		username = "PlayStation Network"
	}
	return m.updateAccount(StorePSN, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.Token = npsso
		a.LastError = ""
	})
}

func (m *Manager) psnLogout() error {
	return m.updateAccount(StorePSN, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
}

func (m *Manager) psnSync() ([]StoreGame, error) {
	acc := m.account(StorePSN)
	if acc.Token == "" {
		return nil, errors.New("not signed in to PlayStation Network")
	}
	accessToken, err := psnExchangeToken(acc.Token)
	if err != nil {
		_ = m.updateAccount(StorePSN, func(a *StoreAccount) {
			a.LastError = err.Error()
		})
		return nil, err
	}
	username := psnFetchOnlineID(accessToken)
	client := &http.Client{Timeout: 25 * time.Second}
	seen := map[string]StoreGame{}

	// 1. Owned / claimed games from PSN entitlements API (PS4, PS5, PS Plus, digital purchases)
	for start := 0; start < 2000; start += 100 {
		u := fmt.Sprintf("https://m.np.playstation.com/api/entitlement/v2/users/me/internal/entitlements?limit=100&start=%d&fields=gameMeta,conceptMeta", start)
		req, err := http.NewRequest("GET", u, nil)
		if err != nil {
			break
		}
		req.Header.Set("Authorization", "Bearer "+accessToken)
		req.Header.Set("Accept-Language", "en-US")
		resp, err := client.Do(req)
		if err != nil {
			return nil, err
		}
		var page struct {
			TotalResults int `json:"totalResults"`
			Entitlements []struct {
				ID              string `json:"id"`
				ProductID       string `json:"productId"`
				EntitlementType int    `json:"entitlementType"`
				ActiveFlag      bool   `json:"activeFlag"`
				GameMeta        struct {
					Name        string `json:"name"`
					IconURL     string `json:"iconUrl"`
					PackageType string `json:"packageType"`
				} `json:"gameMeta"`
			} `json:"entitlements"`
		}
		err = json.NewDecoder(resp.Body).Decode(&page)
		resp.Body.Close()
		if err != nil {
			return nil, fmt.Errorf("parse PSN entitlements: %w", err)
		}
		for _, e := range page.Entitlements {
			name := strings.TrimSpace(e.GameMeta.Name)
			if name == "" || e.ID == "" {
				continue
			}
			// entitlementType 5 = game; skip themes/avatars/DLC packages
			if e.EntitlementType != 0 && e.EntitlementType != 5 {
				continue
			}
			seen[e.ID] = StoreGame{
				Store:    StorePSN,
				ID:       e.ID,
				Name:     name,
				IconURL:  strings.TrimSpace(e.GameMeta.IconURL),
				CoverURL: strings.TrimSpace(e.GameMeta.IconURL),
			}
		}
		if len(page.Entitlements) < 100 || start+100 >= page.TotalResults {
			break
		}
	}

	// 2. Merge played games list for exact playtime & lastPlayed timestamps
	for offset := 0; offset < 2000; offset += 200 {
		u := fmt.Sprintf("https://m.np.playstation.com/api/gamelist/v2/users/me/titles?limit=200&offset=%d", offset)
		req, err := http.NewRequest("GET", u, nil)
		if err != nil {
			break
		}
		req.Header.Set("Authorization", "Bearer "+accessToken)
		req.Header.Set("Accept-Language", "en-US")
		resp, err := client.Do(req)
		if err != nil {
			break
		}
		var page struct {
			Titles []struct {
				TitleID            string `json:"titleId"`
				Name               string `json:"name"`
				ImageURL           string `json:"imageUrl"`
				PlayDuration       string `json:"playDuration"`
				LastPlayedDateTime string `json:"lastPlayedDateTime"`
			} `json:"titles"`
			TotalItemCount int `json:"totalItemCount"`
		}
		err = json.NewDecoder(resp.Body).Decode(&page)
		resp.Body.Close()
		if err != nil {
			break
		}
		for _, t := range page.Titles {
			if t.TitleID == "" || t.Name == "" {
				continue
			}
			var lastPlayed int64
			if t.LastPlayedDateTime != "" {
				if parsed, perr := time.Parse(time.RFC3339, t.LastPlayedDateTime); perr == nil {
					lastPlayed = parsed.Unix()
				}
			}
			playtime := parseISODuration(t.PlayDuration)
			matched := false
			for id, ex := range seen {
				if strings.EqualFold(ex.Name, strings.TrimSpace(t.Name)) {
					if playtime > ex.Playtime {
						ex.Playtime = playtime
					}
					if lastPlayed > ex.LastPlayed {
						ex.LastPlayed = lastPlayed
					}
					if t.ImageURL != "" {
						ex.CoverURL = strings.TrimSpace(t.ImageURL)
					}
					seen[id] = ex
					matched = true
					break
				}
			}
			if !matched {
				seen[t.TitleID] = StoreGame{
					Store:      StorePSN,
					ID:         t.TitleID,
					Name:       strings.TrimSpace(t.Name),
					CoverURL:   strings.TrimSpace(t.ImageURL),
					Playtime:   playtime,
					LastPlayed: lastPlayed,
				}
			}
		}
		if len(page.Titles) < 200 || offset+200 >= page.TotalItemCount {
			break
		}
	}

	games := make([]StoreGame, 0, len(seen))
	for _, g := range seen {
		games = append(games, g)
	}
	_ = m.updateAccount(StorePSN, func(a *StoreAccount) {
		a.SignedIn = true
		if username != "" {
			a.Username = username
		}
		a.Games = games
		a.LastSync = time.Now().Unix()
		a.LastError = ""
	})
	return games, nil
}
