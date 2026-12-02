# Apostrophe AppImage

Self-contained AppImage builds for [Apostrophe](https://gitlab.gnome.org/World/apostrophe),
a GTK4/libadwaita Markdown editor.

Two builds are published from `main`:

| Build | Best for | Build environment | glibc | Release |
| --- | --- | --- | --- | --- |
| Fedora 44 | Fedora 44, Ubuntu 26.04, Linux Mint 27 or newer | Fedora 44 in rootless Podman | Host, 2.43+ | [`v3.5`](https://github.com/butter-fly04/apostrophe-appimage/releases/tag/v3.5) (**Latest**) |
| Anylinux portable | Older distributions, or when the Fedora build reports a glibc error | Arch Linux container with `quick-sharun` | Bundled | [`anylinux-v3.5`](https://github.com/butter-fly04/apostrophe-appimage/releases/tag/anylinux-v3.5) |

The Fedora 44 build is the primary release and remains the repository's
**Latest** release. The portable build is published beside it under its own
tag and is deliberately not marked Latest.

## Install

Download the build that matches your system from the releases page:

- **[Latest release](https://github.com/butter-fly04/apostrophe-appimage/releases/latest)**
  — the Fedora 44 build. Use this on Fedora 44, Ubuntu 26.04, Linux Mint 27,
  or any distribution with glibc 2.43 or newer. It uses the host glibc and
  graphics stack.
- **[Portable Anylinux release](https://github.com/butter-fly04/apostrophe-appimage/releases/tag/anylinux-v3.5)**
  — the portable build. Use this on older distributions, or whenever the
  Fedora build fails with a glibc version error. It bundles glibc and the
  graphics libraries.

```bash
chmod +x Apostrophe-*.AppImage
./Apostrophe-*.AppImage
```

Both releases include a SHA-256 checksum. The portable release also includes a
`.zsync` file for delta updates. See
[all releases](https://github.com/butter-fly04/apostrophe-appimage/releases)
for older versions.

## Layout

```
.github/workflows/build.yml           Fedora 44 CI: build, test, release
.github/workflows/build-anylinux.yml  Portable Anylinux CI: build, test, release
build.sh                              Fedora host driver: source checkout + container build
packaging/
  Containerfile.fedora44              Fedora build image with compile/runtime dependencies
  inner-build.sh                      Runs inside the container: build + assemble AppDir
  latest-tag.sh                       Finds the newest upstream version tag
  bundle-libs.py                      Copies the ELF dependency closure without glibc
  patch-webkit.py                     Relocates WebKitGTK helper-process lookup
  patch-config.py                     Makes installed Apostrophe paths relocatable
  AppRun                              Runtime environment and launcher
  test-appimage.sh                    Clean-container smoke test
anylinux/
  get-dependencies.sh                 Installs packages and builds Apostrophe in Arch
  make-appimage.sh                    Bundles with quick-sharun and packs the AppImage
  tests/selftest.py                   Headless import, export and spell-check test
  tests/webkit_test.py                WebKit preview test under a virtual display
src/                                  Apostrophe source checkout (created by build.sh)
tools/                                AppImage tooling (downloaded on first build)
work/fedora44/                        Build tree, AppDir and temporary files
dist/                                 Output AppImages
```

`src/`, `work/`, `tools/` and `dist/` are generated and git-ignored.

## Build

### Fedora 44

```bash
./build.sh fedora44
```

Produces `dist/Apostrophe-<version>-fedora44-x86_64.AppImage` (about 191 MB).

The upstream tag is pinned to `v3.5` by default. Override it for another
release:

```bash
APOSTROPHE_TAG=v3.6 ./build.sh fedora44
```

`BASE_IMAGE` defaults to `quay.io/fedora/fedora:44`; set it to reuse another
Fedora 44 build image. Use `FORCE_IMAGE=1 ./build.sh fedora44` to rebuild the
Podman image when the `Containerfile` changes.

The output uses zstd level 19. Override the level with
`APPIMAGE_COMPRESS_LEVEL=<1-22>` if needed; the bundled `appimagetool` supports
only zstd.

### Portable Anylinux build

The portable build runs in the pkgforge Arch Linux container. From the
repository root:

```bash
podman run --rm -it -v "$PWD:/work:Z" -w /work -e TAG=v3.5 \
  ghcr.io/pkgforge-dev/archlinux:latest sh

# Inside the container:
pacman -Sy --noconfirm wget
wget -O /tmp/setup.sh \
  https://raw.githubusercontent.com/pkgforge-dev/anylinux-setup-action/ba7321e11074f9e387a0634e653d09b115d576cd/setup.sh
sh /tmp/setup.sh
sh anylinux/get-dependencies.sh
sh anylinux/make-appimage.sh
quick-sharun --test ./dist/*.AppImage
```

Produces `dist/Apostrophe-Anylinux-<version>-x86_64.AppImage` and its `.zsync`
file (about 159 MiB). CI also writes the `.sha256` file.

The portable build follows the
[Anylinux AppImages](https://github.com/pkgforge-dev/Anylinux-AppImages)
`quick-sharun` model. See [BUILD-PROCESS.md](BUILD-PROCESS.md) for the complete
Fedora 44 recipe and design notes.

## GitHub Actions

The Fedora workflow (`.github/workflows/build.yml`) runs on every push to
`main` that changes the Fedora build, weekly on a schedule, and on demand. It:

1. Resolves the newest Apostrophe tag from `packaging/latest-tag.sh`.
2. Skips the build if a GitHub release for that tag already exists (scheduled
   runs only).
3. Builds the AppImage in rootless Podman and smoke-tests it in clean Fedora 44
   and Ubuntu 26.04 containers.
4. Publishes the AppImage and its SHA-256 as a GitHub release tagged with the
   upstream tag. This release is marked **Latest**.

The portable workflow (`.github/workflows/build-anylinux.yml`) runs on changes
to `anylinux/` or its own workflow file, and on demand. It builds in an Arch
Linux container, tests the AppImage in bare Ubuntu 20.04, Ubuntu 22.04,
Debian 12 and Fedora latest containers, and publishes a separate release
tagged `anylinux-<upstream-tag>`. That release is never marked Latest.

To publish a portable release, run it by hand from `main` with **release**
ticked:

```bash
gh workflow run build-anylinux.yml --ref main -f tag=v3.5 -f release=true
```

Use **Actions → Build Apostrophe Anylinux AppImage → Run workflow** in the web
UI. Use **Actions → Build Apostrophe AppImage → Run workflow** for the Fedora
build.

The workflows install Podman on the disposable GitHub runner only. Local
builds still use your existing rootless Podman and do not modify the host.

## Test

Fedora 44 build:

```bash
# Headless import/version check inside a clean Fedora 44 container
packaging/test-appimage.sh dist/Apostrophe-*-fedora44-x86_64.AppImage

# Same check on the minimum supported target
TEST_IMAGE=ubuntu:26.04 packaging/test-appimage.sh dist/Apostrophe-*-fedora44-x86_64.AppImage

# On a graphical host: start WebKit's helper processes and load a page
./dist/Apostrophe-*-fedora44-x86_64.AppImage --apostrophe-webkit-self-test

# Normal launch
./dist/Apostrophe-*-fedora44-x86_64.AppImage
```

Portable build:

```bash
# Headless imports, bundled paths, pandoc, PDF export and spell checking
./dist/Apostrophe-Anylinux-*-x86_64.AppImage \
  python3 anylinux/tests/selftest.py

# WebKit preview on a machine with a display (or under xvfb-run)
./dist/Apostrophe-Anylinux-*-x86_64.AppImage \
  python3 anylinux/tests/webkit_test.py
```

CI runs both portable tests in bare Ubuntu 20.04, Ubuntu 22.04, Debian 12 and
Fedora latest containers. The portable build has also been verified on real
Fedora 44 and Linux Mint 22.3 systems.

## Portability model

### Fedora 44 build

Bundled:

- Python 3.14 (interpreter, standard library and extension modules),
  PyGObject, GTK4, libadwaita, GtkSourceView 5, libspelling, WebKitGTK 6.0.
- WebKit's helper processes (`WebKitWebProcess`, `WebKitNetworkProcess`,
  `WebKitGPUProcess`) and injected bundle, plus the `bwrap` and
  `xdg-dbus-proxy` helpers used by its sandbox.
- Glycin image loaders and their configuration, libproxy modules.
- GLib schemas, GIR typelibs, GdkPixbuf loaders, GIO modules, GtkSourceView
  language data, icons, fonts, translations and Hunspell dictionaries.
- Static upstream `pandoc` 3.12 and `typst` 0.15.1, and reveal.js 6.0.2.

Not bundled:

- glibc, the ELF loader and kernel-facing NSS libraries. The AppImage uses the
  host glibc and therefore needs a host at least as new as the build target.
- Graphics drivers (Mesa, Vulkan, libdrm). The host stack is used.

WebKitGTK 2.52+ removed `WEBKIT_EXEC_PATH`, so `patch-webkit.py` rewrites the
compiled-in helper directory, injected-bundle path, `/usr/bin/bwrap` and
`/usr/bin/xdg-dbus-proxy` strings to short fixed `/tmp` names. `AppRun`
re-points those symlinks at the current AppImage mount before launching.
`patch-config.py` rewrites Apostrophe's Meson-installed `/usr` paths to be
`$APPDIR`-relative at runtime.

### Portable Anylinux build

`quick-sharun` collects the ELF closure and bundles glibc, the ELF loader,
Mesa, WebKitGTK's helper processes and sandbox helpers, GIR typelibs, GIO
modules, GSettings schemas, GtkSourceView data, Hunspell dictionaries, fonts
and the pinned static `pandoc` and `typst` tools. The AppImage uses a DwarFS
filesystem with zstd compression and includes a `.zsync` file for updates.

The installed Apostrophe launcher and `config.py` are rewritten so their
`/usr/share` paths resolve through `sys.prefix`. Enchant's compiled-in
`/usr/lib` and `/usr/share` paths are redirected by `quick-sharun`, so spell
checking works from the bundled Hunspell provider without any host Enchant
plugins.

## Caveats

### Fedora 44 build

- Requires glibc 2.43 or newer.
- The fixed `/tmp` symlinks are per-user; a second user running a different
  Apostrophe AppImage at the same time is rejected with an explicit error.
- WebKit sandboxing requires unprivileged user namespaces, which are enabled by
  default on Fedora. Set `APOSTROPHE_NO_WEBKIT_SANDBOX=1` to disable it.
- `libenchant` provider lookup uses a compiled-in library directory. On a
  non-Fedora host without `enchant-2` in the matching location, spell checking
  may be unavailable even though dictionaries are bundled. Use the portable
  build if this affects you.
- Rendering issues with unusual GPU drivers can be worked around with
  `APOSTROPHE_DISABLE_DMABUF=1`.

### Portable Anylinux build

- The portable AppImage takes longer to extract at startup than the Fedora
  build because it bundles glibc and the graphics stack.
- WebKit sandboxing requires unprivileged user namespaces. Set
  `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1` only to diagnose a sandbox
  problem.
- Rendering issues with unusual GPU drivers can be diagnosed with
  `WEBKIT_DISABLE_DMABUF_RENDERER=1`.

## Releases

- [`v3.5`](https://github.com/butter-fly04/apostrophe-appimage/releases/tag/v3.5)
  — Fedora 44 build, marked **Latest**.
- [`anylinux-v3.5`](https://github.com/butter-fly04/apostrophe-appimage/releases/tag/anylinux-v3.5)
  — portable build with bundled glibc, not marked Latest.

The portable release is intentionally separate so the Fedora 44 release and
its **Latest** status stay unchanged.
