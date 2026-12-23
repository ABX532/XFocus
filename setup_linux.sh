#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_PATH="${SCRIPT_PATH:-$APP_DIR/src/xfocus.py}"
ICON_PATH="$APP_DIR/assets/XFocusLogo.png"
LOG_PATH="$APP_DIR/xfocus.log"
LAUNCHER_PATH="$APP_DIR/start_xfocus.sh"

AUTOSTART_DIR="$HOME/.config/autostart"
AUTOSTART_FILE="$AUTOSTART_DIR/xfocus.desktop"
APPS_DIR="$HOME/.local/share/applications"
MENU_FILE="$APPS_DIR/xfocus.desktop"
DESKTOP_DIR="${XDG_DESKTOP_DIR:-$HOME/Desktop}"
DESKTOP_FILE="$DESKTOP_DIR/xfocus.desktop"

echo "==============================================================="
echo "XFocus Setup (Linux)"
echo "==============================================================="

ask_yes_no() {
  local prompt="$1"
  local reply
  while true; do
    read -r -p "$prompt [y/n]: " reply
    case "${reply,,}" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *) echo "Please answer y or n." ;;
    esac
  done
}

echo "==> Checking python3..."
command -v python3 >/dev/null 2>&1 || { echo "Error: python3 not found"; exit 1; }

if [ ! -f "$ICON_PATH" ]; then
  echo "Warning: Icon not found at $ICON_PATH"
fi

detect_distro_family() {
  local id="" id_like=""
  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    id="${ID:-}"
    id_like="${ID_LIKE:-}"
  fi

  local combined="${id} ${id_like}"
  case "$combined" in
    *ubuntu*|*debian*|*mint*|*pop*|*kali*|*elementary*|*zorin*)
      echo "debian"
      ;;
    *fedora*|*rhel*|*centos*|*rocky*|*alma*)
      echo "fedora"
      ;;
    *arch*|*manjaro*|*endeavouros*|*garuda*|*artix*)
      echo "arch"
      ;;
    *opensuse*|*suse*)
      echo "suse"
      ;;
    *alpine*)
      echo "alpine"
      ;;
    *)
      echo "unknown"
      ;;
  esac
}

install_notify_deps() {
  if python3 -c "import gi; gi.require_version('AyatanaAppIndicator3', '0.1')" >/dev/null 2>&1 \
     || python3 -c "import gi; gi.require_version('AppIndicator3', '0.1')" >/dev/null 2>&1; then
    echo "AppIndicator + PyGObject already available."
    return 0
  fi

  local family
  family="$(detect_distro_family)"
  echo "==> Detected Linux family: $family"

  case "$family" in
    debian)
      if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update
        sudo apt-get install -y gir1.2-ayatanaappindicator3-0.1 python3-gi python3-tk || true
      fi
      ;;
    fedora)
      if command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y python3-gobject libayatana-appindicator-gtk3 python3-tkinter || true
      fi
      ;;
    arch)
      if command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm python-gobject libayatana-appindicator tk || true
      fi
      ;;
    suse)
      if command -v zypper >/dev/null 2>&1; then
        sudo zypper --non-interactive install python3-gobject libayatana-appindicator3-1 python3-tk || true
      fi
      ;;
    alpine)
      if command -v apk >/dev/null 2>&1; then
        sudo apk add --no-cache py3-gobject3 libayatana-appindicator py3-tkinter || true
      fi
      ;;
    *)
      echo "Unknown distro in /etc/os-release; trying available package manager fallback..."
      if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update && sudo apt-get install -y gir1.2-ayatanaappindicator3-0.1 python3-gi python3-tk || true
      elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y python3-gobject libayatana-appindicator-gtk3 python3-tkinter || true
      elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -S --needed --noconfirm python-gobject libayatana-appindicator tk || true
      elif command -v zypper >/dev/null 2>&1; then
        sudo zypper --non-interactive install python3-gobject libayatana-appindicator3-1 python3-tk || true
      fi
      ;;
  esac
}

echo "==> Checking Linux notification/GUI dependencies..."
install_notify_deps

echo "==> Checking Python requirements..."
MISSING=()
python3 -c "import customtkinter"    >/dev/null 2>&1 || MISSING+=("customtkinter")
python3 -c "import pygame"           >/dev/null 2>&1 || MISSING+=("pygame")
python3 -c "import PIL"              >/dev/null 2>&1 || MISSING+=("pillow")
python3 -c "import desktop_notifier" >/dev/null 2>&1 || MISSING+=("desktop-notifier")

if [ "${#MISSING[@]}" -gt 0 ]; then
  echo "Installing missing packages: ${MISSING[*]}"
  if ! python3 -m pip install --upgrade "${MISSING[@]}"; then
    echo "Retrying with --break-system-packages..."
    python3 -m pip install --break-system-packages --upgrade "${MISSING[@]}"
  fi
else
  echo "All Python requirements are installed."
fi

echo "==> Creating launcher: $LAUNCHER_PATH"
cat > "$LAUNCHER_PATH" <<EOF
#!/usr/bin/env bash
set -euo pipefail
cd "$APP_DIR"
exec python3 -u "$SCRIPT_PATH" >> "$LOG_PATH" 2>&1
EOF
chmod +x "$LAUNCHER_PATH"

if ask_yes_no "Add XFocus to the Start / Applications Menu?"; then
  mkdir -p "$APPS_DIR"
  cat > "$MENU_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=XFocus
Comment=Study timer with presets, alarm, and desktop notifications
Exec=$LAUNCHER_PATH
Icon=$ICON_PATH
Terminal=false
Categories=Utility;Education;
StartupNotify=false
EOF
  chmod +x "$MENU_FILE"
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPS_DIR" || true
  fi
  echo "  -> Added Start Menu entry: $MENU_FILE"
else
  echo "  -> Skipped Start Menu entry."
fi

if ask_yes_no "Add XFocus shortcut to your Desktop?"; then
  mkdir -p "$DESKTOP_DIR"
  cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=XFocus
Comment=Study timer with presets, alarm, and desktop notifications
Exec=$LAUNCHER_PATH
Icon=$ICON_PATH
Terminal=false
Categories=Utility;Education;
StartupNotify=false
EOF
  chmod +x "$DESKTOP_FILE"
  if command -v gio >/dev/null 2>&1; then
    gio set "$DESKTOP_FILE" metadata::trusted true >/dev/null 2>&1 || true
  fi
  echo "  -> Added Desktop shortcut: $DESKTOP_FILE"
else
  echo "  -> Skipped Desktop shortcut."
fi

echo ""
if ask_yes_no "Start XFocus Right Now?"; then
  echo "==> Starting XFocus..."
  "$LAUNCHER_PATH"
else
  echo "  -> Skipped XFocus Start."
fi

echo "Done!"
echo "  Launcher: $LAUNCHER_PATH"
echo "  Icon:     $ICON_PATH"
echo "  Logs:     $LOG_PATH"
