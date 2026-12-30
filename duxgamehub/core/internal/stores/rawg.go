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

// RAWGDetails holds metadata returned from RAWG.io's official REST API.
type RAWGDetails struct {
	Rating      int
	AgeRating   string
	ReleaseDate string
	Genres      []string
	Description string
}

// FetchRAWG queries api.rawg.io for a game using the user's RAWG API key.
func (m *Manager) FetchRAWG(title string) (RAWGDetails, error) {
	key := strings.TrimSpace(m.ReadMetadataKeys().RAWGAPIKey)
	if key == "" {
		return RAWGDetails{}, errors.New("RAWG API key not configured")
	}
	clean := strings.TrimSpace(title)
	if clean == "" {
		return RAWGDetails{}, errors.New("empty title")
	}
	u := fmt.Sprintf("https://api.rawg.io/api/games?key=%s&search=%s&page_size=5",
		url.QueryEscape(key), url.QueryEscape(clean))
	client := &http.Client{Timeout: 10 * time.Second}
	resp, err := client.Get(u)
	if err != nil {
		return RAWGDetails{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return RAWGDetails{}, fmt.Errorf("RAWG HTTP %d", resp.StatusCode)
	}
	var parsed struct {
		Results []struct {
			ID         int    `json:"id"`
			Name       string `json:"name"`
			Released   string `json:"released"`
			Metacritic int    `json:"metacritic"`
			Rating     float64 `json:"rating"`
			ESRBRating *struct {
				Name string `json:"name"`
			} `json:"esrb_rating"`
			Genres []struct {
				Name string `json:"name"`
			} `json:"genres"`
		} `json:"results"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&parsed); err != nil || len(parsed.Results) == 0 {
		return RAWGDetails{}, errors.New("no RAWG match")
	}
	pick := parsed.Results[0]
	for _, r := range parsed.Results {
		if strings.EqualFold(strings.TrimSpace(r.Name), clean) {
			pick = r
			break
		}
	}
	var out RAWGDetails
	if pick.Metacritic > 0 {
		out.Rating = pick.Metacritic
	} else if pick.Rating > 0 {
		out.Rating = int(pick.Rating*20 + 0.5)
	}
	if pick.ESRBRating != nil && pick.ESRBRating.Name != "" {
		low := strings.ToLower(strings.TrimSpace(pick.ESRBRating.Name))
		switch {
		case strings.Contains(low, "adults") || low == "ao":
			out.AgeRating = "18"
		case strings.Contains(low, "mature") || low == "m":
			out.AgeRating = "17"
		case strings.Contains(low, "teen") || low == "t":
			out.AgeRating = "13"
		case strings.Contains(low, "everyone 10") || low == "e10+" || low == "e10":
			out.AgeRating = "10"
		case strings.Contains(low, "early childhood") || low == "ec" || strings.Contains(low, "everyone") || low == "e":
			out.AgeRating = "3"
		}
	}
	out.ReleaseDate = strings.TrimSpace(pick.Released)
	for _, g := range pick.Genres {
		if g.Name != "" {
			out.Genres = append(out.Genres, g.Name)
		}
	}
	return out, nil
}
