#!/bin/sh
# Install the wgpu-native release pkg/ui's Linux renderer is built against.
#
#   ./scripts/install-wgpu-native.sh          -> /usr (sudo unless already root)
#   ./scripts/install-wgpu-native.sh /usr/local
#
# pkg/ui wants wgpu-native v29 specifically: it compiles against that ABI and
# nothing else. Pinned by version and by checksum, like every other
# third-party binary this repository fetches.
#
# Into a *system* prefix, deliberately, and not a private one. pkg/ui decides
# whether to compile its renderer with
#
#     __has_include(<webgpu/webgpu.h>) && __has_include(<webgpu/wgpu.h>)
#
# exactly as it does for the Wayland, XCB and Fontconfig headers, which come
# from /usr/include too. Pointing a private prefix at it with BLOOD_CC -I, as
# pkg/ui's README describes for work inside its own repository, does not work
# for a package that merely depends on it: Blood's store sandbox reads the
# files each external package's C sources open and refuses any outside that
# package's root --
#
#     refused external package `ui`: `.../wgpu-native/include/webgpu/webgpu.h`
#     is outside package root `.../pkgs/<hash>`
#
# Linux only. macOS renders through Metal and needs none of this.
set -eu

WGPU_VERSION=29.0.1.1
WGPU_SHA256_x86_64=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
WGPU_SHA256_aarch64=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
case "$platform" in
    linux-x86_64) asset_arch=x86_64; want=$WGPU_SHA256_x86_64 ;;
    linux-arm64) asset_arch=aarch64; want=$WGPU_SHA256_aarch64 ;;
    *) echo "install-wgpu-native: Linux only, not $platform" >&2; exit 1 ;;
esac

prefix=${1:-${ICHOR_WGPU_PREFIX:-/usr}}

# A container job is already root and carries no sudo; a developer's machine
# is neither.
sudo=
if [ "$(id -u)" -ne 0 ]; then
    command -v sudo >/dev/null 2>&1 || {
        echo "install-wgpu-native: $prefix needs root, and sudo is not on PATH" >&2
        echo "install-wgpu-native: pass a prefix you can write to instead" >&2
        exit 1
    }
    sudo=sudo
fi

command -v unzip >/dev/null 2>&1 || {
    echo "install-wgpu-native: unzip is not on PATH" >&2
    exit 1
}

cache=${XDG_CACHE_HOME:-$HOME/.cache}/ichor-packaging
mkdir -p "$cache"
archive="$cache/wgpu-linux-$asset_arch-release-$WGPU_VERSION.zip"
ichor_fetch_verified \
    "https://github.com/gfx-rs/wgpu-native/releases/download/v$WGPU_VERSION/wgpu-linux-$asset_arch-release.zip" \
    "$archive" "$want"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
unzip -q "$archive" -d "$work"

# Only what the build and the shipped artifacts need: the two headers pkg/ui
# includes and the shared library. The 50 MB static archive is not used.
for file in include/webgpu/webgpu.h include/webgpu/wgpu.h lib/libwgpu_native.so; do
    [ -f "$work/$file" ] || {
        echo "install-wgpu-native: $file missing from the release archive" >&2
        exit 1
    }
done
if cmp -s "$work/include/webgpu/webgpu.h" "$prefix/include/webgpu/webgpu.h" &&
   cmp -s "$work/include/webgpu/wgpu.h" "$prefix/include/webgpu/wgpu.h" &&
   cmp -s "$work/lib/libwgpu_native.so" "$prefix/lib/libwgpu_native.so"; then
    echo "install-wgpu-native: verified $WGPU_VERSION in $prefix" >&2
    exit 0
fi
$sudo mkdir -p "$prefix/include/webgpu" "$prefix/lib"
$sudo cp "$work/include/webgpu/webgpu.h" "$work/include/webgpu/wgpu.h" \
    "$prefix/include/webgpu/"
$sudo cp "$work/lib/libwgpu_native.so" "$prefix/lib/"

echo "install-wgpu-native: wgpu-native $WGPU_VERSION in $prefix" >&2
