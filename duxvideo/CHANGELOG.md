## v0.8.1

- `[fix]` Sidebar Icons Container Color Fix (unified cohesive single theme-color active badge across `AppSidebarRail`)
- `[fix]` Handle position in Titlebar (`16px` centered top drag handle strip with balanced spacing above header content)
- `[fix]` Header Not Visible when handle bar is enabled (player header now reveals cleanly below the handle strip without regular minimize/maximize/close window buttons)
- `[fix]` Fixed multi-line wrapping of long pinned playlist names in sidebar and long bookmark section names/subtitles with single-line marquee scrolling
- `[fix]` Fixed Wayland `AppId` (`com.danklinux.dankvideo` → `dev.duxlabs.duxvideo`) and added missing `StartupWMClass` so docks and app switchers match **Video Player** properly
- `[fix]` Fixed duplicate thumbnail size text, Aspect ratio inline alignment, and segmented search bar corner radii/spacing
- `[fix]` Fixed minor QML and shared `DCommon` startup warnings (`SpringSolver`, `Style.expressiveDurations`, `Theme.AnimationSpeed`, and `subtitleCornerRadius` typo)

## v0.8.0

- `[feat]` Brand-new OTT-style playlist mode with split streaming layout, poster view, episode grid, and linked season grouping
- `[feat]` Online metadata fetching for OTT playlist mode (LiveChart.me & Jikan/MAL for anime; TMDB & TheTVDB for movies/TV) with seasons, cast, characters, and media tabs
- `[feat]` Bookmark Sections & Playlist Bookmark Playback (set start/end markers from right-click menu, persistent storage across relaunches, edit name & `MM:SS:MS` timestamps, seekbar segment markers, smooth fade transitions between sections)
- `[feat]` Video Display / Fit Mode options (`V` shortcut & player button cycling 9 animated modes: Fit, Fit Window, Fit Height, Fit Width, Original, Fill, Best Fit, 4:3, 16:9, saved per-video or per-playlist)
- `[feat]` Per-video Zoom & Pan controls (cursor-centered `Ctrl+Scroll`, `Ctrl+Shift++`/`-`/`0` zoom/reset, bounded `Ctrl+Shift+Arrows` pan, and right-click menu actions)
- `[feat]` Upgraded app sidebar (`AppSidebarRail`) across all DUX apps to match the Settings sidebar style (circular accented icon badges, `Theme.selectedContainer` active state, ripple feedback, keyboard-only focus ring, smooth first/mid/last corner morph, thinner/longer in-sidebar floating reveal pill)
- `[feat]` Unified Settings slider UI across all apps (top-right value label with click-to-edit on editable sliders; `0.5px` stepped Focus Ring thickness slider with stops)
- `[feat]` Full Window Layout support (`Integrated`, `Handle`, and `Hidden` modes) across all apps with thin drag handle pill (`OpenHandCursor` / `ClosedHandCursor`), `Ctrl+Q` close shortcut, smooth disabled subtitle animation, and fixed inverted `ownWindowDecorations` binding
- `[feat]` Custom theme JSON picker now uses the in-app `DCommon.FileBrowser` `FileBrowserModal` instead of the system portal; animated `colorSource`, `Typography`, and `Motion` row transitions
- `[feat]` Added Typography **Family**, **Monospace family**, and **Display family** dropdowns (hiding Weight/Scale in Auto mode) and updated Motion duration options (`Off`, `Shorter`, `Short`, `Medium`, `Long`, `Longer`) across all apps
- `[feat]` Added OTT Media tab right-click menu (**Set as season poster** / **Set as season playlist cover**) with selected frame and `Poster` / `Cover` badge UI
- `[feat]` Added search bar, fixed scrollable height, and single-line marquee scrolling to **Save to playlist**, **Move to playlist**, and **Link Season** popups (restyled **Link Season** to match **Save to playlist**)
- `[feat]` Added `Esc` back-navigation from any playlist or album/folder to its parent category page and smoothed floating sidebar transition in OTT mode
- `[fix]` Reorganized Video Settings **Playback** and **Library & folders** tabs (removed duplicate cards, moved Library/OTT/Metadata cards to proper sections, wired `autoHideControls`, updated `Extended volume` description)
- `[fix]` Fixed stale Series and Season dropdown button labels in the metadata editor after selection (`DDropdown` binding break)
- `[fix]` Fixed duplicate `Current` badge on anime Seasons tab, excluded current playlist from **Link Season**, and fixed season linking metadata/cover fetch (`ottAnimeProviderPriority` / `ottNonAnimeProviderPriority` + direct detail flags)
- `[fix]` Fixed OTT Episodes selection (`selectedPaths`, `toggleSelect`, checkbox z-order, inset selection frame) and added selection UI to Quick Access playlist cards
- `[fix]` Updated `DCommon` to latest `dux-qml-common` with backward-compat radius/`reserveText` properties and open-dropdown marquee scroll

## v0.7.0

- `[feat]` Audio & Subtitle `DDropdown` selectors with live `MediaPlayer` track switching and external subtitle file picker
- `[feat]` Subtitle appearance customization in Settings (container toggle, color, opacity, corner radius, font size, text color)
- `[feat]` Session restoration remembering last video, queue/playlist/folder, timestamp, playback speed, audio track, and subtitle track
- `[feat]` Picture-in-Picture (PIP) playback window
- `[feat]` Media Codec diagnostics category in Settings (supported, installed, missing, unsupported codecs)
- `[feat]` Keyboard shortcuts `C` (subtitles), `X` (audio), `Z` (loop), `F` (fullscreen) with toast feedback and right-click context menu
- `[feat]` Per-playlist shuffle/loop persistence, sort popup (`A-Z`, `Z-A`, `Reverse`), and playlist drawer animations
- `[fix]` Renamed `dankvideo` → `duxvideo` and updated App IDs for dynamic theme icons
- `[fix]` Fixed locked-state playlist/queue pill click opening the sidebar, single-video playback controls, special-character URL encoding, and rounded thumbnail clipping
- `[fix]` Updated README with app logo and trimmed feature list

## v0.6.0

- `[feat]` Complete Redesign for Settings, Entire App (Library, Albums, Playlists, Video Player), and Sidebar
- `[feat]` Added Customizable Sidebar & its variants (Icons only, Below icons, Next to icons, Floating sidebar)
- `[feat]` Added Appearance Settings similar to DFiles
- `[feat]` Dedicated Settings Category for keyboard shortcuts
- `[feat]` Quick Access section, Add Folder button, and custom tinted pin button on Video Albums page
- `[feat]` Matched Video Albums grid to Gallery `AlbumCard` UI (2x2 thumbnail preview, centered text, hover scale)
- `[feat]` Renamed "Folders" to "Albums" in sidebar and settings
- `[feat]` Added **Include hidden files** toggle and unified Filter & Sort popup
- `[fix]` Persisted pinned folders, filter/sort settings, and enabled search on Video Albums page
- `[fix]` Removed duplicate QML IDs and fixed `VideoGalleryView` brace nesting
