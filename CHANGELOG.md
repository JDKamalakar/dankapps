# Changelog

## 2026-12-30

### DUX Game Hub (`duxgamehub`)

#### Home Dashboard & Carousel
- Added a dedicated fullscreen **Home** dashboard (`HomePage.qml`) replacing the legacy overlay background leak so switching via the filter bar, `LT`/`RT`, or shortcuts behaves consistently.
- Added a full-width top **Category Carousel** with genre icons, pinned category scrolling (stays anchored until passing the last game in a category), smooth `OutCubic` scrolling, and a prepended **Highly Rated** shelf (`rating >= 90`).
- Anchored **Recently Played** at the bottom with the exact dimensions, spacing, scaling (`0.86 → 1.0`), dim overlay, focus ring margins, and `ListView` highlight physics of `CarouselView`.
- Built the 3-column **Stats** section spanning full width with balanced top/bottom spacing:
  - **Most Played**: Glossy gradient-segmented hollow donut ring with smooth `260ms` active transition, frosted inner circular avatar/readout, and interactive right-side legend list.
  - **Library Stats**: 2×2 rounded inner stat tiles with horizontally centered titles and centered values/subtitles (**Total Games**, **Installed**, **Total Playtime**, **Achievements**).
  - **Achievement Progress**: Larger covers, titles, and `16px` colored progress bars with percentage labels.
- Added a **Wrapped** button directly below the top-right clock pill (opening `WrappedOverlay`, with the `X` close button removed).
- Automatically hides & animates **Search** and **Sort** on Home, keeps the **Account** pill expanded matching the profile editor preview, fixes the **Clock** pill rounded corners when alone on Home, and wires `Esc` to open the sidebar.
- Added **CarouselView** two-tone Year/Developer pill matching detail-view HLTB chips, detail-matched tag chips anchored below a fixed-position age rating badge, and separate Fullscreen Settings toggles for **Show playtime**, **Show last played**, and **Show tags** (with `tags` toggle animation).
- Added carousel-only game tune preview on hover/focus across Home.

#### Sidebar (`AppMenu.qml`) & Popups
- Added open, close, and navigation sounds, animated focus rings with `Theme.primary` tint, and fixed dark-mode active item text contrast.
- Consolidated all sidebar items into a single grouped column, moved **Close DUX Game Hub** above **Restart** and **Turn off**, and added confirmation dialogs (closing the sidebar while open and restoring focus on cancel).
- Added controller binds and inline row hints (`X` desktop/fullscreen toggle, `Y` screensaver placeholder, `RB` full metadata refresh, `RT` / mouse long-press per-worker refresh popup) plus bottom controller hints (`Select`, `Close`).
- Added a `metadataBusy` guard disabling **Update game data** while a library fetch is already active.
- Added 2-panel **Update library metadata** worker popup (powered by a new optional `kind` filter on `games.enrichAll` in the Go backend) and a 2-panel **Add game** popup with all 4 desktop options (**Linux game**, **Windows game**, **Game installer**, **Import games**), using the standard `fsUiTransparency` and `popupBackdropDim` settings.
- Opening Fullscreen Settings from the sidebar while on Home automatically switches to the next adjacent category; when opened from a game's detail page, all settings except **Sounds** (and non-carousel **Appearance** options) are disabled.

#### Backend, Stability & Audio
- Detached `uihost` UI child processes into their own session (`Setsid: true`) so restarting DMS no longer kills Game Hub.
- Fixed `SoundService.qml` gating so `activation.wav` follows `soundEnterExit` (removing duplicate `playActivate()` on game open) and replaced self-referencing `volume: muted ? ...` bindings with direct reactive expressions.
- Added reusable `MorphIcon.qml` widget (single SVG path outline↔filled crossfade & spring scale animation using `QtQuick.Shapes`).

#### Repository Hygiene
- Removed all hardcoded `/home/JD/...` paths across `Install-Apps.desktop`, `duxgamehub/quickshell/Modules/GameHub/`, and `duxview/quickshell/Modules/`.
- Untracked compiled Python bytecode (`__pycache__/*.pyc`) and updated `.gitignore` to exclude `__pycache__/`, `*.pyc`, `*.pyo`, `*.log`, editor swap files, `.DS_Store`, `*/core/bin/`, and local secret/state files.
