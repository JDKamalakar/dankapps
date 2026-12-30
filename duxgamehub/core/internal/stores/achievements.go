package stores

import (
	"bytes"
	"compress/zlib"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

// AchievementStats holds unlocked and total achievement/trophy counts for a game.
type AchievementStats struct {
	Unlocked int
	Total    int
	NoAch    bool // true when the platform confirmed this game has zero achievements
}

// AchievementItem holds a single achievement/trophy for the detail popup list.
type AchievementItem struct {
	ID          string `json:"id"`
	Name        string `json:"name"`
	Description string `json:"description,omitempty"`
	Unlocked    bool   `json:"unlocked"`
	UnlockTime  int64  `json:"unlockTime,omitempty"`
	Icon        string `json:"icon,omitempty"`
}

// FetchAchievementDetails returns full achieved & unachieved items for the popup viewer.
func (m *Manager) FetchAchievementDetails(launcher, gameName string) ([]AchievementItem, error) {
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		return m.fetchSteamAchievementDetails(gameID)
	case StoreGOG:
		return m.fetchGOGAchievementDetails(gameID)
	case StoreEpic:
		return m.fetchEpicAchievementDetails(gameID)
	default:
		_ = gameName
		return nil, nil
	}
}

func (m *Manager) fetchSteamAchievementDetails(appID string) ([]AchievementItem, error) {
	if appID == "" {
		return nil, nil
	}
	acc := m.account(StoreSteam)
	steamID, apiKey := "", strings.TrimSpace(m.ReadMetadataKeys().SteamAPIKey)
	tok := strings.TrimSpace(acc.Token)
	var obj struct {
		SteamID64 string `json:"steamId64"`
		SteamID   string `json:"steamId"`
		APIKey    string `json:"apiKey"`
	}
	if json.Unmarshal([]byte(tok), &obj) == nil {
		if obj.SteamID64 != "" {
			steamID = obj.SteamID64
		} else if obj.SteamID != "" {
			steamID = obj.SteamID
		}
		if apiKey == "" && obj.APIKey != "" {
			apiKey = obj.APIKey
		}
	}
	if apiKey == "" {
		return nil, nil
	}
	client := &http.Client{Timeout: 10 * time.Second}

	type schemaAch struct {
		Name        string `json:"name"`
		DisplayName string `json:"displayName"`
		Description string `json:"description"`
		Icon        string `json:"icon"`
		IconGray    string `json:"icongray"`
	}
	schemaMap := map[string]schemaAch{}
	var order []string
	su := fmt.Sprintf("https://api.steampowered.com/ISteamUserStats/GetSchemaForGame/v2/?appid=%s&key=%s&l=english",
		url.QueryEscape(appID), url.QueryEscape(apiKey))
	if resp, err := client.Get(su); err == nil {
		defer resp.Body.Close()
		if resp.StatusCode == http.StatusOK {
			var sc struct {
				Game struct {
					AvailableGameStats struct {
						Achievements []schemaAch `json:"achievements"`
					} `json:"availableGameStats"`
				} `json:"game"`
			}
			if json.NewDecoder(resp.Body).Decode(&sc) == nil {
				for _, a := range sc.Game.AvailableGameStats.Achievements {
					schemaMap[a.Name] = a
					order = append(order, a.Name)
				}
			}
		}
	}

	unlockedMap := map[string]int64{}
	hasUnlocked := map[string]bool{}
	if steamID != "" {
		pu := fmt.Sprintf("https://api.steampowered.com/ISteamUserStats/GetPlayerAchievements/v1/?appid=%s&key=%s&steamid=%s&l=english",
			url.QueryEscape(appID), url.QueryEscape(apiKey), url.QueryEscape(steamID))
		if resp, err := client.Get(pu); err == nil {
			defer resp.Body.Close()
			if resp.StatusCode == http.StatusOK {
				var ps struct {
					PlayerStats struct {
						Success      bool `json:"success"`
						Achievements []struct {
							APIName    string `json:"apiname"`
							Achieved   int    `json:"achieved"`
							UnlockTime int64  `json:"unlocktime"`
						} `json:"achievements"`
					} `json:"playerstats"`
				}
				if json.NewDecoder(resp.Body).Decode(&ps) == nil && ps.PlayerStats.Success {
					for _, a := range ps.PlayerStats.Achievements {
						if a.Achieved == 1 {
							hasUnlocked[a.APIName] = true
							unlockedMap[a.APIName] = a.UnlockTime
						}
						if _, ok := schemaMap[a.APIName]; !ok {
							order = append(order, a.APIName)
						}
					}
				}
			}
		}
	}

	items := make([]AchievementItem, 0, len(order))
	for _, key := range order {
		sc := schemaMap[key]
		name := strings.TrimSpace(sc.DisplayName)
		if name == "" {
			name = key
		}
		unl := hasUnlocked[key]
		icon := sc.IconGray
		if unl || icon == "" {
			icon = sc.Icon
		}
		items = append(items, AchievementItem{
			ID:          key,
			Name:        name,
			Description: strings.TrimSpace(sc.Description),
			Unlocked:    unl,
			UnlockTime:  unlockedMap[key],
			Icon:        icon,
		})
	}
	return items, nil
}

func (m *Manager) fetchGOGAchievementDetails(gogID string) ([]AchievementItem, error) {
	creds, err := m.gogReadCreds()
	if err != nil || creds.AccessToken == "" || creds.UserID == "" {
		return nil, nil
	}
	clientID := m.lookupGOGClientID(gogID)
	if clientID == "" {
		return nil, nil
	}
	u := fmt.Sprintf("https://gameplay.gog.com/clients/%s/users/%s/achievements", url.PathEscape(clientID), url.PathEscape(creds.UserID))
	req, err := http.NewRequest("GET", u, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
	client := &http.Client{Timeout: 8 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, nil
	}
	var parsed struct {
		Items []struct {
			ID           string  `json:"achievement_id"`
			Name         string  `json:"name"`
			Description  string  `json:"description"`
			DateUnlocked *string `json:"date_unlocked"`
			IconUnlocked string  `json:"image_url_unlocked"`
			IconLocked   string  `json:"image_url_locked"`
		} `json:"items"`
	}
	if json.NewDecoder(resp.Body).Decode(&parsed) != nil {
		return nil, nil
	}
	items := make([]AchievementItem, 0, len(parsed.Items))
	for _, it := range parsed.Items {
		unl := it.DateUnlocked != nil && strings.TrimSpace(*it.DateUnlocked) != ""
		var ts int64
		if unl {
			if t, terr := time.Parse(time.RFC3339, *it.DateUnlocked); terr == nil {
				ts = t.Unix()
			}
		}
		icon := it.IconLocked
		if unl || icon == "" {
			icon = it.IconUnlocked
		}
		items = append(items, AchievementItem{
			ID:          it.ID,
			Name:        strings.TrimSpace(it.Name),
			Description: strings.TrimSpace(it.Description),
			Unlocked:    unl,
			UnlockTime:  ts,
			Icon:        icon,
		})
	}
	return items, nil
}

func (m *Manager) fetchEpicAchievementDetails(epicID string) ([]AchievementItem, error) {
	metaPath := filepath.Join(m.storeDir(StoreEpic), "metadata", epicID+".json")
	data, err := os.ReadFile(metaPath)
	if err != nil {
		return nil, nil
	}
	var meta struct {
		Achievements struct {
			Achievements []struct {
				ID          string `json:"id"`
				DisplayName string `json:"displayName"`
				Description string `json:"description"`
				IconURL     string `json:"iconUrl"`
			} `json:"achievements"`
		} `json:"achievements"`
	}
	if json.Unmarshal(data, &meta) != nil {
		return nil, nil
	}
	items := make([]AchievementItem, 0, len(meta.Achievements.Achievements))
	for _, a := range meta.Achievements.Achievements {
		items = append(items, AchievementItem{
			ID:          a.ID,
			Name:        strings.TrimSpace(a.DisplayName),
			Description: strings.TrimSpace(a.Description),
			Icon:        a.IconURL,
		})
	}
	return items, nil
}

type psnTrophyCache struct {
	mu      sync.Mutex
	fetched time.Time
	token   string
	tokAt   time.Time
	titles  map[string]AchievementStats
}

var (
	psnTrophies psnTrophyCache
	gogClientMu sync.Mutex
	gogClientID = map[string]string{}
)

func normTitle(s string) string {
	var b strings.Builder
	for _, r := range strings.ToLower(s) {
		if (r >= 'a' && r <= 'z') || (r >= '0' && r <= '9') {
			b.WriteRune(r)
		}
	}
	return b.String()
}

// FetchAchievements pulls real unlocked/total achievement counts following PlayniteAchievements'
// provider APIs: Steam Web API, GOG gameplay API (+ gogdb client_id), and PSN trophy/v1.
func (m *Manager) FetchAchievements(launcher, gameName string) (AchievementStats, bool) {
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		if st, ok := m.fetchSteamAchievements(gameID); ok {
			return st, true
		}
	case StoreGOG:
		if st, ok := m.fetchGOGAchievements(gameID); ok {
			return st, true
		}
	case StorePSN:
		if st, ok := m.fetchPSNAchievements(gameName); ok {
			return st, true
		}
	case StoreEpic:
		if st, ok := m.fetchEpicAchievements(gameID); ok {
			return st, true
		}
	case StoreEA:
		if st, ok := m.fetchEAAchievements(gameID); ok {
			return st, true
		}
	case StoreUbisoft:
		if st, ok := m.fetchUbisoftAchievements(gameID); ok {
			return st, true
		}
	case StoreBattlenet:
		if st, ok := m.fetchBattlenetAchievements(gameID); ok {
			return st, true
		}
	case StoreAmazon:
		// Amazon Games on PC does not have an achievement system.
		return AchievementStats{NoAch: true}, true
	}
	return AchievementStats{}, false
}

func (m *Manager) fetchEpicAchievements(epicID string) (AchievementStats, bool) {
	if epicID == "" {
		return AchievementStats{}, false
	}
	metaPath := filepath.Join(m.storeDir(StoreEpic), "metadata", epicID+".json")
	data, err := os.ReadFile(metaPath)
	if err != nil {
		return AchievementStats{}, false
	}
	var meta struct {
		Achievements struct {
			TotalAchievements int `json:"total_achievements"`
			AchievementSets   []struct {
				NumAchievements int `json:"numAchievements"`
			} `json:"achievement_sets"`
		} `json:"achievements"`
	}
	if json.Unmarshal(data, &meta) != nil {
		return AchievementStats{}, false
	}
	total := meta.Achievements.TotalAchievements
	if total == 0 {
		for _, s := range meta.Achievements.AchievementSets {
			total += s.NumAchievements
		}
	}
	if total <= 0 {
		return AchievementStats{NoAch: true}, true
	}
	return AchievementStats{Unlocked: 0, Total: total}, true
}

func (m *Manager) fetchEAAchievements(offerID string) (AchievementStats, bool) {
	acc := m.account(StoreEA)
	if acc.Token == "" || acc.Token == "local" || offerID == "" {
		return AchievementStats{}, false
	}
	client := &http.Client{Timeout: 6 * time.Second}
	q := map[string]any{
		"query": `query ($offerId: String!) { me { achievements(gameId: $offerId) { totalCount unlockedCount } } }`,
		"variables": map[string]any{
			"offerId": offerID,
		},
	}
	body, err := json.Marshal(q)
	if err != nil {
		return AchievementStats{}, false
	}
	req, err := http.NewRequest("POST", eaGraphQLURL, bytes.NewReader(body))
	if err != nil {
		return AchievementStats{}, false
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+acc.Token)
	resp, err := client.Do(req)
	if err != nil {
		return AchievementStats{}, false
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return AchievementStats{}, false
	}
	var parsed struct {
		Data struct {
			Me struct {
				Achievements struct {
					TotalCount    int `json:"totalCount"`
					UnlockedCount int `json:"unlockedCount"`
				} `json:"achievements"`
			} `json:"me"`
		} `json:"data"`
	}
	if json.NewDecoder(resp.Body).Decode(&parsed) != nil {
		return AchievementStats{}, false
	}
	if parsed.Data.Me.Achievements.TotalCount <= 0 {
		return AchievementStats{}, false
	}
	return AchievementStats{
		Unlocked: parsed.Data.Me.Achievements.UnlockedCount,
		Total:    parsed.Data.Me.Achievements.TotalCount,
	}, true
}

func (m *Manager) fetchUbisoftAchievements(productID string) (AchievementStats, bool) {
	// optima-cli does not expose an achievements subcommand or raw token export;
	// keep hook ready for when UbiServices session tokens are directly accessible.
	_ = productID
	return AchievementStats{}, false
}

func (m *Manager) fetchBattlenetAchievements(productID string) (AchievementStats, bool) {
	// Battle.net achievements require a Blizzard Developer OAuth token (not available in local scan mode).
	_ = productID
	return AchievementStats{}, false
}

// SteamAPIKeyFromAccount extracts an existing Steam Web API key stored on the Steam account (if any).
func (m *Manager) SteamAPIKeyFromAccount() string {
	tok := strings.TrimSpace(m.account(StoreSteam).Token)
	if tok == "" {
		return ""
	}
	// Handle JSON tokens stored by Steam account login ({"steamId":"...","apiKey":"..."}).
	var obj struct {
		APIKey string `json:"apiKey"`
	}
	if json.Unmarshal([]byte(tok), &obj) == nil && len(obj.APIKey) >= 20 {
		return strings.TrimSpace(obj.APIKey)
	}
	if strings.Contains(tok, ":") {
		_, ak, _ := strings.Cut(tok, ":")
		ak = strings.Trim(ak, `" }`)
		if len(ak) >= 20 {
			return ak
		}
	} else if len(tok) >= 20 {
		return tok
	}
	return ""
}

func (m *Manager) fetchSteamAchievements(appID string) (AchievementStats, bool) {
	if appID == "" {
		return AchievementStats{}, false
	}
	acc := m.account(StoreSteam)
	client := &http.Client{Timeout: 8 * time.Second}

	// Parse SteamID64 and API key from JSON token ({"steamId64":"...","apiKey":"..."}) or legacy formats + shared MetadataKeys.
	steamID, apiKey := "", strings.TrimSpace(m.ReadMetadataKeys().SteamAPIKey)
	tok := strings.TrimSpace(acc.Token)
	var obj struct {
		SteamID64 string `json:"steamId64"`
		SteamID   string `json:"steamId"`
		APIKey    string `json:"apiKey"`
	}
	if json.Unmarshal([]byte(tok), &obj) == nil && (obj.SteamID64 != "" || obj.SteamID != "" || obj.APIKey != "") {
		if obj.SteamID64 != "" {
			steamID = obj.SteamID64
		} else {
			steamID = obj.SteamID
		}
		if apiKey == "" && obj.APIKey != "" {
			apiKey = obj.APIKey
		}
	} else if strings.Contains(tok, ":") {
		sid, ak, _ := strings.Cut(tok, ":")
		steamID = strings.TrimSpace(sid)
		if apiKey == "" {
			apiKey = strings.TrimSpace(ak)
		}
	} else if len(tok) == 17 && tok[0] == '7' {
		steamID = tok
	} else if apiKey == "" && len(tok) >= 20 {
		apiKey = tok
	}

	if steamID != "" && apiKey != "" {
		u := fmt.Sprintf("https://api.steampowered.com/ISteamUserStats/GetPlayerAchievements/v1/?appid=%s&key=%s&steamid=%s",
			url.QueryEscape(appID), url.QueryEscape(apiKey), url.QueryEscape(steamID))
		if resp, err := client.Get(u); err == nil {
			defer resp.Body.Close()
			if resp.StatusCode == http.StatusOK {
				var parsed struct {
					PlayerStats struct {
						Success      bool `json:"success"`
						Achievements []struct {
							Achieved int `json:"achieved"`
						} `json:"achievements"`
					} `json:"playerstats"`
				}
				if json.NewDecoder(resp.Body).Decode(&parsed) == nil && parsed.PlayerStats.Success {
					if len(parsed.PlayerStats.Achievements) == 0 {
						return AchievementStats{NoAch: true}, true
					}
					unlocked := 0
					for _, a := range parsed.PlayerStats.Achievements {
						if a.Achieved == 1 {
							unlocked++
						}
					}
					return AchievementStats{Unlocked: unlocked, Total: len(parsed.PlayerStats.Achievements)}, true
				}
			} else if resp.StatusCode == http.StatusBadRequest {
				// Steam returns 400 when a game has no stats/achievements at all.
				return AchievementStats{NoAch: true}, true
			}
		}
	}

	// Public fallback: global percentages endpoint returns exact total achievement count with no API key.
	u := "https://api.steampowered.com/ISteamUserStats/GetGlobalAchievementPercentagesForApp/v2/?gameid=" + url.QueryEscape(appID)
	resp, err := client.Get(u)
	if err != nil {
		return AchievementStats{}, false
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return AchievementStats{}, false
	}
	var global struct {
		AchievementPercentages struct {
			Achievements []struct {
				Name string `json:"name"`
			} `json:"achievements"`
		} `json:"achievementpercentages"`
	}
	if json.NewDecoder(resp.Body).Decode(&global) != nil {
		return AchievementStats{}, false
	}
	if len(global.AchievementPercentages.Achievements) == 0 {
		return AchievementStats{NoAch: true}, true
	}
	return AchievementStats{Unlocked: 0, Total: len(global.AchievementPercentages.Achievements)}, true
}

func (m *Manager) lookupGOGClientID(gogID string) string {
	gogClientMu.Lock()
	if cid, ok := gogClientID[gogID]; ok {
		gogClientMu.Unlock()
		return cid
	}
	gogClientMu.Unlock()

	client := &http.Client{Timeout: 8 * time.Second}
	// Resolve Galaxy clientId from GOG's zlib-compressed generation-2 content-system manifest.
	for _, osName := range []string{"windows", "linux"} {
		resp, err := client.Get("https://content-system.gog.com/products/" + url.PathEscape(gogID) + "/os/" + osName + "/builds?generation=2")
		if err != nil {
			continue
		}
		var cs struct {
			Items []struct {
				Link string `json:"link"`
			} `json:"items"`
		}
		err = json.NewDecoder(resp.Body).Decode(&cs)
		resp.Body.Close()
		if err != nil || len(cs.Items) == 0 || cs.Items[0].Link == "" {
			continue
		}
		mresp, err := client.Get(cs.Items[0].Link)
		if err != nil {
			continue
		}
		zr, zerr := zlib.NewReader(mresp.Body)
		var raw []byte
		if zerr == nil {
			raw, _ = io.ReadAll(io.LimitReader(zr, 4<<20))
			zr.Close()
		}
		mresp.Body.Close()
		if len(raw) == 0 {
			continue
		}
		var manifest struct {
			ClientID string `json:"clientId"`
		}
		if json.Unmarshal(raw, &manifest) == nil && manifest.ClientID != "" {
			gogClientMu.Lock()
			gogClientID[gogID] = manifest.ClientID
			gogClientMu.Unlock()
			return manifest.ClientID
		}
	}
	gogClientMu.Lock()
	gogClientID[gogID] = ""
	gogClientMu.Unlock()
	return ""
}

func (m *Manager) fetchGOGAchievements(gogID string) (AchievementStats, bool) {
	if gogID == "" {
		return AchievementStats{}, false
	}
	creds, err := m.gogReadCreds()
	if err != nil || creds.AccessToken == "" || creds.UserID == "" {
		return AchievementStats{}, false
	}
	clientID := m.lookupGOGClientID(gogID)
	if clientID == "" {
		return AchievementStats{NoAch: true}, true
	}
	u := fmt.Sprintf("https://gameplay.gog.com/clients/%s/users/%s/achievements", url.PathEscape(clientID), url.PathEscape(creds.UserID))
	req, err := http.NewRequest("GET", u, nil)
	if err != nil {
		return AchievementStats{}, false
	}
	req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
	client := &http.Client{Timeout: 8 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return AchievementStats{}, false
	}
	defer resp.Body.Close()
	if resp.StatusCode == http.StatusNotFound || resp.StatusCode == http.StatusBadRequest {
		return AchievementStats{NoAch: true}, true
	}
	if resp.StatusCode != http.StatusOK {
		return AchievementStats{}, false
	}
	var parsed struct {
		Items []struct {
			DateUnlocked *string `json:"date_unlocked"`
		} `json:"items"`
	}
	if json.NewDecoder(resp.Body).Decode(&parsed) != nil {
		return AchievementStats{}, false
	}
	if len(parsed.Items) == 0 {
		return AchievementStats{NoAch: true}, true
	}
	unlocked := 0
	for _, it := range parsed.Items {
		if it.DateUnlocked != nil && strings.TrimSpace(*it.DateUnlocked) != "" {
			unlocked++
		}
	}
	return AchievementStats{Unlocked: unlocked, Total: len(parsed.Items)}, true
}

func (m *Manager) fetchPSNAchievements(gameName string) (AchievementStats, bool) {
	acc := m.account(StorePSN)
	if acc.Token == "" {
		return AchievementStats{}, false
	}
	psnTrophies.mu.Lock()
	if time.Since(psnTrophies.fetched) < 10*time.Minute && len(psnTrophies.titles) > 0 {
		st, ok := psnTrophies.titles[normTitle(gameName)]
		psnTrophies.mu.Unlock()
		return st, ok
	}
	token := psnTrophies.token
	tokFresh := token != "" && time.Since(psnTrophies.tokAt) < 30*time.Minute
	psnTrophies.mu.Unlock()

	if !tokFresh {
		newTok, err := psnExchangeToken(acc.Token)
		if err != nil {
			return AchievementStats{}, false
		}
		token = newTok
	}

	req, err := http.NewRequest("GET", "https://m.np.playstation.com/api/trophy/v1/users/me/trophyTitles?limit=200", nil)
	if err != nil {
		return AchievementStats{}, false
	}
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Accept-Language", "en-US")
	client := &http.Client{Timeout: 12 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return AchievementStats{}, false
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return AchievementStats{}, false
	}
	var parsed struct {
		TrophyTitles []struct {
			Name    string `json:"trophyTitleName"`
			Defined struct {
				Bronze   int `json:"bronze"`
				Silver   int `json:"silver"`
				Gold     int `json:"gold"`
				Platinum int `json:"platinum"`
			} `json:"definedTrophies"`
			Earned struct {
				Bronze   int `json:"bronze"`
				Silver   int `json:"silver"`
				Gold     int `json:"gold"`
				Platinum int `json:"platinum"`
			} `json:"earnedTrophies"`
		} `json:"trophyTitles"`
	}
	if json.NewDecoder(resp.Body).Decode(&parsed) != nil {
		return AchievementStats{}, false
	}
	mMap := map[string]AchievementStats{}
	for _, t := range parsed.TrophyTitles {
		tot := t.Defined.Bronze + t.Defined.Silver + t.Defined.Gold + t.Defined.Platinum
		ear := t.Earned.Bronze + t.Earned.Silver + t.Earned.Gold + t.Earned.Platinum
		if tot > 0 {
			mMap[normTitle(t.Name)] = AchievementStats{Unlocked: ear, Total: tot}
		}
	}
	psnTrophies.mu.Lock()
	psnTrophies.token = token
	psnTrophies.tokAt = time.Now()
	psnTrophies.titles = mMap
	psnTrophies.fetched = time.Now()
	st, ok := mMap[normTitle(gameName)]
	psnTrophies.mu.Unlock()
	return st, ok
}
