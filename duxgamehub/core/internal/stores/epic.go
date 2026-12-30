package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

const epicAuthURL = "https://www.epicgames.com/id/login?redirectUrl=https%3A%2F%2Fwww.epicgames.com%2Fid%2Fapi%2Fredirect%3FclientId%3D34a02cf8f4414e29b15921876da36f9a%26responseType%3Dcode"

func (m *Manager) epicCmd(args ...string) (*exec.Cmd, error) {
	bin := m.ToolPath("legendary")
	if bin == "" {
		return nil, errors.New("legendary is not installed — click Install legendary on Epic Games Store")
	}
	cfgDir := m.storeDir(StoreEpic)
	if err := os.MkdirAll(cfgDir, 0o700); err != nil {
		return nil, err
	}
	cmd := exec.Command(bin, args...)
	cmd.Env = append(os.Environ(), "LEGENDARY_CONFIG_PATH="+cfgDir)
	return cmd, nil
}

func epicManifestDirs() []string {
	home, _ := os.UserHomeDir()
	patterns := []string{
		filepath.Join(home, ".wine/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, "Games/epic-games-store/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".local/share/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".config/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".local/share/bottles/bottles/*/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".var/app/com.usebottles.bottles/data/bottles/bottles/*/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".local/share/Steam/steamapps/compatdata/*/pfx/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".local/share/lutris/games/*/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
		filepath.Join(home, ".local/share/EpicGamesLauncher/drive_c/ProgramData/Epic/EpicGamesLauncher/Data/Manifests"),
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

func (m *Manager) scanLocalEpicGames() []StoreGame {
	seen := map[string]StoreGame{}

	// 1. Official Epic Games Launcher *.item manifests across Wine/Bottles/Proton/native prefixes
	for _, dir := range epicManifestDirs() {
		items, _ := filepath.Glob(filepath.Join(dir, "*.item"))
		for _, mf := range items {
			data, err := os.ReadFile(mf)
			if err != nil {
				continue
			}
			var item struct {
				AppName          string `json:"AppName"`
				DisplayName      string `json:"DisplayName"`
				InstallLocation  string `json:"InstallLocation"`
				LaunchExecutable string `json:"LaunchExecutable"`
				IsIncomplete     bool   `json:"bIsIncompleteInstall"`
				InstallSize      int64  `json:"InstallSize"`
			}
			if json.Unmarshal(data, &item) != nil || item.AppName == "" || item.DisplayName == "" {
				continue
			}
			execPath := ""
			if item.InstallLocation != "" && item.LaunchExecutable != "" {
				execPath = filepath.Join(item.InstallLocation, item.LaunchExecutable)
			}
			seen[item.AppName] = StoreGame{
				Store:     StoreEpic,
				ID:        item.AppName,
				Name:      item.DisplayName,
				Platform:  "windows",
				Installed: !item.IsIncomplete && item.InstallLocation != "",
				Dir:       item.InstallLocation,
				Exec:      execPath,
				SizeBytes: item.InstallSize,
			}
		}
	}

	// 2. Installed games from Heroic's legendary config or our own legendary config
	home, _ := os.UserHomeDir()
	instFiles := []string{
		filepath.Join(m.storeDir(StoreEpic), "installed.json"),
		filepath.Join(home, ".config/heroic/legendaryConfig/legendary/installed.json"),
		filepath.Join(home, ".config/legendary/installed.json"),
		filepath.Join(home, ".var/app/com.heroicgameslauncher.hgl/config/heroic/legendaryConfig/legendary/installed.json"),
	}
	for _, fp := range instFiles {
		data, err := os.ReadFile(fp)
		if err != nil {
			continue
		}
		var installed map[string]struct {
			AppName string `json:"app_name"`
			Title   string `json:"title"`
			Path    string `json:"install_path"`
			Exec    string `json:"executable"`
		}
		if json.Unmarshal(data, &installed) != nil {
			continue
		}
		for key, inst := range installed {
			id := inst.AppName
			if id == "" {
				id = key
			}
			if id == "" || inst.Title == "" {
				continue
			}
			if _, ok := seen[id]; ok {
				continue
			}
			execPath := ""
			if inst.Path != "" && inst.Exec != "" {
				execPath = filepath.Join(inst.Path, inst.Exec)
			}
			seen[id] = StoreGame{
				Store:     StoreEpic,
				ID:        id,
				Name:      inst.Title,
				Platform:  "windows",
				Installed: inst.Path != "",
				Dir:       inst.Path,
				Exec:      execPath,
			}
		}
	}

	out := make([]StoreGame, 0, len(seen))
	for _, g := range seen {
		out = append(out, g)
	}
	return out
}

func (m *Manager) epicLogin(code string) error {
	code = strings.TrimSpace(code)
	// Empty input connects in Local Epic mode (scans official Epic Launcher manifests without legendary).
	if code == "" {
		return m.updateAccount(StoreEpic, func(a *StoreAccount) {
			a.SignedIn = true
			a.Username = "Local Epic"
			a.Token = "local"
			a.LastError = ""
		})
	}
	if strings.Contains(code, "authorizationCode") {
		var parsed struct {
			AuthorizationCode string `json:"authorizationCode"`
		}
		if json.Unmarshal([]byte(code), &parsed) == nil && parsed.AuthorizationCode != "" {
			code = parsed.AuthorizationCode
		}
	}
	cmd, err := m.epicCmd("auth", "--code", code)
	if err != nil {
		return err
	}
	out, err := cmd.CombinedOutput()
	if err != nil {
		return fmt.Errorf("legendary login failed: %s", strings.TrimSpace(string(out)))
	}
	username := ""
	if data, err := os.ReadFile(filepath.Join(m.storeDir(StoreEpic), "user.json")); err == nil {
		var u struct {
			DisplayName string `json:"displayName"`
		}
		if json.Unmarshal(data, &u) == nil {
			username = u.DisplayName
		}
	}
	return m.updateAccount(StoreEpic, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.Token = "legendary"
		a.LastError = ""
	})
}

func (m *Manager) epicLogout() error {
	if cmd, err := m.epicCmd("auth", "--delete"); err == nil {
		_ = cmd.Run()
	}
	return os.RemoveAll(m.storeDir(StoreEpic))
}

func (m *Manager) epicSync() ([]StoreGame, error) {
	merged := map[string]StoreGame{}
	for _, g := range m.scanLocalEpicGames() {
		merged[g.ID] = g
	}

	acc := m.account(StoreEpic)
	var cloudErr error
	if acc.Token != "local" && m.ToolPath("legendary") != "" {
		cmd, err := m.epicCmd("list", "--json")
		if err != nil {
			cloudErr = err
		} else if out, err := cmd.Output(); err != nil {
			cloudErr = fmt.Errorf("legendary list failed: %w", err)
		} else {
			var raw []struct {
				AppName  string `json:"app_name"`
				AppTitle string `json:"app_title"`
				Metadata struct {
					KeyImages []struct {
						Type string `json:"type"`
						URL  string `json:"url"`
					} `json:"keyImages"`
				} `json:"metadata"`
			}
			if err := json.Unmarshal(out, &raw); err != nil {
				cloudErr = fmt.Errorf("parse legendary list: %w", err)
			} else {
				installed := map[string]struct {
					Path string `json:"install_path"`
					Exec string `json:"executable"`
				}{}
				if data, err := os.ReadFile(filepath.Join(m.storeDir(StoreEpic), "installed.json")); err == nil {
					_ = json.Unmarshal(data, &installed)
				}
				for _, it := range raw {
					if it.AppName == "" || it.AppTitle == "" {
						continue
					}
					cover := ""
					for _, img := range it.Metadata.KeyImages {
						if img.Type == "DieselGameBoxTall" || (cover == "" && img.Type == "DieselGameBox") {
							cover = img.URL
						}
					}
					inst, ok := installed[it.AppName]
					execPath := ""
					if ok && inst.Path != "" && inst.Exec != "" {
						execPath = filepath.Join(inst.Path, inst.Exec)
					}
					g := StoreGame{
						Store:     StoreEpic,
						ID:        it.AppName,
						Name:      it.AppTitle,
						Platform:  "windows",
						CoverURL:  cover,
						Installed: ok,
						Dir:       inst.Path,
						Exec:      execPath,
					}
					if prev, exists := merged[it.AppName]; exists && prev.Installed && !g.Installed {
						prev.CoverURL = cover
						merged[it.AppName] = prev
					} else {
						merged[it.AppName] = g
					}
				}
			}
		}
	}

	if len(merged) == 0 && cloudErr != nil {
		return nil, cloudErr
	}

	// Pull cloud playtimes from Epic library-service (Heroic 3.0 bidirectional sync).
	if times, err := m.FetchEpicPlaytimes(); err == nil {
		for id, secs := range times {
			if g, ok := merged[id]; ok && secs > g.Playtime {
				g.Playtime = secs
				merged[id] = g
			}
		}
	}

	games := make([]StoreGame, 0, len(merged))
	for _, g := range merged {
		games = append(games, g)
	}
	_ = m.updateAccount(StoreEpic, func(a *StoreAccount) {
		a.SignedIn = true
		if a.Username == "" {
			a.Username = "Local Epic"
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
