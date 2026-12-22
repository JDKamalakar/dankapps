<div align="center">

<a href="https://github.com/JDKamalakar/dankapps">
    <img src="https://raw.githubusercontent.com/AvengeMedia/DankMaterialShell/f2df53afcd0870445e7f3cd45e91ac135a04442e/assets/danklogo.svg" alt="DUX Apps Logo" title="DUX Apps Logo" width="80"/>
</a>

# [DUX Apps Suite](#)

### Material 3 Expressive Desktop Apps for DankMaterialShell (DMS)

A unified suite of **Material 3 Expressive** desktop apps for **DankMaterialShell (DMS)** and **Quickshell** — featuring synchronized themes, foreground layers, translucent blur, and customizable segmented/floating sidebars.

[![DMS Compatible](https://img.shields.io/badge/DMS-Compatible-purple.svg?labelColor=27303D)](https://github.com/Dank-Material-Shell)
[![Quickshell](https://img.shields.io/badge/Quickshell-Qt6-blue.svg?labelColor=27303D&color=0877d2)](https://quickshell.outfoxxed.me/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?labelColor=27303D&color=0877d2)](./LICENSE)
[![Maintenance Status](https://img.shields.io/badge/Status-Maintained-green.svg?labelColor=27303D&color=946300)](https://github.com/JDKamalakar/dankapps/graphs/commit-activity)

</div>

## Apps

| Icon | App | Command | Description | Download |
| :---: | :--- | :--- | :--- | :--- |
| [<img src="./duxview/assets/dev.duxlabs.duxview.svg" width="36" alt="DUX Gallery"/>](https://github.com/JDKamalakar/duxview) | [DUX Gallery](https://github.com/JDKamalakar/duxview) | `dview` | Image viewer & gallery with Cloud (Google Photos) sync, timeline, albums, and EXIF info | [Releases](https://github.com/JDKamalakar/duxview/releases) |
| [<img src="./duxvideo/assets/dev.duxlabs.duxvideo.svg" width="36" alt="DUX Video Player"/>](https://github.com/JDKamalakar/duxvideo) | [DUX Video Player](https://github.com/JDKamalakar/duxvideo) | `dplay` | Hardware-accelerated video player with playlists, audio/subtitle tracks, session restore, and PIP | [Releases](https://github.com/JDKamalakar/duxvideo/releases) |
| [<img src="./duxcalculator/assets/dev.duxlabs.duxcalculator.svg" width="36" alt="DUX Calculator"/>](https://github.com/JDKamalakar/duxcalculator) | [DUX Calculator](https://github.com/JDKamalakar/duxcalculator) | `dcalc` | Scientific calculator, unit converter, and live currency converter | [Releases](https://github.com/JDKamalakar/duxcalculator/releases) |
| [<img src="./duxclock/assets/dev.duxlabs.duxclock.svg" width="36" alt="DUX Clock"/>](https://github.com/JDKamalakar/duxclock) | [DUX Clock](https://github.com/JDKamalakar/duxclock) | `dclock` | World clock, fullscreen alarms, custom timers, Pomodoro, and stopwatch | [Releases](https://github.com/JDKamalakar/duxclock/releases) |
| [<img src="./duxgamehub/assets/dev.duxlabs.duxgamehub.svg" width="36" alt="DUX Game Hub"/>](https://github.com/JDKamalakar/duxgamehub) | [DUX Game Hub](https://github.com/JDKamalakar/duxgamehub) | `dgamehub` | Unified Linux game launcher & fullscreen hub for Steam, Epic, Ubisoft, EA, Prime, and Bottles | [Releases](https://github.com/JDKamalakar/duxgamehub/releases) |
| [<img src="./duzzle/assets/com.danklinux.duzzle.svg" width="36" alt="Duzzle"/>](./duzzle/) | [Duzzle](./duzzle/) | `duzzle` | Puzzle and arcade games | [Releases](https://github.com/JDKamalakar/dankapps/releases) |

## Installation

### Quick Install via `curl`

Run the interactive installer (choose apps and **Release** vs **Git** source):

```bash
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash
```

### Non-Interactive Install (CLI Flags)

```bash
# Install all apps from latest GitHub Releases
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --all --release

# Install all apps from Git (main branch, builds from source)
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --all --git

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

Or build and install a single app:

```bash
cd duxvideo
make && sudo make install
```

## Requirements

<details>
<summary><b>View System Dependencies</b></summary>
<div align="left">

The apps run on [dux-qt-runtime](https://github.com/duxlabs-dev/dux-qt-runtime), with or without DMS. `make` uses the installed `dux-qt-runtime` package or builds it from the submodule (requires Qt 6, CMake, Ninja, Go, and Wayland dev libraries).

```bash
# Debian/Ubuntu
sudo apt install cmake ninja-build pkg-config wayland-protocols libwayland-dev libpipewire-0.3-dev \
  libpam0g-dev libpolkit-gobject-1-dev libpolkit-agent-1-dev libxkbcommon-dev libdrm-dev libgbm-dev libcli11-dev
```

```bash
# Fedora
sudo dnf install cmake ninja-build pkgconf wayland-protocols-devel wayland-devel pipewire-devel \
  pam-devel polkit-devel libxkbcommon-devel libdrm-devel mesa-libgbm-devel cli11-devel
```

```bash
# Arch Linux
sudo pacman -S cmake ninja pkgconf wayland-protocols wayland pipewire pam polkit libxkbcommon libdrm mesa cli11
```

</div>
</details>

## Features

- **Unified Material 3 Expressive UI**: Synchronized theme mode, accent colors, translucent windows, foreground layers, and motion settings across all apps.
- **Customizable Segmented Sidebar**: Choose between **Icons only**, **Below icons**, or **Next to icons** label placement, vertical centering, and an auto-hiding **Floating sidebar**.
- **DUX Gallery (`dview`)**: Cloud (Google Photos) integration with background auto-sync, Timeline date merging, dedicated **Cloud** section, lazy full-res image loading with 24h cache, built-in `DSlider` timestamp pill, and split OAuth Credentials settings.
- **DUX Video Player (`dplay`)**: Hardware-accelerated playback, Audio & Subtitle track selectors, subtitle appearance customization, **Session Restoration** (Remember video, timestamp, speed, audio, subs), **PIP** mode, per-playlist shuffle/loop/sort, Media Codec diagnostics, and right-click context menu.
- **DUX Clock (`dclock`)**: Fullscreen Android-style alert window, idle Timer view with 50:50 split & Custom Timer keypad, `DAnalogClock` World Clock with hover actions, Add City sliding sidebar, and hidden Developer Options (`Slow animations 20x`).
- **DUX Calculator (`dcalc`)**: Scientific calculator, unit converter, and live **Currency** converter tab.
- **DUX Game Hub (`dgamehub`)**: Standalone launcher for Steam, Epic, Ubisoft, EA, Prime, and Bottles with metadata enrichment and controller support.

## Usage

```bash
dview photo.jpg    # DUX Gallery
dplay video.mp4    # DUX Video Player
dcalc              # DUX Calculator & Currency Converter
dclock             # DUX Clock
dgamehub           # DUX Game Hub
duzzle             # Duzzle
```

<div align="center">

## Contributing

Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

### Credits

Built with ❤️ for the [Dank Material Shell](https://github.com/DankMaterialShell) community.

### 📜 License

Distributed under the MIT License. See [LICENSE](./LICENSE) for details.

</div>
