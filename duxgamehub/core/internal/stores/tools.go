package stores

import (
	"archive/tar"
	"archive/zip"
	"compress/gzip"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

// Tool versions pinned to match HeroicGamesLauncher/meta/downloadHelperBinaries.ts.
const (
	legendaryVersion = "0.21.1"
	gogdlVersion     = "v1.4.1"
	nileVersion      = "v1.2.0"
	butlerVersion    = "15.32.0"
	optimaVersion    = "v0.4.0"
	battlenetVersion = "v0.2.2"
)

func (m *Manager) ToolPath(name string) string {
	if name == "" {
		return ""
	}
	managed := filepath.Join(m.toolsDir(), name, name)
	if info, err := os.Stat(managed); err == nil && !info.IsDir() {
		return managed
	}
	flat := filepath.Join(m.toolsDir(), name)
	if info, err := os.Stat(flat); err == nil && !info.IsDir() {
		return flat
	}
	if p, err := exec.LookPath(name); err == nil {
		return p
	}
	return ""
}

func (m *Manager) InstallTool(name string) (path string, retErr error) {
	m.mu.Lock()
	if m.toolBusy[name] {
		m.mu.Unlock()
		return "", fmt.Errorf("%s is already being installed", name)
	}
	m.toolBusy[name] = true
	m.mu.Unlock()
	m.setDownload(DownloadProgress{Name: name, Stage: "download", Kind: "tool"}, "")
	defer func() {
		m.mu.Lock()
		delete(m.toolBusy, name)
		m.mu.Unlock()
		if retErr != nil {
			m.setDownload(DownloadProgress{Name: name, Stage: "failed", Error: retErr.Error(), Kind: "tool"}, "")
			go func() {
				time.Sleep(5 * time.Second)
				m.mu.Lock()
				cur, ok := m.toolDownloads[name]
				stillFailed := ok && cur.Stage == "failed"
				m.mu.Unlock()
				if stillFailed {
					m.setDownload(DownloadProgress{Name: name}, "")
				}
			}()
		} else {
			m.setDownload(DownloadProgress{Name: name}, name)
		}
	}()

	arch := runtime.GOARCH
	var url string
	isZip := false
	isTarGz := false
	isTarXz := false
	switch name {
	case "legendary":
		file := "legendary_linux_x64"
		if arch == "arm64" {
			file = "legendary_linux_arm64"
		}
		url = fmt.Sprintf("https://github.com/legendary-gl/legendary/releases/download/%s/%s", legendaryVersion, file)
	case "gogdl":
		file := "gogdl_linux_x86_64"
		if arch == "arm64" {
			file = "gogdl_linux_arm64"
		}
		url = fmt.Sprintf("https://github.com/Heroic-Games-Launcher/heroic-gogdl/releases/download/%s/%s", gogdlVersion, file)
	case "nile":
		file := "nile_linux_x86_64"
		if arch == "arm64" {
			file = "nile_linux_arm64"
		}
		url = fmt.Sprintf("https://github.com/imLinguin/nile/releases/download/%s/%s", nileVersion, file)
	case "butler":
		channel := "linux-amd64"
		if arch == "arm64" {
			channel = "linux-arm64"
		}
		url = fmt.Sprintf("https://broth.itch.zone/butler/%s/%s/archive/default", channel, butlerVersion)
		isZip = true
	case "optima-cli":
		if arch == "arm64" {
			return "", errors.New("optima-cli prebuilt binary is only published for x86_64")
		}
		url = fmt.Sprintf("https://github.com/Starkka15/Optima/releases/download/%s/optima-cli-linux-x86_64", optimaVersion)
	case "bnet-client":
		if arch == "arm64" {
			return "", errors.New("bnet-client prebuilt binary is only published for x86_64")
		}
		ver := strings.TrimPrefix(battlenetVersion, "v")
		url = fmt.Sprintf("https://github.com/muleyo/battlenet-linux/releases/download/%s/battlenet-linux-%s-x86_64-linux.tar.gz", battlenetVersion, ver)
		isTarGz = true
	default:
		return "", errors.New("unknown tool: " + name)
	}

	destDir := filepath.Join(m.toolsDir(), name)
	if err := os.MkdirAll(destDir, 0o755); err != nil {
		return "", err
	}
	client := &http.Client{Timeout: 5 * time.Minute}
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("User-Agent", "DuxGameHub/1.0")
	resp, err := client.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return "", fmt.Errorf("download %s failed: HTTP %d", name, resp.StatusCode)
	}

	total := resp.ContentLength
	m.setDownload(DownloadProgress{Name: name, Stage: "download", Total: total, Kind: "tool"}, "")
	pr := &progressReader{
		r:     resp.Body,
		total: total,
		onStep: func(done, speed int64) {
			m.setDownload(DownloadProgress{Name: name, Stage: "download", Done: done, Total: total, Speed: speed, Kind: "tool"}, "")
		},
	}

	if isTarXz {
		tmpTar := filepath.Join(destDir, name+".tar.xz")
		tf, err := os.Create(tmpTar)
		if err != nil {
			return "", err
		}
		if _, err := io.Copy(tf, pr); err != nil {
			tf.Close()
			_ = os.Remove(tmpTar)
			return "", err
		}
		tf.Close()
		defer os.Remove(tmpTar)

		m.setDownload(DownloadProgress{Name: name, Stage: "unpack", Done: total, Total: total, Kind: "tool"}, "")
		cmd := exec.Command("tar", "-xJf", tmpTar, "-C", destDir, "--strip-components=1")
		if out, err := cmd.CombinedOutput(); err != nil {
			return "", fmt.Errorf("extract %s failed: %s", name, strings.TrimSpace(string(out)))
		}
		outPath := filepath.Join(destDir, name)
		if _, err := os.Stat(outPath); err != nil {
			return "", fmt.Errorf("%s binary missing after archive extraction", name)
		}
		_ = os.Chmod(outPath, 0o755)
		if svc := filepath.Join(destDir, "xodus-service"); svc != "" {
			_ = os.Chmod(svc, 0o755)
		}
		return outPath, nil
	}

	if isTarGz {
		tmpTar := filepath.Join(destDir, name+".tar.gz")
		tf, err := os.Create(tmpTar)
		if err != nil {
			return "", err
		}
		if _, err := io.Copy(tf, pr); err != nil {
			tf.Close()
			_ = os.Remove(tmpTar)
			return "", err
		}
		tf.Close()
		defer os.Remove(tmpTar)

		m.setDownload(DownloadProgress{Name: name, Stage: "unpack", Done: total, Total: total, Kind: "tool"}, "")
		if err := extractTarGzBin(tmpTar, destDir); err != nil {
			return "", err
		}
		outPath := filepath.Join(destDir, name)
		if _, err := os.Stat(outPath); err != nil {
			return "", fmt.Errorf("%s binary missing after archive extraction", name)
		}
		return outPath, nil
	}

	if !isZip {
		outPath := filepath.Join(destDir, name)
		tmp := outPath + ".tmp"
		f, err := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o755)
		if err != nil {
			return "", err
		}
		if _, err := io.Copy(f, pr); err != nil {
			f.Close()
			_ = os.Remove(tmp)
			return "", err
		}
		f.Close()
		if err := os.Rename(tmp, outPath); err != nil {
			return "", err
		}
		return outPath, nil
	}

	tmpZip := filepath.Join(destDir, name+".zip")
	zf, err := os.Create(tmpZip)
	if err != nil {
		return "", err
	}
	if _, err := io.Copy(zf, pr); err != nil {
		zf.Close()
		_ = os.Remove(tmpZip)
		return "", err
	}
	zf.Close()
	defer os.Remove(tmpZip)

	m.setDownload(DownloadProgress{Name: name, Stage: "unpack", Done: total, Total: total, Kind: "tool"}, "")
	if err := extractZipSafe(tmpZip, destDir); err != nil {
		return "", err
	}
	outPath := filepath.Join(destDir, name)
	if _, err := os.Stat(outPath); err != nil {
		return "", fmt.Errorf("%s binary missing after archive extraction", name)
	}
	entries, _ := os.ReadDir(destDir)
	for _, e := range entries {
		if strings.HasPrefix(e.Name(), name) || strings.Contains(e.Name(), "7z") {
			_ = os.Chmod(filepath.Join(destDir, e.Name()), 0o755)
		}
	}
	return outPath, nil
}

func extractTarGzBin(tarPath, destDir string) error {
	f, err := os.Open(tarPath)
	if err != nil {
		return err
	}
	defer f.Close()
	gz, err := gzip.NewReader(f)
	if err != nil {
		return err
	}
	defer gz.Close()
	tr := tar.NewReader(gz)
	found := 0
	for {
		hdr, err := tr.Next()
		if err == io.EOF {
			break
		}
		if err != nil {
			return err
		}
		if hdr.Typeflag != tar.TypeReg {
			continue
		}
		clean := filepath.ToSlash(filepath.Clean(hdr.Name))
		if !strings.Contains(clean, "/bin/") && !strings.HasPrefix(clean, "bin/") {
			continue
		}
		base := filepath.Base(clean)
		if base == "." || base == "/" || base == "" {
			continue
		}
		target := filepath.Join(destDir, base)
		out, err := os.OpenFile(target, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o755)
		if err != nil {
			return err
		}
		_, copyErr := io.Copy(out, tr)
		out.Close()
		if copyErr != nil {
			return copyErr
		}
		found++
	}
	if found == 0 {
		return errors.New("no binaries found in tar.gz archive")
	}
	return nil
}

func extractZipSafe(zipPath, destDir string) error {
	r, err := zip.OpenReader(zipPath)
	if err != nil {
		return err
	}
	defer r.Close()
	cleanDest := filepath.Clean(destDir) + string(os.PathSeparator)
	for _, f := range r.File {
		target := filepath.Join(destDir, f.Name)
		if !strings.HasPrefix(filepath.Clean(target)+string(os.PathSeparator), cleanDest) && filepath.Clean(target) != filepath.Clean(destDir) {
			return fmt.Errorf("unsafe zip entry: %s", f.Name)
		}
		if f.FileInfo().IsDir() {
			if err := os.MkdirAll(target, 0o755); err != nil {
				return err
			}
			continue
		}
		if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
			return err
		}
		rc, err := f.Open()
		if err != nil {
			return err
		}
		out, err := os.OpenFile(target, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, f.Mode())
		if err != nil {
			rc.Close()
			return err
		}
		_, copyErr := io.Copy(out, rc)
		out.Close()
		rc.Close()
		if copyErr != nil {
			return copyErr
		}
	}
	return nil
}

type progressReader struct {
	r      io.Reader
	total  int64
	done   int64
	lastAt time.Time
	lastB  int64
	onStep func(done, speed int64)
}

func (p *progressReader) Read(buf []byte) (int, error) {
	if p.lastAt.IsZero() {
		p.lastAt = time.Now()
	}
	n, err := p.r.Read(buf)
	if n > 0 {
		p.done += int64(n)
		now := time.Now()
		dt := now.Sub(p.lastAt)
		if dt >= 150*time.Millisecond || err == io.EOF {
			speed := int64(0)
			if dt > 0 {
				speed = int64(float64(p.done-p.lastB) / dt.Seconds())
			}
			p.lastAt = now
			p.lastB = p.done
			if p.onStep != nil {
				p.onStep(p.done, speed)
			}
		}
	}
	return n, err
}
