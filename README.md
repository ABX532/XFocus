<p align="center">
 <img src="assets/XFocusLogo.png" width="200" height="200">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Python-3.9+-3776AB?style=flat&logo=python&logoColor=white">
  <img src="https://img.shields.io/badge/GUI-CustomTkinter-blue">
  <img src="https://img.shields.io/badge/License-GPL-green">
</p>   

# XFocus

A minimalist desktop study timer built with **CustomTkinter**, featuring presets, custom durations, an alarm sound, daily session tracking, and native desktop notifications.

## Features

- **Minimalist GUI:** Clean Dark / Light mode toggle via `CustomTkinter`.
- **Presets & Custom Time:** Quick buttons for `25m Focus`, `5m Break`, and `50m Deep`, plus custom minute input.
- **Subject Tagging:** Optional field to label what you're studying in notifications.
- **Looping Alarm:** Audio alert powered by `pygame` (`sound/alarm.mp3`) with a one-click **Stop Alarm** button.
- **Desktop Notifications:** Cross-platform native alerts via `desktop-notifier`.
- **Session Persistence:** Automatically saves your last duration, theme, daily focus minutes, and session count in `jsons/timer_state.json`.

## Requirements

- **Python 3.10+**
- **Python packages:** `customtkinter`, `pygame`, `pillow`, `desktop-notifier`
- **Linux system packages** (handled automatically by `setup.sh`): `python3-tk`, `python3-gi`, and `libayatana-appindicator`

## Installation

### Linux

```bash
chmod +x setup.sh
./setup.sh
```

Detects your distro via `/etc/os-release` (Debian/Ubuntu, Fedora, Arch, openSUSE, Alpine), installs GUI/notification dependencies and Python packages, creates `start_xfocus.sh`, and offers interactive prompts to add **XFocus** to the Applications Menu, Desktop, and launch it.

### macOS

```bash
chmod +x setup_mac.sh
./setup_mac.sh
```

Installs Python requirements, creates `start_xfocus.sh`, builds a `~/Applications/XFocus.app` bundle with an `.icns` icon (when `sips` and `iconutil` are available), and offers prompts for Applications, Desktop, and immediate launch.

### Windows

```powershell
powershell -ExecutionPolicy Bypass -File .\setup_windows.ps1
```

Installs Python requirements, converts `XFocusLogo.png` to `.ico`, creates `start_xfocus.cmd`, and offers prompts for the Start Menu, Desktop shortcut, and immediate launch.

## Running Manually
If you prefer to run XFocus directly without the setup script:

```bash
pip install customtkinter pygame pillow desktop-notifier
python3 src/xfocus.py
```

Logs from the generated launcher scripts are saved to `xfocus.log`.
