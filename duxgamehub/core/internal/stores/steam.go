package stores

import (
	"encoding/json"
	"encoding/xml"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"
)

const (
	steamAuthURL = "https://steamcommunity.com/dev/apikey"
	steamFlatpak = "com.valvesoftware.Steam"
)

var (
	steamAppIDRe   = regexp.MustCompile(`"appid"\s+"(\d+)"`)
	steamNameRe    = regexp.MustCompile(`"name"\s+"([^"]+)"`)
	steamPathRe    = regexp.MustCompile(`"path"\s+"([^"]+)"`)
	steamID64Re    = regexp.MustCompile(`\b(7656119\d{10})\b`)
	steamCacheRe   = regexp.MustCompile(`^(\d+)_library_600x900\.jpg$`)
	steamFlagsRe   = regexp.MustCompile(`"StateFlags"\s+"(\d+)"`)
	steamInstallRe = regexp.MustCompile(`"installdir"\s+"([^"]+)"`)
	steamSkipIDs   = map[string]bool{
		"228980":  true, // Steamworks Common Redistributables
		"228990":  true,
		"1493710": true, // Proton Experimental
	}
)

type steamCreds struct {
	SteamID64 string `json:"steamId64"`
	APIKey    string `json:"apiKey"`
}

func steamDirs() []string {
	home, _ := os.UserHomeDir()
	candidates := []string{
		filepath.Join(home, ".local/share/Steam"),
		filepath.Join(home, ".steam/steam"),
		filepath.Join(home, ".steam/root"),
		filepath.Join(home, ".var/app", steamFlatpak, "data/Steam"),
		filepath.Join(home, ".var/app", steamFlatpak, ".local/share/Steam"),
	}
	seen := map[string]bool{}
	out := make([]string, 0, len(candidates))
	for _, c := range candidates {
		real, err := filepath.EvalSymlinks(c)
		if err != nil {
			continue
		}
		if seen[real] {
			continue
		}
		if info, err := os.Stat(real); err == nil && info.IsDir() {
			seen[real] = true
			out = append(out, real)
		}
	}
	return out
}

func detectLocalSteamID64() string {
	for _, base := range steamDirs() {
		data, err := os.ReadFile(filepath.Join(base, "config/loginusers.vdf"))
		if err != nil {
			continue
		}
		if m := steamID64Re.FindStringSubmatch(string(data)); len(m) == 2 {
			return m[1]
		}
	}
	return ""
}

func (m *Manager) loadSteamCreds() steamCreds {
	var c steamCreds
	if raw := m.account(StoreSteam).Token; raw != "" {
		_ = json.Unmarshal([]byte(raw), &c)
	}
	// Also pick up steamId64 / steamApiKey from ui-settings.json (Metadata & APIs page).
	if data, err := os.ReadFile(filepath.Join(m.cfgDir, "ui-settings.json")); err == nil {
		var ui struct {
			SteamAPIKey string `json:"steamApiKey"`
			SteamID64   string `json:"steamId64"`
		}
		if json.Unmarshal(data, &ui) == nil {
			if c.APIKey == "" {
				c.APIKey = strings.TrimSpace(ui.SteamAPIKey)
			}
			if c.SteamID64 == "" {
				c.SteamID64 = strings.TrimSpace(ui.SteamID64)
			}
		}
	}
	if c.SteamID64 == "" {
		c.SteamID64 = detectLocalSteamID64()
	}
	return c
}

func (m *Manager) steamLogin(input string) error {
	trimmed := strings.TrimSpace(input)
	creds := steamCreds{}

	if trimmed != "" {
		if strings.Contains(trimmed, ":") {
			parts := strings.SplitN(trimmed, ":", 2)
			creds.SteamID64 = strings.TrimSpace(parts[0])
			creds.APIKey = strings.TrimSpace(parts[1])
		} else if steamID64Re.MatchString(trimmed) {
			creds.SteamID64 = steamID64Re.FindString(trimmed)
		} else if len(trimmed) >= 24 && !strings.Contains(trimmed, " ") {
			// User pasted just the 32-char Steam Web API key; auto-detect local SteamID64.
			creds.APIKey = trimmed
		} else {
			return errors.New("enter a SteamID64, an API key, SteamID64:API_KEY, or leave empty for local Steam")
		}
	}

	if creds.SteamID64 == "" {
		creds.SteamID64 = detectLocalSteamID64()
	}
	if creds.SteamID64 == "" && len(steamDirs()) == 0 {
		return errors.New("could not detect local Steam — enter your SteamID64")
	}

	token, _ := json.Marshal(creds)
	username := "Local Steam"
	if creds.SteamID64 != "" {
		username = "Steam (" + creds.SteamID64 + ")"
	}
	if creds.APIKey != "" {
		username += " • Web API"
	}
	return m.updateAccount(StoreSteam, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.Token = string(token)
		a.LastError = ""
	})
}

func (m *Manager) steamLogout() error {
	return m.updateAccount(StoreSteam, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
}

func localSteamArt(dirs []string, id string) map[string]string {
	art := map[string]string{}
	for _, base := range dirs {
		cache := filepath.Join(base, "appcache/librarycache")
		for kind, names := range map[string][]string{
			"grid": {"library_600x900.jpg", "library_capsule.jpg"},
			"hero": {"library_hero.jpg"},
			"logo": {"logo.png"},
		} {
			if art[kind] != "" {
				continue
			}
			for _, name := range names {
				for _, pattern := range []string{
					filepath.Join(cache, id, name),
					filepath.Join(cache, id, "*", name),
					filepath.Join(cache, id+"_"+name),
				} {
					if found, _ := filepath.Glob(pattern); len(found) > 0 {
						art[kind] = found[0]
						break
					}
				}
				if art[kind] != "" {
					break
				}
			}
		}
	}
	return art
}

func (m *Manager) steamSyncWithCreds(apiKey, steamID64 string) ([]StoreGame, error) {
	creds := m.loadSteamCreds()
	if strings.TrimSpace(apiKey) != "" {
		creds.APIKey = strings.TrimSpace(apiKey)
	}
	if strings.TrimSpace(steamID64) != "" {
		creds.SteamID64 = strings.TrimSpace(steamID64)
	}
	if creds.SteamID64 == "" {
		creds.SteamID64 = detectLocalSteamID64()
	}

	merged := map[string]StoreGame{}
	appNames := map[string]string{}
	localPlaytime := map[string]int64{}
	localLastPlayed := map[string]int64{}

	dirs := steamDirs()
	// 1. Scan localconfig.vdf for app names, playtime, last played, and libraryfolders.vdf for installed libraries.
	libFolders := map[string]bool{}
	reNameEntry := regexp.MustCompile(`"(\d+)"\s*\{[^{}]*"name"\s*"([^"]+)"`)
	rePlaytime := regexp.MustCompile(`"(\d+)"\s*\{[^{}]*"(?:Playtime|playtime)"\s*"(\d+)"`)
	reLastPlayed := regexp.MustCompile(`"(\d+)"\s*\{[^{}]*"LastPlayed"\s*"(\d+)"`)
	for _, base := range dirs {
		libFolders[filepath.Join(base, "steamapps")] = true
		if vdf, err := os.ReadFile(filepath.Join(base, "steamapps/libraryfolders.vdf")); err == nil {
			for _, m := range steamPathRe.FindAllStringSubmatch(string(vdf), -1) {
				p := strings.ReplaceAll(strings.ReplaceAll(m[1], `\\`, `/`), `\`, `/`)
				libFolders[filepath.Join(p, "steamapps")] = true
			}
		}
		if configs, err := filepath.Glob(filepath.Join(base, "userdata/*/config/localconfig.vdf")); err == nil {
			for _, cfg := range configs {
				data, err := os.ReadFile(cfg)
				if err != nil {
					continue
				}
				text := string(data)
				for _, em := range reNameEntry.FindAllStringSubmatch(text, -1) {
					if _, exists := appNames[em[1]]; !exists {
						appNames[em[1]] = em[2]
					}
				}
				for _, pm := range rePlaytime.FindAllStringSubmatch(text, -1) {
					if mins, err := strconv.ParseInt(pm[2], 10, 64); err == nil && mins*60 > localPlaytime[pm[1]] {
						localPlaytime[pm[1]] = mins * 60
					}
				}
				for _, lm := range reLastPlayed.FindAllStringSubmatch(text, -1) {
					if ts, err := strconv.ParseInt(lm[2], 10, 64); err == nil && ts > localLastPlayed[lm[1]] {
						localLastPlayed[lm[1]] = ts
					}
				}
			}
		}
	}

	// 2. Local installed appmanifest_*.acf
	for dir := range libFolders {
		manifests, _ := filepath.Glob(filepath.Join(dir, "appmanifest_*.acf"))
		for _, mf := range manifests {
			data, err := os.ReadFile(mf)
			if err != nil {
				continue
			}
			text := string(data)
			idM := steamAppIDRe.FindStringSubmatch(text)
			nameM := steamNameRe.FindStringSubmatch(text)
			if len(idM) < 2 || len(nameM) < 2 {
				continue
			}
			id := idM[1]
			name := strings.TrimSpace(nameM[1])
			if steamSkipIDs[id] || name == "" {
				continue
			}
			flags := 0
			if fm := steamFlagsRe.FindStringSubmatch(text); len(fm) == 2 {
				flags, _ = strconv.Atoi(fm[1])
			}
			if flags&4 == 0 {
				continue
			}
			installDir := ""
			if im := steamInstallRe.FindStringSubmatch(text); len(im) == 2 {
				installDir = filepath.Join(dir, "common", im[1])
				if _, err := os.Stat(filepath.Join(installDir, "toolmanifest.vdf")); err == nil {
					continue
				}
			}
			appNames[id] = name
			platform := ""
			if strings.Contains(text, `"platform_override_source"`) && strings.Contains(text, `"windows"`) {
				platform = "windows"
			}
			var sizeOnDisk int64
			if sm := steamSizeOnDiskRe.FindStringSubmatch(text); len(sm) == 2 {
				sizeOnDisk, _ = strconv.ParseInt(sm[1], 10, 64)
			}
			updateAvailable := (flags&1024 != 0) || (flags&2 != 0 && flags&4 != 0)
			merged[id] = StoreGame{
				Store:           StoreSteam,
				ID:              id,
				Name:            name,
				Platform:        platform,
				CoverURL:        fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900_2x.jpg", id),
				Installed:       true,
				UpdateAvailable: updateAvailable,
				Dir:             installDir,
				SizeBytes:       sizeOnDisk,
				Playtime:        localPlaytime[id],
				LastPlayed:      localLastPlayed[id],
				LocalArt:        localSteamArt(dirs, id),
			}
		}
	}

	// 3. Steam librarycache posters (uninstalled games cached locally)
	for _, base := range dirs {
		entries, err := os.ReadDir(filepath.Join(base, "appcache/librarycache"))
		if err != nil {
			continue
		}
		for _, e := range entries {
			m := steamCacheRe.FindStringSubmatch(e.Name())
			if len(m) < 2 {
				continue
			}
			id := m[1]
			if steamSkipIDs[id] {
				continue
			}
			if _, exists := merged[id]; exists {
				continue
			}
			name := appNames[id]
			if name == "" {
				continue
			}
			merged[id] = StoreGame{
				Store:      StoreSteam,
				ID:         id,
				Name:       name,
				CoverURL:   fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900_2x.jpg", id),
				Playtime:   localPlaytime[id],
				LastPlayed: localLastPlayed[id],
				LocalArt:   localSteamArt(dirs, id),
			}
		}
	}

	// 4. Steam Web API (GetOwnedGames) or public Community XML fallback
	var onlineErr error
	if creds.APIKey != "" && creds.SteamID64 != "" {
		if online, err := fetchSteamWebAPI(creds.APIKey, creds.SteamID64); err != nil {
			onlineErr = err
		} else {
			for _, g := range online {
				if existing, ok := merged[g.ID]; ok {
					if g.Playtime > existing.Playtime {
						existing.Playtime = g.Playtime
					}
					if g.LastPlayed > existing.LastPlayed {
						existing.LastPlayed = g.LastPlayed
					}
					merged[g.ID] = existing
				} else {
					merged[g.ID] = g
				}
			}
		}
	} else if creds.SteamID64 != "" {
		if online, err := fetchSteamCommunityXML(creds.SteamID64); err == nil {
			for _, g := range online {
				if _, ok := merged[g.ID]; !ok {
					merged[g.ID] = g
				}
			}
		}
	}

	out := make([]StoreGame, 0, len(merged))
	for _, g := range merged {
		out = append(out, g)
	}
	slices.SortFunc(out, func(a, b StoreGame) int {
		return strings.Compare(strings.ToLower(a.Name), strings.ToLower(b.Name))
	})

	if len(out) == 0 && onlineErr != nil {
		return nil, onlineErr
	}
	_ = m.updateAccount(StoreSteam, func(a *StoreAccount) {
		a.SignedIn = true
		if a.Username == "" {
			if creds.SteamID64 != "" {
				a.Username = "Steam (" + creds.SteamID64 + ")"
			} else {
				a.Username = "Local Steam"
			}
		}
		a.Games = out
		a.LastSync = time.Now().Unix()
		if onlineErr != nil {
			a.LastError = "Local synced; Web API failed: " + onlineErr.Error()
		} else {
			a.LastError = ""
		}
	})
	return out, nil
}


func (m *Manager) steamSync() ([]StoreGame, error) {
	return m.steamSyncWithCreds("", "")
}

func fetchSteamWebAPI(apiKey, steamID64 string) ([]StoreGame, error) {
	url := fmt.Sprintf("https://api.steampowered.com/IPlayerService/GetOwnedGames/v0001/?key=%s&steamid=%s&include_appinfo=true&include_played_free_games=true&format=json", apiKey, steamID64)
	client := &http.Client{Timeout: 12 * time.Second}
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("Steam Web API returned HTTP %d", resp.StatusCode)
	}
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, err
	}
	var parsed struct {
		Response struct {
			Games []struct {
				AppID           int    `json:"appid"`
				Name            string `json:"name"`
				PlaytimeForever int64  `json:"playtime_forever"`
				RtimeLastPlayed int64  `json:"rtime_last_played"`
			} `json:"games"`
		} `json:"response"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return nil, err
	}
	out := make([]StoreGame, 0, len(parsed.Response.Games))
	for _, g := range parsed.Response.Games {
		id := strconv.Itoa(g.AppID)
		name := strings.TrimSpace(g.Name)
		if id == "0" || name == "" || steamSkipIDs[id] {
			continue
		}
		out = append(out, StoreGame{
			Store:      StoreSteam,
			ID:         id,
			Name:       name,
			CoverURL:   fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900_2x.jpg", id),
			Playtime:   g.PlaytimeForever * 60,
			LastPlayed: g.RtimeLastPlayed,
		})
	}
	return out, nil
}


func fetchSteamCommunityXML(steamID64 string) ([]StoreGame, error) {
	url := fmt.Sprintf("https://steamcommunity.com/profiles/%s/games?xml=1", steamID64)
	client := &http.Client{Timeout: 8 * time.Second}
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("User-Agent", "Mozilla/5.0")
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("Steam Community XML returned HTTP %d", resp.StatusCode)
	}
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, err
	}
	var doc struct {
		Games []struct {
			AppID string `xml:"appID"`
			Name  string `xml:"name"`
		} `xml:"games>game"`
	}
	if err := xml.Unmarshal(body, &doc); err != nil {
		return nil, err
	}
	out := make([]StoreGame, 0, len(doc.Games))
	for _, g := range doc.Games {
		id := strings.TrimSpace(g.AppID)
		name := strings.TrimSpace(g.Name)
		if id == "" || name == "" || steamSkipIDs[id] {
			continue
		}
		out = append(out, StoreGame{
			Store:    StoreSteam,
			ID:       id,
			Name:     name,
			CoverURL: fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900_2x.jpg", id),
		})
	}
	return out, nil
}

// SteamAppDetails contains rich metadata fetched from the Steam Store API.
type SteamAppDetails struct {
	Description       string
	Developer         string
	Publisher         string
	ReleaseDate       string
	Genres            []string
	HeaderImage       string
	RequiredSize      int64
	Rating            int
	AgeRating         string
	Languages         []string
	AchievementsTotal int
}

var steamSizeOnDiskRe = regexp.MustCompile(`"SizeOnDisk"\s+"(\d+)"`)

// FetchSteamAppDetails fetches store metadata for a Steam appID from store.steampowered.com.
func FetchSteamAppDetails(appID string) (SteamAppDetails, error) {
	url := fmt.Sprintf("https://store.steampowered.com/api/appdetails?appids=%s&l=english", appID)
	client := &http.Client{Timeout: 10 * time.Second}
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return SteamAppDetails{}, err
	}
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return SteamAppDetails{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return SteamAppDetails{}, fmt.Errorf("Steam appdetails returned HTTP %d", resp.StatusCode)
	}
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		return SteamAppDetails{}, err
	}
	var envelope map[string]struct {
		Success bool `json:"success"`
		Data    struct {
			ShortDescription string   `json:"short_description"`
			Developers       []string `json:"developers"`
			Publishers       []string `json:"publishers"`
			HeaderImage      string   `json:"header_image"`
			ReleaseDate      struct {
				Date string `json:"date"`
			} `json:"release_date"`
			Genres []struct {
				Description string `json:"description"`
			} `json:"genres"`
			Metacritic struct {
				Score int `json:"score"`
			} `json:"metacritic"`
			RequiredAge        json.RawMessage `json:"required_age"`
			SupportedLanguages string          `json:"supported_languages"`
			Achievements       struct {
				Total int `json:"total"`
			} `json:"achievements"`
			PCRequirements json.RawMessage `json:"pc_requirements"`
		} `json:"data"`
	}
	if err := json.Unmarshal(body, &envelope); err != nil {
		return SteamAppDetails{}, err
	}
	entry, ok := envelope[appID]
	if !ok || !entry.Success {
		return SteamAppDetails{}, errors.New("app details unavailable")
	}
	d := SteamAppDetails{
		Description:       strings.TrimSpace(entry.Data.ShortDescription),
		ReleaseDate:       strings.TrimSpace(entry.Data.ReleaseDate.Date),
		HeaderImage:       strings.TrimSpace(entry.Data.HeaderImage),
		Rating:            entry.Data.Metacritic.Score,
		AchievementsTotal: entry.Data.Achievements.Total,
	}
	if len(entry.Data.RequiredAge) > 0 {
		raw := strings.Trim(strings.TrimSpace(string(entry.Data.RequiredAge)), `"`)
		if raw != "" && raw != "0" && raw != "null" {
			d.AgeRating = raw
		}
	}
	if entry.Data.SupportedLanguages != "" {
		plain := htmlTagRe.ReplaceAllString(entry.Data.SupportedLanguages, "")
		if idx := strings.Index(plain, "languages with full audio support"); idx >= 0 {
			plain = plain[:idx]
		}
		for _, part := range strings.Split(plain, ",") {
			lang := strings.TrimSpace(strings.TrimSuffix(strings.TrimSpace(part), "*"))
			if lang != "" && len(d.Languages) < 12 {
				d.Languages = append(d.Languages, lang)
			}
		}
	}
	if len(entry.Data.PCRequirements) > 0 {
		var reqObj struct {
			Minimum     string `json:"minimum"`
			Recommended string `json:"recommended"`
		}
		if json.Unmarshal(entry.Data.PCRequirements, &reqObj) == nil {
			if sz := parseStorageBytes(reqObj.Minimum); sz > 0 {
				d.RequiredSize = sz
			} else if sz := parseStorageBytes(reqObj.Recommended); sz > 0 {
				d.RequiredSize = sz
			}
		}
	}
	if len(entry.Data.Developers) > 0 {
		d.Developer = strings.Join(entry.Data.Developers, ", ")
	}
	if len(entry.Data.Publishers) > 0 {
		d.Publisher = strings.Join(entry.Data.Publishers, ", ")
	}
	for _, g := range entry.Data.Genres {
		if name := strings.TrimSpace(g.Description); name != "" {
			d.Genres = append(d.Genres, name)
		}
	}
	return d, nil
}

// DownloadSteamArt fetches online Steam artwork ("grid", "hero", or "logo") with CDN fallbacks.
func DownloadSteamArt(appID, kind, headerFallback string) ([]byte, string, bool) {
	var urls []string
	switch kind {
	case "grid":
		urls = []string{
			fmt.Sprintf("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/%s/library_600x900_2x.jpg", appID),
			fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_600x900.jpg", appID),
		}
		if headerFallback != "" {
			urls = append(urls, headerFallback)
		}
		urls = append(urls, fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/header.jpg", appID))
	case "hero":
		urls = []string{
			fmt.Sprintf("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/%s/library_hero.jpg", appID),
			fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/library_hero.jpg", appID),
		}
		if headerFallback != "" {
			urls = append(urls, headerFallback)
		}
	case "logo":
		urls = []string{
			fmt.Sprintf("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/%s/logo.png", appID),
			fmt.Sprintf("https://cdn.cloudflare.steamstatic.com/steam/apps/%s/logo.png", appID),
		}
	default:
		return nil, "", false
	}

	client := &http.Client{Timeout: 8 * time.Second}
	for _, u := range urls {
		req, err := http.NewRequest("GET", u, nil)
		if err != nil {
			continue
		}
		req.Header.Set("User-Agent", "DUX-GameHub/1.0")
		req.Header.Set("Referer", "https://store.steampowered.com/")
		resp, err := client.Do(req)
		if err != nil {
			continue
		}
		if resp.StatusCode != http.StatusOK {
			resp.Body.Close()
			continue
		}
		data, err := io.ReadAll(io.LimitReader(resp.Body, 10<<20))
		resp.Body.Close()
		if err != nil || len(data) < 256 {
			continue
		}
		ext := ".jpg"
		if strings.HasSuffix(strings.ToLower(u), ".png") {
			ext = ".png"
		}
		return data, ext, true
	}
	return nil, "", false
}
