#!/bin/bash
# Sets up everything needed to run the hotspot tray watcher from scratch:
# the system AppIndicator library (without it, GNOME's tray icon protocol
# doesn't work at all - see hotspot_tray.py's own comment for the story) and
# a Python virtual environment with the required packages installed.
#
# Safe to re-run - skips steps already done. Pass --force to recreate the
# virtual environment even if one already exists (useful after copying this
# folder to a new location/machine - a copied .venv has stale hardcoded
# paths baked into scripts like .venv/bin/pip, so a fresh one is safer than
# reusing a copied one).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FORCE=false
[[ "${1:-}" == "--force" ]] && FORCE=true

echo "=== Checking system AppIndicator library ==="
if dpkg -s gir1.2-ayatanaappindicator3-0.1 >/dev/null 2>&1; then
  echo "Already installed."
else
  echo "Not installed - installing now (will prompt for your sudo password)..."
  sudo apt install -y gir1.2-ayatanaappindicator3-0.1
fi

echo
echo "=== Checking nmap (used for network scanning) ==="
if command -v nmap >/dev/null 2>&1; then
  echo "Already installed."
else
  echo "Not installed - installing now (will prompt for your sudo password)..."
  sudo apt install -y nmap
fi

echo
echo "=== Setting up Python virtual environment ==="
if [[ -d "$SCRIPT_DIR/.venv" && "$FORCE" == false ]]; then
  echo "Already exists at $SCRIPT_DIR/.venv - skipping (pass --force to recreate)."
else
  rm -rf "$SCRIPT_DIR/.venv"
  python3 -m venv --system-site-packages "$SCRIPT_DIR/.venv"
  echo "Created."
fi

echo
echo "=== Installing Python dependencies ==="
"$SCRIPT_DIR/.venv/bin/python" -m pip install --quiet -r "$SCRIPT_DIR/requirements.txt"
echo "Done."

echo
echo "Setup complete. Run ./start.sh to launch it now, or ./enable_autostart.sh to launch it at every login."
