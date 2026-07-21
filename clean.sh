#!/bin/bash
# Removes traces of this tool from the system: stops it if running, and
# deletes its autostart config (unlike disable_autostart.sh, which keeps the
# config around for later - this actually removes it).
#
# Pass --full to also delete the virtual environment (.venv), resetting
# fully back to a fresh-clone state - run setup.sh again afterward to use it
# again.
#
# Never touches the actual tool itself (hotspot_tray.py, the other .sh
# scripts, README.md, requirements.txt) - only removes what setup.sh,
# enable_autostart.sh, and add_desktop_icon.sh created.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FULL=false
[[ "${1:-}" == "--full" ]] && FULL=true

echo "=== Stopping running instance, if any ==="
pids=$(pgrep -f "$SCRIPT_DIR/hotspot_tray.py" || true)
if [[ -n "$pids" ]]; then
  kill $pids
  echo "Stopped."
else
  echo "Not running."
fi

echo
echo "=== Removing autostart config ==="
AUTOSTART_FILE="$HOME/.config/autostart/hotspot-tray.desktop"
if [[ -f "$AUTOSTART_FILE" ]]; then
  rm "$AUTOSTART_FILE"
  echo "Removed $AUTOSTART_FILE."
else
  echo "No autostart config found."
fi

echo
echo "=== Removing Desktop icon ==="
DESKTOP_DIR="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
DESKTOP_ICON="$DESKTOP_DIR/hotspot-tray.desktop"
if [[ -f "$DESKTOP_ICON" ]]; then
  rm "$DESKTOP_ICON"
  echo "Removed $DESKTOP_ICON."
else
  echo "No Desktop icon found."
fi

if [[ "$FULL" == true ]]; then
  echo
  echo "=== Removing virtual environment ==="
  if [[ -d "$SCRIPT_DIR/.venv" ]]; then
    rm -rf "$SCRIPT_DIR/.venv"
    echo "Removed $SCRIPT_DIR/.venv."
  else
    echo "No virtual environment found."
  fi
fi

echo
echo "Clean complete."
if [[ "$FULL" == false ]]; then
  echo "(.venv left in place - pass --full to remove it too.)"
fi
