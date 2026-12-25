## v0.8.0

- `[feat]` Upgraded app sidebar (`AppSidebarRail`) to match the Settings sidebar style (circular accented icon badges, `Theme.selectedContainer` active state, ripple feedback, keyboard-only focus ring, smooth first/mid/last corner morph, thinner/longer in-sidebar floating reveal pill)
- `[feat]` Full Window Layout support (`Integrated`, `Handle`, and `Hidden` modes) in both the Gallery window and Settings with thin drag handle pill (`OpenHandCursor` / `ClosedHandCursor`), `Ctrl+Q` close shortcut, and fixed inverted `ownWindowDecorations` binding
- `[feat]` Unified Settings slider UI (top-right value label with click-to-edit on editable sliders; `0.5px` stepped Focus Ring thickness slider with stops)
- `[feat]` In-app `DCommon.FileBrowser` JSON picker for custom color themes and smooth animated transitions for `colorSource`, `Typography`, and `Motion` rows
- `[feat]` Added Typography **Family**, **Monospace family**, and **Display family** dropdowns (hiding Weight/Scale in Auto mode) and updated Motion duration options (`Off`, `Shorter`, `Short`, `Medium`, `Long`, `Longer`)
- `[fix]` Smoothed floating sidebar backdrop and main content margin transitions when toggling floating sidebar mode
- `[fix]` Updated `DCommon` to latest `dux-qml-common` with backward-compat radius/`reserveText` properties and open-dropdown marquee scroll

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
