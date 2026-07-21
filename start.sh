#!/bin/bash
# Manually starts the hotspot tray watcher right now, in the background.
# Independent of autostart - use this to (re)launch it after quitting it via
# its own tray menu, without waiting for your next login.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if pgrep -f "$SCRIPT_DIR/hotspot_tray.py" >/dev/null 2>&1; then
  echo "Hotspot Tray Watcher is already running."
  exit 0
fi

nohup "$SCRIPT_DIR/.venv/bin/python" "$SCRIPT_DIR/hotspot_tray.py" >/dev/null 2>&1 &
disown
echo "Hotspot Tray Watcher started."
