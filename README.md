# Hotspot Tray Watcher

A system tray icon that watches your current WiFi network and tells you when
a device connects or disconnects - built while debugging why a Raspberry Pi
kept disappearing from a phone hotspot, and generalized into a standalone
tool.

## What it does

- Runs quietly in your system tray, rescanning the network every 10 seconds
- Shows a menu listing every device currently responding on the network,
  labeling your own machine and the gateway automatically
- Pops up a desktop notification the moment a genuinely new device shows up,
  and another when a previously-seen device disappears
- For each device, does a best-effort check of whether its MAC address is
  "randomized" (the default privacy behavior on modern phones/laptops when
  joining WiFi) - a real vendor-assigned MAC can't be identified this way,
  but the randomization itself is a useful hint about what kind of device
  it likely is. Note this hint can be missing for a disconnect notification
  specifically - a device's ARP cache entry can expire quickly once it's
  gone, so its MAC may no longer be available to look up by the time the
  notification fires (the "this machine"/"gateway" labels aren't affected,
  since those are based on fixed IPs, not the ARP lookup)

## Compatibility

Linux only - relies on `ip`, `/proc/net/arp`, `notify-send`, and the XDG
autostart spec, none of which exist on macOS or Windows.

Within Linux, the core tool (`hotspot_tray.py` and the other scripts) isn't
tied to any one distro - `ip`/`/proc/net/arp`/`notify-send`/XDG autostart are
all standard across distros and desktop environments. The one genuinely
Debian/Ubuntu-specific piece is `setup.sh`, which installs system packages
via `apt` - on a distro using a different package manager (Fedora/RHEL,
Arch, openSUSE, etc.) you'd install the equivalent packages by hand instead
of running `setup.sh`'s system-package step. The AppIndicator/tray-extension
requirement we hit while building this is a *GNOME* thing (any distro
running GNOME needs it), not specifically an Ubuntu one - KDE Plasma and
XFCE handle tray icons natively and likely wouldn't need it at all.

## Why it works differently from a normal "ping sweep"

Plain `ping`-based device discovery is unreliable on networks with
client/AP isolation (common on phone hotspots) - isolation blocks ICMP
between two connected clients even when a device is genuinely up and
reachable. This tool instead does a TCP connect scan for port 22 (open or
closed - a "closed" response still proves a host is alive, it's just not
running SSH), which gets through in cases where ping doesn't. See
`hotspot_tray.py`'s own comments for the full story, including a real
GTK/snap-environment bug hit and fixed while building this.

## Setup

From this directory:

```
./setup.sh
```

This installs everything needed, in order:
1. `gir1.2-ayatanaappindicator3-0.1` (system package) - without it, GNOME's
   tray icon protocol doesn't work at all; the icon may appear but clicking
   it won't show a menu
2. `nmap` (system package) - what the scanning itself is built on
3. A Python virtual environment (`.venv/`) with `pystray` and `Pillow`
   installed from `requirements.txt`

Safe to re-run any time - already-installed pieces are skipped. Pass
`--force` to recreate the virtual environment even if one already exists
(useful after copying this folder to a new machine or location, since a
copied `.venv` has absolute paths baked into it that break once moved):

```
./setup.sh --force
```

Both system-package installs use `sudo` and will prompt for your password
if either package isn't already present.

## Usage

| Script                    | What it does                                                     |
|---------------------------|--------------------------------------------------------------------|
| `./start.sh`               | Launch it right now, in the background                             |
| `./stop.sh`                 | Stop the currently running instance                                 |
| `./enable_autostart.sh`     | Launch automatically at every login                                 |
| `./disable_autostart.sh`    | Stop launching at login (keeps the config for later)                |
| `./clean.sh`                | Stop it, remove the autostart config and Desktop icon (`--full` also removes `.venv`) |
| `./add_desktop_icon.sh`     | Add a Desktop icon that runs `start.sh` when double-clicked          |

`add_desktop_icon.sh` is independent of autostart too - it's a manual,
click-when-you-want-it shortcut, not something that runs on its own. Note
that the first double-click may show GNOME's "Untrusted application
launcher" warning - the script attempts to pre-mark the icon as trusted to
avoid this, but that mechanism isn't supported on every GLib/Nautilus
version, so you may need to click through the warning once (or right-click
the icon beforehand and choose "Allow Launching") before it runs directly.

Note that `start.sh`/`stop.sh` and autostart are independent of each other -
`start.sh` never touches the autostart config, and enabling/disabling
autostart never starts or stops a currently running instance. Use whichever
one matches what you actually want to change.

The tray icon itself shows a small badge with the number of *other* devices
currently on the network (everything except this machine and the gateway) -
no badge when it's just you.

You can also quit it via its own tray menu's "Quit" item, trigger an
immediate rescan via "Rescan now" instead of waiting for the next 10-second
cycle, or use the Settings submenu:

- **Start on login** - a checkbox reflecting the actual current state, which
  just calls `enable_autostart.sh`/`disable_autostart.sh` under the hood
  (same config, same effect as running those scripts yourself).
- **Notify on connect / disconnect** - toggles the desktop notifications for
  devices joining/leaving. The tray badge and menu keep updating either way;
  this only silences the pop-ups. The choice is remembered across restarts
  (stored in `~/.config/hotspot-tray/config.json`).

All scripts are safe to run repeatedly - `start.sh`/`stop.sh` check whether
it's already running/stopped first, `enable_autostart.sh`/
`disable_autostart.sh` just toggle a flag in a small config file rather than
creating/deleting anything destructively, and `clean.sh` reports what (if
anything) there was to clean up rather than erroring if there's nothing to
do.

## Files

- `hotspot_tray.py` - the tray application itself
- `requirements.txt` - Python dependencies (installed into `.venv/`)
- `setup.sh` - one-time (or fresh-machine) setup
- `start.sh` / `stop.sh` - manual run control
- `enable_autostart.sh` / `disable_autostart.sh` - login autostart control
- `clean.sh` - remove autostart config and Desktop icon (and optionally `.venv`)
- `add_desktop_icon.sh` - add a click-to-launch Desktop icon
