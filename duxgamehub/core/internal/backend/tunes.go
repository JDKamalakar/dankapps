package backend

import (
	"context"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"sync"
	"time"

	"github.com/duxlabs/duxgamehub/core/internal/stores"
	"github.com/duxlabs-dev/dux-go/ipc"
	"github.com/duxlabs-dev/dux-go/ipc/params"
)

var (
	tunesMu       sync.Mutex
	tunesInFlight = map[string]bool{}
	tunesSem      = make(chan struct{}, 1)
)

func (b *Backend) tunesDir() string {
	dir := filepath.Join(b.dirs.Data, "tunes")
	_ = os.MkdirAll(dir, 0o755)
	return dir
}

func (b *Backend) ytCookieArgs() []string {
	raw := b.stores.ReadMetadataKeys().YTCookies
	if raw == "" {
		return nil
	}
	// Accept either a browser name ("chrome", "firefox", "brave") or a path to a Netscape cookies.txt file.
	if info, err := os.Stat(raw); err == nil && !info.IsDir() {
		return []string{"--cookies", raw}
	}
	switch raw {
	case "chrome", "chromium", "firefox", "brave", "edge", "opera", "vivaldi":
		return []string{"--cookies-from-browser", raw}
	}
	return nil
}

// handleGameTune serves a cached per-game soundtrack (UniPlaySong-style) or fetches it via yt-dlp.
func (b *Backend) handleGameTune(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, nil, errors.New("missing parameter id"))
		return
	}
	game, err := b.library.Get(id)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	mp3Path := filepath.Join(b.tunesDir(), id+".mp3")
	if info, statErr := os.Stat(mp3Path); statErr == nil && info.Size() > 1024 {
		respond(w, req, map[string]any{
			"ready": true,
			"path":  "file://" + mp3Path,
		}, nil)
		return
	}
	if !params.BoolOpt(req.Params, "fetch", true) {
		respond(w, req, map[string]any{"ready": false, "fetching": false}, nil)
		return
	}
	ytdlp, err := exec.LookPath("yt-dlp")
	if err != nil {
		respond(w, req, map[string]any{"ready": false, "error": "yt-dlp not installed"}, nil)
		return
	}
	tunesMu.Lock()
	if tunesInFlight[id] {
		tunesMu.Unlock()
		respond(w, req, map[string]any{"ready": false, "fetching": true}, nil)
		return
	}
	tunesInFlight[id] = true
	tunesMu.Unlock()

	go func(name, out string) {
		defer func() {
			tunesMu.Lock()
			delete(tunesInFlight, id)
			tunesMu.Unlock()
		}()
		select {
		case tunesSem <- struct{}{}:
			defer func() { <-tunesSem }()
		default:
			return
		}
		ctx, cancel := context.WithTimeout(context.Background(), 75*time.Second)
		defer cancel()
		jobName := "Fetching Tunes: " + name
		registerJobCancel("tunes", jobName, cancel)
		defer unregisterJobCancel("tunes", jobName)
		b.stores.SetDownload(stores.DownloadProgress{
			Name:  jobName,
			Stage: "download",
			Done:  0,
			Total: 1,
			Kind:  "tunes",
		}, "")
		defer b.stores.SetDownload(stores.DownloadProgress{Name: jobName, Stage: ""}, "")
		outTpl := filepath.Join(b.tunesDir(), id+".%(ext)s")
		args := []string{
			"--no-playlist",
			"--match-filter", "duration < 600",
			"-f", "ba[abr<=96]/ba",
			"-x", "--audio-format", "mp3", "--audio-quality", "5",
			"-o", outTpl,
		}
		args = append(args, b.ytCookieArgs()...)
		args = append(args, "ytsearch1:"+name+" main theme soundtrack")
		cmd := exec.CommandContext(ctx, ytdlp, args...)
		if err := cmd.Run(); err != nil {
			// Remove any aborted .part files so the cache stays clean.
			if parts, _ := filepath.Glob(filepath.Join(b.tunesDir(), id+".*part*")); len(parts) > 0 {
				for _, p := range parts {
					_ = os.Remove(p)
				}
			}
		}
		if info, statErr := os.Stat(out); statErr == nil && info.Size() > 1024 {
			b.publishGames()
		}
	}(game.Name, mp3Path)

	respond(w, req, map[string]any{"ready": false, "fetching": true}, nil)
}
