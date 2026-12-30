// Package stores provides standalone, Heroic-free integrations for the digital
// game stores supported by Heroic Games Launcher: Epic Games Store (legendary),
// GOG.com (gogdl + REST API), Amazon Games / Prime Gaming (nile), itch.io
// (REST API + optional butler), ZOOM Platform (REST API), and Humble Bundle
// (session cookie REST API).
package stores

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"time"
)

const (
	StoreSteam     = "steam"
	StoreEpic      = "epic"
	StoreGOG       = "gog"
	StoreAmazon    = "amazon"
	StoreEA        = "ea"
	StoreUbisoft   = "ubisoft"
	StoreBattlenet = "battlenet"
	StorePSN       = "psn"
	StoreItchio    = "itchio"
	StoreZoom      = "zoom"
	StoreHumble    = "humble"
)

var AllStores = []string{StoreSteam, StoreEpic, StoreGOG, StoreAmazon, StoreUbisoft, StoreEA, StoreBattlenet, StorePSN, StoreItchio, StoreZoom, StoreHumble}

type StoreGame struct {
	Store        string            `json:"store"`
	ID           string            `json:"id"`
	Name         string            `json:"name"`
	Platform     string            `json:"platform,omitempty"` // "" for linux/multi, "windows" for windows-only
	IconURL      string            `json:"iconUrl,omitempty"`
	CoverURL     string            `json:"coverUrl,omitempty"`
	Installed    bool              `json:"installed,omitempty"`
	Exec         string            `json:"exec,omitempty"`
	Dir          string            `json:"dir,omitempty"`
	Playtime     int64             `json:"playtime,omitempty"`
	LastPlayed   int64             `json:"lastPlayed,omitempty"`
	Description  string            `json:"description,omitempty"`
	Developer    string            `json:"developer,omitempty"`
	Publisher    string            `json:"publisher,omitempty"`
	ReleaseDate  string            `json:"releaseDate,omitempty"`
	Genres       []string          `json:"genres,omitempty"`
	SizeBytes       int64             `json:"sizeBytes,omitempty"`
	RequiredSize    int64             `json:"requiredSize,omitempty"`
	UpdateAvailable bool              `json:"updateAvailable,omitempty"`
	LocalArt        map[string]string `json:"-"`
}

type StoreAccount struct {
	SignedIn  bool        `json:"signedIn"`
	Username  string      `json:"username,omitempty"`
	Token     string      `json:"token,omitempty"`
	LastSync  int64       `json:"lastSync,omitempty"`
	LastError string      `json:"lastError,omitempty"`
	Games     []StoreGame `json:"games,omitempty"`
}

type StoreStatus struct {
	ID            string `json:"id"`
	Name          string `json:"name"`
	ToolName      string `json:"toolName,omitempty"`
	ToolInstalled bool   `json:"toolInstalled"`
	ToolRequired  bool   `json:"toolRequired"`
	SignedIn      bool   `json:"signedIn"`
	Username      string `json:"username,omitempty"`
	GameCount     int    `json:"gameCount"`
	LastSync      int64  `json:"lastSync,omitempty"`
	LastError     string `json:"lastError,omitempty"`
	AuthURL       string `json:"authUrl,omitempty"`
	AuthHint      string `json:"authHint,omitempty"`
}

type stateFile struct {
	Accounts map[string]StoreAccount `json:"accounts"`
}

type DownloadProgress struct {
	Name      string `json:"name"`
	Store     string `json:"store,omitempty"`
	Stage     string `json:"stage"`
	Done      int64  `json:"done"`
	Total     int64  `json:"total"`
	Speed     int64  `json:"speed"`
	Error     string `json:"error"`
	Kind      string `json:"kind,omitempty"`
	StartedAt int64  `json:"startedAt,omitempty"`
}

type Manager struct {
	mu            sync.Mutex
	dataDir       string
	cfgDir        string
	state         stateFile
	toolBusy      map[string]bool
	toolDownloads map[string]DownloadProgress
	onProgress      func(finished string)
	onInstallDone   func(storeID, gameID, installDir string)
}

func NewManager(dataDir, cfgDir string) *Manager {
	m := &Manager{
		dataDir:       dataDir,
		cfgDir:        cfgDir,
		state:         stateFile{Accounts: map[string]StoreAccount{}},
		toolBusy:      map[string]bool{},
		toolDownloads: map[string]DownloadProgress{},
	}
	_ = m.load()
	return m
}

func (m *Manager) SetProgressCallback(fn func(finished string)) {
	m.mu.Lock()
	m.onProgress = fn
	m.mu.Unlock()
}

// SetInstallDoneCallback runs after a store game finishes installing so the library refreshes.
func (m *Manager) SetInstallDoneCallback(fn func(storeID, gameID, installDir string)) {
	m.mu.Lock()
	m.onInstallDone = fn
	m.mu.Unlock()
}

func (m *Manager) Downloads() []DownloadProgress {
	m.mu.Lock()
	defer m.mu.Unlock()
	out := make([]DownloadProgress, 0, len(m.toolDownloads))
	for _, d := range m.toolDownloads {
		out = append(out, d)
	}
	// Keep list strictly newest-to-oldest (progress updates preserve StartedAt).
	slices.SortFunc(out, func(a, b DownloadProgress) int {
		if a.StartedAt != b.StartedAt {
			if a.StartedAt > b.StartedAt {
				return -1
			}
			return 1
		}
		return strings.Compare(strings.ToLower(a.Name), strings.ToLower(b.Name))
	})
	return out
}

func (m *Manager) setDownload(d DownloadProgress, finished string) {
	m.mu.Lock()
	if d.Stage == "" {
		delete(m.toolDownloads, d.Name)
	} else {
		if prev, exists := m.toolDownloads[d.Name]; exists && prev.StartedAt > 0 {
			d.StartedAt = prev.StartedAt
		} else if d.StartedAt == 0 {
			d.StartedAt = time.Now().UnixNano()
		}
		m.toolDownloads[d.Name] = d
	}
	cb := m.onProgress
	m.mu.Unlock()
	if cb != nil {
		cb(finished)
	}
}

// SetDownload exposes progress reporting for backend tasks (such as metadata enrichment).
func (m *Manager) SetDownload(d DownloadProgress, finished string) {
	m.setDownload(d, finished)
}

func (m *Manager) statePath() string {
	return filepath.Join(m.cfgDir, "stores.json")
}

func (m *Manager) storeDir(id string) string {
	return filepath.Join(m.dataDir, "stores", id)
}

func (m *Manager) toolsDir() string {
	return filepath.Join(m.dataDir, "tools")
}

func (m *Manager) load() error {
	data, err := os.ReadFile(m.statePath())
	if err != nil {
		return err
	}
	var st stateFile
	if err := json.Unmarshal(data, &st); err != nil {
		return err
	}
	if st.Accounts == nil {
		st.Accounts = map[string]StoreAccount{}
	}
	m.state = st
	return nil
}

func (m *Manager) saveLocked() error {
	if err := os.MkdirAll(filepath.Dir(m.statePath()), 0o700); err != nil {
		return err
	}
	data, err := json.MarshalIndent(m.state, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(m.statePath(), data, 0o600)
}

func (m *Manager) updateAccount(id string, fn func(a *StoreAccount)) error {
	m.mu.Lock()
	defer m.mu.Unlock()
	acc := m.state.Accounts[id]
	fn(&acc)
	m.state.Accounts[id] = acc
	return m.saveLocked()
}

func (m *Manager) account(id string) StoreAccount {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.state.Accounts[id]
}

func storeMeta(id string) (name, toolName string, toolRequired bool, authURL, authHint string) {
	switch id {
	case StoreSteam:
		return "Steam", "", false,
			steamAuthURL, "Leave empty to auto-detect local Steam, or enter SteamID64 / Steam Web API key / SteamID64:API_KEY"
	case StoreEpic:
		return "Epic Games Store", "legendary", false,
			epicAuthURL, "Leave empty to scan local Epic Games Launcher manifests, or install legendary and paste your authorizationCode for full cloud sync"
	case StoreGOG:
		return "GOG.com", "gogdl", true,
			gogAuthURL, "Click Open Sign-In, then paste the redirected URL (containing code=...) or raw code/token"
	case StoreAmazon:
		return "Amazon Games (Prime)", "nile", true,
			"", "Click Open Sign-In to generate an Amazon login URL, then paste the redirected URL or token/code"
	case StoreEA:
		return "EA App", "", false,
			eaAuthURL, "Leave empty for local scan, or click Open Sign-In and paste the redirected URL (containing access_token=...)"
	case StoreUbisoft:
		return "Ubisoft Connect", "optima-cli", false,
			"https://connect.ubisoft.com", "Leave empty for local scan. Cloud sync (optima-cli): open connect.ubisoft.com → F12 → Network → filter 'ubiservices' → F5 → click 'me'/'profiles' (xhr) → copy authorization (after 'ubi_v1 t=') & ubi-sessionid as TICKET:SESSION_ID"
	case StoreBattlenet:
		return "Battle.net", "bnet-client", false,
			bnetAuthURL, "Leave empty and click Connect / Sync — scans local Battle.net installs (.build.info) and merges the bnet-client catalog automatically. Browser login is only needed to launch games logged in with bnet-client."
	case StorePSN:
		return "PlayStation Network", "", false,
			psnAuthURL, "Sign into playstation.com in your browser, open ca.account.sony.com/api/v1/ssocookie, and paste the JSON or 64-character npsso token"
	case StoreItchio:
		return "itch.io", "butler", false,
			"https://itch.io/user/settings/api-keys", "Generate a personal API key on itch.io and paste it here (no CLI required to sync)"
	case StoreZoom:
		return "ZOOM Platform", "", false,
			"https://www.zoom-platform.com", "Paste the callback URL containing li_token=... or the raw li_token"
	case StoreHumble:
		return "Humble Bundle", "", false,
			"https://www.humblebundle.com/home/library", "Paste your _simpleauth_sess cookie value from humblebundle.com"
	default:
		return id, "", false, "", ""
	}
}

func (m *Manager) List() []StoreStatus {
	out := make([]StoreStatus, 0, len(AllStores))
	for _, id := range AllStores {
		name, tool, required, authURL, authHint := storeMeta(id)
		acc := m.account(id)
		toolInstalled := tool == "" || m.ToolPath(tool) != ""
		out = append(out, StoreStatus{
			ID:            id,
			Name:          name,
			ToolName:      tool,
			ToolInstalled: toolInstalled,
			ToolRequired:  required,
			SignedIn:      acc.SignedIn,
			Username:      acc.Username,
			GameCount:     len(acc.Games),
			LastSync:      acc.LastSync,
			LastError:     acc.LastError,
			AuthURL:       authURL,
			AuthHint:      authHint,
		})
	}
	return out
}

func (m *Manager) BeginAuth(storeID string) (map[string]any, error) {
	switch storeID {
	case StoreSteam:
		return map[string]any{"url": steamAuthURL, "store": storeID}, nil
	case StoreEpic:
		return map[string]any{"url": epicAuthURL, "store": storeID}, nil
	case StoreGOG:
		return map[string]any{"url": gogAuthURL, "store": storeID}, nil
	case StoreAmazon:
		return m.amazonBeginLogin()
	case StoreEA:
		return map[string]any{"url": eaAuthURL, "store": storeID}, nil
	case StoreUbisoft:
		return map[string]any{"url": "https://connect.ubisoft.com", "store": storeID}, nil
	case StoreBattlenet:
		return map[string]any{"url": bnetAuthURL, "store": storeID}, nil
	case StorePSN:
		return map[string]any{"url": psnAuthURL, "store": storeID}, nil
	case StoreItchio:
		return map[string]any{"url": "https://itch.io/user/settings/api-keys", "store": storeID}, nil
	case StoreZoom:
		return map[string]any{"url": zoomAuthURL, "store": storeID}, nil
	case StoreHumble:
		return map[string]any{"url": "https://www.humblebundle.com/home/library", "store": storeID}, nil
	default:
		return nil, errors.New("unknown store: " + storeID)
	}
}

func (m *Manager) Login(storeID, input string, extra map[string]any) error {
	var err error
	switch storeID {
	case StoreSteam:
		err = m.steamLogin(input)
	case StoreEpic:
		err = m.epicLogin(input)
	case StoreGOG:
		err = m.gogLogin(input)
	case StoreAmazon:
		err = m.amazonCompleteLogin(input, extra)
	case StoreEA:
		err = m.eaLogin(input)
	case StoreUbisoft:
		err = m.ubisoftLogin(input)
	case StoreBattlenet:
		err = m.battlenetLogin(input)
	case StorePSN:
		err = m.psnLogin(input)
	case StoreItchio:
		err = m.itchioLogin(input)
	case StoreZoom:
		err = m.zoomLogin(input)
	case StoreHumble:
		err = m.humbleLogin(input)
	default:
		err = errors.New("unknown store: " + storeID)
	}
	if err != nil {
		_ = m.updateAccount(storeID, func(a *StoreAccount) {
			a.LastError = err.Error()
		})
	}
	return err
}

func (m *Manager) Logout(storeID string) error {
	var err error
	switch storeID {
	case StoreSteam:
		return m.steamLogout()
	case StoreEpic:
		err = m.epicLogout()
	case StoreGOG:
		err = m.gogLogout()
	case StoreAmazon:
		err = m.amazonLogout()
	case StoreEA:
		return m.eaLogout()
	case StoreUbisoft:
		return m.ubisoftLogout()
	case StoreBattlenet:
		return m.battlenetLogout()
	case StorePSN:
		return m.psnLogout()
	case StoreItchio, StoreZoom, StoreHumble:
		err = os.RemoveAll(m.storeDir(storeID))
	default:
		return errors.New("unknown store: " + storeID)
	}
	_ = m.updateAccount(storeID, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
	return err
}

func (m *Manager) Sync(storeID string) ([]StoreGame, error) {
	var games []StoreGame
	var err error
	switch storeID {
	case StoreSteam:
		games, err = m.steamSync()
	case StoreEpic:
		games, err = m.epicSync()
	case StoreGOG:
		games, err = m.gogSync()
	case StoreAmazon:
		games, err = m.amazonSync()
	case StoreEA:
		return m.eaSync()
	case StoreUbisoft:
		return m.ubisoftSync()
	case StoreBattlenet:
		return m.battlenetSync()
	case StorePSN:
		return m.psnSync()
	case StoreItchio:
		games, err = m.itchioSync()
	case StoreZoom:
		games, err = m.zoomSync()
	case StoreHumble:
		games, err = m.humbleSync()
	default:
		return nil, errors.New("unknown store: " + storeID)
	}
	_ = m.updateAccount(storeID, func(a *StoreAccount) {
		if err != nil {
			a.LastError = err.Error()
			return
		}
		a.Games = games
		a.LastSync = time.Now().Unix()
		a.LastError = ""
	})
	return games, err
}

func (m *Manager) SyncSteam(apiKey, steamID64 string) ([]StoreGame, error) {
	return m.steamSyncWithCreds(apiKey, steamID64)
}

func (m *Manager) SyncAll() (map[string][]StoreGame, map[string]string) {
	results := map[string][]StoreGame{}
	errs := map[string]string{}
	for _, id := range AllStores {
		if !m.account(id).SignedIn {
			continue
		}
		games, err := m.Sync(id)
		if err != nil {
			errs[id] = err.Error()
			continue
		}
		results[id] = games
	}
	return results, errs
}
