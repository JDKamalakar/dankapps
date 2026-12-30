package stores

import (
	"encoding/json"
	"net/http"
	"net/url"
	"regexp"
	"slices"
	"strings"
	"time"
)

// LocalizationItem represents per-language UI / Audio / Subtitles support (CheckLocalizations style).
type LocalizationItem struct {
	Language  string `json:"language"`
	UI        bool   `json:"ui"`
	Audio     *bool  `json:"audio,omitempty"` // nil when source does not report audio separately
	Subtitles bool   `json:"subtitles"`
}

var htmlTagCleanRe = regexp.MustCompile(`<[^>]*>`)

// FetchLocalizations returns detailed per-language UI/Audio/Subtitles support when available.
func (m *Manager) FetchLocalizations(launcher string, fallbackLangs []string) []LocalizationItem {
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		if items := fetchSteamLocalizations(gameID); len(items) > 0 {
			return items
		}
	case StoreGOG:
		if items := fetchGOGLocalizations(gameID); len(items) > 0 {
			return items
		}
	}
	if len(fallbackLangs) == 0 {
		return nil
	}
	out := make([]LocalizationItem, 0, len(fallbackLangs))
	for _, l := range fallbackLangs {
		name := strings.TrimSpace(l)
		if name == "" {
			continue
		}
		out = append(out, LocalizationItem{
			Language:  name,
			UI:        true,
			Subtitles: true,
		})
	}
	return out
}

func fetchSteamLocalizations(appID string) []LocalizationItem {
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
			SupportedLanguages string `json:"supported_languages"`
		} `json:"data"`
	}
	if json.NewDecoder(resp.Body).Decode(&env) != nil {
		return nil
	}
	raw := env[appID].Data.SupportedLanguages
	if raw == "" {
		return nil
	}
	plain := htmlTagCleanRe.ReplaceAllString(raw, "")
	if idx := strings.Index(strings.ToLower(plain), "languages with full audio support"); idx >= 0 {
		plain = plain[:idx]
	}
	var out []LocalizationItem
	for _, part := range strings.Split(plain, ",") {
		p := strings.TrimSpace(part)
		if p == "" {
			continue
		}
		hasAudio := strings.HasSuffix(p, "*")
		name := strings.TrimSpace(strings.TrimSuffix(p, "*"))
		if name == "" {
			continue
		}
		audioVal := hasAudio
		out = append(out, LocalizationItem{
			Language:  name,
			UI:        true,
			Audio:     &audioVal,
			Subtitles: true,
		})
	}
	slices.SortFunc(out, func(a, b LocalizationItem) int {
		return strings.Compare(strings.ToLower(a.Language), strings.ToLower(b.Language))
	})
	return out
}

func fetchGOGLocalizations(gogID string) []LocalizationItem {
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
		Localizations []struct {
			Name  string `json:"name"`
			Text  bool   `json:"text"`
			Audio bool   `json:"audio"`
		} `json:"localizations"`
	}
	if json.NewDecoder(resp.Body).Decode(&prod) != nil || len(prod.Localizations) == 0 {
		return nil
	}
	out := make([]LocalizationItem, 0, len(prod.Localizations))
	for _, l := range prod.Localizations {
		name := strings.TrimSpace(l.Name)
		if name == "" {
			continue
		}
		audioVal := l.Audio
		out = append(out, LocalizationItem{
			Language:  name,
			UI:        l.Text,
			Audio:     &audioVal,
			Subtitles: l.Text,
		})
	}
	slices.SortFunc(out, func(a, b LocalizationItem) int {
		return strings.Compare(strings.ToLower(a.Language), strings.ToLower(b.Language))
	})
	return out
}
