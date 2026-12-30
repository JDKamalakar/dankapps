package stores

import (
	"bufio"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"time"
)

const bnetAuthURL = "https://account.battle.net/"

func (m *Manager) bnetCmd(args ...string) (*exec.Cmd, error) {
	bin := m.ToolPath("bnet-client")
	if bin == "" {
		return nil, errors.New("bnet-client is not installed — click Install bnet-client on Battle.net")
	}
	return exec.Command(bin, args...), nil
}

func bnetConfigPath() string {
	home, _ := os.UserHomeDir()
	if xdg := os.Getenv("XDG_CONFIG_HOME"); xdg != "" {
		return filepath.Join(xdg, "bnet-client", "config.toml")
	}
	return filepath.Join(home, ".config", "bnet-client", "config.toml")
}

func parseBnetConfigGames() []StoreGame {
	data, err := os.ReadFile(bnetConfigPath())
	if err != nil {
		return nil
	}
	var out []StoreGame
	var curName, curProduct, curRoot string
	flush := func() {
		if curName == "" || curRoot == "" {
			return
		}
		if info, err := os.Stat(curRoot); err == nil && info.IsDir() {
			id := curProduct
			if id == "" {
				id = curName
			}
			out = append(out, StoreGame{
				Store:     StoreBattlenet,
				ID:        id,
				Name:      curName,
				Platform:  "windows",
				Installed: true,
				Dir:       curRoot,
			})
		}
	}
	sc := bufio.NewScanner(strings.NewReader(string(data)))
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if strings.HasPrefix(line, "[games.") && strings.HasSuffix(line, "]") {
			flush()
			curName = strings.Trim(line[len("[games."):len(line)-1], `"`)
			curProduct = ""
			curRoot = ""
			continue
		}
		if strings.HasPrefix(line, "[") {
			flush()
			curName = ""
			curProduct = ""
			curRoot = ""
			continue
		}
		if curName == "" {
			continue
		}
		if k, v, ok := strings.Cut(line, "="); ok {
			k = strings.TrimSpace(k)
			v = strings.Trim(strings.TrimSpace(v), `"`)
			switch k {
			case "product":
				curProduct = v
			case "root":
				curRoot = v
			}
		}
	}
	flush()
	return out
}

func (m *Manager) scanLocalBattlenetGames() []StoreGame {
	seen := map[string]StoreGame{}
	for _, g := range parseBnetConfigGames() {
		seen[g.ID] = g
	}

	home, _ := os.UserHomeDir()
	patterns := []string{
		filepath.Join(home, "Games/*/.build.info"),
	}
	for _, driveC := range eaPrefixRoots() {
		patterns = append(patterns,
			filepath.Join(driveC, "Program Files (x86)/*/.build.info"),
			filepath.Join(driveC, "Program Files/*/.build.info"),
			filepath.Join(driveC, "Games/*/.build.info"),
		)
	}
	for _, pat := range patterns {
		matches, _ := filepath.Glob(pat)
		for _, bi := range matches {
			dir := filepath.Dir(bi)
			name := filepath.Base(dir)
			lower := strings.ToLower(name)
			if lower == "battle.net" || lower == "blizzard" {
				continue
			}
			id := strings.ToLower(strings.ReplaceAll(name, " ", "_"))
			already := false
			for _, ex := range seen {
				if ex.Dir == dir {
					already = true
					break
				}
			}
			if already {
				continue
			}
			seen[id] = StoreGame{
				Store:     StoreBattlenet,
				ID:        id,
				Name:      name,
				Platform:  "windows",
				Installed: true,
				Dir:       dir,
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

func (m *Manager) battlenetLogin(input string) error {
	trimmed := strings.TrimSpace(input)
	if trimmed == "" {
		return m.updateAccount(StoreBattlenet, func(a *StoreAccount) {
			a.SignedIn = true
			a.Username = "Local Battle.net"
			a.Token = "local"
			a.LastError = ""
		})
	}
	// When bnet-client is installed, store session mode so sync merges its catalog.
	return m.updateAccount(StoreBattlenet, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = "Battle.net"
		a.Token = "bnet-client"
		a.LastError = ""
	})
}

func (m *Manager) battlenetLogout() error {
	return m.updateAccount(StoreBattlenet, func(a *StoreAccount) {
		*a = StoreAccount{}
	})
}

func (m *Manager) battlenetSync() ([]StoreGame, error) {
	merged := map[string]StoreGame{}
	for _, g := range m.scanLocalBattlenetGames() {
		merged[g.ID] = g
	}

	var catalogErr error
	if m.ToolPath("bnet-client") != "" {
		cmd, err := m.bnetCmd("games")
		if err != nil {
			catalogErr = err
		} else if out, err := cmd.Output(); err != nil {
			catalogErr = err
		} else {
			for _, line := range strings.Split(string(out), "\n") {
				line = strings.TrimSpace(line)
				if line == "" {
					continue
				}
				fields := strings.Fields(line)
				if len(fields) < 2 {
					continue
				}
				product := fields[0]
				name := strings.TrimSpace(strings.TrimPrefix(line, product))
				if product == "" || name == "" {
					continue
				}
				if prev, exists := merged[product]; exists && prev.Installed {
					prev.Name = name
					merged[product] = prev
				} else {
					merged[product] = StoreGame{
						Store:    StoreBattlenet,
						ID:       product,
						Name:     name,
						Platform: "windows",
					}
				}
			}
		}
	}

	games := make([]StoreGame, 0, len(merged))
	for _, g := range merged {
		games = append(games, g)
	}
	slices.SortFunc(games, func(a, b StoreGame) int {
		return strings.Compare(strings.ToLower(a.Name), strings.ToLower(b.Name))
	})
	_ = m.updateAccount(StoreBattlenet, func(a *StoreAccount) {
		a.SignedIn = true
		if a.Username == "" {
			a.Username = "Local Battle.net"
		}
		a.Games = games
		a.LastSync = time.Now().Unix()
		if catalogErr != nil {
			a.LastError = "Local synced; bnet-client catalog failed: " + catalogErr.Error()
		} else {
			a.LastError = ""
		}
	})
	return games, nil
}

// BnetDryRunSize returns the exact download size reported by `bnet-client install --dry-run <product>`.
func (m *Manager) BnetDryRunSize(product string) int64 {
	if product == "" {
		return 0
	}
	cmd, err := m.bnetCmd("install", "--dry-run", product)
	if err != nil {
		return 0
	}
	out, err := cmd.CombinedOutput()
	if err != nil {
		return 0
	}
	mm := bnetDrySizeRe.FindStringSubmatch(string(out))
	if len(mm) < 3 {
		return 0
	}
	val, err := strconv.ParseFloat(strings.ReplaceAll(mm[1], ",", "."), 64)
	if err != nil || val <= 0 {
		return 0
	}
	switch strings.ToLower(mm[2]) {
	case "tib", "tb":
		return int64(val * 1024 * 1024 * 1024 * 1024)
	case "gib", "gb":
		return int64(val * 1024 * 1024 * 1024)
	case "mib", "mb":
		return int64(val * 1024 * 1024)
	}
	return 0
}
