package gphotos

import (
	"bytes"
	"context"
	"crypto/sha1"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

type MediaItem struct {
	ID           string `json:"id"`
	Filename     string `json:"filename"`
	MimeType     string `json:"mimeType"`
	CreationTime string `json:"creationTime"`
	ModTime      int64  `json:"modTime"`
	Width        int    `json:"width"`
	Height       int    `json:"height"`
	BaseURL      string `json:"baseUrl"`
	LocalThumb   string `json:"localThumb"`
	AlbumTitle   string `json:"albumTitle,omitempty"`
}

type AlbumInfo struct {
	ID    string   `json:"id"`
	Title string   `json:"title"`
	Count int      `json:"count"`
	Items []string `json:"items"`
}

type State struct {
	ClientID     string      `json:"clientId"`
	ClientSecret string      `json:"clientSecret"`
	AccessToken  string      `json:"accessToken"`
	RefreshToken string      `json:"refreshToken"`
	ExpiresAt    int64       `json:"expiresAt"`
	Email        string      `json:"email"`
	Name         string      `json:"name"`
	LastSync     int64       `json:"lastSync"`
	SignedOutAt  int64       `json:"signedOutAt,omitempty"`
	Browser      string      `json:"browser,omitempty"`
	Items        []MediaItem `json:"items"`
	Albums       []AlbumInfo `json:"albums"`
}

type Status struct {
	SignedIn   bool   `json:"signedIn"`
	Email      string `json:"email"`
	Name       string `json:"name"`
	ItemCount  int    `json:"itemCount"`
	AlbumCount int    `json:"albumCount"`
	LastSync          int64    `json:"lastSync"`
	Browser           string   `json:"browser,omitempty"`
	AvailableBrowsers []string `json:"availableBrowsers,omitempty"`
	Error             string   `json:"error,omitempty"`
}

func statePath() string {
	cfg, err := os.UserConfigDir()
	if err != nil {
		cfg = filepath.Join(os.Getenv("HOME"), ".config")
	}
	return filepath.Join(cfg, "dankview", "gphotos.json")
}

func thumbDir() string {
	cache, err := os.UserCacheDir()
	if err != nil {
		cache = filepath.Join(os.Getenv("HOME"), ".cache")
	}
	return filepath.Join(cache, "dankview", "gphotos", "thumbs")
}

func LoadState() (*State, error) {
	p := statePath()
	data, err := os.ReadFile(p)
	if err != nil {
		if os.IsNotExist(err) {
			return &State{}, nil
		}
		return nil, err
	}
	var st State
	if err := json.Unmarshal(data, &st); err != nil {
		return &State{}, nil
	}
	pruneExpiredSignedOutState(&st)
	return &st, nil
}

func SaveState(st *State) error {
	p := statePath()
	if err := os.MkdirAll(filepath.Dir(p), 0o700); err != nil {
		return err
	}
	data, err := json.MarshalIndent(st, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(p, data, 0o600)
}

func GetStatus() Status {
	st, err := LoadState()
	if err != nil {
		return Status{AvailableBrowsers: DetectBrowsers(), Error: err.Error()}
	}
	browser := st.Browser
	if browser == "" {
		browser = DefaultBrowser()
	}
	return Status{
		SignedIn:          st.AccessToken != "" || st.RefreshToken != "",
		Email:             st.Email,
		Name:              st.Name,
		ItemCount:         len(st.Items),
		AlbumCount:        len(st.Albums),
		LastSync:          st.LastSync,
		Browser:           browser,
		AvailableBrowsers: DetectBrowsers(),
	}
}

func SetBrowser(browser string) Status {
	st, err := LoadState()
	if err != nil {
		return Status{AvailableBrowsers: DetectBrowsers(), Error: err.Error()}
	}
	st.Browser = browser
	_ = SaveState(st)
	return GetStatus()
}

const signedOutRetention = 7 * 24 * time.Hour

func pruneExpiredSignedOutState(st *State) {
	if st == nil || st.SignedOutAt <= 0 {
		return
	}
	if time.Since(time.Unix(st.SignedOutAt, 0)) < signedOutRetention {
		return
	}
	for _, it := range st.Items {
		if it.LocalThumb != "" {
			_ = os.Remove(it.LocalThumb)
		}
	}
	_ = os.RemoveAll(filepath.Join(thumbDir(), "full"))
	st.Items = nil
	st.Albums = nil
	st.SignedOutAt = 0
	_ = SaveState(st)
}

func Logout() Status {
	if st, err := LoadState(); err == nil {
		for _, it := range st.Items {
			if it.LocalThumb != "" {
				_ = os.Remove(it.LocalThumb)
			}
		}
	}
	_ = os.RemoveAll(filepath.Join(thumbDir(), "full"))
	_ = os.Remove(filepath.Join(filepath.Dir(thumbDir()), "cookies.json"))
	_ = os.Remove(statePath())
	return Status{
		SignedIn:          false,
		AvailableBrowsers: DetectBrowsers(),
	}
}

func Authenticate(clientID, clientSecret string) Status {
	clientID = strings.TrimSpace(clientID)
	clientSecret = strings.TrimSpace(clientSecret)
	if clientID == "" || clientSecret == "" {
		return Status{Error: "Client ID and Client Secret are required"}
	}

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return Status{Error: fmt.Sprintf("listen failed: %v", err)}
	}
	defer ln.Close()

	port := ln.Addr().(*net.TCPAddr).Port
	redirectURI := fmt.Sprintf("http://127.0.0.1:%d/callback", port)

	codeCh := make(chan string, 1)
	errCh := make(chan string, 1)

	mux := http.NewServeMux()
	mux.HandleFunc("/callback", func(w http.ResponseWriter, r *http.Request) {
		q := r.URL.Query()
		if e := q.Get("error"); e != "" {
			w.Header().Set("Content-Type", "text/html")
			fmt.Fprintf(w, "<html><body><h2>Authentication failed: %s</h2><p>You can close this window.</p></body></html>", e)
			errCh <- e
			return
		}
		code := q.Get("code")
		w.Header().Set("Content-Type", "text/html")
		fmt.Fprint(w, "<html><body><h2>DUX Gallery Connected!</h2><p>You can close this browser tab and return to DUX Gallery.</p></body></html>")
		codeCh <- code
	})

	srv := &http.Server{Handler: mux}
	go func() { _ = srv.Serve(ln) }()
	defer func() {
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		defer cancel()
		_ = srv.Shutdown(ctx)
	}()

	scopes := strings.Join([]string{
		"https://www.googleapis.com/auth/photoslibrary.readonly",
		"https://www.googleapis.com/auth/photospicker.mediaitems.readonly",
		"https://www.googleapis.com/auth/userinfo.email",
		"https://www.googleapis.com/auth/userinfo.profile",
	}, " ")

	authURL := "https://accounts.google.com/o/oauth2/v2/auth?" + url.Values{
		"client_id":     {clientID},
		"redirect_uri":  {redirectURI},
		"response_type": {"code"},
		"scope":         {scopes},
		"access_type":   {"offline"},
		"prompt":        {"consent"},
	}.Encode()

	_ = exec.Command("xdg-open", authURL).Start()

	var code string
	select {
	case code = <-codeCh:
	case e := <-errCh:
		return Status{Error: e}
	case <-time.After(3 * time.Minute):
		return Status{Error: "Authentication timed out"}
	}

	form := url.Values{
		"code":          {code},
		"client_id":     {clientID},
		"client_secret": {clientSecret},
		"redirect_uri":  {redirectURI},
		"grant_type":    {"authorization_code"},
	}
	resp, err := http.PostForm("https://oauth2.googleapis.com/token", form)
	if err != nil {
		return Status{Error: fmt.Sprintf("token exchange failed: %v", err)}
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(resp.Body)

	var tok struct {
		AccessToken  string `json:"access_token"`
		RefreshToken string `json:"refresh_token"`
		ExpiresIn    int64  `json:"expires_in"`
		Error        string `json:"error"`
		ErrorDesc    string `json:"error_description"`
	}
	if err := json.Unmarshal(body, &tok); err != nil || tok.AccessToken == "" {
		msg := tok.ErrorDesc
		if msg == "" {
			msg = tok.Error
		}
		if msg == "" {
			msg = string(body)
		}
		return Status{Error: "Token error: " + msg}
	}

	st, _ := LoadState()
	st.ClientID = clientID
	st.ClientSecret = clientSecret
	st.AccessToken = tok.AccessToken
	if tok.RefreshToken != "" {
		st.RefreshToken = tok.RefreshToken
	}
	st.ExpiresAt = time.Now().Unix() + tok.ExpiresIn - 60

	if email, name, err := fetchUserInfo(st.AccessToken); err == nil {
		st.Email = email
		st.Name = name
	}
	st.SignedOutAt = 0

	if err := SaveState(st); err != nil {
		return Status{Error: err.Error()}
	}
	return GetStatus()
}

func ensureToken(st *State) error {
	if st.AccessToken != "" && time.Now().Unix() < st.ExpiresAt {
		return nil
	}
	if st.RefreshToken == "" || st.ClientID == "" || st.ClientSecret == "" {
		return fmt.Errorf("not signed in")
	}
	form := url.Values{
		"client_id":     {st.ClientID},
		"client_secret": {st.ClientSecret},
		"refresh_token": {st.RefreshToken},
		"grant_type":    {"refresh_token"},
	}
	resp, err := http.PostForm("https://oauth2.googleapis.com/token", form)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(resp.Body)
	var tok struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int64  `json:"expires_in"`
		Error       string `json:"error"`
	}
	if err := json.Unmarshal(body, &tok); err != nil || tok.AccessToken == "" {
		return fmt.Errorf("token refresh failed: %s", string(body))
	}
	st.AccessToken = tok.AccessToken
	st.ExpiresAt = time.Now().Unix() + tok.ExpiresIn - 60
	return SaveState(st)
}

func fetchUserInfo(token string) (string, string, error) {
	req, _ := http.NewRequest("GET", "https://www.googleapis.com/oauth2/v2/userinfo", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return "", "", err
	}
	defer resp.Body.Close()
	var u struct {
		Email string `json:"email"`
		Name  string `json:"name"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&u); err != nil {
		return "", "", err
	}
	return u.Email, u.Name, nil
}

func downloadThumb(id, baseURL, token string, sendAuth bool) string {
	return downloadThumbWithCookie(id, baseURL, token, sendAuth, "")
}

func isValidImageFile(path string) bool {
	f, err := os.Open(path)
	if err != nil {
		return false
	}
	defer f.Close()
	buf := make([]byte, 12)
	n, err := f.Read(buf)
	if err != nil || n < 4 {
		return false
	}
	// JPEG, PNG, GIF, WEBP magic bytes
	if buf[0] == 0xFF && buf[1] == 0xD8 && buf[2] == 0xFF {
		return true
	}
	if buf[0] == 0x89 && buf[1] == 'P' && buf[2] == 'N' && buf[3] == 'G' {
		return true
	}
	if buf[0] == 'G' && buf[1] == 'I' && buf[2] == 'F' {
		return true
	}
	if n >= 12 && string(buf[0:4]) == "RIFF" && string(buf[8:12]) == "WEBP" {
		return true
	}
	return false
}

func downloadThumbWithCookie(id, baseURL, token string, sendAuth bool, cookie string) string {
	if baseURL == "" {
		return ""
	}
	dir := thumbDir()
	_ = os.MkdirAll(dir, 0o755)
	h := sha1.Sum([]byte(id))
	out := filepath.Join(dir, hex.EncodeToString(h[:])+".jpg")
	if info, err := os.Stat(out); err == nil && info.Size() > 0 && isValidImageFile(out) {
		return out
	}
	_ = os.Remove(out)
	req, err := http.NewRequest("GET", baseURL+"=w512-h512", nil)
	if err != nil {
		return ""
	}
	if sendAuth && token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	if cookie != "" {
		req.Header.Set("Cookie", cookie)
		req.Header.Set("Referer", "https://photos.google.com/")
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil || resp.StatusCode != 200 {
		if resp != nil {
			resp.Body.Close()
		}
		return ""
	}
	defer resp.Body.Close()
	ct := resp.Header.Get("Content-Type")
	if ct != "" && !strings.HasPrefix(ct, "image/") {
		return ""
	}
	data, err := io.ReadAll(resp.Body)
	if err != nil || len(data) == 0 {
		return ""
	}
	if err := os.WriteFile(out, data, 0o644); err != nil {
		return ""
	}
	if !isValidImageFile(out) {
		_ = os.Remove(out)
		return ""
	}
	return out
}

func parseModTime(ts string) int64 {
	if ts == "" {
		return time.Now().Unix()
	}
	t, err := time.Parse(time.RFC3339, ts)
	if err != nil {
		return time.Now().Unix()
	}
	return t.Unix()
}

func SyncLibrary() Status {
	st, err := LoadState()
	if err != nil {
		return Status{Error: err.Error()}
	}
	if err := ensureToken(st); err != nil {
		return ScrapeLibrary(st)
	}

	req, _ := http.NewRequest("GET", "https://photoslibrary.googleapis.com/v1/mediaItems?pageSize=100", nil)
	req.Header.Set("Authorization", "Bearer "+st.AccessToken)
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return Status{Error: err.Error()}
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(resp.Body)
	if resp.StatusCode == 403 {
		return ScrapeLibrary(st)
	}
	if resp.StatusCode != 200 {
		return Status{
			SignedIn: true, Email: st.Email, Name: st.Name,
			Error: fmt.Sprintf("Library API error (%d): %s", resp.StatusCode, string(body)),
		}
	}

	var libResp struct {
		MediaItems []struct {
			ID            string `json:"id"`
			Filename      string `json:"filename"`
			MimeType      string `json:"mimeType"`
			BaseURL       string `json:"baseUrl"`
			MediaMetadata struct {
				CreationTime string `json:"creationTime"`
				Width        string `json:"width"`
				Height       string `json:"height"`
			} `json:"mediaMetadata"`
		} `json:"mediaItems"`
	}
	if err := json.Unmarshal(body, &libResp); err != nil {
		return Status{Error: err.Error()}
	}

	var items []MediaItem
	for _, m := range libResp.MediaItems {
		thumb := downloadThumb(m.ID, m.BaseURL, st.AccessToken, false)
		if thumb == "" {
			continue
		}
		items = append(items, MediaItem{
			ID:           m.ID,
			Filename:     m.Filename,
			MimeType:     m.MimeType,
			CreationTime: m.MediaMetadata.CreationTime,
			ModTime:      parseModTime(m.MediaMetadata.CreationTime),
			BaseURL:      m.BaseURL,
			LocalThumb:   thumb,
		})
	}
	st.Items = items

	// Fetch albums
	areq, _ := http.NewRequest("GET", "https://photoslibrary.googleapis.com/v1/albums?pageSize=50", nil)
	areq.Header.Set("Authorization", "Bearer "+st.AccessToken)
	if aresp, err := http.DefaultClient.Do(areq); err == nil {
		defer aresp.Body.Close()
		if aresp.StatusCode == 200 {
			var albResp struct {
				Albums []struct {
					ID    string `json:"id"`
					Title string `json:"title"`
				} `json:"albums"`
			}
			if err := json.NewDecoder(aresp.Body).Decode(&albResp); err == nil {
				var albums []AlbumInfo
				for _, a := range albResp.Albums {
					sbody, _ := json.Marshal(map[string]any{"albumId": a.ID, "pageSize": 50})
					sreq, _ := http.NewRequest("POST", "https://photoslibrary.googleapis.com/v1/mediaItems:search", bytes.NewReader(sbody))
					sreq.Header.Set("Authorization", "Bearer "+st.AccessToken)
					sreq.Header.Set("Content-Type", "application/json")
					var paths []string
					if sresp, err := http.DefaultClient.Do(sreq); err == nil {
						var sr struct {
							MediaItems []struct {
								ID      string `json:"id"`
								BaseURL string `json:"baseUrl"`
							} `json:"mediaItems"`
						}
						_ = json.NewDecoder(sresp.Body).Decode(&sr)
						sresp.Body.Close()
						for _, sm := range sr.MediaItems {
							if tp := downloadThumb(sm.ID, sm.BaseURL, st.AccessToken, false); tp != "" {
								paths = append(paths, tp)
							}
						}
					}
					if len(paths) > 0 {
						albums = append(albums, AlbumInfo{ID: a.ID, Title: a.Title, Count: len(paths), Items: paths})
					}
				}
				st.Albums = albums
			}
		}
	}

	st.LastSync = time.Now().Unix()
	_ = SaveState(st)
	return GetStatus()
}

func PickPhotos() Status {
	st, err := LoadState()
	if err != nil {
		return Status{Error: err.Error()}
	}
	if err := ensureToken(st); err != nil {
		return ScrapeLibrary(st)
	}

	req, _ := http.NewRequest("POST", "https://photospicker.googleapis.com/v1/sessions", bytes.NewReader([]byte("{}")))
	req.Header.Set("Authorization", "Bearer "+st.AccessToken)
	req.Header.Set("Content-Type", "application/json")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return Status{Error: err.Error()}
	}
	defer resp.Body.Close()
	body, _ := io.ReadAll(resp.Body)
	if resp.StatusCode == 403 {
		return ScrapeLibrary(st)
	}
	if resp.StatusCode != 200 {
		return Status{SignedIn: true, Email: st.Email, Name: st.Name, Error: fmt.Sprintf("Picker API error (%d): %s", resp.StatusCode, string(body))}
	}

	var sess struct {
		ID            string `json:"id"`
		PickerURI     string `json:"pickerUri"`
		MediaItemsSet bool   `json:"mediaItemsSet"`
	}
	if err := json.Unmarshal(body, &sess); err != nil || sess.PickerURI == "" {
		return Status{Error: "Invalid picker session response"}
	}

	_ = exec.Command("xdg-open", sess.PickerURI+"/autoclose").Start()

	deadline := time.Now().Add(5 * time.Minute)
	for time.Now().Before(deadline) {
		time.Sleep(2 * time.Second)
		preq, _ := http.NewRequest("GET", "https://photospicker.googleapis.com/v1/sessions/"+sess.ID, nil)
		preq.Header.Set("Authorization", "Bearer "+st.AccessToken)
		presp, err := http.DefaultClient.Do(preq)
		if err != nil {
			continue
		}
		var ps struct {
			MediaItemsSet bool `json:"mediaItemsSet"`
		}
		_ = json.NewDecoder(presp.Body).Decode(&ps)
		presp.Body.Close()
		if ps.MediaItemsSet {
			sess.MediaItemsSet = true
			break
		}
	}
	if !sess.MediaItemsSet {
		return Status{SignedIn: true, Email: st.Email, Name: st.Name, Error: "Picker session timed out"}
	}

	mreq, _ := http.NewRequest("GET", "https://photospicker.googleapis.com/v1/mediaItems?sessionId="+url.QueryEscape(sess.ID)+"&pageSize=100", nil)
	mreq.Header.Set("Authorization", "Bearer "+st.AccessToken)
	mresp, err := http.DefaultClient.Do(mreq)
	if err != nil {
		return Status{Error: err.Error()}
	}
	defer mresp.Body.Close()
	var mr struct {
		MediaItems []struct {
			ID         string `json:"id"`
			CreateTime string `json:"createTime"`
			MediaFile  struct {
				BaseURL  string `json:"baseUrl"`
				MimeType string `json:"mimeType"`
				Filename string `json:"filename"`
			} `json:"mediaFile"`
		} `json:"mediaItems"`
	}
	if err := json.NewDecoder(mresp.Body).Decode(&mr); err != nil {
		return Status{Error: err.Error()}
	}

	existing := map[string]bool{}
	for _, it := range st.Items {
		existing[it.ID] = true
	}
	for _, m := range mr.MediaItems {
		if existing[m.ID] {
			continue
		}
		thumb := downloadThumb(m.ID, m.MediaFile.BaseURL, st.AccessToken, true)
		if thumb == "" {
			continue
		}
		st.Items = append(st.Items, MediaItem{
			ID:           m.ID,
			Filename:     m.MediaFile.Filename,
			MimeType:     m.MediaFile.MimeType,
			CreationTime: m.CreateTime,
			ModTime:      parseModTime(m.CreateTime),
			BaseURL:      m.MediaFile.BaseURL,
			LocalThumb:   thumb,
		})
	}
	st.LastSync = time.Now().Unix()
	_ = SaveState(st)
	return GetStatus()
}
