#!/usr/bin/env python3
"""Piexed Command Palette - global command launcher (enterprise)."""
import json
import os
import subprocess

try:
    import gi
    gi.require_version('Gtk', '3.0')
    from gi.repository import Gtk, Gdk, GLib
    HAS_GTK = True
except Exception:
    HAS_GTK = False

COMMANDS = [
    ("Settings", "piexed settings", "preferences-system"),
    ("Piexed AI", "piexed ai", "assistant"),
    ("Terminal", "piexed terminal", "utilities-terminal"),
    ("Piexed Store", "piexed store", "system-software-install"),
    ("Software Update", "piexed update --check", "system-software-update"),
    ("Kernel Auto-Patch", "piexed patch", "system-run"),
    ("Firewall Status", "piexed firewall status", "network-firewall"),
    ("Firewall Panic", "piexed firewall panic", "dialog-warning"),
    ("System Status", "piexed status", "dialog-information"),
]


class Palette:
    def __init__(self):
        self.win = Gtk.Window(title="Piexed Command")
        self.win.set_default_size(520, 420)
        self.win.set_position(Gtk.WindowPosition.CENTER)
        self.win.set_keep_above(True)
        self.win.connect("destroy", Gtk.main_quit)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_margin(12)
        self.win.add(box)

        self.entry = Gtk.SearchEntry()
        self.entry.set_placeholder_text("Type a command...")
        self.entry.connect("search-changed", self.filter)
        self.entry.connect("activate", self.run_first)
        box.pack_start(self.entry, False, False, 0)

        self.listbox = Gtk.ListBox()
        self.listbox.set_selection_mode(Gtk.SelectionMode.SINGLE)
        self.listbox.connect("row-activated", self.on_activate)
        scroll = Gtk.ScrolledWindow()
        scroll.add(self.listbox)
        box.pack_start(scroll, True, True, 0)

        self.rows = []
        for name, cmd, icon in COMMANDS:
            row = Gtk.ListBoxRow()
            hb = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
            hb.set_margin(6)
            img = Gtk.Image.new_from_icon_name(icon, Gtk.IconSize.MENU)
            hb.pack_start(img, False, False, 0)
            lbl = Gtk.Label(label=name)
            lbl.set_xalign(0)
            hb.pack_start(lbl, True, True, 0)
            row.add(hb)
            row.cmd = cmd
            self.listbox.add(row)
            self.rows.append((row, name.lower(), cmd))

        self.win.show_all()
        self.entry.grab_focus()

    def filter(self, w):
        q = w.get_text().lower()
        for row, name, cmd in self.rows:
            row.set_visible(q in name)

    def on_activate(self, lb, row):
        subprocess.Popen(row.cmd, shell=True)
        self.win.destroy()

    def run_first(self, *a):
        for row, name, cmd in self.rows:
            if row.get_visible():
                subprocess.Popen(cmd, shell=True)
                self.win.destroy()
                return


def main():
    if not HAS_GTK:
        for name, cmd, icon in COMMANDS:
            print(name, "->", cmd)
        return
    Palette()
    Gtk.main()


if __name__ == "__main__":
    main()
