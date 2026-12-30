package stores

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"time"
)

type epicUserCreds struct {
	AccessToken string `json:"access_token"`
	AccountID   string `json:"account_id"`
}

func (m *Manager) readEpicCreds() (epicUserCreds, bool) {
	home, _ := os.UserHomeDir()
	candidates := []string{
		filepath.Join(m.storeDir(StoreEpic), "user.json"),
		filepath.Join(home, ".config/legendary/user.json"),
		filepath.Join(home, ".config/heroic/legendaryConfig/legendary/user.json"),
		filepath.Join(home, ".var/app/com.heroicgameslauncher.hgl/config/heroic/legendaryConfig/legendary/user.json"),
	}
	for _, fp := range candidates {
		data, err := os.ReadFile(fp)
		if err != nil {
			continue
		}
		var c epicUserCreds
		if json.Unmarshal(data, &c) == nil && c.AccessToken != "" && c.AccountID != "" {
			return c, true
		}
	}
	return epicUserCreds{}, false
}

// FetchEpicPlaytimes pulls total playtime (in seconds) per artifactId from Epic's
// library-service API (same endpoint used by Heroic Games Launcher 3.0).
func (m *Manager) FetchEpicPlaytimes() (map[string]int64, error) {
	creds, ok := m.readEpicCreds()
	if !ok {
		return nil, fmt.Errorf("no Epic OAuth credentials found")
	}
	url := fmt.Sprintf("https://library-service.live.use1a.on.epicgames.com/library/api/public/playtime/account/%s/all", creds.AccountID)
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	client := &http.Client{Timeout: 12 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("Epic playtime GET returned HTTP %d", resp.StatusCode)
	}
	var items []struct {
		ArtifactID string `json:"artifactId"`
		TotalTime  int64  `json:"totalTime"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&items); err != nil {
		return nil, err
	}
	out := make(map[string]int64, len(items))
	for _, it := range items {
		if it.ArtifactID != "" && it.TotalTime > 0 {
			out[it.ArtifactID] = it.TotalTime
		}
	}
	return out, nil
}

// PushEpicPlaytime uploads a played session to Epic's library-service API so
// playtime stays synced bidirectionally with the official Epic Launcher & Heroic.
func (m *Manager) PushEpicPlaytime(artifactID string, startTime, endTime time.Time) error {
	if artifactID == "" || !endTime.After(startTime) {
		return nil
	}
	creds, ok := m.readEpicCreds()
	if !ok {
		return fmt.Errorf("no Epic OAuth credentials found")
	}
	payload := map[string]any{
		"artifactId": artifactID,
		"startTime":  startTime.UTC().Format(time.RFC3339),
		"endTime":    endTime.UTC().Format(time.RFC3339),
	}
	body, err := json.Marshal(payload)
	if err != nil {
		return err
	}
	url := fmt.Sprintf("https://library-service.live.use1a.on.epicgames.com/library/api/public/playtime/account/%s", creds.AccountID)
	req, err := http.NewRequest("PUT", url, bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+creds.AccessToken)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	client := &http.Client{Timeout: 12 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		return fmt.Errorf("Epic playtime PUT returned HTTP %d", resp.StatusCode)
	}
	return nil
}
