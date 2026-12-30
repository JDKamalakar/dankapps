package backend

import (
	"context"
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/duxlabs/duxgamehub/core/internal/library"
	"github.com/duxlabs/duxgamehub/core/internal/stores"
	"github.com/duxlabs-dev/dux-go/ipc"
	"github.com/duxlabs-dev/dux-go/ipc/params"
)

func (b *Backend) handleStoresList(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	w.Respond(req.ID, map[string]any{"stores": b.stores.List()})
}

func (b *Backend) handleStoresInstallTool(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	tool := params.StringOpt(req.Params, "tool", "")
	if tool == "" {
		respond(w, req, nil, errors.New("missing parameter tool"))
		return
	}
	path, err := b.stores.InstallTool(tool)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	respond(w, req, map[string]any{"path": path, "stores": b.stores.List()}, nil)
}

func (b *Backend) handleStoresOpenTool(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	tool := params.StringOpt(req.Params, "tool", "")
	if tool == "" {
		respond(w, req, nil, errors.New("missing parameter tool"))
		return
	}
	bin := b.stores.ToolPath(tool)
	if bin == "" && tool == "bnet-client-gui" {
		if cli := b.stores.ToolPath("bnet-client"); cli != "" {
			cand := filepath.Join(filepath.Dir(cli), "bnet-client-gui")
			if info, err := os.Stat(cand); err == nil && !info.IsDir() {
				bin = cand
			}
		}
	}
	if bin == "" {
		respond(w, req, nil, errors.New(tool+" is not installed"))
		return
	}
	cmd := exec.Command(bin)
	cmd.Dir = filepath.Dir(bin)
	if err := cmd.Start(); err != nil {
		respond(w, req, nil, err)
		return
	}
	go func() { _ = cmd.Wait() }()
	respond(w, req, map[string]any{"ok": true}, nil)
}

func (b *Backend) handleStoresBeginAuth(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	storeID := params.StringOpt(req.Params, "store", "")
	res, err := b.stores.BeginAuth(storeID)
	respond(w, req, res, err)
}

func (b *Backend) handleStoresLogin(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	storeID := params.StringOpt(req.Params, "store", "")
	input := params.StringOpt(req.Params, "input", "")
	extra := map[string]any{}
	if raw, ok := req.Params["extra"].(map[string]any); ok {
		extra = raw
	}
	err := b.stores.Login(storeID, input, extra)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	// Automatically sync games immediately after signing in.
	added, updated := 0, 0
	syncErr := ""
	games, serr := b.stores.Sync(storeID)
	if serr != nil {
		syncErr = serr.Error()
	} else {
		added, updated = b.applySyncedGames(map[string][]stores.StoreGame{storeID: games})
	}
	resp := map[string]any{
		"stores":  b.stores.List(),
		"added":   added,
		"updated": updated,
	}
	if syncErr != "" {
		resp["syncError"] = syncErr
	}
	respond(w, req, resp, nil)
}

func (b *Backend) handleStoresLogout(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	storeID := params.StringOpt(req.Params, "store", "")
	err := b.stores.Logout(storeID)
	respond(w, req, map[string]any{"stores": b.stores.List()}, err)
}

func (b *Backend) handleStoresSync(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	storeID := params.StringOpt(req.Params, "store", "")
	added := 0
	updated := 0
	syncErrors := map[string]string{}

	var syncMap map[string][]stores.StoreGame
	if storeID == "" || storeID == "all" {
		syncMap, syncErrors = b.stores.SyncAll()
	} else if storeID == stores.StoreSteam {
		apiKey := params.StringOpt(req.Params, "steamApiKey", "")
		steamID := params.StringOpt(req.Params, "steamId64", "")
		games, err := b.stores.SyncSteam(apiKey, steamID)
		if err != nil {
			respond(w, req, nil, err)
			return
		}
		syncMap = map[string][]stores.StoreGame{storeID: games}
	} else {
		games, err := b.stores.Sync(storeID)
		if err != nil {
			respond(w, req, nil, err)
			return
		}
		syncMap = map[string][]stores.StoreGame{storeID: games}
	}

	added, updated = b.applySyncedGames(syncMap)
	respond(w, req, map[string]any{
		"added":   added,
		"updated": updated,
		"errors":  syncErrors,
		"stores":  b.stores.List(),
	}, nil)
}

func (b *Backend) applySyncedGames(syncMap map[string][]stores.StoreGame) (added int, updated int) {
	existing := b.library.List()
	byLauncher := make(map[string]library.Game, len(existing))
	byName := make(map[string]library.Game, len(existing))
	for _, g := range existing {
		if g.Launcher != "" {
			byLauncher[g.Launcher] = g
		}
		byName[strings.ToLower(strings.TrimSpace(g.Name))] = g
	}

	for _, games := range syncMap {
		for _, sg := range games {
			if sg.Name == "" || sg.ID == "" {
				continue
			}
			key := sg.Store + ":" + sg.ID
			if cur, ok := byLauncher[key]; ok {
				needUpdate := (sg.Installed && sg.Exec != "" && cur.Exec == "") ||
					sg.Playtime > cur.Playtime || sg.LastPlayed > cur.LastPlayed ||
					(sg.SizeBytes > 0 && cur.SizeBytes == 0) ||
					(sg.RequiredSize > 0 && cur.RequiredSize == 0) ||
					(sg.Developer != "" && cur.Developer == "") ||
					(sg.ReleaseDate != "" && cur.ReleaseDate == "") ||
					(sg.Description != "" && cur.Description == "")
				if needUpdate {
					_ = b.library.Update(cur.ID, func(g *library.Game) {
						if sg.Installed && sg.Exec != "" && g.Exec == "" {
							g.Exec = sg.Exec
							g.Dir = sg.Dir
						}
						if sg.Playtime > g.Playtime {
							g.Playtime = sg.Playtime
						}
						if sg.LastPlayed > g.LastPlayed {
							g.LastPlayed = sg.LastPlayed
						}
						if sg.SizeBytes > 0 && g.SizeBytes == 0 {
							g.SizeBytes = sg.SizeBytes
						}
						if sg.RequiredSize > 0 && g.RequiredSize == 0 {
							g.RequiredSize = sg.RequiredSize
						}
						if sg.Developer != "" && g.Developer == "" {
							g.Developer = sg.Developer
						}
						if sg.Publisher != "" && g.Publisher == "" {
							g.Publisher = sg.Publisher
						}
						if sg.ReleaseDate != "" && g.ReleaseDate == "" {
							g.ReleaseDate = sg.ReleaseDate
						}
						if sg.Description != "" && g.Description == "" {
							g.Description = sg.Description
						}
						if len(sg.Genres) > 0 && len(g.Genres) == 0 {
							g.Genres = sg.Genres
						}
					})
					updated++
				}
				continue
			}
			nameKey := strings.ToLower(strings.TrimSpace(sg.Name))
			if cur, ok := byName[nameKey]; ok {
				if cur.Launcher == "" {
					_ = b.library.Update(cur.ID, func(g *library.Game) {
						g.Launcher = key
						if sg.Playtime > g.Playtime {
							g.Playtime = sg.Playtime
						}
						if sg.LastPlayed > g.LastPlayed {
							g.LastPlayed = sg.LastPlayed
						}
					})
					byLauncher[key] = cur
					updated++
				}
				continue
			}
			game := library.Game{
				Name:         sg.Name,
				Platform:     sg.Platform,
				Launcher:     key,
				Playtime:     sg.Playtime,
				LastPlayed:   sg.LastPlayed,
				Developer:    sg.Developer,
				Publisher:    sg.Publisher,
				ReleaseDate:  sg.ReleaseDate,
				Description:  sg.Description,
				Genres:       sg.Genres,
				SizeBytes:    sg.SizeBytes,
				RequiredSize: sg.RequiredSize,
			}
			if sg.Installed && sg.Exec != "" {
				game.Exec = sg.Exec
				game.Dir = sg.Dir
			}
			if saved, err := b.library.Save(game); err == nil {
				for kind, src := range sg.LocalArt {
					if data, rerr := os.ReadFile(src); rerr == nil && len(data) > 0 {
						ext := filepath.Ext(src)
						if ext == "" {
							ext = ".jpg"
						}
						_ = b.library.SetArt(saved.ID, kind, ext, data)
					}
				}
				byLauncher[key] = saved
				byName[nameKey] = saved
				added++
			}
		}
	}

	if added > 0 || updated > 0 {
		b.publishGames()
	}
	// Enrich any synced games (Steam and non-Steam) missing metadata, sizes, or artwork in the background.
	if ids := b.gamesNeedingEnrich(); len(ids) > 0 {
		go b.enrichGames(ids)
	}
	return added, updated
}

func (b *Backend) gamesNeedingEnrich() []string {
	var ids []string
	for _, g := range b.library.List() {
		if g.NonGame {
			continue
		}
		missingMeta := g.Description == "" || g.Developer == "" || g.ReleaseDate == "" || len(g.Languages) == 0 || g.AchievementsTotal == 0 || g.AgeRating == ""
		missingHLTB := g.HLTBMain == 0 && g.HLTBExtra == 0 && g.HLTBComplete == 0
		missingArt := g.Art["grid"] == "" || g.Art["hero"] == ""
		missingSize := (g.Dir != "" && g.SizeBytes == 0) || (g.Dir == "" && g.RequiredSize == 0)
		if missingMeta || missingHLTB || missingArt || missingSize {
			ids = append(ids, g.ID)
		}
	}
	return ids
}

func (b *Backend) enrichOneGame(gameID string) bool {
	return b.enrichOneGameOpt(gameID, false)
}

func (b *Backend) enrichOneGameOpt(gameID string, force bool) bool {
	game, err := b.library.Get(gameID)
	if err != nil {
		return false
	}
	changed := false

	// 1. Compute on-disk size for installed games if missing (including Steam appmanifest SizeOnDisk).
	if game.SizeBytes == 0 {
		var sz int64
		if strings.HasPrefix(game.Launcher, "steam:") {
			sz = stores.SteamAppSizeOnDisk(strings.TrimPrefix(game.Launcher, "steam:"))
		} else if game.Dir != "" {
			sz = stores.DirSize(game.Dir)
		}
		if sz > 0 {
			_ = b.library.Update(gameID, func(g *library.Game) {
				if g.SizeBytes == 0 {
					g.SizeBytes = sz
					changed = true
				}
			})
		}
	}

	// 1b. Query exact download size from bnet-client --dry-run for Battle.net games.
	if strings.HasPrefix(game.Launcher, "battlenet:") && game.RequiredSize == 0 {
		product := strings.TrimPrefix(game.Launcher, "battlenet:")
		if sz := b.stores.BnetDryRunSize(product); sz > 0 {
			_ = b.library.Update(gameID, func(g *library.Game) {
				if g.RequiredSize == 0 {
					g.RequiredSize = sz
					changed = true
				}
			})
		}
	}

	// 1c. Sync real achievements/trophies (PlayniteAchievements-style: Steam, GOG, PSN).
	if force || (!game.AchievementsChecked && (game.AchievementsTotal == 0 || game.AchievementsUnlocked == 0)) {
		if st, ok := b.stores.FetchAchievements(game.Launcher, game.Name); ok {
			_ = b.library.Update(gameID, func(g *library.Game) {
				if st.NoAch {
					g.AchievementsChecked = true
					changed = true
					return
				}
				if st.Total > 0 && (g.AchievementsTotal != st.Total || g.AchievementsUnlocked != st.Unlocked) {
					g.AchievementsTotal = st.Total
					g.AchievementsUnlocked = st.Unlocked
					changed = true
				}
			})
		}
	}

	// 2. Shared metadata lookup for ALL stores (Steam, GOG, Epic, Amazon, Ubisoft, EA, Battle.net, Xbox, etc.).
	matchedSteamID := ""
	headerFallback := ""
	if force || game.Description == "" || game.Developer == "" || game.ReleaseDate == "" || game.RequiredSize == 0 || len(game.Languages) == 0 || game.AchievementsTotal == 0 || game.AgeRating == "" || game.Rating == 0 {
		if details, steamID, err := stores.FetchGameMetadata(game.Launcher, game.Name); err == nil {
			matchedSteamID = steamID
			headerFallback = details.HeaderImage
			_ = b.library.Update(gameID, func(g *library.Game) {
				if details.Description != "" && g.Description == "" {
					g.Description = details.Description
					changed = true
				}
				if details.Developer != "" && g.Developer == "" {
					g.Developer = details.Developer
					changed = true
				}
				if details.Publisher != "" && g.Publisher == "" {
					g.Publisher = details.Publisher
					changed = true
				}
				if details.ReleaseDate != "" && g.ReleaseDate == "" {
					g.ReleaseDate = details.ReleaseDate
					changed = true
				}
				if len(details.Genres) > 0 && len(g.Genres) == 0 {
					g.Genres = details.Genres
					changed = true
				}
				if details.RequiredSize > 0 && g.RequiredSize == 0 {
					g.RequiredSize = details.RequiredSize
					changed = true
				}
				if details.Rating > 0 && g.Rating == 0 {
					g.Rating = details.Rating
					changed = true
				}
				if details.AgeRating != "" && g.AgeRating == "" {
					g.AgeRating = details.AgeRating
					changed = true
				}
				if len(details.Languages) > 0 && len(g.Languages) == 0 {
					g.Languages = details.Languages
					changed = true
				}
				if details.AchievementsTotal > 0 && g.AchievementsTotal == 0 {
					g.AchievementsTotal = details.AchievementsTotal
					changed = true
				}
			})
		}
	}

	// 2b. Best-effort HowLongToBeat completion times when missing.
	if game.HLTBMain == 0 && game.HLTBExtra == 0 && game.HLTBComplete == 0 {
		if ht, err := stores.FetchHLTB(game.Name); err == nil {
			_ = b.library.Update(gameID, func(g *library.Game) {
				if g.HLTBMain == 0 && ht.Main > 0 {
					g.HLTBMain = ht.Main
					changed = true
				}
				if g.HLTBExtra == 0 && ht.Extra > 0 {
					g.HLTBExtra = ht.Extra
					changed = true
				}
				if g.HLTBComplete == 0 && ht.Complete > 0 {
					g.HLTBComplete = ht.Complete
					changed = true
				}
			})
		}
	}

	// 3. Artwork fallback for Steam (or matched Steam appID if art is missing).
	artAppID := matchedSteamID
	if artAppID == "" && strings.HasPrefix(game.Launcher, "steam:") {
		artAppID = strings.TrimPrefix(game.Launcher, "steam:")
	}
	if artAppID != "" {
		for _, kind := range []string{"grid", "hero", "logo"} {
			cur, err := b.library.Get(gameID)
			if err != nil || cur.Art[kind] != "" {
				continue
			}
			if data, ext, found := stores.DownloadSteamArt(artAppID, kind, headerFallback); found {
				if err := b.library.SetArt(gameID, kind, ext, data); err == nil {
					changed = true
				}
			}
		}
	}
	return changed
}

var (
	enrichMu        sync.Mutex
	enrichRunning   bool
	enrichAttempted = map[string]time.Time{}
)

func (b *Backend) enrichGames(gameIDs []string) {
	b.enrichGamesKind(gameIDs, false, "")
}

func (b *Backend) enrichGamesOpt(gameIDs []string, allowConcurrent bool) {
	b.enrichGamesKind(gameIDs, allowConcurrent, "")
}

func (b *Backend) enrichGamesKind(gameIDs []string, allowConcurrent bool, onlyKind string) {
	if !allowConcurrent {
		enrichMu.Lock()
		if enrichRunning {
			enrichMu.Unlock()
			return
		}
		enrichRunning = true
		enrichMu.Unlock()
		defer func() {
			enrichMu.Lock()
			enrichRunning = false
			enrichMu.Unlock()
		}()
	}

	total := int64(len(gameIDs))
	if total == 0 {
		return
	}

	runPhase := func(label string, kind string, ids []string, workers int, fn func(gid string) bool) {
		if onlyKind != "" && onlyKind != kind {
			return
		}
		total := int64(len(ids))
		if total == 0 {
			return
		}
		ctx, cancel := context.WithCancel(b.ctx)
		registerJobCancel(kind, label, cancel)
		defer unregisterJobCancel(kind, label)
		defer cancel()

		var doneCount int64
		var anyChanged bool
		var mu sync.Mutex
		lastPublish := time.Now()
		lastDl := time.Time{}

		b.stores.SetDownload(stores.DownloadProgress{
			Name:  label,
			Stage: "download",
			Done:  0,
			Total: total,
			Kind:  kind,
		}, "")

		sem := make(chan struct{}, workers)
		var wg sync.WaitGroup
		for _, id := range ids {
			if ctx.Err() != nil {
				break
			}
			wg.Add(1)
			select {
			case sem <- struct{}{}:
			case <-ctx.Done():
				wg.Done()
				break
			}
			go func(gid string) {
				defer wg.Done()
				defer func() { <-sem }()
				if ctx.Err() != nil {
					return
				}
				changed := fn(gid)
				if ctx.Err() != nil {
					return
				}
				mu.Lock()
				doneCount++
				cur := doneCount
				if changed {
					anyChanged = true
				}
				shouldPub := changed && time.Since(lastPublish) >= 3*time.Second
				if shouldPub {
					lastPublish = time.Now()
				}
				shouldDl := time.Since(lastDl) >= 600*time.Millisecond || cur == total
				if shouldDl {
					lastDl = time.Now()
				}
				mu.Unlock()
				if shouldDl {
					b.stores.SetDownload(stores.DownloadProgress{
						Name:  label,
						Stage: "download",
						Done:  cur,
						Total: total,
						Kind:  kind,
					}, "")
				}
				if shouldPub {
					b.publishGames()
				}
			}(id)
		}
		wg.Wait()
		b.stores.SetDownload(stores.DownloadProgress{Name: label, Stage: ""}, "")
		if anyChanged {
			b.publishGames()
		}
	}

	// Filter per-category queues so games that already have a given field are skipped.
	var sizeIDs, metaIDs, achIDs, hltbIDs, ratingIDs []string
	keys := b.stores.ReadMetadataKeys()
	fallbackOn := keys.FallbackEnabled()
	hasIGDB := fallbackOn && strings.TrimSpace(keys.IGDBClientID) != "" && strings.TrimSpace(keys.IGDBClientSecret) != ""
	hasRAWG := fallbackOn && strings.TrimSpace(keys.RAWGAPIKey) != ""
	hasHLTB := strings.TrimSpace(keys.HLTBCookie) != ""
	for _, gid := range gameIDs {
		g, err := b.library.Get(gid)
		if err != nil || (!allowConcurrent && g.NonGame) {
			continue
		}
		if (g.SizeBytes == 0 && (g.Dir != "" || strings.HasPrefix(g.Launcher, "steam:"))) || (strings.HasPrefix(g.Launcher, "battlenet:") && g.RequiredSize == 0) {
			sizeIDs = append(sizeIDs, gid)
		}
		if g.Description == "" || g.Developer == "" || g.ReleaseDate == "" || len(g.Genres) == 0 || len(g.Languages) == 0 {
			metaIDs = append(metaIDs, gid)
		}
		// Skip games already confirmed to have zero achievements.
		// On auto/manual bulk fetch, check unlocked counts for installed games (incl. Steam games whose dir is null).
		if !g.AchievementsChecked {
			isAchStore := strings.HasPrefix(g.Launcher, "steam:") || strings.HasPrefix(g.Launcher, "gog:") || strings.HasPrefix(g.Launcher, "psn:") || strings.HasPrefix(g.Launcher, "epic:") || strings.HasPrefix(g.Launcher, "ea:")
			steamInstalled := strings.HasPrefix(g.Launcher, "steam:") && stores.SteamAppInstalled(strings.TrimPrefix(g.Launcher, "steam:"))
			needUnlocked := allowConcurrent || g.Dir != "" || steamInstalled
			if g.AchievementsTotal == 0 || (isAchStore && needUnlocked && g.AchievementsUnlocked == 0) {
				achIDs = append(achIDs, gid)
			}
		}
		if hasHLTB && g.HLTBMain == 0 && g.HLTBExtra == 0 && g.HLTBComplete == 0 {
			hltbIDs = append(hltbIDs, gid)
		}
		if (hasIGDB || hasRAWG) && (g.Rating == 0 || g.AgeRating == "" || g.Developer == "" || g.Publisher == "" || len(g.Languages) == 0) {
			ratingIDs = append(ratingIDs, gid)
		}
	}

	// Run all independent fetch queues concurrently so 4-5 live progress bars appear at once.
	var allWG sync.WaitGroup
	launch := func(fn func()) {
		allWG.Add(1)
		go func() {
			defer allWG.Done()
			fn()
		}()
	}

	launch(func() {
		runPhase("Fetching Sizes", "sizes", sizeIDs, 4, func(gid string) bool {
			g, err := b.library.Get(gid)
			if err != nil {
				return false
			}
			changed := false
			if g.SizeBytes == 0 {
				var sz int64
				if strings.HasPrefix(g.Launcher, "steam:") {
					sz = stores.SteamAppSizeOnDisk(strings.TrimPrefix(g.Launcher, "steam:"))
				} else if g.Dir != "" {
					sz = stores.DirSize(g.Dir)
				}
				if sz > 0 {
					_ = b.library.Update(gid, func(x *library.Game) {
						if x.SizeBytes == 0 { x.SizeBytes = sz; changed = true }
					})
				}
			}
			if strings.HasPrefix(g.Launcher, "battlenet:") && g.RequiredSize == 0 {
				product := strings.TrimPrefix(g.Launcher, "battlenet:")
				if sz := b.stores.BnetDryRunSize(product); sz > 0 {
					_ = b.library.Update(gid, func(x *library.Game) {
						if x.RequiredSize == 0 { x.RequiredSize = sz; changed = true }
					})
				}
			}
			return changed
		})
	})

	launch(func() {
		runPhase("Fetching Descriptions", "metadata", metaIDs, 4, func(gid string) bool {
			return b.enrichOneGame(gid)
		})
	})

	launch(func() {
		runPhase("Fetching Achievements", "achievements", achIDs, 3, func(gid string) bool {
			g, err := b.library.Get(gid)
			if err != nil {
				return false
			}
			st, ok := b.stores.FetchAchievements(g.Launcher, g.Name)
			if !ok {
				return false
			}
			changed := false
			_ = b.library.Update(gid, func(x *library.Game) {
				if st.NoAch {
					x.AchievementsChecked = true
					changed = true
					return
				}
				if st.Total > 0 {
					if x.AchievementsTotal != st.Total || x.AchievementsUnlocked != st.Unlocked {
						x.AchievementsTotal = st.Total
						x.AchievementsUnlocked = st.Unlocked
						changed = true
					}
					if x.AchievementsUnlocked > 0 || (!strings.HasPrefix(x.Launcher, "steam:") && !strings.HasPrefix(x.Launcher, "gog:") && !strings.HasPrefix(x.Launcher, "psn:") && !strings.HasPrefix(x.Launcher, "ea:")) {
						x.AchievementsChecked = true
					}
				}
			})
			return changed
		})
	})

	launch(func() {
		// HLTB strictly uses HowLongToBeat only — never falls back to IGDB or any other service.
		runPhase("Fetching HowLongToBeat", "hltb", hltbIDs, 3, func(gid string) bool {
			g, err := b.library.Get(gid)
			if err != nil || g.HLTBMain > 0 || g.HLTBExtra > 0 || g.HLTBComplete > 0 {
				return false
			}
			ht, err := stores.FetchHLTBWithCookie(g.Name, keys.HLTBCookie)
			if err != nil {
				return false
			}
			changed := false
			_ = b.library.Update(gid, func(x *library.Game) {
				if x.HLTBMain == 0 && ht.Main > 0 { x.HLTBMain = ht.Main; changed = true }
				if x.HLTBExtra == 0 && ht.Extra > 0 { x.HLTBExtra = ht.Extra; changed = true }
				if x.HLTBComplete == 0 && ht.Complete > 0 { x.HLTBComplete = ht.Complete; changed = true }
			})
			return changed
		})
	})

	launch(func() {
		runPhase("Fetching Ratings", "ratings", ratingIDs, 3, func(gid string) bool {
			g, err := b.library.Get(gid)
			if err != nil {
				return false
			}
			changed := false
			if hasIGDB {
				if ig, err := b.stores.FetchIGDB(g.Name); err == nil {
					_ = b.library.Update(gid, func(x *library.Game) {
						if x.Rating == 0 && ig.Rating > 0 { x.Rating = ig.Rating; changed = true }
						if x.AgeRating == "" && ig.AgeRating != "" { x.AgeRating = ig.AgeRating; changed = true }
						if x.Description == "" && ig.Description != "" { x.Description = ig.Description; changed = true }
						if x.Developer == "" && ig.Developer != "" { x.Developer = ig.Developer; changed = true }
						if x.Publisher == "" && ig.Publisher != "" { x.Publisher = ig.Publisher; changed = true }
						if len(x.Languages) == 0 && len(ig.Languages) > 0 { x.Languages = ig.Languages; changed = true }
						if x.ReleaseDate == "" && ig.ReleaseDate != "" { x.ReleaseDate = ig.ReleaseDate; changed = true }
						if len(x.Genres) == 0 && len(ig.Genres) > 0 { x.Genres = ig.Genres; changed = true }
					})
				}
			}
			if hasRAWG {
				if rw, err := b.stores.FetchRAWG(g.Name); err == nil {
					_ = b.library.Update(gid, func(x *library.Game) {
						if x.Rating == 0 && rw.Rating > 0 { x.Rating = rw.Rating; changed = true }
						if x.AgeRating == "" && rw.AgeRating != "" { x.AgeRating = rw.AgeRating; changed = true }
						if x.ReleaseDate == "" && rw.ReleaseDate != "" { x.ReleaseDate = rw.ReleaseDate; changed = true }
						if len(x.Genres) == 0 && len(rw.Genres) > 0 { x.Genres = rw.Genres; changed = true }
					})
				}
			}
			return changed
		})
	})

	// Queue bulk background soundtrack fetching (UniPlaySong-style) when yt-dlp is installed.
	if ytdlp, lookErr := exec.LookPath("yt-dlp"); lookErr == nil && ytdlp != "" {
		tunesDir := b.tunesDir()
		var tuneIDs []string
		for _, gid := range gameIDs {
			if g, err := b.library.Get(gid); err != nil || (!allowConcurrent && g.NonGame) {
				continue
			}
			mp3 := filepath.Join(tunesDir, gid+".mp3")
			if info, err := os.Stat(mp3); err != nil || info.Size() <= 1024 {
				tuneIDs = append(tuneIDs, gid)
			}
		}
		if len(tuneIDs) > 0 {
			launch(func() {
				runPhase("Fetching Tunes", "tunes", tuneIDs, 1, func(gid string) bool {
					g, err := b.library.Get(gid)
					if err != nil {
						return false
					}
					outTpl := filepath.Join(tunesDir, gid+".%(ext)s")
					ctx, cancel := context.WithTimeout(b.ctx, 75*time.Second)
					defer cancel()
					args := []string{
						"--no-playlist",
						"--match-filter", "duration < 600",
						"-f", "ba[abr<=96]/ba",
						"-x", "--audio-format", "mp3", "--audio-quality", "5",
						"-o", outTpl,
					}
					args = append(args, b.ytCookieArgs()...)
					args = append(args, "ytsearch1:"+g.Name+" main theme soundtrack")
					cmd := exec.CommandContext(ctx, ytdlp, args...)
					if err := cmd.Run(); err != nil {
						if parts, _ := filepath.Glob(filepath.Join(tunesDir, gid+".*part*")); len(parts) > 0 {
							for _, p := range parts {
								_ = os.Remove(p)
							}
						}
						return false
					}
					return true
				})
			})
		}
	}

	allWG.Wait()
}

var (
	jobCancelMu sync.Mutex
	jobCancels  = map[string]context.CancelFunc{}
)

func registerJobCancel(kind, name string, cancel context.CancelFunc) {
	jobCancelMu.Lock()
	jobCancels[kind+":"+name] = cancel
	jobCancelMu.Unlock()
}

func unregisterJobCancel(kind, name string) {
	jobCancelMu.Lock()
	delete(jobCancels, kind+":"+name)
	jobCancelMu.Unlock()
}

func (b *Backend) handleCancelJob(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	kind := params.StringOpt(req.Params, "kind", "")
	name := params.StringOpt(req.Params, "name", "")
	jobCancelMu.Lock()
	cancel, ok := jobCancels[kind+":"+name]
	if ok {
		delete(jobCancels, kind+":"+name)
	}
	jobCancelMu.Unlock()
	if ok && cancel != nil {
		cancel()
	}
	if name != "" {
		b.stores.SetDownload(stores.DownloadProgress{Name: name, Stage: ""}, "")
	}
	respond(w, req, map[string]any{"cancelled": ok}, nil)
}

func (b *Backend) handleGetMetadataKeys(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	k := b.stores.ReadMetadataKeys()
	steamKey := strings.TrimSpace(k.SteamAPIKey)
	if steamKey == "" {
		// Auto-fill from the connected Steam account token so the user never enters it twice.
		steamKey = b.stores.SteamAPIKeyFromAccount()
	}
	respond(w, req, map[string]any{
		"igdbClientId":     k.IGDBClientID,
		"igdbClientSecret": k.IGDBClientSecret,
		"hltbCookie":       k.HLTBCookie,
		"steamApiKey":      steamKey,
		"rawgApiKey":       k.RAWGAPIKey,
		"ytCookies":        k.YTCookies,
		"artworkFallback":  k.FallbackEnabled(),
	}, nil)
}

func (b *Backend) handleSaveMetadataKeys(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	// Merge into existing keys so updating one field can never accidentally wipe out others.
	k := b.stores.ReadMetadataKeys()
	if _, ok := req.Params["igdbClientId"]; ok {
		k.IGDBClientID = params.StringOpt(req.Params, "igdbClientId", "")
	}
	if _, ok := req.Params["igdbClientSecret"]; ok {
		k.IGDBClientSecret = params.StringOpt(req.Params, "igdbClientSecret", "")
	}
	if _, ok := req.Params["hltbCookie"]; ok {
		k.HLTBCookie = params.StringOpt(req.Params, "hltbCookie", "")
	}
	if _, ok := req.Params["steamApiKey"]; ok {
		k.SteamAPIKey = params.StringOpt(req.Params, "steamApiKey", "")
	}
	if _, ok := req.Params["rawgApiKey"]; ok {
		k.RAWGAPIKey = params.StringOpt(req.Params, "rawgApiKey", "")
	}
	if _, ok := req.Params["ytCookies"]; ok {
		k.YTCookies = params.StringOpt(req.Params, "ytCookies", "")
	}
	if _, ok := req.Params["artworkFallback"]; ok {
		fb := params.BoolOpt(req.Params, "artworkFallback", true)
		k.ArtworkFallback = &fb
	}
	err := b.stores.SaveMetadataKeys(k)
	respond(w, req, nil, err)
}

func (b *Backend) handleFetchDetails(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, nil, errors.New("missing parameter id"))
		return
	}
	force := params.BoolOpt(req.Params, "force", false)
	if !force {
		enrichMu.Lock()
		if t, ok := enrichAttempted[id]; ok && time.Since(t) < 5*time.Minute {
			enrichMu.Unlock()
			respond(w, req, map[string]any{"queued": false}, nil)
			return
		}
		enrichAttempted[id] = time.Now()
		enrichMu.Unlock()
	}

	go func() {
		if force {
			b.enrichGamesOpt([]string{id}, true)
			return
		}
		changed := b.enrichOneGameOpt(id, false)
		if changed {
			b.publishGames()
		}
	}()
	respond(w, req, map[string]any{"queued": true}, nil)
}

func (b *Backend) handleEnrichAll(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	kind := params.StringOpt(req.Params, "kind", "")
	ids := b.gamesNeedingEnrich()
	if len(ids) > 0 {
		go b.enrichGamesKind(ids, false, kind)
	}
	respond(w, req, map[string]any{"queued": len(ids), "kind": kind}, nil)
}

func (b *Backend) handleGameMedia(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, map[string]any{"items": []any{}}, nil)
		return
	}
	game, err := b.library.Get(id)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	items := b.stores.FetchGameMedia(game.Launcher, game.Art["hero"])
	respond(w, req, map[string]any{"items": items}, nil)
}

func (b *Backend) handleGameLocalizations(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, map[string]any{"items": []any{}}, nil)
		return
	}
	game, err := b.library.Get(id)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	items := b.stores.FetchLocalizations(game.Launcher, game.Languages)
	respond(w, req, map[string]any{"items": items}, nil)
}

func (b *Backend) handleGameAchievements(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, map[string]any{"items": []any{}, "unlocked": []any{}, "locked": []any{}}, nil)
		return
	}
	game, err := b.library.Get(id)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	items, err := b.stores.FetchAchievementDetails(game.Launcher, game.Name)
	if err != nil {
		respond(w, req, map[string]any{"items": []any{}, "unlocked": []any{}, "locked": []any{}, "warning": err.Error()}, nil)
		return
	}
	var unlocked, locked []stores.AchievementItem
	for _, it := range items {
		if it.Unlocked {
			unlocked = append(unlocked, it)
		} else {
			locked = append(locked, it)
		}
	}
	respond(w, req, map[string]any{
		"items":    items,
		"unlocked": unlocked,
		"locked":   locked,
	}, nil)
}

func (b *Backend) handleGameDLCs(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	id := params.StringOpt(req.Params, "id", "")
	if id == "" {
		respond(w, req, map[string]any{"items": []any{}, "owned": []any{}, "unowned": []any{}}, nil)
		return
	}
	game, err := b.library.Get(id)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	items, err := b.stores.FetchDLCs(game.Launcher)
	if err != nil {
		respond(w, req, map[string]any{"items": []any{}, "owned": []any{}, "unowned": []any{}, "warning": err.Error()}, nil)
		return
	}
	var owned, unowned []stores.DLCItem
	for _, it := range items {
		if it.Owned {
			owned = append(owned, it)
		} else {
			unowned = append(unowned, it)
		}
	}
	respond(w, req, map[string]any{
		"items":   items,
		"owned":   owned,
		"unowned": unowned,
	}, nil)
}

func (b *Backend) handleGamesInstall(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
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
	storeID, gameID, _ := strings.Cut(game.Launcher, ":")
	if storeID == "" || gameID == "" {
		respond(w, req, nil, errors.New("this game has no store launcher configured for background install"))
		return
	}
	dlcs := params.StringSlice(req.Params, "dlcs")
	method, err := b.stores.InstallGameWithDLCs(storeID, gameID, game.Name, dlcs)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	respond(w, req, map[string]any{"ok": true, "method": method}, nil)
}

func (b *Backend) handleGamesUninstall(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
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
	storeID, gameID, _ := strings.Cut(game.Launcher, ":")
	if storeID == "" || gameID == "" {
		respond(w, req, nil, errors.New("this game has no store launcher configured for uninstall"))
		return
	}
	method, err := b.stores.UninstallGame(storeID, gameID, game.Dir)
	if err != nil {
		respond(w, req, nil, err)
		return
	}
	// Clear local exec/dir so the game cleanly reverts to Install state, preserving its size in RequiredSize.
	_ = b.library.Update(id, func(g *library.Game) {
		if g.RequiredSize == 0 && g.SizeBytes > 0 {
			g.RequiredSize = g.SizeBytes
		}
		g.Exec = ""
		g.Dir = ""
		g.SizeBytes = 0
	})
	b.publishGames()
	respond(w, req, map[string]any{"ok": true, "method": method}, nil)
}
