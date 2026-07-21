#!/bin/bash
# Adds a desktop icon that launches the tray watcher (via start.sh) when
# double-clicked. Separate from autostart - this is a manual "click to
# launch" shortcut, not something that runs automatically at login.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
DESKTOP_FILE="$DESKTOP_DIR/hotspot-tray.desktop"

mkdir -p "$DESKTOP_DIR"

cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Name=Hotspot Tray Watcher
Comment=Start watching the current WiFi network for device connections
Exec=$SCRIPT_DIR/start.sh
Icon=network-wireless-symbolic
Terminal=false
EOF

chmod +x "$DESKTOP_FILE"

# Attempt to pre-mark it as trusted, so GNOME's Files (Nautilus) doesn't show
# an "Untrusted application launcher" warning on first double-click. This is
# a best-effort attempt only - confirmed (2026) that gio's metadata::trusted
# attribute isn't supported on at least some current GLib/Nautilus versions,
# in which case this silently does nothing and the one-time warning dialog
# below still applies.
if command -v gio >/dev/null 2>&1; then
  gio set "$DESKTOP_FILE" metadata::trusted true 2>/dev/null || true
fi

echo "Desktop icon created at $DESKTOP_FILE"
echo "Note: the first double-click may show an 'Untrusted application"
echo "launcher' warning - click through it once (or right-click the icon"
echo "and choose 'Allow Launching' beforehand) and it won't ask again."
