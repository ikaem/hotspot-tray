#!/bin/bash
# Disables the hotspot tray watcher's autostart-at-login, without deleting
# its configuration - run enable_autostart.sh to turn it back on later.
set -euo pipefail

DESKTOP_FILE="$HOME/.config/autostart/hotspot-tray.desktop"

if [[ ! -f "$DESKTOP_FILE" ]]; then
  echo "Autostart is already not configured (no $DESKTOP_FILE found)."
  exit 0
fi

sed -i 's/^X-GNOME-Autostart-enabled=.*/X-GNOME-Autostart-enabled=false/' "$DESKTOP_FILE"
echo "Autostart disabled - Hotspot Tray Watcher will NOT launch on next login."
echo "(Run enable_autostart.sh to turn it back on.)"
