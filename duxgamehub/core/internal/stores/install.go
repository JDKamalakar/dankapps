package stores

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
)

var (
	pctRe   = regexp.MustCompile(`(\d{1,3}(?:\.\d+)?)\s*%`)
	sizeRe  = regexp.MustCompile(`(\d+(?:\.\d+)?)\s*(GiB|MiB|KiB|GB|MB|KB|B)\s*/\s*(\d+(?:\.\d+)?)\s*(GiB|MiB|KiB|GB|MB|KB|B)`)
	speedRe = regexp.MustCompile(`(\d+(?:\.\d+)?)\s*(GiB|MiB|KiB|GB|MB|KB)/s`)
)

func parseUnitBytes(valStr, unit string) int64 {
	v, err := strconv.ParseFloat(valStr, 64)
	if err != nil || v < 0 {
		return 0
	}
	switch strings.ToLower(unit) {
	case "gib":
		return int64(v * 1024 * 1024 * 1024)
	case "gb":
		return int64(v * 1e9)
	case "mib":
		return int64(v * 1024 * 1024)
	case "mb":
		return int64(v * 1e6)
	case "kib":
		return int64(v * 1024)
	case "kb":
		return int64(v * 1e3)
	default:
		return int64(v)
	}
}

// splitCRLF splits on both '\r' and '\n' so CLI progress bars updating in place are scanned live.
func splitCRLF(data []byte, atEOF bool) (advance int, token []byte, err error) {
	if atEOF && len(data) == 0 {
		return 0, nil, nil
	}
	for i, b := range data {
		if b == '\n' || b == '\r' {
			return i + 1, data[:i], nil
		}
	}
	if atEOF {
		return len(data), data, nil
	}
	return 0, nil, nil
}
var safeDirRe = regexp.MustCompile(`[^a-zA-Z0-9._ -]+`)

func safeDirName(name string) string {
	s := strings.TrimSpace(safeDirRe.ReplaceAllString(name, ""))
	s = strings.Trim(s, ". ")
	if s == "" {
		return "game"
	}
	return s
}

func storeDisplayLabel(storeID string) string {
	switch storeID {
	case StoreSteam:
		return "Steam"
	case StoreEpic:
		return "Epic"
	case StoreGOG:
		return "GOG"
	case StoreAmazon:
		return "Amazon"
	case StoreUbisoft:
		return "Ubisoft"
	case StoreEA:
		return "EA"
	case StoreBattlenet:
		return "Battle.net"
	case StorePSN:
		return "PlayStation"
	default:
		return storeID
	}
}

func (m *Manager) gogDownloadWithFallback(gameID, gameName, installDir string) {
	bin := m.ToolPath("gogdl")
	auth := m.gogAuthFile()
	// Prefer native Linux first; fall back to Windows when the game has no Linux build.
	if err := exec.Command(bin, "--auth-config-path", auth, "info", gameID, "--platform", "linux").Run(); err == nil {
		cmd := exec.Command(bin, "--auth-config-path", auth, "download", gameID, "--path", installDir, "--platform", "linux")
		m.runInstallWithProgress(StoreGOG, gameID, gameName, installDir, cmd)
		return
	}
	cmd := exec.Command(bin, "--auth-config-path", auth, "download", gameID, "--path", installDir, "--platform", "windows")
	m.runInstallWithProgress(StoreGOG, gameID, gameName, installDir, cmd)
}
func (m *Manager) defaultInstallDir(storeID string) string {
	home, _ := os.UserHomeDir()
	dir := filepath.Join(home, "Games", storeID)
	_ = os.MkdirAll(dir, 0o755)
	return dir
}

// InstallGame triggers a background installation for a store game using its
// CLI tool where available (without launching a full store GUI).
func (m *Manager) InstallGame(storeID, gameID, gameName string) (string, error) {
	if gameName == "" {
		gameName = gameID
	}
	switch storeID {
	case StoreEpic:
		cmd, err := m.epicCmd("install", gameID, "-y")
		if err != nil {
			return "", err
		}
		installDir := filepath.Join(m.defaultInstallDir(StoreEpic), safeDirName(gameName))
		go m.runInstallWithProgress(storeID, gameID, gameName, installDir, cmd)
		return "legendary", nil

	case StoreGOG:
		bin := m.ToolPath("gogdl")
		if bin == "" {
			return "", errors.New("gogdl is not installed — install it in Settings → Accounts")
		}
		installDir := filepath.Join(m.defaultInstallDir(StoreGOG), safeDirName(gameName))
		_ = os.MkdirAll(installDir, 0o755)
		go m.gogDownloadWithFallback(gameID, gameName, installDir)
		return "gogdl", nil

	case StoreAmazon:
		installDir := filepath.Join(m.defaultInstallDir(StoreAmazon), safeDirName(gameName))
		_ = os.MkdirAll(installDir, 0o755)
		cmd, err := m.nileCmd("install", gameID, "--path", installDir)
		if err != nil {
			return "", err
		}
		go m.runInstallWithProgress(storeID, gameID, gameName, installDir, cmd)
		return "nile", nil

	case StoreSteam:
		// Use steam://install/<appID> which triggers Steam's background downloader silently.
		// If steamcmd is installed, prefer headless steamcmd.
		if steamcmd, err := exec.LookPath("steamcmd"); err == nil {
			installDir := m.defaultInstallDir(StoreSteam)
			cmd := exec.Command(steamcmd, "+force_install_dir", installDir, "+login", "anonymous", "+app_update", gameID, "validate", "+quit")
			go m.runInstallWithProgress(storeID, gameID, gameName, installDir, cmd)
			return "steamcmd", nil
		}
		cmd := exec.Command("xdg-open", "steam://install/"+gameID)
		if err := cmd.Start(); err != nil {
			return "", fmt.Errorf("could not trigger Steam install: %w", err)
		}
		go func() { _ = cmd.Wait() }()
		return "steam-protocol", nil

	case StoreUbisoft:
		bin := m.ToolPath("optima-cli")
		if bin == "" {
			return "", errors.New("optima-cli is not installed — install it in Settings → Accounts")
		}
		who, werr := exec.Command(bin, "whoami").CombinedOutput()
		whoLow := strings.ToLower(string(who))
		if werr != nil || strings.Contains(whoLow, "not logged") || strings.Contains(whoLow, "unauthorized") || strings.Contains(whoLow, "expired") {
			// Attempt silent session refresh before asking the user to re-authenticate in Settings.
			if rerr := exec.Command(bin, "refresh").Run(); rerr == nil {
				who, werr = exec.Command(bin, "whoami").CombinedOutput()
				whoLow = strings.ToLower(string(who))
			}
			if werr != nil || strings.Contains(whoLow, "not logged") || strings.Contains(whoLow, "unauthorized") || strings.Contains(whoLow, "expired") {
				return "", errors.New("Ubisoft download login needed — open Settings → Accounts → Ubisoft Connect and sign in with email:password or TICKET:SESSION_ID")
			}
		}
		cmd := exec.Command(bin, "install", gameID)
		go m.runInstallWithProgress(storeID, gameID, gameName, "", cmd)
		return "optima-cli", nil
	case StoreEA:
		return "", errors.New("EA background install requires EA App (no standalone install CLI yet)")
	case StoreBattlenet:
		bin := m.ToolPath("bnet-client")
		if bin == "" {
			return "", errors.New("bnet-client is not installed — install it in Settings → Accounts")
		}
		cmd := exec.Command(bin, "install", gameID)
		go m.runInstallWithProgress(storeID, gameID, gameName, "", cmd)
		return "bnet-client", nil
	default:
		return "", fmt.Errorf("background install is not supported for %s yet", storeID)
	}
}

func (m *Manager) runInstallWithProgress(storeID, gameID, name, installDir string, cmd *exec.Cmd) {
	storeLabel := storeDisplayLabel(storeID)
	m.setDownload(DownloadProgress{
		Name:  name,
		Store: storeLabel,
		Stage: "download",
		Done:  0,
		Total: 100,
		Kind:  "game",
	}, "")

	stdout, err := cmd.StdoutPipe()
	if err != nil {
		m.setDownload(DownloadProgress{Name: name, Store: storeLabel, Stage: "failed", Error: err.Error(), Kind: "game"}, "")
		return
	}
	stderr, err := cmd.StderrPipe()
	if err != nil {
		m.setDownload(DownloadProgress{Name: name, Store: storeLabel, Stage: "failed", Error: err.Error(), Kind: "game"}, "")
		return
	}
	if err := cmd.Start(); err != nil {
		m.setDownload(DownloadProgress{Name: name, Store: storeLabel, Stage: "failed", Error: err.Error(), Kind: "game"}, "")
		return
	}

	var lastDone, lastTotal, lastSpeed int64
	var lastLine string
	scan := func(r io.Reader) {
		sc := bufio.NewScanner(r)
		sc.Split(splitCRLF)
		for sc.Scan() {
			line := strings.TrimSpace(sc.Text())
			if line == "" {
				continue
			}
			lastLine = line
			var done, total, speed int64
			if sm := speedRe.FindStringSubmatch(line); len(sm) >= 3 {
				speed = parseUnitBytes(sm[1], sm[2])
			}
			if zm := sizeRe.FindStringSubmatch(line); len(zm) >= 5 {
				done = parseUnitBytes(zm[1], zm[2])
				total = parseUnitBytes(zm[3], zm[4])
			} else if mm := pctRe.FindStringSubmatch(line); len(mm) >= 2 {
				if v, perr := strconv.ParseFloat(mm[1], 64); perr == nil {
					p := int64(v)
					if p > 100 {
						p = 100
					}
					done, total = p, 100
				}
			}
			if total > 0 && (done != lastDone || total != lastTotal || speed != lastSpeed) {
				lastDone, lastTotal, lastSpeed = done, total, speed
				m.setDownload(DownloadProgress{
					Name:  name,
					Store: storeLabel,
					Stage: "download",
					Done:  done,
					Total: total,
					Speed: speed,
					Kind:  "game",
				}, "")
			}
		}
	}

	doneCh := make(chan struct{})
	go func() {
		scan(stderr)
		close(doneCh)
	}()
	scan(stdout)
	<-doneCh

	if err := cmd.Wait(); err != nil {
		msg := err.Error()
		if lastLine != "" {
			msg = lastLine + " (" + msg + ")"
		}
		m.setDownload(DownloadProgress{Name: name, Store: storeLabel, Stage: "failed", Error: msg, Kind: "game"}, "")
		return
	}
	m.setDownload(DownloadProgress{Name: name, Store: storeLabel, Stage: ""}, name)
	m.mu.Lock()
	cb := m.onInstallDone
	m.mu.Unlock()
	if cb != nil {
		cb(storeID, gameID, installDir)
	}
}

// UninstallGame removes an installed store game using its CLI tool or protocol handler.
// Local folder deletion is restricted strictly to the managed ~/Games/<store>/ directory.
func (m *Manager) UninstallGame(storeID, gameID, gameDir string) (string, error) {
	safeRemoveManaged := func(dir, expectedStore string) error {
		if dir == "" {
			return errors.New("game install directory is unknown")
		}
		home, _ := os.UserHomeDir()
		managedRoot := filepath.Join(home, "Games", expectedStore) + string(os.PathSeparator)
		clean := filepath.Clean(dir)
		if !strings.HasPrefix(clean, managedRoot) {
			return fmt.Errorf("refusing to delete directory outside %s — remove %s manually", managedRoot, clean)
		}
		return os.RemoveAll(clean)
	}

	switch storeID {
	case StoreEpic:
		cmd, err := m.epicCmd("uninstall", gameID, "-y")
		if err != nil {
			return "", err
		}
		if out, err := cmd.CombinedOutput(); err != nil {
			return "", fmt.Errorf("legendary uninstall failed: %s", strings.TrimSpace(string(out)))
		}
		return "legendary", nil

	case StoreAmazon:
		cmd, err := m.nileCmd("uninstall", gameID)
		if err != nil {
			return "", err
		}
		if out, err := cmd.CombinedOutput(); err != nil {
			return "", fmt.Errorf("nile uninstall failed: %s", strings.TrimSpace(string(out)))
		}
		return "nile", nil

	case StoreSteam:
		cmd := exec.Command("xdg-open", "steam://uninstall/"+gameID)
		if err := cmd.Start(); err != nil {
			return "", fmt.Errorf("could not trigger Steam uninstall: %w", err)
		}
		go func() { _ = cmd.Wait() }()
		return "steam-protocol", nil

	case StoreGOG:
		if err := safeRemoveManaged(gameDir, StoreGOG); err != nil {
			return "", err
		}
		return "removed-dir", nil

	case StoreBattlenet:
		if err := safeRemoveManaged(gameDir, StoreBattlenet); err != nil {
			return "", err
		}
		return "removed-dir", nil

	case StorePSN:
		return "", errors.New("PSN games are managed on your PlayStation console")
	case StoreUbisoft:
		return "", errors.New("Ubisoft games must be uninstalled via Ubisoft Connect")
	case StoreEA:
		return "", errors.New("EA games must be uninstalled via EA App")
	default:
		return "", fmt.Errorf("uninstall is not supported for %s yet", storeID)
	}
}
