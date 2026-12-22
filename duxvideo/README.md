<div align="center">

<a href="https://github.com/JDKamalakar/duxvideo">
    <img src="https://raw.githubusercontent.com/AvengeMedia/DankMaterialShell/f2df53afcd0870445e7f3cd45e91ac135a04442e/assets/danklogo.svg" alt="DUX Video Player Logo" title="DUX Video Player Logo" width="80"/>
</a>

# [DUX Video Player](#)

### Hardware-Accelerated Material 3 Expressive Video Player

A sleek, translucent video library and player for **DankMaterialShell (DMS)** and **Quickshell**, built for playlists, track switching, and seamless session restoration.

[![DMS Compatible](https://img.shields.io/badge/DMS-Compatible-purple.svg?labelColor=27303D)](https://github.com/Dank-Material-Shell)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?labelColor=27303D&color=0877d2)](https://github.com/JDKamalakar/dankapps/blob/main/LICENSE)
[![Maintenance Status](https://img.shields.io/badge/Status-Maintained-green.svg?labelColor=27303D&color=946300)](https://github.com/JDKamalakar/duxvideo/graphs/commit-activity)

## Download

[![GitHub Releases](https://img.shields.io/badge/Download-Latest%20Release-06599d?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/duxvideo/releases)
[![DUX Apps Suite](https://img.shields.io/badge/Main%20Repo-dankapps-purple?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/dankapps)

</div>

## Features

- **Audio & Subtitle Selectors**: Unified fixed-width `DDropdown` buttons with always-visible icons, live track switching, and external subtitle picker.
- **Subtitle Customization**: Configure container toggle, color, opacity, corner radius, font size, and text color in Settings.
- **Session Restoration**: Remembers last video, queue/playlist/folder, timestamp, playback speed, selected audio track, and subtitle track (configurable in Settings).
- **Playlists & Library**: Per-playlist shuffle/loop state persistence, sort popup (`A-Z`, `Z-A`, `Reverse`), animated drawer, and group-by-date library view.
- **Picture-in-Picture (PIP)**: Floating PIP playback window with quick controls.
- **Media Codec Info**: Settings category showing supported, installed, missing, and unsupported codecs.
- **Locked State**: Click the playlist/queue pill even when locked to open its sidebar.
- **Right-Click Context Menu & Shortcuts**: `C` (subtitles), `X` (audio), `Z` (loop), `F` (fullscreen) with toast feedback.

## Installation

```bash
# Quick install via dankapps installer
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --apps video
```

Or build from source inside [dankapps](https://github.com/JDKamalakar/dankapps):

```bash
git clone --recursive https://github.com/JDKamalakar/dankapps.git
cd dankapps/duxvideo
make && sudo make install
```

<div align="center">

### Credits

Part of the [DUX Apps Suite](https://github.com/JDKamalakar/dankapps) for [Dank Material Shell](https://github.com/DankMaterialShell).

</div>
