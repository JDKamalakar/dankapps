<div align="center">

<a href="https://github.com/JDKamalakar/duxclock">
    <img src="https://raw.githubusercontent.com/AvengeMedia/DankMaterialShell/f2df53afcd0870445e7f3cd45e91ac135a04442e/assets/danklogo.svg" alt="DUX Clock Logo" title="DUX Clock Logo" width="80"/>
</a>

# [DUX Clock](#)

### Material 3 Expressive Clock, Alarms & Timers

A expressive clock, world clock, alarm, timer, Pomodoro, and stopwatch app for **DankMaterialShell (DMS)** and **Quickshell**.

[![DMS Compatible](https://img.shields.io/badge/DMS-Compatible-purple.svg?labelColor=27303D)](https://github.com/Dank-Material-Shell)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg?labelColor=27303D&color=0877d2)](https://github.com/JDKamalakar/dankapps/blob/main/LICENSE)
[![Maintenance Status](https://img.shields.io/badge/Status-Maintained-green.svg?labelColor=27303D&color=946300)](https://github.com/JDKamalakar/duxclock/graphs/commit-activity)

## Download

[![GitHub Releases](https://img.shields.io/badge/Download-Latest%20Release-06599d?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/duxclock/releases)
[![DUX Apps Suite](https://img.shields.io/badge/Main%20Repo-dankapps-purple?style=flat-square&logo=github&logoColor=white)](https://github.com/JDKamalakar/dankapps)

</div>

## Features

- **Fullscreen Alert Window**: Android-style alert overlay (`PanelWindow` with `WindowBlur`, rotating `DMaterialShape`s, grouped Snooze/Dismiss buttons, and settings toggle).
- **Idle Timer View**: 50:50 split layout with `All Timers` list on the left, `Custom Timer` keypad with keyboard input, and staged slide/resize animations.
- **World Clock**: `DAnalogClock` hands with smooth second-dot sweep, hover-reveal Hide/Remove actions with slide-out animation, and M3 Cookie time-of-day badges.
- **Add City Sidebar**: Sliding sidebar with live search, first-result highlight, Enter-to-add, and outside-click/Esc dismissal.
- **Rounded Variable Font**: Thick rounded variable typography (`ROND: 100, wght: 750`) for large clock displays.
- **Developer Options**: Hidden `Slow animations 20x` toggle unlocked via 7-tap on the About hero card.

## Installation

```bash
# Quick install via dankapps installer
curl -fsSL https://raw.githubusercontent.com/JDKamalakar/dankapps/main/install.sh | bash -s -- --apps clock
```

Or build from source inside [dankapps](https://github.com/JDKamalakar/dankapps):

```bash
git clone --recursive https://github.com/JDKamalakar/dankapps.git
cd dankapps/duxclock
make && sudo make install
```

<div align="center">

### Credits

Part of the [DUX Apps Suite](https://github.com/JDKamalakar/dankapps) for [Dank Material Shell](https://github.com/DankMaterialShell).

</div>
