#!/bin/bash
# Stops the currently running hotspot tray watcher, if any.
# Does not touch autostart config - it'll still launch again next login
# unless you also run disable_autostart.sh.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

pids=$(pgrep -f "$SCRIPT_DIR/hotspot_tray.py" || true)

if [[ -z "$pids" ]]; then
  echo "Hotspot Tray Watcher is not running."
  exit 0
fi

kill $pids
echo "Hotspot Tray Watcher stopped."
