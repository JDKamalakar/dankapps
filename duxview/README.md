<div align="center">

<a href="https://github.com/JDKamalakar/duxview">
    <img src="https://raw.githubusercontent.com/AvengeMedia/DankMaterialShell/f2df53afcd0870445e7f3cd45e91ac135a04442e/assets/danklogo.svg" alt="DUX Gallery Logo" title="DUX Gallery Logo" width="80"/>
</a>

# [DUX Gallery](#)

### Material 3 Expressive Image Viewer & Cloud Gallery

A fast, translucent **Material 3 Expressive** gallery and image viewer for **DankMaterialShell (DMS)** and **Quickshell**, with integrated Google Photos **Cloud** sync.

[![DMS Compatible](https://img.shields.io/badge/DMS-Compatible-purple.svg?labelColor=27303D)](https://github.com/Dank-Material-Shell)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?labelColor=27303D&color=0877d2)](https://github.com/JDKamalakar/dankapps/blob/main/LICENSE)
[![Maintenance Status](https://img.shields.io/badge/Status-Maintained-green.svg?labelColor=27303D&color=946300)](https://github.com/JDKamalakar/duxview/graphs/commit-activity)

## Download

[![GitHub Releases](https://img.shields.io/badge/Download-Latest%20Release-06599d?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/duxview/releases)
[![DUX Apps Suite](https://img.shields.io/badge/Main%20Repo-dankapps-purple?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/dankapps)

</div>

## Features

- **Google Photos Cloud Sync**: Incremental background auto-sync via CDP browser session or Google Photos Picker.
- **Dedicated Cloud Section**: Always-pinned **Cloud** header in both sidebar and Albums view with bundled Google Photos icon.
- **Timeline Merging**: Cloud media is merged into the main Timeline chronologically by capture date.
- **Lazy Full-Res Loading**: Syncs lightweight thumbnails first and fetches full-resolution media on open (with automatic 24h cache cleanup).
- **Quick Refresh**: First-segment Refresh button with `DLoadingIndicator` directly next to the search bar.
- **Split Account Settings**: Separate **Account**, **Account Actions** (with smooth hover animations), and **OAuth Credentials** (required only for Pick Photos, with validation popup).
- **Built-in Video Player**: Integrated video playback with `DSlider` formatted drag-bar timestamp pill (`mm:ss`).
- **Unified M3E UI**: Synchronized themes, translucent blur, EXIF inspector, favorites, and customizable sidebar.

## Installation

```bash
# Quick install via dankapps installer
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --apps view
```

Or build from source inside [dankapps](https://github.com/JDKamalakar/dankapps):

```bash
git clone --recursive https://github.com/JDKamalakar/dankapps.git
cd dankapps/duxview
make && sudo make install
```

<div align="center">

### Credits

Part of the [DUX Apps Suite](https://github.com/JDKamalakar/dankapps) for [Dank Material Shell](https://github.com/DankMaterialShell).

</div>
