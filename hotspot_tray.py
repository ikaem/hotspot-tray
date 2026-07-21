#!/usr/bin/env python3
"""Tray icon that watches the current WiFi network for connected devices.

Builds on the same approach as ../watch_devices.sh: a TCP connect scan (not
ping) for port 22, since some networks (phone hotspots with client/AP
isolation) block ICMP between clients even when a device is genuinely up and
reachable over TCP. Fast timing is fine here because we scan repeatedly - a
missed pass just gets caught a few seconds later.
"""

import os

# Must happen before importing pystray/PIL - they pull in GTK at import time,
# and GTK's behavior is decided the moment it initializes. If this process is
# ever launched from a shell that inherited a snap's confinement environment
# (e.g. a terminal opened inside VS Code, itself installed as a snap), stray
# GTK_PATH/GDK_PIXBUF_*/SNAP* variables point GTK at that snap's bundled
# libraries instead of the system's own - causing anything from a blank/
# broken tray icon to a hard crash (a real one: "symbol lookup error" from a
# mismatched libpthread, hit and fixed while first building this script).
for _var in (
    "GTK_PATH", "GTK_EXE_PREFIX", "GDK_PIXBUF_MODULEDIR", "GDK_PIXBUF_MODULE_FILE",
    "GIO_MODULE_DIR", "GSETTINGS_SCHEMA_DIR", "LOCPATH", "GTK_IM_MODULE_FILE",
    "SNAP", "SNAP_NAME", "SNAP_CONTEXT", "SNAP_COOKIE", "SNAP_INSTANCE_NAME",
    "SNAP_REVISION", "SNAP_ARCH", "SNAP_DATA", "SNAP_COMMON", "SNAP_USER_DATA",
    "SNAP_USER_COMMON", "SNAP_LIBRARY_PATH", "SNAP_REAL_HOME", "SNAP_EUID",
    "SNAP_UID", "SNAP_LAUNCHER_ARCH_TRIPLET", "XDG_DATA_DIRS",
):
    os.environ.pop(_var, None)

import subprocess
import threading
import time
from pathlib import Path

from PIL import Image, ImageDraw
import pystray

SCAN_INTERVAL_SECONDS = 10
SCRIPT_DIR = Path(__file__).resolve().parent
AUTOSTART_DESKTOP_FILE = Path.home() / ".config/autostart/hotspot-tray.desktop"


def is_autostart_enabled():
    if not AUTOSTART_DESKTOP_FILE.exists():
        return False
    return "X-GNOME-Autostart-enabled=true" in AUTOSTART_DESKTOP_FILE.read_text()


def detect_own_ip_and_subnet():
    route = subprocess.run(
        ["ip", "route", "get", "1.1.1.1"], capture_output=True, text=True
    ).stdout.split()
    own_ip = route[route.index("src") + 1] if "src" in route else None
    iface = route[route.index("dev") + 1] if "dev" in route else None

    subnet = None
    if iface:
        addr_out = subprocess.run(
            ["ip", "-4", "addr", "show", iface], capture_output=True, text=True
        ).stdout
        for line in addr_out.splitlines():
            line = line.strip()
            if line.startswith("inet "):
                subnet = line.split()[1]
                break
    return own_ip, subnet


def detect_gateway():
    route_out = subprocess.run(["ip", "route"], capture_output=True, text=True).stdout
    for line in route_out.splitlines():
        if line.startswith("default"):
            return line.split()[2]
    return None


def scan(subnet):
    """Return the set of IPs currently responding on port 22 (open or closed -
    closed still proves a host is alive and reachable, just not running SSH)."""
    result = subprocess.run(
        ["nmap", "-sT", "-Pn", "-p22", "-T4", "--max-retries", "1", "-oG", "-", subnet],
        capture_output=True,
        text=True,
        timeout=60,
    ).stdout
    ips = set()
    for line in result.splitlines():
        if "22/open" in line or "22/closed" in line:
            parts = line.split()
            if len(parts) > 1:
                ips.add(parts[1])
    return ips


def mac_hint(ip):
    """Best-effort MAC lookup from the ARP cache, plus a locally-administered-
    bit check - that bit being set means a randomized/private MAC (the
    default on modern phones/laptops for privacy), so a real vendor can't be
    identified from it. Returns (mac_or_None, is_randomized_or_None)."""
    try:
        with open("/proc/net/arp") as f:
            for line in f.readlines()[1:]:
                fields = line.split()
                if len(fields) >= 4 and fields[0] == ip and fields[3] != "00:00:00:00:00:00":
                    mac = fields[3]
                    first_byte = int(mac.split(":")[0], 16)
                    randomized = bool(first_byte & 0x02)
                    return mac, randomized
    except OSError:
        pass
    return None, None


def make_icon_image(color):
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    draw.ellipse((8, 8, 56, 56), fill=color)
    return img


def load_theme_icon(name, size=64):
    """Resolve a themed icon name to a PIL image via GTK's own icon theme
    lookup - the same mechanism (and so the same actual icon file) used to
    render Icon= in a .desktop file, keeping the tray icon and the desktop
    icon (add_desktop_icon.sh) visually consistent. Returns None if the name
    isn't present in the active theme, so callers can fall back gracefully -
    not every icon theme has every generic freedesktop icon name (confirmed:
    Ubuntu's default "Yaru" theme has no plain "network-wireless", only
    variants like "network-wireless-symbolic")."""
    try:
        import gi

        gi.require_version("Gtk", "3.0")
        from gi.repository import Gtk

        pixbuf = Gtk.IconTheme.get_default().load_icon(name, size, 0)
    except Exception:
        return None

    mode = "RGBA" if pixbuf.get_has_alpha() else "RGB"
    img = Image.frombuffer(
        mode,
        (pixbuf.get_width(), pixbuf.get_height()),
        pixbuf.get_pixels(),
        "raw",
        mode,
        pixbuf.get_rowstride(),
        1,
    )
    return img.convert("RGBA")


def notify(title, message):
    subprocess.run(["notify-send", title, message])


class HotspotWatcher:
    def __init__(self):
        self.own_ip, self.subnet = detect_own_ip_and_subnet()
        self.gateway_ip = detect_gateway()

        self.known = set()
        if self.own_ip:
            self.known.add(self.own_ip)
        if self.gateway_ip:
            self.known.add(self.gateway_ip)

        self.current = set()
        self.lock = threading.Lock()

        icon_image = load_theme_icon("network-wireless-symbolic") or make_icon_image("gray")
        self.icon = pystray.Icon(
            "hotspot-watch",
            icon_image,
            "Hotspot Watch - starting...",
            menu=self.build_menu(),
        )

    def label_for(self, ip):
        tags = []
        if ip == self.own_ip:
            tags.append("this machine")
        if ip == self.gateway_ip:
            tags.append("gateway")
        mac, randomized = mac_hint(ip)
        if mac:
            tags.append("randomized MAC" if randomized else mac)
        tag_str = f" ({', '.join(tags)})" if tags else ""
        return f"{ip}{tag_str}"

    def build_menu(self):
        with self.lock:
            devices = sorted(self.current)

        if not devices:
            device_items = [pystray.MenuItem("(scanning...)", None, enabled=False)]
        else:
            device_items = [
                pystray.MenuItem(self.label_for(ip), None, enabled=False)
                for ip in devices
            ]

        settings_menu = pystray.Menu(
            pystray.MenuItem(
                "Start on login",
                self.toggle_autostart,
                checked=lambda item: is_autostart_enabled(),
            ),
        )

        return pystray.Menu(
            pystray.MenuItem(f"Devices on {self.subnet or '?'}:", None, enabled=False),
            *device_items,
            pystray.Menu.SEPARATOR,
            pystray.MenuItem("Settings", settings_menu),
            pystray.MenuItem("Rescan now", self.rescan_now),
            pystray.MenuItem("Quit", self.quit),
        )

    def rescan_now(self, icon=None, item=None):
        threading.Thread(target=self.scan_once, daemon=True).start()

    def toggle_autostart(self, icon, item):
        script = "disable_autostart.sh" if is_autostart_enabled() else "enable_autostart.sh"
        subprocess.run([str(SCRIPT_DIR / script)])
        icon.update_menu()

    def scan_once(self):
        if not self.subnet:
            return
        try:
            found = scan(self.subnet)
        except Exception:
            return

        with self.lock:
            new_ips = found - self.current - self.known
            departed_ips = self.current - found
            self.current = found

        for ip in sorted(new_ips):
            notify("New device on network", self.label_for(ip))

        for ip in sorted(departed_ips):
            notify("Device disconnected", self.label_for(ip))

        self.icon.menu = self.build_menu()
        self.icon.update_menu()
        self.icon.title = f"Hotspot Watch - {len(self.current)} device(s)"

    def loop(self):
        while True:
            self.scan_once()
            time.sleep(SCAN_INTERVAL_SECONDS)

    def quit(self, icon, item):
        icon.stop()

    def run(self):
        threading.Thread(target=self.loop, daemon=True).start()
        self.icon.run()


if __name__ == "__main__":
    HotspotWatcher().run()
