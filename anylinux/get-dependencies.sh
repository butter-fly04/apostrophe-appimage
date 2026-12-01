#!/bin/sh
# Runs as root inside the Arch Linux container.
set -eu

: "${TAG:?set TAG to an upstream tag such as v3.5}"

PANDOC_VERSION=3.12
TYPST_VERSION=0.15.1
REVEALJS_VERSION=6.0.2
WORK=$(mktemp -d)

echo "== Install packages"
pacman -Syu --needed --noconfirm \
	base-devel git meson ninja gettext appstream desktop-file-utils wget \
	xorg-server-xvfb xorg-xauth \
	python python-gobject python-cairo python-regex python-chardet \
	python-pypandoc \
	glib2 glib2-devel gobject-introspection gtk4 libadwaita gtksourceview5 libspelling \
	webkitgtk-6.0 glib-networking gsettings-desktop-schemas libproxy dconf \
	bubblewrap xdg-dbus-proxy \
	enchant hunspell hunspell-en_us hunspell-en_gb \
	adwaita-icon-theme hicolor-icon-theme ttf-fira-sans ttf-fira-mono

# Must come after every pacman -S, or pacman restores the large packages
echo "== Install slimmed packages"
get-debloated-pkgs --add-common --prefer-nano

echo "== Build Apostrophe $TAG"
git clone --depth 1 --branch "$TAG" \
	https://gitlab.gnome.org/World/apostrophe.git "$WORK/src"
meson setup "$WORK/build" "$WORK/src" --prefix=/usr --buildtype=release
ninja -C "$WORK/build"
ninja -C "$WORK/build" install

echo "== Make installed paths relocatable"
python3 - <<'PY'
import glob, pathlib, re, sys

files = [pathlib.Path("/usr/bin/apostrophe")]
files += map(pathlib.Path, glob.glob(
    "/usr/lib/python3*/site-packages/apostrophe/config.py"))
if len(files) != 2:
    sys.exit(f"expected launcher and config.py, found {files}")

for path in files:
    text = path.read_text()
    # '/usr/share/x' becomes sys.prefix + '/share/x'
    text, count = re.subn(r"""(['"])/usr/share/""",
                          r"__import__('sys').prefix + \1/share/", text)
    if count == 0:
        sys.exit(f"no /usr/share path found in {path}; check upstream changes")
    path.write_text(text)
    print(f"patched {count} path(s) in {path}")
PY

echo "== Add reveal.js (slideshow export)"
wget -q -O "$WORK/reveal.tar.gz" \
	"https://github.com/hakimel/reveal.js/archive/refs/tags/$REVEALJS_VERSION.tar.gz"
rjs=/usr/share/apostrophe/libs/reveal.js
mkdir -p "$rjs"
tar -xzf "$WORK/reveal.tar.gz" -C "$rjs" --strip-components=1
rm -rf "$rjs/examples" "$rjs/test" "$rjs/react" "$rjs/scripts" \
	"$rjs/demo.html" "$rjs/package-lock.json"

echo "== Add static pandoc and typst"
wget -q -O "$WORK/pandoc.tar.gz" \
	"https://github.com/jgm/pandoc/releases/download/$PANDOC_VERSION/pandoc-$PANDOC_VERSION-linux-amd64.tar.gz"
mkdir "$WORK/pandoc"
tar -xzf "$WORK/pandoc.tar.gz" -C "$WORK/pandoc" --strip-components=1
install -Dm755 "$WORK/pandoc/bin/pandoc" /usr/bin/pandoc

wget -q -O "$WORK/typst.tar.xz" \
	"https://github.com/typst/typst/releases/download/v$TYPST_VERSION/typst-x86_64-unknown-linux-musl.tar.xz"
mkdir "$WORK/typst"
tar -xJf "$WORK/typst.tar.xz" -C "$WORK/typst" --strip-components=1
install -Dm755 "$WORK/typst/typst" /usr/bin/typst

echo "${TAG#v}" > "$HOME/version"
