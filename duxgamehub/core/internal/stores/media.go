package stores

import (
	"encoding/json"
	"net/http"
	"net/url"
	"strings"
	"time"
)

// MediaItem represents a screenshot, hero artwork, or video trailer for the detail media viewer.
type MediaItem struct {
	Type     string `json:"type"` // "image" or "video"
	Title    string `json:"title,omitempty"`
	Thumb    string `json:"thumb"`
	URL      string `json:"url"`
	Local    bool   `json:"local,omitempty"`
}

// FetchGameMedia returns official trailers & screenshots for a game (always seeded with local hero art).
func (m *Manager) FetchGameMedia(launcher, heroPath string) []MediaItem {
	var out []MediaItem
	if heroPath != "" {
		out = append(out, MediaItem{
			Type:  "image",
			Title: "Artwork",
			Thumb: heroPath,
			URL:   heroPath,
			Local: true,
		})
	}
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		out = append(out, fetchSteamMedia(gameID)...)
	case StoreGOG:
		out = append(out, fetchGOGMedia(gameID)...)
	}
	return out
}

func fetchSteamMedia(appID string) []MediaItem {
	if appID == "" {
		return nil
	}
	client := &http.Client{Timeout: 8 * time.Second}
	u := "https://store.steampowered.com/api/appdetails?appids=" + url.QueryEscape(appID) + "&l=english"
	resp, err := client.Get(u)
	if err != nil {
		return nil
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil
	}
	var env map[string]struct {
		Success bool `json:"success"`
		Data    struct {
			Movies []struct {
				Name      string `json:"name"`
				Thumbnail string `json:"thumbnail"`
				HLSH264   string `json:"hls_h264"`
				MP4       struct {
					Max string `json:"max"`
					Q48 string `json:"480"`
				} `json:"mp4"`
				WebM struct {
					Max string `json:"max"`
					Q48 string `json:"480"`
				} `json:"webm"`
			} `json:"movies"`
			Screenshots []struct {
				PathThumbnail string `json:"path_thumbnail"`
				PathFull      string `json:"path_full"`
			} `json:"screenshots"`
		} `json:"data"`
	}
	if json.NewDecoder(resp.Body).Decode(&env) != nil {
		return nil
	}
	data := env[appID].Data
	var out []MediaItem
	for _, mv := range data.Movies {
		videoURL := mv.MP4.Max
		if videoURL == "" {
			videoURL = mv.MP4.Q48
		}
		if videoURL == "" {
			videoURL = mv.WebM.Max
		}
		if videoURL == "" {
			videoURL = mv.WebM.Q48
		}
		if videoURL == "" {
			videoURL = mv.HLSH264
		}
		if videoURL == "" {
			continue
		}
		out = append(out, MediaItem{
			Type:  "video",
			Title: strings.TrimSpace(mv.Name),
			Thumb: mv.Thumbnail,
			URL:   videoURL,
		})
	}
	for i, ss := range data.Screenshots {
		if i >= 14 {
			break
		}
		if ss.PathFull == "" {
			continue
		}
		thumb := ss.PathThumbnail
		if thumb == "" {
			thumb = ss.PathFull
		}
		out = append(out, MediaItem{
			Type:  "image",
			Thumb: thumb,
			URL:   ss.PathFull,
		})
	}
	return out
}

func fetchGOGMedia(gogID string) []MediaItem {
	if gogID == "" {
		return nil
	}
	client := &http.Client{Timeout: 8 * time.Second}
	resp, err := client.Get("https://www.gogdb.org/data/products/" + url.PathEscape(gogID) + "/product.json")
	if err != nil {
		return nil
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil
	}
	var prod struct {
		Screenshots []string `json:"screenshots"`
	}
	if json.NewDecoder(resp.Body).Decode(&prod) != nil {
		return nil
	}
	var out []MediaItem
	for i, raw := range prod.Screenshots {
		if i >= 12 {
			break
		}
		hash := strings.TrimSpace(raw)
		if hash == "" {
			continue
		}
		if strings.HasPrefix(hash, "http") {
			out = append(out, MediaItem{Type: "image", Thumb: hash, URL: hash})
			continue
		}
		u := "https://images.gog-statics.com/" + hash + ".jpg"
		out = append(out, MediaItem{Type: "image", Thumb: u, URL: u})
	}
	return out
}
