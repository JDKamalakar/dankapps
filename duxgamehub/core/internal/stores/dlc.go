package stores

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"
)

var (
	gogOwnedMu    sync.Mutex
	gogOwnedAt    time.Time
	gogOwnedCache map[string]bool
)

func (m *Manager) gogOwnedIDs(client *http.Client, accessToken string) map[string]bool {
	gogOwnedMu.Lock()
	if time.Since(gogOwnedAt) < 10*time.Minute && len(gogOwnedCache) > 0 {
		c := gogOwnedCache
		gogOwnedMu.Unlock()
		return c
	}
	gogOwnedMu.Unlock()

	req, err := http.NewRequest("GET", "https://embed.gog.com/user/data/games", nil)
	if err != nil {
		return nil
	}
	req.Header.Set("Authorization", "Bearer "+accessToken)
	resp, err := client.Do(req)
	if err != nil {
		return nil
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil
	}
	var parsed struct {
		Owned []json.Number `json:"owned"`
	}
	if json.NewDecoder(resp.Body).Decode(&parsed) != nil {
		return nil
	}
	out := make(map[string]bool, len(parsed.Owned))
	for _, n := range parsed.Owned {
		out[n.String()] = true
	}
	gogOwnedMu.Lock()
	gogOwnedCache = out
	gogOwnedAt = time.Now()
	gogOwnedMu.Unlock()
	return out
}

// DLCItem represents a single DLC entry for a base game, split into Owned vs Not Owned.
type DLCItem struct {
	ID    string `json:"id"`
	Name  string `json:"name"`
	Owned bool   `json:"owned"`
	Free  bool   `json:"free,omitempty"`
	Price string `json:"price,omitempty"`
}

// FetchDLCs returns catalog DLCs and ownership status following Playnite CheckDlc conventions.
func (m *Manager) FetchDLCs(launcher string) ([]DLCItem, error) {
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		return m.fetchSteamDLCs(gameID)
	case StoreGOG:
		return m.fetchGOGDLCs(gameID)
	case StoreEpic:
		return m.fetchEpicDLCs(gameID)
	default:
		return nil, nil
	}
}

var (
	acfDepotRe  = regexp.MustCompile(`"(\d+)"\s*\{`)
	vdfTicketRe = regexp.MustCompile(`"(\d+)"\s+"[0-9a-fA-F]{16,}"`)
)

// SteamAppInstalled reports whether a Steam appID currently has an appmanifest on disk.
func SteamAppInstalled(appID string) bool {
	if appID == "" {
		return false
	}
	home, _ := os.UserHomeDir()
	for _, p := range []string{
		filepath.Join(home, ".local/share/Steam/steamapps/appmanifest_"+appID+".acf"),
		filepath.Join(home, ".steam/steam/steamapps/appmanifest_"+appID+".acf"),
	} {
		if _, err := os.Stat(p); err == nil {
			return true
		}
	}
	return false
}

// SteamAppSizeOnDisk reads the exact installed SizeOnDisk from Steam's appmanifest_<appID>.acf.
func SteamAppSizeOnDisk(appID string) int64 {
	if appID == "" {
		return 0
	}
	home, _ := os.UserHomeDir()
	libs := []string{
		filepath.Join(home, ".local/share/Steam"),
		filepath.Join(home, ".steam/steam"),
	}
	for _, root := range libs {
		if raw, err := os.ReadFile(filepath.Join(root, "steamapps/libraryfolders.vdf")); err == nil {
			for _, line := range strings.Split(string(raw), "\n") {
				t := strings.TrimSpace(line)
				if strings.HasPrefix(t, `"path"`) {
					parts := strings.Split(t, `"`)
					if len(parts) >= 4 && parts[3] != "" {
						libs = append(libs, parts[3])
					}
				}
			}
		}
	}
	re := regexp.MustCompile(`"SizeOnDisk"\s+"(\d+)"`)
	for _, root := range libs {
		raw, err := os.ReadFile(filepath.Join(root, "steamapps/appmanifest_"+appID+".acf"))
		if err != nil {
			continue
		}
		if m := re.FindSubmatch(raw); len(m) >= 2 {
			if sz, err := strconv.ParseInt(string(m[1]), 10, 64); err == nil && sz > 0 {
				return sz
			}
		}
	}
	return 0
}

// steamAppTickets reads Steam's local cryptographic ownership tickets from userdata/*/config/localconfig.vdf.
// Every owned Steam app and DLC (installed or not) has a ticket entry under "apptickets".
func steamAppTickets() map[string]bool {
	out := map[string]bool{}
	home, _ := os.UserHomeDir()
	var files []string
	for _, pat := range []string{
		filepath.Join(home, ".local/share/Steam/userdata/*/config/localconfig.vdf"),
		filepath.Join(home, ".steam/steam/userdata/*/config/localconfig.vdf"),
	} {
		ms, _ := filepath.Glob(pat)
		files = append(files, ms...)
	}
	for _, p := range files {
		data, err := os.ReadFile(p)
		if err != nil {
			continue
		}
		text := string(data)
		idx := strings.Index(strings.ToLower(text), `"apptickets"`)
		if idx < 0 {
			continue
		}
		sub := text[idx:]
		if end := strings.Index(sub, "\n\t}"); end > 0 {
			sub = sub[:end]
		}
		for _, m := range vdfTicketRe.FindAllStringSubmatch(sub, -1) {
			out[m[1]] = true
		}
	}
	return out
}

func steamInstalledDepots(appID string) map[string]bool {
	out := map[string]bool{}
	home, _ := os.UserHomeDir()
	candidates := []string{
		filepath.Join(home, ".local/share/Steam/steamapps/appmanifest_"+appID+".acf"),
		filepath.Join(home, ".steam/steam/steamapps/appmanifest_"+appID+".acf"),
	}
	for _, p := range candidates {
		data, err := os.ReadFile(p)
		if err != nil {
			continue
		}
		text := string(data)
		for _, section := range []string{`"InstalledDepots"`, `"MountedDepots"`} {
			if idx := strings.Index(text, section); idx >= 0 {
				sub := text[idx:]
				if end := strings.Index(sub, "\n\t}"); end > 0 {
					sub = sub[:end]
				}
				for _, match := range acfDepotRe.FindAllStringSubmatch(sub, -1) {
					out[match[1]] = true
				}
			}
		}
	}
	return out
}

func (m *Manager) fetchSteamDLCs(appID string) ([]DLCItem, error) {
	if appID == "" {
		return nil, nil
	}
	client := &http.Client{Timeout: 10 * time.Second}
	u := "https://store.steampowered.com/api/dlcforapp/?appid=" + url.QueryEscape(appID) + "&l=english"
	resp, err := client.Get(u)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("steam dlcforapp HTTP %d", resp.StatusCode)
	}
	var parsed struct {
		DLC []struct {
			ID            int    `json:"id"`
			Name          string `json:"name"`
			IsFree        bool   `json:"is_free"`
			PriceOverview *struct {
				FinalFormatted string `json:"final_formatted"`
			} `json:"price_overview"`
		} `json:"dlc"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&parsed); err != nil {
		return nil, err
	}
	depots := steamInstalledDepots(appID)
	tickets := steamAppTickets()
	items := make([]DLCItem, 0, len(parsed.DLC))
	for _, d := range parsed.DLC {
		idStr := strconv.Itoa(d.ID)
		price := ""
		if d.PriceOverview != nil {
			price = d.PriceOverview.FinalFormatted
		} else if d.IsFree {
			price = "Free"
		}
		items = append(items, DLCItem{
			ID:    idStr,
			Name:  strings.TrimSpace(d.Name),
			Owned: depots[idStr] || tickets[idStr],
			Free:  d.IsFree,
			Price: price,
		})
	}
	return items, nil
}

func (m *Manager) fetchGOGDLCs(gogID string) ([]DLCItem, error) {
	if gogID == "" {
		return nil, nil
	}
	client := &http.Client{Timeout: 10 * time.Second}
	// 1. Full catalog DLC list (public).
	resp, err := client.Get("https://api.gog.com/products/" + url.PathEscape(gogID) + "?expand=expanded_dlcs")
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("GOG products HTTP %d", resp.StatusCode)
	}
	var prod struct {
		ExpandedDLCs []struct {
			ID    json.Number `json:"id"`
			Title string      `json:"title"`
		} `json:"expanded_dlcs"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&prod); err != nil {
		return nil, err
	}
	if len(prod.ExpandedDLCs) == 0 {
		return nil, nil
	}

	// 2. Check owned DLC IDs via authenticated GOG user/data/games owned product ID list.
	owned := map[string]bool{}
	if creds, err := m.gogReadCreds(); err == nil && creds.AccessToken != "" {
		if ids := m.gogOwnedIDs(client, creds.AccessToken); ids != nil {
			owned = ids
		}
	}

	items := make([]DLCItem, 0, len(prod.ExpandedDLCs))
	for _, d := range prod.ExpandedDLCs {
		idStr := d.ID.String()
		name := strings.TrimSpace(d.Title)
		items = append(items, DLCItem{
			ID:    idStr,
			Name:  name,
			Owned: owned[idStr],
		})
	}
	return items, nil
}

func (m *Manager) fetchEpicDLCs(epicID string) ([]DLCItem, error) {
	if epicID == "" {
		return nil, nil
	}
	epicDir := m.storeDir(StoreEpic)
	metaPath := filepath.Join(epicDir, "metadata", epicID+".json")
	data, err := os.ReadFile(metaPath)
	if err != nil {
		return nil, nil
	}
	var meta struct {
		Metadata struct {
			DLCItemList []struct {
				ID          string `json:"id"`
				Title       string `json:"title"`
				ReleaseInfo []struct {
					AppID string `json:"appId"`
				} `json:"releaseInfo"`
			} `json:"dlcItemList"`
		} `json:"metadata"`
	}
	if json.Unmarshal(data, &meta) != nil || len(meta.Metadata.DLCItemList) == 0 {
		return nil, nil
	}

	// Cross-reference against local legendary entitlements.json (catalogItemId + entitlementName)
	// AND standalone metadata/<appId>.json files (catches all owned downloadable Epic DLCs).
	ownedCatalog := map[string]bool{}
	ownedNames := map[string]bool{}
	if entData, err := os.ReadFile(filepath.Join(epicDir, "entitlements.json")); err == nil {
		var ents []struct {
			CatalogItemID   string `json:"catalogItemId"`
			EntitlementName string `json:"entitlementName"`
			Active          bool   `json:"active"`
		}
		if json.Unmarshal(entData, &ents) == nil {
			for _, e := range ents {
				if !e.Active {
					continue
				}
				if e.CatalogItemID != "" {
					ownedCatalog[e.CatalogItemID] = true
				}
				if e.EntitlementName != "" {
					ownedNames[e.EntitlementName] = true
				}
			}
		}
	}

	items := make([]DLCItem, 0, len(meta.Metadata.DLCItemList))
	seen := map[string]bool{}
	cleanDLCTitle := func(s string) string {
		s = strings.TrimSpace(s)
		for _, suf := range []string{" audience", " Audience"} {
			s = strings.TrimSuffix(s, suf)
		}
		return strings.TrimSpace(s)
	}
	for _, d := range meta.Metadata.DLCItemList {
		name := cleanDLCTitle(d.Title)
		if name == "" || seen[strings.ToLower(name)] {
			continue
		}
		seen[strings.ToLower(name)] = true
		installID := d.ID
		isOwned := ownedCatalog[d.ID] || (d.Title != "" && ownedNames[d.Title])
		for _, r := range d.ReleaseInfo {
			if r.AppID == "" {
				continue
			}
			installID = r.AppID
			if _, serr := os.Stat(filepath.Join(epicDir, "metadata", r.AppID+".json")); serr == nil {
				isOwned = true
			}
		}
		items = append(items, DLCItem{
			ID:    installID,
			Name:  name,
			Owned: isOwned,
		})
	}
	return items, nil
}

// InstallGameWithDLCs installs a store game and optionally installs the user-selected owned DLC IDs.
func (m *Manager) InstallGameWithDLCs(storeID, gameID, gameName string, dlcs []string) (string, error) {
	if gameName == "" {
		gameName = gameID
	}
	switch storeID {
	case StoreGOG:
		bin := m.ToolPath("gogdl")
		if bin == "" {
			return "", fmt.Errorf("gogdl is not installed — install it in Settings → Accounts")
		}
		installDir := filepath.Join(m.defaultInstallDir(StoreGOG), safeDirName(gameName))
		_ = os.MkdirAll(installDir, 0o755)
		go m.gogDownloadWithDLCs(gameID, gameName, installDir, dlcs)
		return "gogdl", nil

	case StoreEpic:
		args := []string{"install", gameID, "-y", "--skip-dlcs"}
		cmd, err := m.epicCmd(args...)
		if err != nil {
			return "", err
		}
		installDir := filepath.Join(m.defaultInstallDir(StoreEpic), safeDirName(gameName))
		go func() {
			m.runInstallWithProgress(storeID, gameID, gameName, installDir, cmd)
			for _, dlcID := range dlcs {
				if dlcID == "" {
					continue
				}
				if dcmd, derr := m.epicCmd("install", dlcID, "-y", "--skip-dlcs"); derr == nil {
					m.runInstallWithProgress(storeID, dlcID, gameName+" · "+dlcID, installDir, dcmd)
				}
			}
		}()
		return "legendary", nil

	default:
		return m.InstallGame(storeID, gameID, gameName)
	}
}

func (m *Manager) gogDownloadWithDLCs(gameID, gameName, installDir string, dlcs []string) {
	bin := m.ToolPath("gogdl")
	auth := m.gogAuthFile()
	osFlag := "windows"
	if err := exec.Command(bin, "--auth-config-path", auth, "info", gameID, "--platform", "linux").Run(); err == nil {
		osFlag = "linux"
	}
	args := []string{"--auth-config-path", auth, "download", gameID, "--path", installDir, "--platform", osFlag}
	if len(dlcs) > 0 {
		args = append(args, "--dlcs", strings.Join(dlcs, ","))
	} else {
		args = append(args, "--skip-dlcs")
	}
	cmd := exec.Command(bin, args...)
	m.runInstallWithProgress(StoreGOG, gameID, gameName, installDir, cmd)
}
