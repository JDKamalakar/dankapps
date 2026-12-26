## v0.8.0

### New Features
- `[feat]` Added **Window layout** similar to DFiles (`Integrated`, `Handle`, and `Hidden` modes) across Gallery, Media Viewer, and Settings with `Ctrl+Q` close shortcut and fixed inverted `ownWindowDecorations` binding
- `[feat]` Upgraded app sidebar (`AppSidebarRail`) with cohesive single theme-color active badges (`Theme.primary`), `MultiEffect`-tinted SVG icon support (`iconUrl` / `activeIconUrl`), ripple feedback, keyboard-only focus ring, smooth first/mid/last corner morph, and a thinner in-sidebar floating reveal pill
- `[feat]` Custom **Google Photos** outlined & filled geometric SVG icons for the sidebar and Settings Account card header (properly theme-tinted in both light and dark modes)
- `[feat]` Minor **cloud** indicator badge on Google Photos thumbnails whose full-resolution photo or video has not been cached locally yet (clears immediately once downloaded)
- `[feat]` Top-anchored full-resolution / video fetching status pill (`Loading full resolution...` / `Loading full video...`) and expired-session error banner in the media viewer
- `[feat]` **Re-login** button inside the Google Photos Account name row (shown and enabled only when the browser session expires) so you can re-authenticate without losing cached thumbnails
- `[feat]` Customizable **Full-media cache duration** setting under **Settings → Account → Google Photos** (`1 hour`, `6 hours`, `12 hours`, `24 hours` default, `3 days`, `7 days`, `30 days`, or `Until sign-out`), backed by `-gphotos-retention-hours`
- `[feat]` Documented **Google Photos Cache & Retention** policy in `README.md` (7-day thumbnail retention on session expiry, immediate cleanup on manual sign-out, configurable full-res cache expiry)
- `[feat]` Click-to-play/pause on the video area inside the gallery media viewer (debounced so double-click zoom still works), synced with the bottom control bar play/pause icon and auto-hide timer
- `[feat]` Unified Settings slider UI (top-right value label with click-to-edit on editable sliders; `0.5px` stepped Focus Ring thickness slider) and in-app `DCommon.FileBrowser` JSON picker for custom color themes
- `[feat]` Added Typography **Family**, **Monospace family**, and **Display family** dropdowns (hiding Weight/Scale in Auto mode) and updated Motion duration options (`Off`, `Shorter`, `Short`, `Medium`, `Long`, `Longer`)
- `[feat]` Reorganized Settings sections (split Media Viewer into Display & backdrop / Controls / Actions; moved Include videos to Library & folders → Scanning)

### Fixes
- `[fix]` Fixed Wayland `AppId` (`com.danklinux.dankview` → `dev.duxlabs.duxview`) so desktop entries, docks, and app switchers match **Gallery** properly
- `[fix]` Fixed launch color flash by loading `dms-colors.json` and custom theme JSON synchronously (`blockLoading: true`) before the first frame renders
- `[fix]` Fixed multi-line wrapping of long pinned album names in the sidebar with single-line marquee scrolling
- `[fix]` Google Photos full-resolution downloads now reuse the running Chrome CDP port, use URL-scoped deduplicated cookies, auto-refresh expired `403` URLs via `/photo/<ID>`, and fall back properly across download suffixes (`=d`, `=s0`, `=w0-h0-no`, `=w4096-h4096-no`, `=w2048-h2048-no`, `=dv`)
- `[fix]` Google Photos videos now automatically swap from thumbnail preview to full `.mp4` playback in the viewer instead of staying stuck on the thumbnail
- `[fix]` Fixed video rounded corners in the media viewer by masking against `videoOutput.contentRect` (clamped cleanly for both fit and fill modes)
- `[fix]` Handle titlebar mode now keeps the `16px` centered drag handle strip pinned cleanly above the viewer header content with balanced spacing, hides regular minimize/maximize/close window buttons, fixes the `OpenHandCursor` / `ClosedHandCursor` pointer in Gallery mode, and removes the extra top margin on the gallery card
- `[fix]` Manual sign-out immediately clears cached Google Photos thumbnails, full-res downloads, cookies, and account state; expired sessions start a 7-day retention timer before automatic cleanup
- `[fix]` Fixed Google Photos sidebar selection state when opened from Albums and fixed `oauthRequiredPopup` trigger in Settings
- `[fix]` Fixed duplicate thumbnail size text in Filter & Sort (now uses `displayValueOverride`) and converted Sort Order to a dropdown
- `[fix]` Fixed segmented pill corner radii & uniform spacing on the search bar and adjacent buttons, and fixed uneven right-side margin clipping in `GalleryTimeline`
- `[fix]` Smoothed floating sidebar backdrop and main content margin transitions, updated `DCommon` to latest `dux-qml-common`, and fixed minor startup QML and shared `DCommon` warnings

## v0.7.0

- `[feat]` Google Photos Cloud sync with incremental background auto-sync via CDP browser session or Google Photos Picker
- `[feat]` Dedicated always-pinned **Cloud** section in sidebar and Albums view
- `[feat]` Chronological **Timeline** merging local folders and cloud media by date
- `[feat]` Lazy full-resolution loading for cloud media with automatic 24h cache cleanup
- `[feat]` Built-in minimal video player with formatted drag-bar timestamp pill (`DSlider`)
- `[feat]` Split Account, Account Actions (with smooth hover animations), and OAuth Credentials settings with validation popup
- `[feat]` First-segment Refresh button with `DLoadingIndicator` next to search bar
- `[fix]` Renamed `dankview` → `duxview` and fixed `DUX Galary` → `DUX Gallery` naming typos
- `[fix]` Updated README with app logo and trimmed feature list

## v0.6.0

- `[feat]` Complete Redesign for Settings, Entire App (Timeline, Albums, Favorites, Image Viewer), and Sidebar
- `[feat]` Added Customizable Sidebar & its variants (Icons only, Below icons, Next to icons, Floating sidebar)
- `[feat]` Added Appearance Settings similar to DFiles
- `[feat]` Added More Edit Options
- `[feat]` Quick Access sidebar section, pinned albums, and Add Folder button
- `[feat]` Unified 2-column Filter & Sort popup (980px width)
- `[fix]` Used `ImageService.favoriteCount > 0` for sidebar Favorites visibility and fixed Albums index mapping
- `[fix]` Removed black hover tint from grid thumbnails and rounded 2x2 album preview corners
