package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"
)

func (m *Manager) humbleLogin(cookie string) error {
	cookie = strings.TrimSpace(cookie)
	cookie = strings.TrimPrefix(cookie, "_simpleauth_sess=")
	if cookie == "" {
		return errors.New("Humble Bundle _simpleauth_sess cookie value is required")
	}
	client := &http.Client{Timeout: 15 * time.Second}
	req, _ := http.NewRequest("GET", "https://www.humblebundle.com/api/v1/user/order", nil)
	req.Header.Set("Cookie", "_simpleauth_sess="+cookie)
	req.Header.Set("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) DuxGameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("Humble Bundle rejected session cookie (HTTP %d)", resp.StatusCode)
	}
	return m.updateAccount(StoreHumble, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = "Humble Bundle"
		a.Token = cookie
		a.LastError = ""
	})
}

func (m *Manager) humbleSync() ([]StoreGame, error) {
	acc := m.account(StoreHumble)
	if acc.Token == "" {
		return nil, errors.New("not signed in to Humble Bundle")
	}
	client := &http.Client{Timeout: 30 * time.Second}
	req, _ := http.NewRequest("GET", "https://www.humblebundle.com/api/v1/orders?all_tpkds=true", nil)
	req.Header.Set("Cookie", "_simpleauth_sess="+acc.Token)
	req.Header.Set("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) DuxGameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("Humble Bundle orders request failed (HTTP %d)", resp.StatusCode)
	}
	var orders map[string]struct {
		Subproducts []struct {
			MachineName string `json:"machine_name"`
			HumanName   string `json:"human_name"`
			Icon        string `json:"icon"`
			Downloads   []struct {
				Platform string `json:"platform"`
			} `json:"downloads"`
		} `json:"subproducts"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&orders); err != nil {
		return nil, err
	}
	seen := map[string]bool{}
	var games []StoreGame
	for _, ord := range orders {
		for _, sp := range ord.Subproducts {
			if sp.MachineName == "" || sp.HumanName == "" || seen[sp.MachineName] {
				continue
			}
			seen[sp.MachineName] = true
			hasLinux := false
			hasWin := false
			for _, d := range sp.Downloads {
				switch strings.ToLower(d.Platform) {
				case "linux":
					hasLinux = true
				case "windows":
					hasWin = true
				}
			}
			plat := ""
			if !hasLinux && hasWin {
				plat = "windows"
			}
			games = append(games, StoreGame{
				Store:    StoreHumble,
				ID:       sp.MachineName,
				Name:     sp.HumanName,
				Platform: plat,
				IconURL:  sp.Icon,
			})
		}
	}
	return games, nil
}
