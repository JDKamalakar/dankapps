package stores

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"
)

// MetadataKeys stores optional user-provided API credentials for IGDB, HLTB, Steam Web API, RAWG, YouTube cookies, and auto-fallback settings.
type MetadataKeys struct {
	IGDBClientID     string `json:"igdbClientId,omitempty"`
	IGDBClientSecret string `json:"igdbClientSecret,omitempty"`
	HLTBCookie       string `json:"hltbCookie,omitempty"`
	SteamAPIKey      string `json:"steamApiKey,omitempty"`
	RAWGAPIKey       string `json:"rawgApiKey,omitempty"`
	YTCookies        string `json:"ytCookies,omitempty"`
	ArtworkFallback  *bool  `json:"artworkFallback,omitempty"`
}

func (k MetadataKeys) FallbackEnabled() bool {
	if k.ArtworkFallback == nil {
		return true
	}
	return *k.ArtworkFallback
}

// IGDBDetails holds official IGDB metadata and completion times.
type IGDBDetails struct {
	Rating       int
	AgeRating    string
	Description  string
	Developer    string
	Publisher    string
	Languages    []string
	Genres       []string
	ReleaseDate  string
	HLTBMain     float64
	HLTBExtra    float64
	HLTBComplete float64
}

var igdbAuth struct {
	mu      sync.Mutex
	token   string
	expires time.Time
}

func (m *Manager) metadataKeysFile() string {
	return filepath.Join(m.cfgDir, "metadata-keys.json")
}

func (m *Manager) ReadMetadataKeys() MetadataKeys {
	var k MetadataKeys
	if data, err := os.ReadFile(m.metadataKeysFile()); err == nil {
		_ = json.Unmarshal(data, &k)
	}
	return k
}

func (m *Manager) SaveMetadataKeys(k MetadataKeys) error {
	_ = os.MkdirAll(m.cfgDir, 0o700)
	data, err := json.MarshalIndent(k, "", "  ")
	if err != nil {
		return err
	}
	igdbAuth.mu.Lock()
	igdbAuth.token = ""
	igdbAuth.expires = time.Time{}
	igdbAuth.mu.Unlock()
	return os.WriteFile(m.metadataKeysFile(), data, 0o600)
}

func (m *Manager) igdbToken(clientID, clientSecret string) (string, error) {
	igdbAuth.mu.Lock()
	if igdbAuth.token != "" && time.Now().Before(igdbAuth.expires) {
		tok := igdbAuth.token
		igdbAuth.mu.Unlock()
		return tok, nil
	}
	igdbAuth.mu.Unlock()

	form := url.Values{
		"client_id":     {clientID},
		"client_secret": {clientSecret},
		"grant_type":    {"client_credentials"},
	}
	client := &http.Client{Timeout: 10 * time.Second}
	resp, err := client.PostForm("https://id.twitch.tv/oauth2/token", form)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", errors.New("Twitch rejected IGDB Client ID / Secret")
	}
	var res struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int64  `json:"expires_in"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&res); err != nil || res.AccessToken == "" {
		return "", errors.New("invalid IGDB token response")
	}
	igdbAuth.mu.Lock()
	igdbAuth.token = res.AccessToken
	igdbAuth.expires = time.Now().Add(time.Duration(max(60, res.ExpiresIn-120)) * time.Second)
	igdbAuth.mu.Unlock()
	return res.AccessToken, nil
}

func igdbAgeLabel(ratings []struct {
	Organization   int `json:"organization"`
	RatingCategory int `json:"rating_category"`
}) string {
	// Authoritative IGDB /v4/age_rating_categories IDs mapped strictly to numeric ages.
	// Priority: PEGI (2) > ESRB (1) > USK (4) > CLASS_IND (6) > GRAC (5) > CERO (3) > ACB (7).
	catMap := func(org, cat int) string {
		switch org {
		case 1: // ESRB
			switch cat {
			case 2, 3:
				return "3"
			case 4:
				return "10"
			case 5:
				return "13"
			case 6:
				return "17"
			case 7:
				return "18"
			}
		case 2: // PEGI
			switch cat {
			case 8:
				return "3"
			case 9:
				return "7"
			case 10:
				return "12"
			case 11:
				return "16"
			case 12:
				return "18"
			}
		case 3: // CERO
			switch cat {
			case 13:
				return "3"
			case 14:
				return "12"
			case 15:
				return "15"
			case 16:
				return "17"
			case 17:
				return "18"
			}
		case 4: // USK
			switch cat {
			case 18:
				return "0"
			case 19:
				return "6"
			case 20:
				return "12"
			case 21:
				return "16"
			case 22:
				return "18"
			}
		case 5: // GRAC
			switch cat {
			case 23:
				return "3"
			case 24:
				return "12"
			case 25:
				return "15"
			case 26:
				return "19"
			case 40:
				return "18"
			}
		case 6: // CLASS_IND
			switch cat {
			case 28:
				return "3"
			case 29:
				return "10"
			case 30:
				return "12"
			case 31:
				return "14"
			case 32:
				return "16"
			case 33:
				return "18"
			}
		case 7: // ACB
			switch cat {
			case 34:
				return "3"
			case 35:
				return "7"
			case 36, 37:
				return "15"
			case 38:
				return "18"
			}
		}
		return ""
	}
	for _, pref := range []int{2, 1, 4, 6, 5, 3, 7} {
		for _, r := range ratings {
			if r.Organization == pref {
				if v := catMap(r.Organization, r.RatingCategory); v != "" {
					return v
				}
			}
		}
	}
	return ""
}

// FetchIGDB queries IGDB's official free API for ratings, age rating, genres, summary, and time_to_beats.
func (m *Manager) FetchIGDB(title string) (IGDBDetails, error) {
	keys := m.ReadMetadataKeys()
	cid := strings.TrimSpace(keys.IGDBClientID)
	sec := strings.TrimSpace(keys.IGDBClientSecret)
	if cid == "" || sec == "" {
		return IGDBDetails{}, errors.New("IGDB credentials not configured")
	}
	token, err := m.igdbToken(cid, sec)
	if err != nil {
		return IGDBDetails{}, err
	}
	client := &http.Client{Timeout: 10 * time.Second}
	candidates := cleanTitleCandidates(title)
	if len(candidates) == 0 {
		return IGDBDetails{}, errors.New("empty title")
	}
	var games []struct {
		ID               int64   `json:"id"`
		Name             string  `json:"name"`
		Rating           float64 `json:"rating"`
		AggregatedRating float64 `json:"aggregated_rating"`
		Summary          string  `json:"summary"`
		FirstReleaseDate int64   `json:"first_release_date"`
		Genres           []struct {
			Name string `json:"name"`
		} `json:"genres"`
		AgeRatings []struct {
			Organization   int `json:"organization"`
			RatingCategory int `json:"rating_category"`
		} `json:"age_ratings"`
		InvolvedCompanies []struct {
			Developer bool `json:"developer"`
			Publisher bool `json:"publisher"`
			Company   struct {
				Name string `json:"name"`
			} `json:"company"`
		} `json:"involved_companies"`
		LanguageSupports []struct {
			Language struct {
				Name string `json:"name"`
			} `json:"language"`
		} `json:"language_supports"`
	}
	for _, cand := range candidates {
		safeName := strings.ReplaceAll(strings.TrimSpace(cand), `"`, `\"`)
		query := fmt.Sprintf(`search "%s"; fields id,name,rating,aggregated_rating,summary,first_release_date,genres.name,age_ratings.organization,age_ratings.rating_category,involved_companies.developer,involved_companies.publisher,involved_companies.company.name,language_supports.language.name; limit 5;`, safeName)
		req, err := http.NewRequest("POST", "https://api.igdb.com/v4/games", bytes.NewBufferString(query))
		if err != nil {
			continue
		}
		req.Header.Set("Client-ID", cid)
		req.Header.Set("Authorization", "Bearer "+token)
		req.Header.Set("Content-Type", "text/plain")
		resp, err := client.Do(req)
		if err != nil {
			continue
		}
		_ = json.NewDecoder(resp.Body).Decode(&games)
		resp.Body.Close()
		if len(games) > 0 {
			break
		}
	}
	if len(games) == 0 {
		return IGDBDetails{}, errors.New("no IGDB match")
	}
	clean := candidates[0]
	pick := games[0]
	for _, g := range games {
		if strings.EqualFold(strings.TrimSpace(g.Name), clean) || strings.EqualFold(strings.TrimSpace(g.Name), strings.TrimSpace(title)) {
			pick = g
			break
		}
	}
	var out IGDBDetails
	if pick.AggregatedRating > 0 {
		out.Rating = int(pick.AggregatedRating + 0.5)
	} else if pick.Rating > 0 {
		out.Rating = int(pick.Rating + 0.5)
	}
	out.AgeRating = igdbAgeLabel(pick.AgeRatings)
	out.Description = strings.TrimSpace(pick.Summary)
	if pick.FirstReleaseDate > 0 {
		out.ReleaseDate = time.Unix(pick.FirstReleaseDate, 0).UTC().Format("2006-01-02")
	}
	for _, g := range pick.Genres {
		if g.Name != "" {
			out.Genres = append(out.Genres, g.Name)
		}
	}
	for _, ic := range pick.InvolvedCompanies {
		nm := strings.TrimSpace(ic.Company.Name)
		if nm == "" {
			continue
		}
		if ic.Developer && out.Developer == "" {
			out.Developer = nm
		}
		if ic.Publisher && out.Publisher == "" {
			out.Publisher = nm
		}
	}
	seenLang := map[string]bool{}
	for _, ls := range pick.LanguageSupports {
		nm := strings.TrimSpace(ls.Language.Name)
		if nm != "" && !seenLang[nm] && len(out.Languages) < 12 {
			seenLang[nm] = true
			out.Languages = append(out.Languages, nm)
		}
	}

	// Fetch official completion times from game_time_to_beats.
	ttbQuery := fmt.Sprintf(`fields hastily,normally,completely; where game_id = %d; limit 1;`, pick.ID)
	treq, err := http.NewRequest("POST", "https://api.igdb.com/v4/game_time_to_beats", bytes.NewBufferString(ttbQuery))
	if err == nil {
		treq.Header.Set("Client-ID", cid)
		treq.Header.Set("Authorization", "Bearer "+token)
		treq.Header.Set("Content-Type", "text/plain")
		if tresp, err := client.Do(treq); err == nil {
			defer tresp.Body.Close()
			if tresp.StatusCode == http.StatusOK {
				var ttbs []struct {
					Hastily    int64 `json:"hastily"`
					Normally   int64 `json:"normally"`
					Completely int64 `json:"completely"`
				}
				if json.NewDecoder(tresp.Body).Decode(&ttbs) == nil && len(ttbs) > 0 {
					out.HLTBMain = float64(ttbs[0].Hastily) / 3600.0
					out.HLTBExtra = float64(ttbs[0].Normally) / 3600.0
					out.HLTBComplete = float64(ttbs[0].Completely) / 3600.0
				}
			}
		}
	}
	return out, nil
}
