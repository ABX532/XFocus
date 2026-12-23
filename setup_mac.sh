#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_PATH="${SCRIPT_PATH:-$APP_DIR/src/xfocus.py}"
ICON_PNG="$APP_DIR/assets/XFocusLogo.png"
LOG_PATH="$APP_DIR/xfocus.log"
LAUNCHER_PATH="$APP_DIR/start_xfocus.sh"

APP_BUNDLE="$HOME/Applications/XFocus.app"
DESKTOP_FILE="$HOME/Desktop/XFocus.command"

echo "==============================================================="
echo "XFocus Setup (macOS)"
echo "==============================================================="

ask_yes_no() {
  local prompt="$1"
  local reply
  while true; do
    read -r -p "$prompt [y/n]: " reply
    case "$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]')" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *) echo "Please answer y or n." ;;
    esac
  done
}

echo "==> Checking python3..."
command -v python3 >/dev/null 2>&1 || { echo "Error: python3 not found."; exit 1; }

if [ ! -f "$ICON_PNG" ]; then
  echo "Warning: Icon not found at $ICON_PNG"
fi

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

build_app_bundle() {
  local contents="$APP_BUNDLE/Contents"
  local macos_dir="$contents/MacOS"
  local res_dir="$contents/Resources"

  mkdir -p "$macos_dir" "$res_dir"

  cat > "$macos_dir/XFocus" <<EOF
#!/usr/bin/env bash
exec "$LAUNCHER_PATH"
EOF
  chmod +x "$macos_dir/XFocus"

  local icon_name="XFocusLogo"
  if [ -f "$ICON_PNG" ] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    local iconset
    iconset="$(mktemp -d)/XFocusLogo.iconset"
    mkdir -p "$iconset"
    for sz in 16 32 128 256 512; do
      sips -z "$sz" "$sz" "$ICON_PNG" --out "$iconset/icon_${sz}x${sz}.png" >/dev/null 2>&1 || true
      local sz2=$((sz * 2))
      sips -z "$sz2" "$sz2" "$ICON_PNG" --out "$iconset/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1 || true
    done
    iconutil -c icns "$iconset" -o "$res_dir/XFocusLogo.icns" >/dev/null 2>&1 || true
  fi

  cat > "$contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>XFocus</string>
  <key>CFBundleDisplayName</key>
  <string>XFocus</string>
  <key>CFBundleIdentifier</key>
  <string>com.xfocus.app</string>
  <key>CFBundleVersion</key>
  <string>1.0</string>
  <key>CFBundleExecutable</key>
  <string>XFocus</string>
  <key>CFBundleIconFile</key>
  <string>$icon_name</string>
</dict>
</plist>
EOF
}

echo ""
if ask_yes_no "Add XFocus to Applications / Spotlight?"; then
  build_app_bundle
  echo "  -> Added Applications entry: $APP_BUNDLE"
else
  echo "  -> Skipped Applications entry."
fi

if ask_yes_no "Add XFocus shortcut to your Desktop?"; then
  cat > "$DESKTOP_FILE" <<EOF
#!/usr/bin/env bash
exec "$LAUNCHER_PATH"
EOF
  chmod +x "$DESKTOP_FILE"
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
echo "  Icon:     $ICON_PNG"
echo "  Logs:     $LOG_PATH"
