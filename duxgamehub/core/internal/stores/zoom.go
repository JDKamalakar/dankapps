package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"
)

const zoomAuthURL = "https://www.zoom-platform.com"

func (m *Manager) zoomLogin(input string) error {
	token := strings.TrimSpace(input)
	if strings.Contains(token, "li_token=") {
		if u, err := url.Parse(token); err == nil {
			if t := u.Query().Get("li_token"); t != "" {
				token = t
			}
		}
	}
	if token == "" {
		return errors.New("ZOOM Platform li_token is required")
	}
	client := &http.Client{Timeout: 15 * time.Second}
	req, _ := http.NewRequest("GET", zoomAuthURL+"/li/loggedin", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("ZOOM Platform rejected token (HTTP %d)", resp.StatusCode)
	}
	var res struct {
		Name string `json:"name"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&res)
	return m.updateAccount(StoreZoom, func(a *StoreAccount) {
		a.SignedIn = true
		a.Username = res.Name
		a.Token = token
		a.LastError = ""
	})
}

func (m *Manager) zoomSync() ([]StoreGame, error) {
	acc := m.account(StoreZoom)
	if acc.Token == "" {
		return nil, errors.New("not signed in to ZOOM Platform")
	}
	client := &http.Client{Timeout: 25 * time.Second}
	var games []StoreGame
	for page := 1; page <= 50; page++ {
		req, _ := http.NewRequest("GET", fmt.Sprintf("%s/li/games?page=%d", zoomAuthURL, page), nil)
		req.Header.Set("Authorization", "Bearer "+acc.Token)
		resp, err := client.Do(req)
		if err != nil {
			return nil, err
		}
		var res struct {
			Games []struct {
				ID          json.Number `json:"id"`
				Name        string      `json:"name"`
				PosterURL   string      `json:"poster_url"`
				OperatingSystems []string `json:"operating_systems"`
			} `json:"games"`
			TotalPages int `json:"total_pages"`
		}
		err = json.NewDecoder(resp.Body).Decode(&res)
		resp.Body.Close()
		if err != nil {
			return nil, err
		}
		for _, g := range res.Games {
			if g.Name == "" {
				continue
			}
			hasLinux := false
			for _, osName := range g.OperatingSystems {
				if strings.Contains(strings.ToLower(osName), "linux") {
					hasLinux = true
				}
			}
			plat := ""
			if !hasLinux && len(g.OperatingSystems) > 0 {
				plat = "windows"
			}
			games = append(games, StoreGame{
				Store:    StoreZoom,
				ID:       g.ID.String(),
				Name:     g.Name,
				Platform: plat,
				CoverURL: g.PosterURL,
			})
		}
		if res.TotalPages <= 0 || page >= res.TotalPages || len(res.Games) == 0 {
			break
		}
	}
	return games, nil
}
