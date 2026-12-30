package stores

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"time"
)

const (
	eaAuthURL    = "https://accounts.ea.com/connect/auth?client_id=DX_DROP_JS_WEB_APP&response_type=token&redirect_uri=https%3A%2F%2Fwww.ea.com%2Fstatic-pages%2Fauth.html"
	eaGraphQLURL = "https://service-aggregation-layer.juno.ea.com/graphql"
	eaIdentityURL = "https://gateway.ea.com/proxy/identity/pids/me"
	eaUserAgent  = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 QtWebEngine/5.8.0"
)

var eaMFSTIDRe = regexp.MustCompile(`id=([^&]+)`)

func eaPrefixRoots() []string {
	home, _ := os.UserHomeDir()
	patterns := []string{
		filepath.Join(home, ".wine/drive_c"),
		filepath.Join(home, "Games/*/drive_c"),
		filepath.Join(home, ".local/share/bottles/bottles/*/drive_c"),
		filepath.Join(home, ".var/app/com.usebottles.bottles/data/bottles/bottles/*/drive_c"),
		filepath.Join(home, ".local/share/Steam/steamapps/compatdata/*/pfx/drive_c"),
		filepath.Join(home, ".local/share/lutris/games/*/drive_c"),
	}
	seen := map[string]bool{}
	var out []string
	for _, pat := range patterns {
		matches, _ := filepath.Glob(pat)
		for _, p := range matches {
			if seen[p] {
				continue
			}
			if info, err := os.Stat(p); err == nil && info.IsDir() {
				seen[p] = true
				out = append(out, p)
			}
		}
	}
	return out
}

func (m *Manager) scanLocalEAGames() []StoreGame {
	seen := map[string]StoreGame{}

	for _, driveC := range eaPrefixRoots() {
		xmlPatterns := []string{
			filepath.Join(driveC, "Program Files/EA Games/*/__Installer/installerdata.xml"),
			filepath.Join(driveC, "Program Files (x86)/Origin Games/*/__Installer/installerdata.xml"),
			filepath.Join(driveC, "Program Files/Origin Games/*/__Installer/installerdata.xml"),
		}
		for _, pat := range xmlPatterns {
			matches, _ := filepath.Glob(pat)
			for _, xf := range matches {
				data, err := os.ReadFile(xf)
				if err != nil {
					continue
				}
				var doc struct {
					ContentIDs struct {
						IDs []string `xml:"contentID"`
					} `xml:"contentIDs"`
					GameTitles struct {
						Titles []struct {
							Locale string `xml:"locale,attr"`
							Text   string `xml:",chardata"`
						} `xml:"gameTitle"`
					} `xml:"gameTitles"`
					Runtime struct {
						Launcher []struct {
							FilePath string `xml:"filePath"`
						} `xml:"launcher"`
					} `xml:"runtime"`
				}
				if len(data) == 0 {
					continue
				}
				// Use simple regex/xml extraction safely (EA installerdata XML can omit namespaces).
				id := ""
				if m := regexp.MustCompile(`<contentID>([^<]+)</contentID>`).FindStringSubmatch(string(data)); len(m) == 2 {
					id = strings.TrimSpace(m[1])
				}
				gameDir := filepath.Dir(filepath.Dir(xf))
				name := filepath.Base(gameDir)
				if m := regexp.MustCompile(`<gameTitle[^>]*locale="en_US"[^>]*>([^<]+)</gameTitle>`).FindStringSubmatch(string(data)); len(m) == 2 {
					name = strings.TrimSpace(m[1])
				} else if m := regexp.MustCompile(`<gameTitle[^>]*>([^<]+)</gameTitle>`).FindStringSubmatch(string(data)); len(m) == 2 {
					name = strings.TrimSpace(m[1])
				}
				_ = doc
				if id == "" {
					id = strings.ToLower(strings.ReplaceAll(name, " ", "_"))
				}
				execPath := ""
				if m := regexp.MustCompile(`<filePath>([^<]+)</filePath>`).FindStringSubmatch(string(data)); len(m) == 2 {
					raw := strings.TrimSpace(m[1])
					if idx := strings.Index(raw, "]"); idx >= 0 {
						raw = raw[idx+1:]
					}
					raw = strings.TrimPrefix(strings.ReplaceAll(raw, `\`, "/"), "/")
					if raw != "" {
						cand := filepath.Join(gameDir, raw)
						if _, err := os.Stat(cand); err == nil {
							execPath = cand
						}
					}
				}
				seen[id] = StoreGame{
					Store:     StoreEA,
					ID:        id,
					Name:      name,
					Platform:  "windows",
					Installed: true,
					Dir:       gameDir,
					Exec:      execPath,
				}
			}
		}

		mfsts, _ := filepath.Glob(filepath.Join(driveC, "ProgramData/Origin/LocalContent/*/*.mfst"))
		for _, mf := range mfsts {
			gameName := filepath.Base(filepath.Dir(mf))
			id := strings.TrimSuffix(filepath.Base(mf), ".mfst")
			if data, err := os.ReadFile(mf); err == nil {
				if sm := eaMFSTIDRe.FindStringSubmatch(string(data)); len(sm) == 2 {
					id = sm[1]
				}
			}
			if _, exists := seen[id]; exists || gameName == "" {
				continue
			}
			seen[id] = StoreGame{
				Store:     StoreEA,
				ID:        id,
				Name:      gameName,
				Platform:  "windows",
				Installed: true,
			}
		}
	}

	out := make([]StoreGame, 0, len(seen))
	for _, g := range seen {
		out = append(out, g)
	}
	slices.SortFunc(out, func(a, b StoreGame) int {
		return strings.Compare(strings.ToLower(a.Name), strings.ToLower(b.Name))
	})
	return out
}

func eaGraphQL(token, query string, vars map[string]any, out any) error {
	payload, err := json.Marshal(map[string]any{
		"query":     query,
		"variables": vars,
	})
	if err != nil {
		return err
	}
	client := &http.Client{Timeout: 20 * time.Second}
	req, err := http.NewRequest("POST", eaGraphQLURL, bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("AuthToken", token)
	req.Header.Set("X-AuthToken", token)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("User-Agent", eaUserAgent)

	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return err
	}
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("EA API returned HTTP %d", resp.StatusCode)
	}
	return json.Unmarshal(body, out)
}

func fetchEAIdentity(token string) (string, error) {
	client := &http.Client{Timeout: 15 * time.Second}
	req, err := http.NewRequest("GET", eaIdentityURL, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("User-Agent", eaUserAgent)
	resp, err := client.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusUnauthorized || resp.StatusCode == http.StatusForbidden {
		return "", errors.New("EA access token is invalid or expired — click Open Sign-In and paste a fresh URL")
	}
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("EA identity check returned HTTP %d", resp.StatusCode)
	}
	var parsed struct {
		PID struct {
			DisplayName string `json:"externalRefValue"`
			Email       string `json:"email"`
			PidID       any    `json:"pidId"`
		} `json:"pid"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&parsed); err != nil {
		return "EA Account", nil
	}
	if parsed.PID.Email != "" {
		return parsed.PID.Email, nil
	}
	if parsed.PID.DisplayName != "" {
		return parsed.PID.DisplayName, nil
	}
	return "EA Account", nil
}

func fetchEAOwnedGames(token string) ([]StoreGame, error) {
	// First try without restricting storefront/type so EA Play, compilations, free-to-play, and cross-store games are all included.
	entQuery := `query getEntitlements($limit: Int, $next: String) {
		me {
			ownedGameProducts(
				locale: "DEFAULT"
				entitlementEnabled: true
				platforms: [PC]
				paging: { limit: $limit, next: $next }
			) {
				next
				items {
					originOfferId
					product {
						id
						baseItem { gameType }
					}
				}
			}
		}
	}`

	var offerIDs []string
	seenID := map[string]bool{}
	var next any
	for page := 0; page < 30; page++ {
		vars := map[string]any{"limit": 100}
		if next != nil {
			vars["next"] = next
		}
		var res struct {
			Data struct {
				Me struct {
					OwnedGameProducts struct {
						Next  any `json:"next"`
						Items []struct {
							OriginOfferID string `json:"originOfferId"`
							Product       *struct {
								ID       string `json:"id"`
								BaseItem *struct {
									GameType string `json:"gameType"`
								} `json:"baseItem"`
							} `json:"product"`
						} `json:"items"`
					} `json:"ownedGameProducts"`
				} `json:"me"`
			} `json:"data"`
			Errors []struct {
				Message string `json:"message"`
			} `json:"errors"`
		}
		if err := eaGraphQL(token, entQuery, vars, &res); err != nil {
			return nil, err
		}
		if len(res.Errors) > 0 && len(res.Data.Me.OwnedGameProducts.Items) == 0 {
			return nil, errors.New(res.Errors[0].Message)
		}
		for _, it := range res.Data.Me.OwnedGameProducts.Items {
			if it.Product != nil && it.Product.BaseItem != nil {
				gt := strings.ToUpper(it.Product.BaseItem.GameType)
				if gt == "DLC" || gt == "EXPANSION" || gt == "EXTRA" || gt == "ADDON" || gt == "SOUNDTRACK" {
					continue
				}
			}
			id := strings.TrimSpace(it.OriginOfferID)
			if id == "" && it.Product != nil {
				id = strings.TrimSpace(it.Product.ID)
			}
			if id != "" && !seenID[id] {
				seenID[id] = true
				offerIDs = append(offerIDs, id)
			}
		}
		next = res.Data.Me.OwnedGameProducts.Next
		if next == nil || next == "" {
			break
		}
	}

	if len(offerIDs) == 0 {
		return nil, nil
	}

	offersQuery := `query getOffers($offerIds: [String!]!) {
		gameProducts(offerIds: $offerIds, locale: "DEFAULT") {
			items {
				id
				originOfferId
				baseItem {
					title
					packArt { largestImage { path } }
					keyArt { largestImage { path } }
				}
			}
		}
	}`

	var games []StoreGame
	for i := 0; i < len(offerIDs); i += 100 {
		end := min(i+100, len(offerIDs))
		var res struct {
			Data struct {
				GameProducts struct {
					Items []struct {
						ID            string `json:"id"`
						OriginOfferID string `json:"originOfferId"`
						BaseItem      struct {
							Title   string `json:"title"`
							PackArt *struct {
								LargestImage *struct {
									Path string `json:"path"`
								} `json:"largestImage"`
							} `json:"packArt"`
							KeyArt *struct {
								LargestImage *struct {
									Path string `json:"path"`
								} `json:"largestImage"`
							} `json:"keyArt"`
						} `json:"baseItem"`
					} `json:"items"`
				} `json:"gameProducts"`
			} `json:"data"`
		}
		if err := eaGraphQL(token, offersQuery, map[string]any{"offerIds": offerIDs[i:end]}, &res); err != nil {
			return nil, err
		}
		for _, it := range res.Data.GameProducts.Items {
			id := it.OriginOfferID
			if id == "" {
				id = it.ID
			}
			title := strings.TrimSpace(it.BaseItem.Title)
			if id == "" || title == "" {
				continue
			}
			cover := ""
			if it.BaseItem.PackArt != nil && it.BaseItem.PackArt.LargestImage != nil {
				cover = it.BaseItem.PackArt.LargestImage.Path
			} else if it.BaseItem.KeyArt != nil && it.BaseItem.KeyArt.LargestImage != nil {
				cover = it.BaseItem.KeyArt.LargestImage.Path
			}
			games = append(games, StoreGame{
				Store:    StoreEA,
				ID:       id,
				Name:     title,
				Platform: "windows",
				CoverURL: cover,
			})
		}
	}
	return games, nil
}

func (m *Manager) eaLogin(input string) error {
	trimmed := strings.TrimSpace(input)
	if trimmed == "" {
		return m.updateAccount(StoreEA, func(a *StoreAccount) {
			a.SignedIn = true
			a.Username = "Local EA App"
			a.Token = "local"
			a.LastError = ""
		})
	}
	token := strings.TrimPrefix(extractQueryParam(trimmed, "access_token"), "Bearer ")
	token = strings.TrimSpace(token)
	if token == "" {
		return errors.New("paste the redirected auth.html URL (containing access_token=...) or leave empty for local scan")
	}
	username, err := fetchEAIdentity(token)
	if err != nil {
		return err
	}
	return m.updateAccount(StoreEA, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.Token = token
		a.LastError = ""
	})
}

func (m *Manager) eaLogout() error {
	return m.updateAccount(StoreEA, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
}

func (m *Manager) eaSync() ([]StoreGame, error) {
	merged := map[string]StoreGame{}
	for _, g := range m.scanLocalEAGames() {
		merged[g.ID] = g
	}

	acc := m.account(StoreEA)
	var cloudErr error
	if acc.Token != "" && acc.Token != "local" {
		if cloud, err := fetchEAOwnedGames(acc.Token); err != nil {
			cloudErr = err
		} else {
			for _, g := range cloud {
				if prev, exists := merged[g.ID]; exists && prev.Installed {
					if g.CoverURL != "" {
						prev.CoverURL = g.CoverURL
					}
					merged[g.ID] = prev
				} else {
					merged[g.ID] = g
				}
			}
		}
	}

	if len(merged) == 0 && cloudErr != nil {
		return nil, cloudErr
	}

	games := make([]StoreGame, 0, len(merged))
	for _, g := range merged {
		games = append(games, g)
	}
	slices.SortFunc(games, func(a, b StoreGame) int {
		return strings.Compare(strings.ToLower(a.Name), strings.ToLower(b.Name))
	})
	_ = m.updateAccount(StoreEA, func(a *StoreAccount) {
		a.SignedIn = true
		if a.Username == "" {
			a.Username = "Local EA App"
		}
		a.Games = games
		a.LastSync = time.Now().Unix()
		if cloudErr != nil {
			a.LastError = "Local synced; cloud sync failed: " + cloudErr.Error()
		} else {
			a.LastError = ""
		}
	})
	return games, nil
}
