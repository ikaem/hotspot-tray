#!/bin/bash
# Enables the hotspot tray watcher to launch automatically at login.
# Safe to run repeatedly - always (re)writes the full, correct config.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTOSTART_DIR="$HOME/.config/autostart"
DESKTOP_FILE="$AUTOSTART_DIR/hotspot-tray.desktop"

mkdir -p "$AUTOSTART_DIR"

cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Hotspot Tray Watcher
Comment=Watches the current WiFi network for new device connections
Exec=$SCRIPT_DIR/.venv/bin/python $SCRIPT_DIR/hotspot_tray.py
Terminal=false
X-GNOME-Autostart-enabled=true
EOF

echo "Autostart enabled - Hotspot Tray Watcher will launch on next login."
echo "(config: $DESKTOP_FILE)"
