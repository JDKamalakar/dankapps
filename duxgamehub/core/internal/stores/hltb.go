package stores

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"strings"
	"sync"
	"time"
	"unicode"
)

var (
	editionSuffixRe = regexp.MustCompile(`(?i)[\s\-–—:]*\b(mac\s*/\s*linux|linux|macos|windows|remastered|game of the year edition|game of the year|goty edition|goty|the final cut|final cut|definitive edition|legacy edition|enhanced edition|complete edition|digital edition|special edition|director'?s cut|collector'?s edition|deluxe edition|ultimate edition|standard edition|anniversary edition|gold edition|lite|demo|beta|edition)\b[\s\-–—:]*$`)
	multiSpaceRe    = regexp.MustCompile(`\s+`)
)

// cleanTitleCandidates returns normalized search queries from most specific to stripped base title.
func cleanTitleCandidates(raw string) []string {
	stripSymbols := func(s string) string {
		var b strings.Builder
		for _, r := range s {
			if r == '™' || r == '®' || r == '©' {
				continue
			}
			if r == '–' || r == '—' {
				b.WriteRune('-')
				continue
			}
			if r > 0x2000 && !unicode.IsLetter(r) && !unicode.IsNumber(r) && r != '\'' && r != '-' && r != ':' {
				b.WriteRune(' ')
				continue
			}
			b.WriteRune(r)
		}
		return strings.TrimSpace(multiSpaceRe.ReplaceAllString(b.String(), " "))
	}

	var out []string
	seen := map[string]bool{}
	add := func(s string) {
		s = strings.TrimSpace(strings.Trim(multiSpaceRe.ReplaceAllString(s, " "), "-:"))
		if s == "" || seen[strings.ToLower(s)] {
			return
		}
		seen[strings.ToLower(s)] = true
		out = append(out, s)
	}

	c := stripSymbols(raw)
	add(c)
	// Strip trailing platform/edition qualifiers repeatedly (e.g. "Mac/Linux", "Remastered", "Game of the Year Edition").
	stripped := c
	for range 3 {
		next := strings.TrimSpace(editionSuffixRe.ReplaceAllString(stripped, ""))
		if next == stripped || next == "" {
			break
		}
		stripped = next
		add(stripped)
	}
	// Try without punctuation like ':' or '-'
	noPunct := strings.NewReplacer(":", " ", "-", " ").Replace(stripped)
	add(noPunct)
	// Try just the part before ':' or ' - ' for subtitle editions
	if idx := strings.Index(stripped, " - "); idx > 3 {
		add(stripped[:idx])
	}
	return out
}

// HLTBTimes holds completion estimates (in hours) from HowLongToBeat.
type HLTBTimes struct {
	Main     float64
	Extra    float64
	Complete float64
}

var hltbTok struct {
	mu      sync.Mutex
	token   string
	hpKey   string
	hpVal   string
	cookie  string
	expires time.Time
}

const hltbUA = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

func fetchHLTBInit(client *http.Client, cookie string) (token, hpKey, hpVal string, err error) {
	hltbTok.mu.Lock()
	if hltbTok.token != "" && hltbTok.cookie == cookie && time.Now().Before(hltbTok.expires) {
		t, k, v := hltbTok.token, hltbTok.hpKey, hltbTok.hpVal
		hltbTok.mu.Unlock()
		return t, k, v, nil
	}
	hltbTok.mu.Unlock()

	initURL := fmt.Sprintf("https://howlongtobeat.com/api/search/site/init?t=%d", time.Now().UnixMilli())
	req, err := http.NewRequest("GET", initURL, nil)
	if err != nil {
		return "", "", "", err
	}
	req.Header.Set("Referer", "https://howlongtobeat.com/")
	req.Header.Set("Origin", "https://howlongtobeat.com")
	req.Header.Set("User-Agent", hltbUA)
	if cookie != "" {
		req.Header.Set("Cookie", cookie)
	}
	resp, err := client.Do(req)
	if err != nil {
		return "", "", "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", "", "", fmt.Errorf("HLTB init HTTP %d", resp.StatusCode)
	}
	var parsed struct {
		Token string `json:"token"`
		HPKey string `json:"hpKey"`
		HPVal string `json:"hpVal"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&parsed); err != nil || parsed.Token == "" {
		return "", "", "", errors.New("HLTB init returned no token (cookie may be missing or expired)")
	}
	hltbTok.mu.Lock()
	hltbTok.token = parsed.Token
	hltbTok.hpKey = parsed.HPKey
	hltbTok.hpVal = parsed.HPVal
	hltbTok.cookie = cookie
	hltbTok.expires = time.Now().Add(10 * time.Minute)
	hltbTok.mu.Unlock()
	return parsed.Token, parsed.HPKey, parsed.HPVal, nil
}

// FetchHLTB queries HowLongToBeat's search API for completion times.
func FetchHLTB(title string) (HLTBTimes, error) {
	return FetchHLTBWithCookie(title, "")
}

// FetchHLTBWithCookie uses the user-provided browser session cookie (saved in Settings → Metadata & APIs)
// via the standard /api/search/site/init → x-auth-token → /api/search/site flow.
func FetchHLTBWithCookie(title, cookie string) (HLTBTimes, error) {
	clean := strings.TrimSpace(title)
	cookie = strings.TrimSpace(cookie)
	if clean == "" {
		return HLTBTimes{}, errors.New("empty title")
	}
	if cookie == "" {
		return HLTBTimes{}, errors.New("no HLTB cookie configured")
	}

	client := &http.Client{Timeout: 8 * time.Second}
	token, hpKey, hpVal, err := fetchHLTBInit(client, cookie)
	if err != nil {
		return HLTBTimes{}, err
	}

	candidates := cleanTitleCandidates(clean)
	for _, query := range candidates {
		terms := strings.Fields(query)
		if len(terms) == 0 {
			continue
		}
		payload := map[string]any{
			"searchType":  "games",
			"searchTerms": terms,
			"searchPage":  1,
			"size":        5,
			"searchOptions": map[string]any{
				"games": map[string]any{
					"userId":        0,
					"platform":      "",
					"sortCategory":  "popular",
					"rangeCategory": "main",
					"rangeTime":     map[string]any{"min": nil, "max": nil},
					"gameplay":      map[string]any{"perspective": "", "flow": "", "genre": "", "difficulty": ""},
					"rangeYear":     map[string]any{"min": "", "max": ""},
					"modifier":      "",
				},
				"users":      map[string]any{"sortCategory": "postcount"},
				"lists":      map[string]any{"sortCategory": "follows"},
				"filter":     "",
				"sort":       0,
				"randomizer": 0,
			},
			"useCache": true,
		}
		if hpKey != "" && hpVal != "" {
			payload[hpKey] = hpVal
		}
		body, err := json.Marshal(payload)
		if err != nil {
			continue
		}
		req, err := http.NewRequest("POST", "https://howlongtobeat.com/api/search/site", bytes.NewReader(body))
		if err != nil {
			continue
		}
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Referer", "https://howlongtobeat.com/")
		req.Header.Set("Origin", "https://howlongtobeat.com")
		req.Header.Set("User-Agent", hltbUA)
		req.Header.Set("Cookie", cookie)
		req.Header.Set("x-auth-token", token)
		if hpKey != "" && hpVal != "" {
			req.Header.Set("x-hp-key", hpKey)
			req.Header.Set("x-hp-val", hpVal)
		}

		resp, err := client.Do(req)
		if err != nil {
			continue
		}
		if resp.StatusCode == http.StatusForbidden || resp.StatusCode == http.StatusUnauthorized {
			resp.Body.Close()
			hltbTok.mu.Lock()
			hltbTok.token = ""
			hltbTok.mu.Unlock()
			return HLTBTimes{}, fmt.Errorf("HLTB HTTP %d", resp.StatusCode)
		}
		if resp.StatusCode != http.StatusOK {
			resp.Body.Close()
			continue
		}
		var parsed struct {
			Data []struct {
				GameName string `json:"game_name"`
				CompMain int64  `json:"comp_main"`
				CompPlus int64  `json:"comp_plus"`
				Comp100  int64  `json:"comp_100"`
			} `json:"data"`
		}
		if json.NewDecoder(resp.Body).Decode(&parsed) != nil || len(parsed.Data) == 0 {
			resp.Body.Close()
			continue
		}
		resp.Body.Close()
		pick := parsed.Data[0]
		for _, it := range parsed.Data {
			if strings.EqualFold(strings.TrimSpace(it.GameName), query) || strings.EqualFold(strings.TrimSpace(it.GameName), clean) {
				pick = it
				break
			}
		}
		if pick.CompMain > 0 || pick.CompPlus > 0 || pick.Comp100 > 0 {
			return HLTBTimes{
				Main:     float64(pick.CompMain) / 3600.0,
				Extra:    float64(pick.CompPlus) / 3600.0,
				Complete: float64(pick.Comp100) / 3600.0,
			}, nil
		}
	}
	return HLTBTimes{}, errors.New("no HLTB match")
}
