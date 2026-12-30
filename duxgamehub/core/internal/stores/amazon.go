package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

func (m *Manager) nileCmd(args ...string) (*exec.Cmd, error) {
	bin := m.ToolPath("nile")
	if bin == "" {
		return nil, errors.New("nile is not installed — click Install tool on Amazon Games")
	}
	cfgDir := m.storeDir(StoreAmazon)
	if err := os.MkdirAll(cfgDir, 0o700); err != nil {
		return nil, err
	}
	cmd := exec.Command(bin, args...)
	cmd.Env = append(os.Environ(), "XDG_CONFIG_HOME="+cfgDir)
	return cmd, nil
}

func (m *Manager) amazonBeginLogin() (map[string]any, error) {
	cmd, err := m.nileCmd("auth", "--login", "--non-interactive")
	if err != nil {
		return nil, err
	}
	out, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("nile auth init failed: %w", err)
	}
	var res map[string]any
	if err := json.Unmarshal(out, &res); err != nil {
		return nil, fmt.Errorf("parse nile auth data: %w", err)
	}
	res["store"] = StoreAmazon
	return res, nil
}

func (m *Manager) amazonCompleteLogin(codeOrURL string, extra map[string]any) error {
	code := extractQueryParam(codeOrURL, "openid.oa2.authorization_code")
	verifier, _ := extra["code_verifier"].(string)
	serial, _ := extra["serial"].(string)
	clientID, _ := extra["client_id"].(string)
	if code == "" || verifier == "" || serial == "" || clientID == "" {
		return errors.New("click Open Sign-In first and paste the redirected Amazon URL or authorization code")
	}
	cmd, err := m.nileCmd("register", "--code", code, "--code-verifier", verifier, "--serial", serial, "--client-id", clientID)
	if err != nil {
		return err
	}
	out, err := cmd.CombinedOutput()
	if err != nil && !strings.Contains(strings.ToLower(string(out)), "registered") {
		return fmt.Errorf("nile register failed: %s", strings.TrimSpace(string(out)))
	}
	return m.updateAccount(StoreAmazon, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = "Amazon Games"
		a.LastError = ""
	})
}

func (m *Manager) amazonLogout() error {
	if cmd, err := m.nileCmd("auth", "--logout"); err == nil {
		_ = cmd.Run()
	}
	return os.RemoveAll(m.storeDir(StoreAmazon))
}

func (m *Manager) amazonSync() ([]StoreGame, error) {
	cmd, err := m.nileCmd("library", "sync")
	if err != nil {
		return nil, err
	}
	if out, err := cmd.CombinedOutput(); err != nil {
		return nil, fmt.Errorf("nile library sync failed: %s", strings.TrimSpace(string(out)))
	}
	libPath := filepath.Join(m.storeDir(StoreAmazon), "nile", "library.json")
	data, err := os.ReadFile(libPath)
	if err != nil {
		return nil, err
	}
	var raw []struct {
		Product struct {
			ID            string `json:"id"`
			Title         string `json:"title"`
			ProductDetail struct {
				IconURL string `json:"iconUrl"`
			} `json:"productDetail"`
		} `json:"product"`
	}
	if err := json.Unmarshal(data, &raw); err != nil {
		return nil, err
	}
	games := make([]StoreGame, 0, len(raw))
	for _, it := range raw {
		if it.Product.ID == "" || it.Product.Title == "" {
			continue
		}
		games = append(games, StoreGame{
			Store:    StoreAmazon,
			ID:       it.Product.ID,
			Name:     it.Product.Title,
			Platform: "windows",
			IconURL:  it.Product.ProductDetail.IconURL,
		})
	}
	return games, nil
}
