package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"
)

func (m *Manager) itchioLogin(apiKey string) error {
	apiKey = strings.TrimSpace(apiKey)
	if apiKey == "" {
		return errors.New("itch.io API key is required")
	}
	client := &http.Client{Timeout: 15 * time.Second}
	req, _ := http.NewRequest("GET", "https://itch.io/api/1/"+apiKey+"/me", nil)
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("itch.io rejected API key (HTTP %d)", resp.StatusCode)
	}
	var res struct {
		User struct {
			Username    string `json:"username"`
			DisplayName string `json:"display_name"`
		} `json:"user"`
		Errors []string `json:"errors"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&res); err != nil {
		return err
	}
	if len(res.Errors) > 0 {
		return errors.New(strings.Join(res.Errors, "; "))
	}
	name := res.User.DisplayName
	if name == "" {
		name = res.User.Username
	}
	return m.updateAccount(StoreItchio, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = name
		a.Token = apiKey
		a.LastError = ""
	})
}

func (m *Manager) itchioSync() ([]StoreGame, error) {
	acc := m.account(StoreItchio)
	if acc.Token == "" {
		return nil, errors.New("not signed in to itch.io")
	}
	client := &http.Client{Timeout: 20 * time.Second}
	req, _ := http.NewRequest("GET", "https://itch.io/api/1/"+acc.Token+"/my-games", nil)
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("itch.io library request failed (HTTP %d)", resp.StatusCode)
	}
	var res struct {
		Games []struct {
			ID       int64  `json:"id"`
			Title    string `json:"title"`
			CoverURL string `json:"cover_url"`
			Linux    bool   `json:"p_linux"`
			Windows  bool   `json:"p_windows"`
		} `json:"games"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&res); err != nil {
		return nil, err
	}
	games := make([]StoreGame, 0, len(res.Games))
	for _, g := range res.Games {
		plat := ""
		if !g.Linux && g.Windows {
			plat = "windows"
		}
		games = append(games, StoreGame{
			Store:    StoreItchio,
			ID:       fmt.Sprintf("%d", g.ID),
			Name:     g.Title,
			Platform: plat,
			CoverURL: g.CoverURL,
		})
	}
	return games, nil
}
