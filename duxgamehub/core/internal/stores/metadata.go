package stores

import (
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"net/http"
	"net/url"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
)

var (
	storageSizeRe  = regexp.MustCompile(`(?i)(?:storage|hard\s*drive|disk\s*space)[^0-9]{0,40}(\d+(?:[.,]\d+)?)[\s+]*(gb|mb|tb)`)
	bnetDrySizeRe  = regexp.MustCompile(`(?i)(\d+(?:[.,]\d+)?)\s*(gib|mib|tib|gb|mb|tb)\s+to\s+download`)
	htmlTagRe      = regexp.MustCompile(`<[^>]+>`)
)

func parseStorageBytes(html string) int64 {
	if html == "" {
		return 0
	}
	plain := htmlTagRe.ReplaceAllString(html, " ")
	m := storageSizeRe.FindStringSubmatch(plain)
	if len(m) < 3 {
		return 0
	}
	numStr := strings.ReplaceAll(m[1], ",", ".")
	val, err := strconv.ParseFloat(numStr, 64)
	if err != nil || val <= 0 {
		return 0
	}
	switch strings.ToLower(m[2]) {
	case "tb":
		return int64(val * 1024 * 1024 * 1024 * 1024)
	case "gb":
		return int64(val * 1024 * 1024 * 1024)
	case "mb":
		return int64(val * 1024 * 1024)
	}
	return 0
}

// FetchGOGProductDetails pulls public catalog metadata from GOG's API.
func FetchGOGProductDetails(productID string) (SteamAppDetails, error) {
	u := fmt.Sprintf("https://api.gog.com/products/%s?expand=description,downloads", url.PathEscape(productID))
	client := &http.Client{Timeout: 10 * time.Second}
	req, err := http.NewRequest("GET", u, nil)
	if err != nil {
		return SteamAppDetails{}, err
	}
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return SteamAppDetails{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return SteamAppDetails{}, fmt.Errorf("GOG API returned HTTP %d", resp.StatusCode)
	}
	var payload struct {
		ReleaseDate string `json:"release_date"`
		Description struct {
			Lead string `json:"lead"`
		} `json:"description"`
		Downloads struct {
			Installers []struct {
				TotalSize int64 `json:"total_size"`
			} `json:"installers"`
		} `json:"downloads"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&payload); err != nil {
		return SteamAppDetails{}, err
	}
	d := SteamAppDetails{
		Description: strings.TrimSpace(htmlTagRe.ReplaceAllString(payload.Description.Lead, "")),
		ReleaseDate: strings.TrimSpace(payload.ReleaseDate),
	}
	var maxSize int64
	for _, inst := range payload.Downloads.Installers {
		if inst.TotalSize > maxSize {
			maxSize = inst.TotalSize
		}
	}
	d.RequiredSize = maxSize
	return d, nil
}

// SearchSteamAppID searches Steam Storefront for the best matching appID by title.
func SearchSteamAppID(title string) (string, error) {
	clean := strings.TrimSpace(title)
	if clean == "" {
		return "", errors.New("empty title")
	}
	u := "https://store.steampowered.com/api/storesearch/?term=" + url.QueryEscape(clean) + "&l=english&cc=US"
	client := &http.Client{Timeout: 10 * time.Second}
	req, err := http.NewRequest("GET", u, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("User-Agent", "DUX-GameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("Steam search returned HTTP %d", resp.StatusCode)
	}
	var res struct {
		Items []struct {
			ID   int    `json:"id"`
			Name string `json:"name"`
		} `json:"items"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&res); err != nil {
		return "", err
	}
	if len(res.Items) == 0 {
		return "", errors.New("no Steam match")
	}
	norm := func(s string) string {
		s = strings.ToLower(strings.TrimSpace(s))
		var b strings.Builder
		for _, r := range s {
			if (r >= 'a' && r <= 'z') || (r >= '0' && r <= '9') {
				b.WriteRune(r)
			}
		}
		return b.String()
	}
	target := norm(clean)
	bestID := strconv.Itoa(res.Items[0].ID)
	for _, it := range res.Items {
		if norm(it.Name) == target {
			return strconv.Itoa(it.ID), nil
		}
	}
	return bestID, nil
}

// FetchGameMetadata fetches rich metadata (developer, publisher, releaseDate,
// description, genres, approx requiredSize) for any store game.
func FetchGameMetadata(launcher, name string) (SteamAppDetails, string, error) {
	storeID, gameID, _ := strings.Cut(launcher, ":")
	switch storeID {
	case StoreSteam:
		if gameID == "" {
			return SteamAppDetails{}, "", errors.New("missing Steam appID")
		}
		d, err := FetchSteamAppDetails(gameID)
		return d, gameID, err
	case StoreGOG:
		var merged SteamAppDetails
		if gameID != "" {
			if gd, err := FetchGOGProductDetails(gameID); err == nil {
				merged = gd
			}
		}
		if appID, err := SearchSteamAppID(name); err == nil {
			if sd, err := FetchSteamAppDetails(appID); err == nil {
				if merged.Description == "" {
					merged.Description = sd.Description
				}
				if merged.Developer == "" {
					merged.Developer = sd.Developer
				}
				if merged.Publisher == "" {
					merged.Publisher = sd.Publisher
				}
				if merged.ReleaseDate == "" {
					merged.ReleaseDate = sd.ReleaseDate
				}
				if len(merged.Genres) == 0 {
					merged.Genres = sd.Genres
				}
				if merged.RequiredSize == 0 {
					merged.RequiredSize = sd.RequiredSize
				}
				if merged.HeaderImage == "" {
					merged.HeaderImage = sd.HeaderImage
				}
				return merged, appID, nil
			}
		}
		if merged.Description != "" || merged.ReleaseDate != "" || merged.RequiredSize > 0 {
			return merged, "", nil
		}
		return SteamAppDetails{}, "", errors.New("metadata unavailable")
	default:
		appID, err := SearchSteamAppID(name)
		if err != nil {
			return SteamAppDetails{}, "", err
		}
		d, err := FetchSteamAppDetails(appID)
		return d, appID, err
	}
}

// DirSize calculates the approximate on-disk size of a directory with a safety cap.
func DirSize(dir string) int64 {
	if dir == "" {
		return 0
	}
	var total int64
	var seen int
	const maxFiles = 60000
	_ = filepath.WalkDir(dir, func(_ string, d fs.DirEntry, err error) error {
		if err != nil {
			return nil
		}
		if d.IsDir() {
			return nil
		}
		seen++
		if seen > maxFiles {
			return fs.SkipAll
		}
		if info, err := d.Info(); err == nil && info.Mode().IsRegular() {
			total += info.Size()
		}
		return nil
	})
	return total
}
