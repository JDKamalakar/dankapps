<div align="center">

<a href="https://github.com/JDKamalakar/duxview">
    <img src="assets/dev.duxlabs.duxview.svg" alt="DUX Gallery Logo" title="DUX Gallery Logo" width="80"/>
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
- **Dedicated Cloud Section**: Always-pinned Cloud header in both sidebar and Albums view.
- **Timeline**: Chronologically sorted media files combining local folders and cloud providers.
- **Lazy Full-Res Loading for Cloud Media**: Syncs lightweight thumbnails first and fetches full-resolution media on open (with automatic 24h cache cleanup).
- **Built-in Video Player**: Integrated minimal video playback.
- **Unified M3E UI**: Synchronized themes, translucent blur, EXIF inspector, favorites, and customizable sidebar.

## Google Photos Cache & Retention

- **Session expiry (auto sign-out)**: Cached thumbnails are kept for **7 days** after an expired session so you have time to sign back in using **Re-login** without losing your library previews.
- **Manual sign-out**: Signing out from **Settings → Account** immediately clears all cached Google Photos thumbnails, full-resolution downloads, cookies, and account state.
- **Full-resolution media cache**: Downloaded full-resolution photos and videos are automatically removed **24 hours** after last access by default, and the retention duration can be customized (from **1 hour** up to **Until sign-out**) in **Settings → Account**.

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
