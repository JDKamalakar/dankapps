# DUX Apps Suite for DankMaterialShell (DMS)

[![Quickshell](https://img.shields.io/badge/Quickshell-Qt6-blue.svg)](https://quickshell.outfoxxed.me/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A unified suite of **Material 3 Expressive** desktop apps for **DankMaterialShell (DMS)** and **Quickshell** — featuring synchronized themes, foreground layers, translucent blur, and customizable segmented/floating sidebars.

---

## 🌟 Features

- 🎨 **Unified Material 3 Expressive UI**: Synchronized theme mode, accent color, translucent windows, foreground layers, and motion settings across all apps.
- 🧩 **Customizable Segmented Sidebar**: Choose between **Icons only**, **Below icons**, or **Next to icons** label placement, vertical centering, and an auto-hiding **Floating sidebar** with a configurable delay slider and edge reveal pill.
- 🎮 **DUX Game Hub (`dgamehub`)**: Standalone launcher & hub for Steam, Epic, Ubisoft, EA, Prime, and Bottles with platform filtering, metadata enrichment, and controller support.
- 💱 **Currency & Unit Converter (`dcalc`)**: Dedicated **Currency** sidebar tab with live exchange rates alongside scientific calculator and unit conversion.
- 🖼️ **DUX Galary & Video (`dview`, `dplay`)**: Unified 2-column Filter & Sort popup, Quick Access pinned albums, group-by-date, and floating search bar with backdrop blur.

---

## 📦 Apps

| App | Command | Description |
|---|---|---|
| [DUX Gallery](https://github.com/JDKamalakar/duxview) | `dview` | Image viewer & gallery with albums, favorites, Quick Access, and EXIF info |
| [DUX Video Player](https://github.com/JDKamalakar/duxvideo) | `dplay` | Hardware-accelerated video library & player with albums, playlists, and group-by-date |
| [DUX Calculator](https://github.com/JDKamalakar/duxcalculator) | `dcalc` | Scientific calculator, unit converter, and live currency converter |
| [DUX Clock](https://github.com/JDKamalakar/duxclock) | `dclock` | Clock, world clock, alarm, timer, Pomodoro, and stopwatch |
| [DUX Game Hub](https://github.com/JDKamalakar/duxgamehub) | `dgamehub` | Unified Linux game launcher & fullscreen hub for Steam, Epic, Ubisoft, EA, Prime, and Bottles |
| [Duzzle](./duzzle/) | `duzzle` | Puzzle and arcade games |

---

## 🛠️ Installation

### Quick Install via `curl`

Run the interactive installer directly:

```bash
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash
```

### Non-Interactive Install (CLI Flags)

Pass `--all` or `--apps` (or app names directly) to install without any prompts:

```bash
# Install all apps
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --all

# Install specific apps (e.g. Game Hub, Gallery, and Calculator)
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --apps gamehub,view,calc
```

Available app names for `--apps`: `clock`, `calc`, `video`, `view` (or `gallery`), `duzzle`, `gamehub`.

### From Source

```bash
git clone --recursive https://github.com/JDKamalakar/dankapps.git
cd dankapps
./install.sh --all
```

Or build and install one app system-wide:

```bash
cd dankvideo
make && sudo make install
```

The apps run on [dux-qt-runtime](https://github.com/duxlabs-dev/dux-qt-runtime), with or without DMS. `make` uses the installed `dux-qt-runtime` package, or builds the runtime from the submodule and embeds it, which needs Qt 6, CMake, Ninja and the runtime's own build dependencies. `QTRUNTIME=0` or `QTRUNTIME=1` forces either way.

---

## 📖 Usage

```bash
dview photo.jpg    # DUX Galary
dplay video.mp4    # DUX Video Player
dcalc              # DUX Calculator & Currency Converter
dclock             # DUX Clock
dgamehub           # DUX Game Hub
duzzle             # Duzzle
```

---

## 📄 License

Distributed under the MIT License. See [LICENSE](./LICENSE) for details.
