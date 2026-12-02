"""Headless test, run with the AppImage's own Python."""
import os
import subprocess
import sys
import tempfile

import gi

for name, version in (("Gtk", "4.0"), ("Adw", "1"), ("GtkSource", "5"),
                      ("Spelling", "1"), ("WebKit", "6.0")):
    gi.require_version(name, version)
from gi.repository import Adw, Gtk, GtkSource, Spelling, WebKit  # noqa: F401

import chardet  # noqa: F401
import pypandoc
import regex  # noqa: F401
from apostrophe import config

appdir = os.environ["APPDIR"]
# Apostrophe also runs from "/", which Typst needs to import the template
os.chdir("/")


def inside(path):
    root = os.path.realpath(appdir)
    path = os.path.realpath(path)
    return path == root or path.startswith(root + os.sep)


# Everything must come from the bundle, not the host
assert inside(sys.prefix), f"host Python in use: {sys.prefix}"
assert inside(config.PKGDATA_DIR), f"bad data path: {config.PKGDATA_DIR}"
assert os.path.isfile(os.path.join(config.PKGDATA_DIR, "apostrophe.gresource"))
for tool in ("pandoc", "typst"):
    path = subprocess.check_output(["sh", "-c", f"command -v {tool}"], text=True)
    assert inside(path.strip()), f"host {tool} in use: {path}"
print("OK imports and paths")

html = pypandoc.convert_text("# Hello", "html5", format="markdown")
assert "<h1" in html
print("OK pandoc", pypandoc.get_pandoc_version())

with tempfile.TemporaryDirectory() as tmp:
    pdf = os.path.join(tmp, "test.pdf")
    template = os.path.join(config.PKGDATA_DIR, "pandoc_templates/typst.typ")
    pypandoc.convert_text(
        "# Hello\n\nTypst export test.", "pdf", format="markdown",
        outputfile=pdf,
        extra_args=["--pdf-engine=typst", "--variable=papersize:a4",
                    "-V", f"template={template}"])
    with open(pdf, "rb") as handle:
        assert handle.read(5) == b"%PDF-"
print("OK PDF export")

assert Spelling.Provider.get_default().supports_language("en_US"), \
    "en_US spell checking unavailable"
print("OK spell checking")
