package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"
)

var (
	ubiSectionRe = regexp.MustCompile(`^\[Software\\\\(?:Wow6432Node\\\\)?Ubisoft\\\\Launcher\\\\Installs\\\\(\d+)\]`)
	ubiDirRe     = regexp.MustCompile(`^"InstallDir"="([^"]+)"`)

	// optima-cli returns internal sequential titles for older Assassin's Creed entries;
	// map their product IDs to proper retail titles so artwork/metadata lookups match accurately.
	ubiTitleOverrides = map[string]string{
		"82":   "Assassin's Creed",
		"4":    "Assassin's Creed II",
		"428":  "Assassin's Creed: Brotherhood",
		"40":   "Assassin's Creed: Revelations",
		"1651": "Assassin's Creed Chronicles: China",
		"1847": "Assassin's Creed Chronicles: India",
		"1848": "Assassin's Creed Chronicles: Russia",
		"1875": "Assassin's Creed Syndicate",
	}
)

func (m *Manager) optimaCmd(args ...string) (*exec.Cmd, error) {
	bin := m.ToolPath("optima-cli")
	if bin == "" {
		return nil, errors.New("optima-cli is not installed — click Install optima-cli on Ubisoft Connect")
	}
	return exec.Command(bin, args...), nil
}

func (m *Manager) scanLocalUbisoftGames() []StoreGame {
	seen := map[string]StoreGame{}

	for _, driveC := range eaPrefixRoots() {
		// 1. Parse Wine system.reg for Ubisoft Connect installed games
		pfxDir := filepath.Dir(driveC)
		regPath := filepath.Join(pfxDir, "system.reg")
		if data, err := os.ReadFile(regPath); err == nil {
			currentID := ""
			for _, line := range strings.Split(string(data), "\n") {
				line = strings.TrimSpace(line)
				if sm := ubiSectionRe.FindStringSubmatch(line); len(sm) == 2 {
					currentID = sm[1]
					continue
				}
				if strings.HasPrefix(line, "[") {
					currentID = ""
					continue
				}
				if currentID != "" {
					if dm := ubiDirRe.FindStringSubmatch(line); len(dm) == 2 {
						winDir := strings.ReplaceAll(strings.ReplaceAll(dm[1], `\\`, `/`), `\`, `/`)
						linuxDir := winDir
						if len(winDir) >= 3 && (winDir[0] == 'C' || winDir[0] == 'c') && winDir[1] == ':' {
							linuxDir = filepath.Join(driveC, strings.TrimPrefix(winDir[2:], "/"))
						}
						if info, err := os.Stat(linuxDir); err == nil && info.IsDir() {
							name := filepath.Base(linuxDir)
							seen[currentID] = StoreGame{
								Store:     StoreUbisoft,
								ID:        currentID,
								Name:      name,
								Platform:  "windows",
								Installed: true,
								Dir:       linuxDir,
							}
						}
					}
				}
			}
		}

		// 2. Fallback: Ubisoft Game Launcher/games/* folders
		gameFolders, _ := filepath.Glob(filepath.Join(driveC, "Program Files (x86)/Ubisoft/Ubisoft Game Launcher/games/*"))
		for _, gf := range gameFolders {
			info, err := os.Stat(gf)
			if err != nil || !info.IsDir() {
				continue
			}
			name := filepath.Base(gf)
			id := strings.ToLower(strings.ReplaceAll(name, " ", "_"))
			alreadyFound := false
			for _, existing := range seen {
				if existing.Dir == gf {
					alreadyFound = true
					break
				}
			}
			if alreadyFound {
				continue
			}
			seen[id] = StoreGame{
				Store:     StoreUbisoft,
				ID:        id,
				Name:      name,
				Platform:  "windows",
				Installed: true,
				Dir:       gf,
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

func (m *Manager) ubisoftLogin(input string) error {
	trimmed := strings.TrimSpace(input)
	// Empty input connects in Local Ubisoft Connect mode (no optima-cli needed).
	if trimmed == "" {
		return m.updateAccount(StoreUbisoft, func(a *StoreAccount) {
			a.SignedIn = true
			a.Username = "Local Ubisoft Connect"
			a.Token = "local"
			a.LastError = ""
		})
	}

	var args []string
	// Allow either "email:password" OR "ubi_v1 t=<ticket>" / "<ticket>" / "<ticket>:<session-id>"
	if idx := strings.Index(trimmed, ":"); idx > 0 && strings.Contains(trimmed[:idx], "@") && !strings.Contains(trimmed[:idx], " ") {
		email := strings.TrimSpace(trimmed[:idx])
		pass := trimmed[idx+1:]
		args = []string{"login", "--email", email, "--password", pass}
	} else {
		ticket := strings.TrimSpace(trimmed)
		ticket = strings.TrimPrefix(ticket, "Authorization:")
		ticket = strings.TrimSpace(ticket)
		if i := strings.Index(strings.ToLower(ticket), "ubi_v1 t="); i >= 0 {
			ticket = strings.TrimSpace(ticket[i+len("ubi_v1 t="):])
		}
		sessionID := ""
		if parts := strings.SplitN(ticket, ":", 2); len(parts) == 2 && !strings.Contains(parts[0], " ") {
			ticket = strings.TrimSpace(parts[0])
			sessionID = strings.TrimSpace(parts[1])
		}
		if ticket == "" {
			return errors.New("enter a ubi_v1 ticket (or ticket:session-id), email:password, or leave empty for local scan")
		}
		args = []string{"login", "--ticket", ticket}
		if sessionID != "" {
			args = append(args, "--session-id", sessionID)
		}
	}

	cmd, err := m.optimaCmd(args...)
	if err != nil {
		return err
	}
	out, err := cmd.CombinedOutput()
	if err != nil {
		msg := strings.TrimSpace(string(out))
		if msg == "" {
			msg = err.Error()
		}
		return fmt.Errorf("optima-cli login failed: %s", msg)
	}

	username := "Ubisoft Connect"
	if wcmd, werr := m.optimaCmd("whoami"); werr == nil {
		if wout, werr := wcmd.Output(); werr == nil {
			for _, line := range strings.Split(string(wout), "\n") {
				line = strings.TrimSpace(line)
				if line != "" {
					username = line
					break
				}
			}
		}
	}
	return m.updateAccount(StoreUbisoft, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = username
		a.Token = "optima"
		a.LastError = ""
	})
}

func (m *Manager) ubisoftLogout() error {
	return m.updateAccount(StoreUbisoft, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
}

func (m *Manager) ubisoftSync() ([]StoreGame, error) {
	merged := map[string]StoreGame{}
	for _, g := range m.scanLocalUbisoftGames() {
		merged[g.ID] = g
	}

	acc := m.account(StoreUbisoft)
	var cloudErr error
	if acc.Token == "optima" && m.ToolPath("optima-cli") != "" {
		cmd, err := m.optimaCmd("list-games", "--json")
		if err != nil {
			cloudErr = err
		} else if out, err := cmd.Output(); err != nil {
			cloudErr = fmt.Errorf("optima-cli list-games failed: %w", err)
		} else {
			var raw []struct {
				ProductID   json.RawMessage `json:"product_id"`
				Name        string          `json:"name"`
				Installable bool            `json:"installable"`
			}
			if err := json.Unmarshal(out, &raw); err != nil {
				cloudErr = fmt.Errorf("parse optima-cli list-games: %w", err)
			} else {
				for _, it := range raw {
					id := strings.Trim(strings.TrimSpace(string(it.ProductID)), `"`)
					if n, err := strconv.Atoi(id); err == nil && n > 0 {
						id = strconv.Itoa(n)
					}
					name := strings.TrimSpace(it.Name)
					if override, ok := ubiTitleOverrides[id]; ok {
						name = override
					}
					if id == "" || name == "" {
						continue
					}
					if prev, exists := merged[id]; exists && prev.Installed {
						if prev.Name == "" {
							prev.Name = name
						}
						merged[id] = prev
					} else {
						merged[id] = StoreGame{
							Store:    StoreUbisoft,
							ID:       id,
							Name:     name,
							Platform: "windows",
						}
					}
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
	_ = m.updateAccount(StoreUbisoft, func(a *StoreAccount) {
		a.SignedIn = true
		if a.Username == "" {
			a.Username = "Local Ubisoft Connect"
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
