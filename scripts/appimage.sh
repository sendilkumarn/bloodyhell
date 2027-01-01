#!/bin/sh
# Build a single-file, double-clickable Ichor.AppImage on Linux.
#
#   ./scripts/appimage.sh         -> dist/Ichor-<version>-<arch>.AppImage
#   ./scripts/appimage.sh /tmp/out
#
# The name is `Ichor-<version>-<arch>.AppImage`, not the `ichor-<version>-
# linux-<arch>` the other artifacts use, because appimage.github.io's test
# checks it: an AppImage must not carry `linux` in its name (they all are), and
# a lowercase name marks a command line tool, which Ichor is not.
#
# What this does and does not bundle matters. Every library Ichor links for
# windowing and text — libwayland-client, libxcb, libfontconfig, libfreetype,
# libharfbuzz — is on the AppImage project's excludelist, meaning it must come
# from the host or font rendering and display break. So the AppImage is not a
# dependency-free build: it bundles only the direct dependencies that are safe
# to carry (libxkbcommon, libdbus-1 and friends) and still needs the host to
# provide the rest, exactly as the plain tarball does. What it buys is one
# executable file, a desktop entry and an icon.
set -eu

APPIMAGETOOL_VERSION=1.9.1
APPIMAGETOOL_SHA256_x86_64=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
APPIMAGETOOL_SHA256_aarch64=f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
case "$platform" in
    linux-x86_64) tool_arch=x86_64; tool_sha=$APPIMAGETOOL_SHA256_x86_64 ;;
    linux-arm64) tool_arch=aarch64; tool_sha=$APPIMAGETOOL_SHA256_aarch64 ;;
    *) echo "appimage: Linux only, not $platform" >&2; exit 1 ;;
esac

version=$(ichor_version "$root")
out=${1:-$root/dist}
image="$out/Ichor-$version-${platform#linux-}.AppImage"

ichor_build "$root"
cd "$root"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
appdir="$work/Ichor.AppDir"

mkdir -p "$appdir/usr/bin" "$appdir/usr/lib" \
    "$appdir/usr/share/applications" \
    "$appdir/usr/share/icons/hicolor/512x512/apps"

cp ichor "$appdir/usr/bin/ichor"
chmod +x "$appdir/usr/bin/ichor"
cp docs/images/ichor-icon.png "$appdir/usr/share/icons/hicolor/512x512/apps/ichor.png"
cp docs/images/ichor-icon.png "$appdir/ichor.png"

# Bundle only our own NEEDED entries, so nothing arrives by accident through a
# transitive closure. Anything on the AppImage excludelist, and the C runtime,
# has to come from the host.
if command -v objdump >/dev/null 2>&1; then
    needed=$(objdump -p ichor | awk '/NEEDED/ { print $2 }')
else
    echo "appimage: no objdump on PATH; bundling no libraries" >&2
    needed=
fi
bundled=0
total=0
for lib in $needed; do
    total=$((total + 1))
    case "$lib" in
        libc.so.* | libm.so.* | libdl.so.* | libpthread.so.* | librt.so.* | ld-linux*)
            continue ;;
        libstdc++.so.* | libgcc_s.so.*)
            continue ;;
        libxcb.so.* | libX11* | libwayland-* | libfontconfig.so.* | libfreetype.so.* | libharfbuzz.so.*)
            continue ;;
        libGL* | libEGL* | libgbm* | libdrm* | libglapi*)
            continue ;;
    esac
    path=$(ldd ichor | awk -v want="$lib" '$1 == want { print $3 }' | head -1)
    if [ -n "$path" ] && [ -f "$path" ]; then
        cp -L "$path" "$appdir/usr/lib/"
        echo "appimage: bundled $lib" >&2
        bundled=$((bundled + 1))
    else
        echo "appimage: could not resolve $lib; leaving it to the host" >&2
    fi
done
echo "appimage: bundled $bundled of $total NEEDED libraries; the rest come from the host" >&2

cp packaging/ichor.desktop "$appdir/ichor.desktop"
cp packaging/ichor.desktop "$appdir/usr/share/applications/ichor.desktop"

cat > "$appdir/AppRun" <<'APPRUN'
#!/bin/sh
here=$(dirname "$(readlink -f "$0")")
export LD_LIBRARY_PATH="$here/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
# The spec's default when XDG_DATA_DIRS is unset is /usr/local/share:/usr/share,
# and prepending to an unset variable replaces that default rather than adding
# to it. The Vulkan loader finds its drivers through this: an ICD manifest
# lives in /usr/share/vulkan/icd.d, and the loader reads XDG_DATA_DIRS instead
# of the default when it is set. Dropping it therefore hid every driver on the
# host and Ichor exited with "no Vulkan graphics adapter" — on exactly the
# minimal sessions, and sandboxes like the catalog's, where the variable is
# unset.
export XDG_DATA_DIRS="$here/usr/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
exec "$here/usr/bin/ichor" "$@"
APPRUN
chmod +x "$appdir/AppRun"

# The renderer is the one bundled library the AppImage cannot open a window
# without, and `optional=wgpu_native` means a build that missed it still
# produces a working-looking binary. ichor_build already refused such a binary;
# this confirms the library travelled with it rather than staying on the build
# machine, where the NEEDED entry would point at nothing.
if [ ! -f "$appdir/usr/lib/libwgpu_native.so" ]; then
    echo "appimage: libwgpu_native.so is not in the AppDir; the AppImage would" >&2
    echo "appimage: start, answer --version, and exit 2 without a window" >&2
    exit 1
fi
# AppRun puts usr/lib on LD_LIBRARY_PATH already; this makes the executable
# find the renderer on its own as well, so extracting the AppImage and running
# usr/bin/ichor directly works too.
# shellcheck disable=SC2016 # $ORIGIN is for the loader, not the shell
ichor_set_rpath "$appdir/usr/bin/ichor" '$ORIGIN/../lib'

# Before packaging, not after: an AppImage that asks the host for a glibc newer
# than the oldest Ubuntu LTS in standard support does not start on
# appimage.github.io's test system, and nothing else in the build would say so.
"$root/scripts/glibc-floor.sh" "$appdir"

cache=${XDG_CACHE_HOME:-$HOME/.cache}/ichor-packaging
mkdir -p "$cache"
tool="$cache/appimagetool-$APPIMAGETOOL_VERSION-$tool_arch.AppImage"
ichor_fetch_verified \
    "https://github.com/AppImage/appimagetool/releases/download/$APPIMAGETOOL_VERSION/appimagetool-$tool_arch.AppImage" \
    "$tool" "$tool_sha"
chmod +x "$tool"

mkdir -p "$out"
rm -f "$image"
# CI runners have no FUSE, so both appimagetool and the image it writes have to
# run by extracting themselves first.
ARCH=$tool_arch APPIMAGE_EXTRACT_AND_RUN=1 "$tool" "$appdir" "$image"
chmod +x "$image"

echo "built $image"
