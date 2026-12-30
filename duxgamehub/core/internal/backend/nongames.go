package backend

import (
	"context"
	"encoding/json"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"sync"

	"github.com/duxlabs/duxgamehub/core/internal/library"
	"github.com/duxlabs-dev/dux-go/ipc"
	"github.com/duxlabs-dev/dux-go/ipc/params"
)

type nonGamesConfig struct {
	AutoHide  *bool    `json:"autoHide,omitempty"`
	Overrides []string `json:"overrides,omitempty"`
	Manual    []string `json:"manual,omitempty"`
}

var (
	nonGameMu     sync.Mutex
	nonGameRe     = regexp.MustCompile(`(?i)(\bUMG\b|\bBlueprints?\b|\bPlugin\b|\bShader\b|\bVFX\b|\bNiagara\b|\bMegascans?\b|\bQuixel\b|\bMetaHuman\b|\bStarter Content\b|\bSample Project\b|\bEditor Utility\b|\bProperty Transfer\b|\bCircular Dependencies\b|\bAsync Loading Screen\b|\bEasyXML|\bEasyJson|\bQuickCommands\b|\bMagic Node\b|\bInteractive Water\b|\bRadial Menu\b|\bWeb\s?Sockets?\s+BP\b|\bFileSDK\b|\bImageResizUEr\b|\bScreenFade\b|\bWindowCapture2D\b|\bGraph (Printer|Formatter)\b|\bCheckAppInstance\b|\bAnti-Cheat Solution\b|\bObjectDeliverer\b|\bFactions Extension\b|\bAttributes Extension\b|\bDirectional & Planet Gravity\b|\bProjectVersionFromGit\b|\bSurface Footstep System\b|\bThumbnail Render Extension\b|\bEasy File Dialog\b|\bEasyBallistics\b|\bTechnocrane Tracker\b|\bSubstance 3D\b|\bTCP Socket\b|\bRuntime (Audio Importer|Files Downloader)\b|\bXsolla Game Commerce\b|\b4K Materials\b|\bSafe Delete\b|\bPlayFab SDK\b|\bUnreal Live Link\b|\bModular Snap System\b|\bProductivity Tools\b|\bHello Mod Kit\b|\bMod Kit\b|\bPrefabricator\b|\bImporter\b|\bExtended Standard Library\b|\bLEVEL DESIGN ASSISTANT\b|\bNew C\+\+ Module\b|\bMegapack\b|\bGoodie Pack\b|\bGoodies Pack\b|\bDigital Goodies\b|\bContent Examples\b|\bTrack Editor\b|\bMars 2030 Editor\b|\bGameGuru\b|\bPaintSchemes\b|\bDedicated Server\b|\bSoundtrack\b|\b\(?OST\)?\b|\bArt\s?book\b|\bModding Tool|\bAuthoring Tool|\bSteamworks\b|\bSDK\b|\bBenchmark\b|\bUnreal Engine\b|\bProton\s+\d|\bLIS Theme\b|\bFreeTestPaintSchemes\b|\bAvatar\s*-|\bKoenigsegg Pack\b|\bTurning Tides\b|\bNaval Strike\b|\bChevrolet Colorado\b|\bRange Rover Sport SVR\b|\bShotgun Pack\b|\bAssault Rifle\b|\bSniper Rifle\b|\bWarfare Gear\b|\bWeapon and Armor\b|\bRecon Hood\b|\bUmbra Visor\b|\bInferno Armor\b|\bCerberus (Network|Arc Projector)\b|\bCollector's Edition Materials\b|\bFirewalker Pack\b|\bGroundside Resistance Pack\b|\bGameAnalytics\b|\bRealtime Mesh\b|\bTeleportation and Portal\b|\bTropical Jungle Pack\b|\bIsometric - Interiors\b)`)
	nonGameIDRe   = regexp.MustCompile(`(?i)(^epic:[A-Za-z0-9]+V\d+$|^epic:ContentExamples|^psn:.*(AVATAR|THEME|XPACK|DLCP|NFS18[A-Z]|NFSKOENIGSEGG))`)
)

func (b *Backend) nonGamesConfigPath() string {
	return filepath.Join(b.dirs.Config, "nongames.json")
}

func (b *Backend) loadNonGamesConfig() (autoHide bool, overrides []string, manual []string) {
	autoHide = true
	data, err := os.ReadFile(b.nonGamesConfigPath())
	if err != nil {
		return autoHide, nil, nil
	}
	var cfg nonGamesConfig
	if json.Unmarshal(data, &cfg) != nil {
		return autoHide, nil, nil
	}
	if cfg.AutoHide != nil {
		autoHide = *cfg.AutoHide
	}
	return autoHide, cfg.Overrides, cfg.Manual
}

func (b *Backend) saveNonGamesConfig(autoHide bool, overrides, manual []string) error {
	_ = os.MkdirAll(b.dirs.Config, 0o700)
	data, err := json.MarshalIndent(nonGamesConfig{
		AutoHide:  &autoHide,
		Overrides: overrides,
		Manual:    manual,
	}, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(b.nonGamesConfigPath(), data, 0o600)
}

func isNonGameTitle(launcher, name string) bool {
	if launcher != "" && nonGameIDRe.MatchString(launcher) {
		return true
	}
	if name == "" {
		return false
	}
	return nonGameRe.MatchString(name)
}

// applyNonGameScan tags non-game entries (skipping user-restored overrides) and returns how many are tagged.
func (b *Backend) applyNonGameScan() (bool, int) {
	nonGameMu.Lock()
	defer nonGameMu.Unlock()

	autoHide, overrides, manual := b.loadNonGamesConfig()
	changed := false
	tagged := 0
	for _, g := range b.library.List() {
		if slices.Contains(manual, g.ID) {
			tagged++
			if !g.NonGame {
				_ = b.library.Update(g.ID, func(x *library.Game) { x.NonGame = true })
				changed = true
			}
			continue
		}
		if !autoHide {
			if g.NonGame {
				_ = b.library.Update(g.ID, func(x *library.Game) { x.NonGame = false })
				changed = true
			}
			continue
		}
		if slices.Contains(overrides, g.ID) {
			if g.NonGame {
				_ = b.library.Update(g.ID, func(x *library.Game) { x.NonGame = false })
				changed = true
			}
			continue
		}
		isNG := isNonGameTitle(g.Launcher, g.Name)
		if isNG {
			tagged++
		}
		if g.NonGame != isNG {
			_ = b.library.Update(g.ID, func(x *library.Game) { x.NonGame = isNG })
			changed = true
		}
	}
	if changed {
		b.publishGames()
	}
	return autoHide, tagged
}

func (b *Backend) handleNonGamesList(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	autoHide, _, _ := b.loadNonGamesConfig()
	var items []map[string]any
	for _, g := range b.library.List() {
		if g.NonGame {
			store, _, _ := strings.Cut(g.Launcher, ":")
			if store == "" {
				store = "manual"
			}
			items = append(items, map[string]any{
				"id":    g.ID,
				"name":  g.Name,
				"store": store,
			})
		}
	}
	slices.SortFunc(items, func(a, b map[string]any) int {
		return strings.Compare(strings.ToLower(a["name"].(string)), strings.ToLower(b["name"].(string)))
	})
	respond(w, req, map[string]any{
		"enabled": autoHide,
		"items":   items,
		"count":   len(items),
	}, nil)
}

func (b *Backend) handleSetAutoHideNonGames(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	enabled := params.BoolOpt(req.Params, "enabled", true)
	_, overrides, manual := b.loadNonGamesConfig()
	err := b.saveNonGamesConfig(enabled, overrides, manual)
	_, tagged := b.applyNonGameScan()
	respond(w, req, map[string]any{"enabled": enabled, "count": tagged}, err)
}

func (b *Backend) handleMarkNonGame(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, nil, nil)
		return
	}
	autoHide, overrides, manual := b.loadNonGamesConfig()
	overrides = slices.DeleteFunc(overrides, func(s string) bool { return s == id })
	if !slices.Contains(manual, id) {
		manual = append(manual, id)
	}
	err := b.saveNonGamesConfig(autoHide, overrides, manual)
	_ = b.library.Update(id, func(x *library.Game) { x.NonGame = true })
	b.publishGames()
	respond(w, req, map[string]any{"ok": true}, err)
}

func (b *Backend) handleUnmarkNonGame(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, nil, nil)
		return
	}
	autoHide, overrides, manual := b.loadNonGamesConfig()
	manual = slices.DeleteFunc(manual, func(s string) bool { return s == id })
	if !slices.Contains(overrides, id) {
		overrides = append(overrides, id)
	}
	err := b.saveNonGamesConfig(autoHide, overrides, manual)
	_ = b.library.Update(id, func(x *library.Game) { x.NonGame = false })
	b.publishGames()
	respond(w, req, map[string]any{"ok": true}, err)
}

func (b *Backend) handleRescanNonGames(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	enabled, tagged := b.applyNonGameScan()
	respond(w, req, map[string]any{"enabled": enabled, "count": tagged}, nil)
}
