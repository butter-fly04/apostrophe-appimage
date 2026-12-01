#!/bin/sh
# Bundles the installed app with quick-sharun and packs the AppImage.
set -eu

: "${TAG:?}"
: "${GITHUB_REPOSITORY:=butter-fly04/apostrophe-appimage}"
ARCH=$(uname -m)
APP_ID=org.gnome.gitlab.somas.Apostrophe

export ARCH
export OUTPATH=./dist
export OUTNAME="Apostrophe-Anylinux-${TAG#v}-$ARCH.AppImage"
export DESKTOP=/usr/share/applications/$APP_ID.desktop
export ICON=/usr/share/icons/hicolor/scalable/apps/$APP_ID.svg
export MAIN_BIN=apostrophe
export DEPLOY_PYTHON=1
export STRACE_TIME=5
# Point updates at this release only, never at the Fedora build's "latest"
export UPINFO="gh-releases-zsync|${GITHUB_REPOSITORY%/*}|${GITHUB_REPOSITORY#*/}|anylinux-$TAG|Apostrophe-Anylinux-*-$ARCH.AppImage.zsync"
# Enchant has built-in /usr paths that must be redirected
export PATH_MAPPING_HARDCODED='libenchant-2.so* enchant_hunspell.so'

FONT_DIRS=$(pacman -Qlq ttf-fira-sans ttf-fira-mono \
	| grep -E '\.(ttf|otf)$' | sed 's|/[^/]*$||' | sort -u)
[ -n "$FONT_DIRS" ] || { echo "Fira fonts not found" >&2; exit 1; }

# $FONT_DIRS is intentionally unquoted: one argument per directory
quick-sharun \
	/usr/bin/apostrophe                     \
	/usr/bin/pandoc                         \
	/usr/bin/typst                          \
	/usr/lib/libgtk-4.so*                   \
	/usr/lib/libadwaita-1.so*               \
	/usr/lib/libgtksourceview-5.so*         \
	/usr/lib/libspelling-1.so*              \
	/usr/lib/libwebkitgtk-6.0.so*           \
	/usr/lib/libjavascriptcoregtk-6.0.so*   \
	/usr/lib/libgirepository*.so*           \
	/usr/lib/libenchant-2.so*               \
	/usr/lib/enchant-2/enchant_hunspell.so  \
	/usr/share/apostrophe                   \
	/usr/share/gtksourceview-5              \
	/usr/share/hunspell                     \
	$FONT_DIRS

echo 'TYPST_FONT_PATHS=${SHARUN_DIR}/share/fonts' >> ./AppDir/.env

quick-sharun --make-appimage
