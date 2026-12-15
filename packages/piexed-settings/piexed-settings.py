#!/usr/bin/env python3
"""
Piexed OS Settings - all panels functional.
Settings persist to ~/.config/piexed/settings.json
"""
import json
import os
import subprocess
import threading

try:
    import gi
    gi.require_version('Gtk', '3.0')
    from gi.repository import Gtk, Gdk, GLib, Pango
    HAS_GTK = True
except Exception:
    HAS_GTK = False

CONFIG_DIR = os.path.expanduser("~/.config/piexed")
CONFIG_FILE = os.path.join(CONFIG_DIR, "settings.json")

DEFAULTS = {
    "theme": "light",
    "accent": "blue",
    "animations": True,
    "reduce_motion": False,
    "night_shift": False,
    "dock_size": 48,
    "dock_magnification": True,
    "auto_hide_dock": False,
    "desktop_icons": True,
    "lock_screen": True,
    "wifi": True,
    "bluetooth": True,
    "airdrop": False,
    "firewall": True,
    "auto_update": True,
    "kernel_autopatch": True,
    "security_patches": True,
    "ssh_enabled": True,
    "remote_login": False,
}


def load_settings():
    try:
        with open(CONFIG_FILE) as f:
            s = json.load(f)
        for k, v in DEFAULTS.items():
            s.setdefault(k, v)
        return s
    except Exception:
        return dict(DEFAULTS)


def save_settings(s):
    os.makedirs(CONFIG_DIR, exist_ok=True)
    with open(CONFIG_FILE, "w") as f:
        json.dump(s, f, indent=2)


PANELS = [
    ("general", "General"),
    ("appearance", "Appearance"),
    ("desktop", "Desktop & Dock"),
    ("display", "Display"),
    ("network", "Network"),
    ("privacy", "Privacy & Security"),
    ("users", "Users & Groups"),
    ("ssh", "Remote Login (SSH)"),
    ("update", "Software Update"),
    ("about", "About"),
]


class SettingsWindow:
    def __init__(self):
        self.settings = load_settings()
        self.win = Gtk.Window(title="Piexed Settings")
        self.win.set_default_size(900, 620)
        self.win.set_position(Gtk.WindowPosition.CENTER)
        self.win.connect("destroy", Gtk.main_quit)

        main_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=0)
        self.win.add(main_box)

        # Sidebar
        sidebar = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        sidebar.set_size_request(220, -1)
        sidebar.modify_bg(Gtk.StateType.NORMAL, Gdk.color_parse("#F5F5F7"))
        sidebar.set_margin_top(12)
        sidebar.set_margin_bottom(12)
        sidebar.set_margin_start(8)
        sidebar.set_margin_end(8)

        for pid, pname in PANELS:
            btn = Gtk.Button(label=pname)
            btn.set_relief(Gtk.ReliefStyle.NONE)
            btn.set_alignment(0.0, 0.5)
            btn.connect("clicked", self.show_panel, pid)
            sidebar.pack_start(btn, False, False, 0)

        main_box.pack_start(sidebar, False, False, 0)

        # Content
        self.content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.content.set_margin(20)
        main_box.pack_start(self.content, True, True, 0)

        self.show_panel(None, "general")
        self.win.show_all()

    def clear_content(self):
        for c in self.content.get_children():
            self.content.remove(c)

    def add_row(self, box, label, widget):
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        row.set_margin_top(8)
        row.set_margin_bottom(8)
        lbl = Gtk.Label(label=label)
        lbl.set_xalign(0)
        row.pack_start(lbl, True, True, 0)
        row.pack_end(widget, False, False, 0)
        box.pack_start(row, False, False, 0)

    def toggle(self, key):
        sw = Gtk.Switch()
        sw.set_active(bool(self.settings.get(key, False)))
        sw.connect("notify::active", lambda w, p: self.set_key(key, w.get_active()))
        return sw

    def set_key(self, key, val):
        self.settings[key] = val
        save_settings(self.settings)

    def slider(self, key, lo, hi):
        adj = Gtk.Adjustment(value=self.settings.get(key, lo), lower=lo, upper=hi, step_increment=1)
        sc = Gtk.Scale(orientation=Gtk.Orientation.HORIZONTAL, adjustment=adj)
        sc.set_size_request(200, -1)
        sc.connect("value-changed", lambda w: self.set_key(key, int(w.get_value())))
        return sc

    def show_panel(self, widget, pid):
        self.clear_content()
        title = Gtk.Label()
        title.set_markup("<span font='20' font_weight='bold'>" + dict(PANELS)[pid] + "</span>")
        title.set_xalign(0)
        self.content.pack_start(title, False, False, 0)
        self.content.pack_start(Gtk.Separator(), False, False, 8)

        if pid == "general":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Theme", self.make_combo("theme", ["light", "dark", "auto"]))
            self.add_row(box, "Accent color", self.make_combo("accent", ["blue", "red", "green", "purple"]))
            self.add_row(box, "Animations", self.toggle("animations"))
            self.add_row(box, "Reduce motion", self.toggle("reduce_motion"))
            self.add_row(box, "Night Shift", self.toggle("night_shift"))
            self.content.pack_start(box, True, True, 0)

        elif pid == "appearance":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Dock size", self.slider("dock_size", 32, 96))
            self.add_row(box, "Dock magnification", self.toggle("dock_magnification"))
            self.add_row(box, "Auto-hide dock", self.toggle("auto_hide_dock"))
            self.add_row(box, "Desktop icons", self.toggle("desktop_icons"))
            self.content.pack_start(box, True, True, 0)

        elif pid == "desktop":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Desktop icons", self.toggle("desktop_icons"))
            self.add_row(box, "Lock screen", self.toggle("lock_screen"))
            self.content.pack_start(box, True, True, 0)

        elif pid == "display":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            lbl = Gtk.Label(label="Display settings are managed by xrandr.")
            lbl.set_xalign(0)
            box.pack_start(lbl, False, False, 0)
            btn = Gtk.Button(label="Open Display Tool")
            btn.connect("clicked", lambda w: subprocess.Popen(["xrandr", "--listmonitors"]))
            box.pack_start(btn, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "network":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Wi-Fi", self.toggle("wifi"))
            self.add_row(box, "Bluetooth", self.toggle("bluetooth"))
            self.add_row(box, "AirDrop (compat)", self.toggle("airdrop"))
            btn = Gtk.Button(label="Open Network Manager")
            btn.connect("clicked", lambda w: subprocess.Popen(["nm-connection-editor"]))
            box.pack_start(btn, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "privacy":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Firewall (piexed-fw)", self.toggle("firewall"))
            info = Gtk.Label(label="No telemetry. No tracking. No data stored.")
            info.set_xalign(0)
            box.pack_start(info, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "users":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            lbl = Gtk.Label(label="Manage users with: pw usermod / adduser")
            lbl.set_xalign(0)
            box.pack_start(lbl, False, False, 0)
            btn = Gtk.Button(label="Open Users (CLI)")
            btn.connect("clicked", lambda w: subprocess.Popen(["xterm", "-e", "sudo", "pw", "usershow"]))
            box.pack_start(btn, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "ssh":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Enable SSH server", self.toggle("ssh_enabled"))
            self.add_row(box, "Remote login", self.toggle("remote_login"))
            info = Gtk.Label(label="SSH: openssh. Connect with: ssh user@host")
            info.set_xalign(0)
            box.pack_start(info, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "update":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            self.add_row(box, "Auto-update", self.toggle("auto_update"))
            self.add_row(box, "Kernel auto-patch", self.toggle("kernel_autopatch"))
            self.add_row(box, "Security patches", self.toggle("security_patches"))
            btn = Gtk.Button(label="Check for Updates")
            btn.connect("clicked", self.do_update)
            box.pack_start(btn, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        elif pid == "about":
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
            info = Gtk.Label()
            info.set_markup(
                "<span font='14' font_weight='bold'>Piexed OS 9.0.1 \"Pi\"</span>\n"
                "<span font='11'>Base: FreeBSD 14-STABLE</span>\n"
                "<span font='11'>Kernel: auto-patch enabled</span>\n"
                "<span font='11'>No telemetry. Open source.</span>"
            )
            info.set_xalign(0)
            box.pack_start(info, False, False, 4)
            self.content.pack_start(box, True, True, 0)

        self.content.show_all()

    def make_combo(self, key, values):
        cb = Gtk.ComboBoxText()
        for v in values:
            cb.append_text(v)
        cur = self.settings.get(key, values[0])
        if cur in values:
            cb.set_active(values.index(cur))
        cb.connect("changed", lambda w: self.set_key(key, w.get_active_text()))
        return cb

    def do_update(self, widget):
        def worker():
            subprocess.run(["pkg", "update"], capture_output=True)
            GLib.idle_add(lambda: self.show_msg("Update check complete."))
        threading.Thread(target=worker, daemon=True).start()

    def show_msg(self, text):
        d = Gtk.MessageDialog(self.win, Gtk.DialogFlags.MODAL, Gtk.MessageType.INFO,
                             Gtk.ButtonsType.OK, text)
        d.run()
        d.destroy()


def main():
    if not HAS_GTK:
        print(json.dumps(load_settings(), indent=2))
        return
    SettingsWindow()
    Gtk.main()


if __name__ == "__main__":
    main()
