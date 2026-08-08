# TODO / Observations

Notes on possible improvements to the Hotspot Tray Watcher, from a review of
the codebase. None are urgent for a personal tool; they're captured here so
the tradeoffs aren't lost.

## Device discovery

- [ ] **Hardcoded port 22 assumption.** Discovery relies on a device
      responding (open *or* closed) on port 22 - see `scan()` in
      `hotspot_tray.py`. A device that never surfaces a port-22 response
      (fully firewalled/filtered, many IoT devices) is invisible. Consider
      probing a few common ports, or supplementing with ARP-table-based
      discovery, to widen coverage.

## Robustness

- [x] **Stale network parameters on hotspot/WiFi switch.** `own_ip`/`subnet`/
      `gateway` were detected only once at startup, so switching networks left
      it scanning a stale subnet and badging a bogus count (observed: a real
      "99+" after moving hotspots). Fixed by `refresh_network()`, called at the
      top of every `scan_once()`, which re-detects and resets accumulated state
      on change (suppressing the would-be notification flood for that first
      scan) and shows "no network" when disconnected.
- [ ] **Silent failure swallowing.** `scan_once()` catches all exceptions and
      returns quietly. A persistently broken `nmap` would leave the tray stuck
      at "(scanning...)" with no signal to the user. Consider surfacing repeated
      scan failures (e.g. via the tray title or a one-time notification).
- [ ] **`notify-send` presence not checked.** If `libnotify-bin` is absent,
      notifications silently do nothing. `setup.sh` installs `nmap` but not
      `libnotify-bin` - add it to the setup step, or at least warn if the
      binary is missing.

## Thread safety

- [ ] **Icon state mutated from the scan thread.** `scan_once()` sets
      `self.icon.menu`, `self.icon.icon`, and `self.icon.title` from the scan
      thread while pystray's own thread renders the icon. `self.lock` only
      guards `self.current`, not the icon mutations. Works in practice but is
      technically racy; worth tightening if flicker/inconsistency ever shows up.
      (The count-badge repaint of `self.icon.icon` extends this same pattern.)

## Project hygiene

- [ ] **No license.** Add one if the tool is meant to be shared publicly.
- [ ] **No tests / CI.** Expected for a personal tool; note it if the scope
      grows or others start contributing.

## Notes (intentional, not action items)

- `--system-site-packages` venv (`setup.sh`) is deliberate - the app needs the
  system `gi`/GTK bindings. It ties the venv to the host, which is why the
  README documents the `--force`-after-copy step. Working as intended.
