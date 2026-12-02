"""Loads a page in WebKit, run with the AppImage's Python under xvfb-run."""
import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("WebKit", "6.0")
from gi.repository import GLib, Gtk, WebKit

Gtk.init()
loop = GLib.MainLoop()
result = {"ok": False}

window = Gtk.Window()
window.set_default_size(480, 320)
view = WebKit.WebView()
window.set_child(view)


def on_load(_view, event):
    if event == WebKit.LoadEvent.FINISHED:
        view.evaluate_javascript("document.title", -1, None, None, None,
                                 on_script)


def on_script(_view, task):
    result["ok"] = view.evaluate_javascript_finish(task).to_string() == "ready"
    loop.quit()


def on_crash(_view, reason):
    print("web process terminated:", reason)
    loop.quit()


view.connect("load-changed", on_load)
view.connect("web-process-terminated", on_crash)
window.present()
view.load_html("<title>ready</title><h1>WebKit OK</h1>", "file:///")
GLib.timeout_add_seconds(60, loop.quit)
loop.run()
print("OK WebKit" if result["ok"] else "FAIL WebKit")
sys.exit(0 if result["ok"] else 1)
