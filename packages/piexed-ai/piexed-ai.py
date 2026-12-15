#!/usr/bin/env python3
"""
Piexed AI - built-in assistant for Piexed OS (like Siri).
Uses a public AI API. No account required. No data stored.
"""
import json
import threading
import urllib.parse
import urllib.request

try:
    import gi
    gi.require_version('Gtk', '3.0')
    from gi.repository import Gtk, Gdk, GLib, Pango
    HAS_GTK = True
except Exception:
    HAS_GTK = False

API_URL = "https://text.pollinations.ai/{prompt}"
APP_VERSION = "9.0.1"


def ask(prompt):
    url = API_URL.format(prompt=urllib.parse.quote(prompt))
    try:
        with urllib.request.urlopen(url, timeout=30) as r:
            return r.read().decode('utf-8', errors='replace').strip()
    except Exception as e:
        return "Piexed AI is offline: " + str(e)


class PiexedAIWindow:
    def __init__(self):
        self.win = Gtk.Window(title="Piexed AI")
        self.win.set_default_size(460, 600)
        self.win.set_position(Gtk.WindowPosition.CENTER)
        self.win.connect("destroy", Gtk.main_quit)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.set_margin(12)
        self.win.add(box)

        title = Gtk.Label()
        title.set_markup("<span font='16' font_weight='bold'>Piexed AI</span>")
        box.pack_start(title, False, False, 0)

        self.scroll = Gtk.ScrolledWindow()
        self.scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.chat = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.scroll.add(self.chat)
        box.pack_start(self.scroll, True, True, 0)

        entry_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        self.entry = Gtk.Entry()
        self.entry.set_placeholder_text("Ask Piexed AI...")
        self.entry.connect("activate", self.on_send)
        entry_box.pack_start(self.entry, True, True, 0)
        send = Gtk.Button(label="Send")
        send.connect("clicked", self.on_send)
        entry_box.pack_start(send, False, False, 0)
        box.pack_start(entry_box, False, False, 0)

        self.win.show_all()

    def add_msg(self, who, text):
        lbl = Gtk.Label()
        lbl.set_markup("<b>" + who + ":</b> " + GLib.markup_escape_text(text))
        lbl.set_line_wrap(True)
        lbl.set_xalign(0)
        self.chat.pack_start(lbl, False, False, 0)
        self.chat.show_all()

    def on_send(self, *args):
        q = self.entry.get_text().strip()
        if not q:
            return
        self.entry.set_text("")
        self.add_msg("You", q)
        self.add_msg("Piexed AI", "Thinking...")

        def worker():
            ans = ask(q)
            GLib.idle_add(self.replace_last, ans)

        threading.Thread(target=worker, daemon=True).start()

    def replace_last(self, ans):
        # remove last "Thinking..." label
        children = self.chat.get_children()
        if children:
            self.chat.remove(children[-1])
        self.add_msg("Piexed AI", ans)


def main():
    if not HAS_GTK:
        # CLI fallback
        import sys
        q = " ".join(sys.argv[1:]) if len(sys.argv) > 1 else input("Ask: ")
        print(ask(q))
        return
    PiexedAIWindow()
    Gtk.main()


if __name__ == "__main__":
    main()
