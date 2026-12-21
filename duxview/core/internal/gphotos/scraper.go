package gphotos

import (
	"crypto/sha1"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

const cdpScraperPy = `#!/usr/bin/env python3
import base64
import json
import os
import shutil
import socket
import struct
import subprocess
import sys
import time
import urllib.request

MAX_ITEMS = 50

def find_browser(preferred=""):
    if preferred:
        p = shutil.which(preferred)
        if p:
            return p
    for b in ("google-chrome", "google-chrome-beta", "google-chrome-unstable", "chromium", "chromium-browser", "brave-browser", "microsoft-edge", "vivaldi"):
        p = shutil.which(b)
        if p:
            return p
    return None

def prepare_profile(fallback_dir):
    os.makedirs(fallback_dir, exist_ok=True)
    return fallback_dir

def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p

class CDP:
    def __init__(self, ws_url):
        assert ws_url.startswith("ws://")
        rest = ws_url[5:]
        host_port, path = rest.split("/", 1)
        host, port = host_port.split(":")
        self.sock = socket.create_connection((host, int(port)), timeout=20)
        key = base64.b64encode(os.urandom(16)).decode()
        req = (
            f"GET /{path} HTTP/1.1\r\n"
            f"Host: {host_port}\r\n"
            f"Upgrade: websocket\r\n"
            f"Connection: Upgrade\r\n"
            f"Sec-WebSocket-Key: {key}\r\n"
            f"Sec-WebSocket-Version: 13\r\n\r\n"
        )
        self.sock.sendall(req.encode())
        buf = b""
        while b"\r\n\r\n" not in buf:
            buf += self.sock.recv(4096)
        self.msg_id = 0

    def _send_frame(self, text):
        data = text.encode("utf-8")
        mask = os.urandom(4)
        header = bytearray([0x81])
        n = len(data)
        if n < 126:
            header.append(0x80 | n)
        elif n < 65536:
            header.append(0x80 | 126)
            header.extend(struct.pack("!H", n))
        else:
            header.append(0x80 | 127)
            header.extend(struct.pack("!Q", n))
        header.extend(mask)
        masked = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
        self.sock.sendall(bytes(header) + masked)

    def _recv_exact(self, n):
        buf = bytearray()
        while len(buf) < n:
            chunk = self.sock.recv(n - len(buf))
            if not chunk:
                raise EOFError("ws closed")
            buf.extend(chunk)
        return bytes(buf)

    def _recv_frame(self):
        while True:
            b1, b2 = self._recv_exact(2)
            opcode = b1 & 0x0F
            length = b2 & 0x7F
            if length == 126:
                length = struct.unpack("!H", self._recv_exact(2))[0]
            elif length == 127:
                length = struct.unpack("!Q", self._recv_exact(8))[0]
            if b2 & 0x80:
                mask = self._recv_exact(4)
                payload = bytes(b ^ mask[i % 4] for i, b in enumerate(self._recv_exact(length)))
            else:
                payload = self._recv_exact(length)
            if opcode == 0x8:
                raise EOFError("ws close")
            if opcode == 0x9:
                hdr = bytearray([0x8A, 0x80 | len(payload)])
                mask = os.urandom(4)
                hdr.extend(mask)
                masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
                self.sock.sendall(bytes(hdr) + masked)
                continue
            if opcode in (0x1, 0x2):
                return payload.decode("utf-8", errors="replace")

    def call(self, method, params=None):
        self.msg_id += 1
        cid = self.msg_id
        self._send_frame(json.dumps({"id": cid, "method": method, "params": params or {}}))
        while True:
            msg = json.loads(self._recv_frame())
            if msg.get("id") == cid:
                return msg.get("result", {})

    def eval(self, expr, await_promise=False):
        try:
            res = self.call("Runtime.evaluate", {
                "expression": expr,
                "returnByValue": True,
                "awaitPromise": await_promise,
            })
            return res.get("result", {}).get("value")
        except Exception:
            return None

def launch_and_scrape(browser, profile_dir, headless, max_items, known_ids):
    port = free_port()
    args = [
        browser,
        f"--remote-debugging-port={port}",
        "--remote-allow-origins=*",
        f"--user-data-dir={profile_dir}",
        "--no-first-run",
        "--no-default-browser-check",
        "--window-size=1280,800",
    ]
    if headless:
        args.append("--headless=new")
    args.append("https://photos.google.com/")

    proc = subprocess.Popen(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        targets = None
        for _ in range(60):
            try:
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/json", timeout=2) as r:
                    targets = json.loads(r.read().decode())
                    if targets:
                        break
            except Exception:
                time.sleep(0.25)
        if not targets:
            return None, "Failed to connect to browser DevTools"

        page = next((t for t in targets if t.get("type") == "page" and t.get("webSocketDebuggerUrl")), None)
        if not page:
            return None, "No debuggable browser tab found"
        cdp = CDP(page["webSocketDebuggerUrl"])

        wait_secs = 12 if headless else 180
        logged_in = False
        for _ in range(wait_secs):
            url = cdp.eval("location.href") or ""
            if url.startswith("https://photos.google.com") and "accounts.google.com" not in url:
                count = cdp.eval("document.querySelectorAll('a[href*=\"/photo/\"]').length") or 0
                if count > 0:
                    logged_in = True
                    time.sleep(1.5)
                    break
            time.sleep(1)

        if not logged_in:
            return None, "NEED_LOGIN" if headless else "Timed out waiting for Google Photos login in browser"

        seen = {}
        dom_seen = set()
        stale_rounds = 0
        for _ in range(300):
            batch = cdp.eval("""
            (() => {
                const out = [];
                const links = document.querySelectorAll('a[href*="/photo/"]');
                for (const a of links) {
                    const href = a.getAttribute('href') || '';
                    const m = href.match(/\\/photo\\/([^/?#]+)/);
                    if (!m) continue;
                    const id = m[1];
                    let src = '';
                    const bgEl = a.querySelector('.RY3tic, [style*="background-image"]');
                    if (bgEl) {
                        const bi = bgEl.style.backgroundImage || getComputedStyle(bgEl).backgroundImage || '';
                        const bm = bi.match(/url\\(["']?([^"')]+)["']?\\)/);
                        if (bm) src = bm[1];
                    }
                    if (!src) {
                        const img = a.querySelector('img') || a.closest('[data-latest-bg]')?.querySelector('img');
                        if (img) src = img.src || img.getAttribute('data-src') || '';
                    }
                    if (!src || !(src.includes('googleusercontent.com') || src.includes('usercontent.google.com'))) continue;
                    const aria = a.getAttribute('aria-label') || '';
                    const isVideo = /video/i.test(aria);
                    out.push({id, url: src, label: aria, isVideo});
                }
                return out;
            })()
            """) or []
            prev_dom = len(dom_seen)
            added_new = 0
            for item in batch:
                dom_seen.add(item["id"])
                if item["id"] in known_ids or item["id"] in seen:
                    continue
                if len(seen) >= max_items:
                    break
                seen[item["id"]] = item
                added_new += 1
            if len(seen) >= max_items:
                break
            if len(dom_seen) == prev_dom:
                stale_rounds += 1
            else:
                stale_rounds = 0
            if stale_rounds >= 10:
                break
            cdp.eval("""
            (() => {
                window.scrollBy(0, window.innerHeight * 2.5);
                const scrollers = Array.from(document.querySelectorAll('div, main, c-wiz')).filter(el => el.scrollHeight > el.clientHeight + 200);
                scrollers.sort((a, b) => (b.scrollHeight - b.clientHeight) - (a.scrollHeight - a.clientHeight));
                if (scrollers[0]) scrollers[0].scrollTop += scrollers[0].clientHeight * 2.5;
            })()
            """)
            time.sleep(0.45 if added_new == 0 else 0.85)

        items = list(seen.values())
        # Fetch real thumbnail image bytes directly inside the authenticated browser context
        for it in items:
            u = it["url"].split("=", 1)[0] + "=w512-h512-no"
            b64 = cdp.eval(
                "(async () => {"
                "  try {"
                f"   const r = await fetch({json.dumps(u)}, {{credentials: 'include'}});"
                "    if (!r.ok) return '';"
                "    const ct = r.headers.get('content-type') || '';"
                "    if (!ct.startsWith('image/')) return '';"
                "    const buf = await r.arrayBuffer();"
                "    const bytes = new Uint8Array(buf);"
                "    let bin = '';"
                "    for (let i = 0; i < bytes.length; i += 8192) {"
                "      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 8192));"
                "    }"
                "    return btoa(bin);"
                "  } catch (e) { return ''; }"
                "})()",
                await_promise=True,
            )
            if b64:
                it["thumbB64"] = b64

        return items, ""
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except Exception:
            proc.kill()

def main():
    fallback_dir = sys.argv[1]
    preferred = sys.argv[2] if len(sys.argv) > 2 else ""
    max_items = int(sys.argv[3]) if len(sys.argv) > 3 else MAX_ITEMS
    known_file = sys.argv[4] if len(sys.argv) > 4 else ""
    known_ids = set()
    if known_file and os.path.isfile(known_file):
        try:
            with open(known_file) as f:
                known_ids = set(json.load(f))
        except Exception:
            known_ids = set()
    browser = find_browser(preferred)
    if not browser:
        print(json.dumps({"error": "No Chromium/Chrome browser found for Google Photos scraping"}))
        return
    profile_dir = prepare_profile(fallback_dir)
    has_session = os.path.isfile(os.path.join(profile_dir, "Default", "Cookies")) or os.path.isfile(os.path.join(profile_dir, "Default", "Network", "Cookies"))

    items, err = None, ""
    if has_session:
        items, err = launch_and_scrape(browser, profile_dir, True, max_items, known_ids)
    if err == "NEED_LOGIN" or not has_session:
        items, err = launch_and_scrape(browser, profile_dir, False, max_items, known_ids)

    if err:
        print(json.dumps({"error": err, "browser": os.path.basename(browser)}))
        return
    print(json.dumps({"items": items or [], "browser": os.path.basename(browser)}))

if __name__ == "__main__":
    main()
`

var gphotosDateRe = regexp.MustCompile(`([A-Z][a-z]{2}\s+\d{1,2},\s+\d{4}(?:,\s+\d{1,2}:\d{2}:\d{2}\s*[AP]M)?)`)

func parseGPhotosLabelTime(label string, fallback int64) (int64, string) {
	m := gphotosDateRe.FindString(label)
	if m == "" {
		return fallback, ""
	}
	normalized := strings.ReplaceAll(m, "\u202f", " ")
	normalized = strings.ReplaceAll(normalized, "\u00a0", " ")
	layouts := []string{
		"Jan 2, 2006, 3:04:05 PM",
		"Jan 2, 2006, 3:04:05PM",
		"Jan 2, 2006",
	}
	for _, layout := range layouts {
		if t, err := time.ParseInLocation(layout, normalized, time.Local); err == nil {
			return t.Unix(), t.Format(time.RFC3339)
		}
	}
	return fallback, ""
}

func DetectBrowsers() []string {
	candidates := []string{"google-chrome", "google-chrome-beta", "google-chrome-unstable", "chromium", "chromium-browser", "brave-browser", "microsoft-edge", "vivaldi"}
	def := ""
	if out, err := exec.Command("xdg-settings", "get", "default-web-browser").Output(); err == nil {
		name := strings.TrimSuffix(strings.TrimSpace(string(out)), ".desktop")
		if _, err := exec.LookPath(name); err == nil {
			def = name
		}
	}
	var found []string
	if def != "" {
		found = append(found, def)
	}
	for _, b := range candidates {
		if b == def {
			continue
		}
		if _, err := exec.LookPath(b); err == nil {
			found = append(found, b)
		}
	}
	return found
}

func DefaultBrowser() string {
	if list := DetectBrowsers(); len(list) > 0 {
		return list[0]
	}
	return ""
}

func ScrapeLibrary(st *State) Status {
	cfg, err := os.UserConfigDir()
	if err != nil {
		cfg = filepath.Join(os.Getenv("HOME"), ".config")
	}
	profileDir := filepath.Join(cfg, "dankview", "gphotos-browser")
	_ = os.MkdirAll(profileDir, 0755)

	browser := st.Browser
	if browser == "" {
		browser = DefaultBrowser()
	}
	avail := DetectBrowsers()

	tmpScript := filepath.Join(os.TempDir(), "duxview_gphotos_scrape.py")
	if err := os.WriteFile(tmpScript, []byte(cdpScraperPy), 0700); err != nil {
		return Status{SignedIn: true, Email: st.Email, Name: st.Name, Browser: browser, AvailableBrowsers: avail, Error: err.Error()}
	}
	defer os.Remove(tmpScript)

	knownIDs := make([]string, 0, len(st.Items))
	existingByID := make(map[string]MediaItem, len(st.Items))
	for _, it := range st.Items {
		knownIDs = append(knownIDs, it.ID)
		existingByID[it.ID] = it
	}
	knownFile := filepath.Join(os.TempDir(), "duxview_gphotos_known.json")
	if kb, kerr := json.Marshal(knownIDs); kerr == nil {
		_ = os.WriteFile(knownFile, kb, 0o600)
	}
	defer os.Remove(knownFile)

	cmd := exec.Command("python3", tmpScript, profileDir, browser, "50", knownFile)
	var stderrBuf strings.Builder
	cmd.Stderr = &stderrBuf
	out, err := cmd.Output()
	if err != nil {
		errDetail := strings.TrimSpace(stderrBuf.String())
		if errDetail != "" {
			errDetail = ": " + errDetail
		}
		return Status{SignedIn: true, Email: st.Email, Name: st.Name, Browser: browser, AvailableBrowsers: avail, Error: fmt.Sprintf("Scraper failed (%s): %v%s", browser, err, errDetail)}
	}

	var res struct {
		Items []struct {
			ID       string `json:"id"`
			URL      string `json:"url"`
			Label    string `json:"label"`
			IsVideo  bool   `json:"isVideo"`
			ThumbB64 string `json:"thumbB64"`
		} `json:"items"`
		Browser string `json:"browser"`
		Error   string `json:"error"`
	}
	if err := json.Unmarshal(out, &res); err != nil {
		return Status{SignedIn: true, Email: st.Email, Name: st.Name, Browser: browser, AvailableBrowsers: avail, Error: "Invalid scraper output: " + err.Error()}
	}
	if res.Error != "" {
		return Status{
			SignedIn: true, Email: st.Email, Name: st.Name,
			ItemCount: len(st.Items), AlbumCount: len(st.Albums), LastSync: st.LastSync,
			Browser: browser, AvailableBrowsers: avail,
			Error: res.Error,
		}
	}

	dir := thumbDir()
	_ = os.MkdirAll(dir, 0o755)

	var items []MediaItem
	now := time.Now().Unix()
	for i, it := range res.Items {
		baseURL := it.URL
		if idx := strings.Index(baseURL, "="); idx != -1 {
			baseURL = baseURL[:idx]
		}
		h := sha1.Sum([]byte(it.ID))
		outPath := filepath.Join(dir, hex.EncodeToString(h[:])+".jpg")
		thumb := ""
		if it.ThumbB64 != "" {
			if data, derr := base64.StdEncoding.DecodeString(it.ThumbB64); derr == nil && len(data) > 0 {
				if werr := os.WriteFile(outPath, data, 0o644); werr == nil && isValidImageFile(outPath) {
					thumb = outPath
				} else {
					_ = os.Remove(outPath)
				}
			}
		}
		if thumb == "" {
			continue
		}
		mime := "image/jpeg"
		if it.IsVideo {
			mime = "video/mp4"
		}
		name := it.Label
		if name == "" {
			name = fmt.Sprintf("gphoto_%s.jpg", it.ID)
		}
		modTime, creationTime := parseGPhotosLabelTime(it.Label, now-int64(i))
		items = append(items, MediaItem{
			ID:           it.ID,
			Filename:     name,
			MimeType:     mime,
			CreationTime: creationTime,
			ModTime:      modTime,
			BaseURL:      baseURL,
			LocalThumb:   thumb,
		})
	}

	if len(res.Items) > 0 && len(items) == 0 {
		return Status{
			SignedIn: true, Email: st.Email, Name: st.Name,
			ItemCount: len(st.Items), AlbumCount: len(st.Albums), LastSync: st.LastSync,
			Browser: browser, AvailableBrowsers: avail,
			Error: fmt.Sprintf("Found %d items in %s but failed to download valid image thumbnails", len(res.Items), browser),
		}
	}

	// Merge new items into existing library instead of replacing it
	var newItems []MediaItem
	for _, it := range items {
		if _, exists := existingByID[it.ID]; !exists {
			newItems = append(newItems, it)
			existingByID[it.ID] = it
		}
	}
	if len(newItems) > 0 {
		st.Items = append(st.Items, newItems...)
	}
	st.LastSync = time.Now().Unix()
	_ = SaveState(st)
	CleanupFullMediaCache(24 * time.Hour)

	return Status{
		SignedIn:          true,
		Email:             st.Email,
		Name:              st.Name,
		ItemCount:         len(st.Items),
		AlbumCount:        len(st.Albums),
		LastSync:          st.LastSync,
		Browser:           browser,
		AvailableBrowsers: avail,
	}
}

const cdpFetchFullPy = `#!/usr/bin/env python3
import base64
import json
import os
import shutil
import socket
import struct
import subprocess
import sys
import time
import urllib.request

def find_browser(preferred=""):
    if preferred:
        p = shutil.which(preferred)
        if p:
            return p
    for b in ("google-chrome", "google-chrome-beta", "google-chrome-unstable", "chromium", "chromium-browser", "brave-browser", "microsoft-edge", "vivaldi"):
        p = shutil.which(b)
        if p:
            return p
    return None

def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p

def main():
    profile_dir, preferred, target_url, out_path = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
    browser = find_browser(preferred)
    if not browser:
        print(json.dumps({"error": "No browser found"}))
        return
    port = free_port()
    proc = subprocess.Popen(
        [browser, "--headless=new", f"--remote-debugging-port={port}", "--remote-allow-origins=*",
         f"--user-data-dir={profile_dir}", "--no-first-run", "--no-default-browser-check", "https://photos.google.com/"],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        targets = None
        for _ in range(40):
            try:
                with urllib.request.urlopen(f"http://127.0.0.1:{port}/json", timeout=2) as r:
                    targets = json.loads(r.read().decode())
                    if targets: break
            except Exception:
                time.sleep(0.25)
        if not targets:
            print(json.dumps({"error": "DevTools failed"}))
            return
        page = next((t for t in targets if t.get("type") == "page" and t.get("webSocketDebuggerUrl")), None)
        ws_url = page["webSocketDebuggerUrl"]
        host_port, path = ws_url[5:].split("/", 1)
        host, pt = host_port.split(":")
        sock = socket.create_connection((host, int(pt)), timeout=30)
        key = base64.b64encode(os.urandom(16)).decode()
        sock.sendall(f"GET /{path} HTTP/1.1\r\nHost: {host_port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
        buf = b""
        while b"\r\n\r\n" not in buf:
            buf += sock.recv(4096)

        def eval_promise(expr):
            data = json.dumps({"id": 1, "method": "Runtime.evaluate", "params": {"expression": expr, "returnByValue": True, "awaitPromise": True}}).encode()
            mask = os.urandom(4)
            hdr = bytearray([0x81])
            n = len(data)
            if n < 126: hdr.append(0x80 | n)
            elif n < 65536: hdr.append(0x80 | 126); hdr.extend(struct.pack("!H", n))
            else: hdr.append(0x80 | 127); hdr.extend(struct.pack("!Q", n))
            sock.sendall(bytes(hdr) + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))
            def rx(n):
                b = bytearray()
                while len(b) < n:
                    c = sock.recv(n - len(b))
                    if not c: raise EOFError()
                    b.extend(c)
                return bytes(b)
            while True:
                b1, b2 = rx(2)
                op = b1 & 0x0F
                ln = b2 & 0x7F
                if ln == 126: ln = struct.unpack("!H", rx(2))[0]
                elif ln == 127: ln = struct.unpack("!Q", rx(8))[0]
                pay = rx(ln)
                if op in (1, 2):
                    m = json.loads(pay.decode("utf-8", errors="replace"))
                    if m.get("id") == 1:
                        return m.get("result", {}).get("result", {}).get("value")

        time.sleep(2)
        b64 = eval_promise(
            "(async () => {"
            "  try {"
            f"   const r = await fetch({json.dumps(target_url)}, {{credentials: 'include'}});"
            "    if (!r.ok) return '';"
            "    const buf = await r.arrayBuffer();"
            "    const bytes = new Uint8Array(buf);"
            "    let bin = '';"
            "    for (let i = 0; i < bytes.length; i += 8192) {"
            "      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 8192));"
            "    }"
            "    return btoa(bin);"
            "  } catch (e) { return ''; }"
            "})()"
        )
        if not b64:
            print(json.dumps({"error": "Failed to fetch full media"}))
            return
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        with open(out_path, "wb") as f:
            f.write(base64.b64decode(b64))
        print(json.dumps({"path": out_path}))
    finally:
        proc.terminate()
        try: proc.wait(timeout=3)
        except Exception: proc.kill()

if __name__ == "__main__":
    main()
`

func CleanupFullMediaCache(maxAge time.Duration) {
	fullDir := filepath.Join(thumbDir(), "full")
	entries, err := os.ReadDir(fullDir)
	if err != nil {
		return
	}
	cutoff := time.Now().Add(-maxAge)
	for _, e := range entries {
		if e.IsDir() {
			continue
		}
		p := filepath.Join(fullDir, e.Name())
		if info, err := e.Info(); err == nil && info.ModTime().Before(cutoff) {
			_ = os.Remove(p)
		}
	}
}

func FetchFullMedia(idOrPath string) map[string]string {
	CleanupFullMediaCache(24 * time.Hour)
	st, err := LoadState()
	if err != nil {
		return map[string]string{"error": err.Error()}
	}
	var match *MediaItem
	for i := range st.Items {
		if st.Items[i].ID == idOrPath || st.Items[i].LocalThumb == idOrPath {
			match = &st.Items[i]
			break
		}
	}
	if match == nil || match.BaseURL == "" {
		return map[string]string{"error": "Item not found"}
	}
	ext := ".jpg"
	suffix := "=w2048-h2048-no"
	if strings.HasPrefix(match.MimeType, "video/") {
		ext = ".mp4"
		suffix = "=dv"
	}
	fullDir := filepath.Join(thumbDir(), "full")
	h := sha1.Sum([]byte(match.ID))
	outPath := filepath.Join(fullDir, hex.EncodeToString(h[:])+ext)
	if info, err := os.Stat(outPath); err == nil && info.Size() > 0 {
		now := time.Now()
		_ = os.Chtimes(outPath, now, now)
		return map[string]string{"path": outPath}
	}
	cfg, err := os.UserConfigDir()
	if err != nil {
		cfg = filepath.Join(os.Getenv("HOME"), ".config")
	}
	profileDir := filepath.Join(cfg, "dankview", "gphotos-browser")
	browser := st.Browser
	if browser == "" {
		browser = DefaultBrowser()
	}
	tmpScript := filepath.Join(os.TempDir(), "duxview_gphotos_fetch.py")
	if err := os.WriteFile(tmpScript, []byte(cdpFetchFullPy), 0o700); err != nil {
		return map[string]string{"error": err.Error()}
	}
	defer os.Remove(tmpScript)

	out, err := exec.Command("python3", tmpScript, profileDir, browser, match.BaseURL+suffix, outPath).Output()
	if err != nil {
		return map[string]string{"error": err.Error()}
	}
	var res map[string]string
	if err := json.Unmarshal(out, &res); err != nil {
		return map[string]string{"error": err.Error()}
	}
	return res
}
