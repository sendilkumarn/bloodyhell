#!/bin/sh
# Install Ichor's Linux artifacts the way a user does and check they run.
#
#   ./scripts/install-probe.sh dist
#
# Meant for a bare container holding only what the README tells a user to
# install — nothing from the build. Everything here is a mistake this
# repository has actually shipped or nearly shipped:
#
#   * the tarball's binary could not find its renderer, because the build
#     machine's /usr/lib is not anyone else's (0.1.2);
#   * the Homebrew formula dropped lib/libwgpu_native.so entirely, which would
#     have left an installed binary that cannot even load (#76);
#   * the AppImage shipped without a renderer at all (0.1.0, 0.1.1).
#
# It deliberately does not open a window: that needs a display and a Vulkan
# driver, and is the window test's job. What it proves is that the files land
# where the executable looks for them.
set -eu

dist=${1:?usage: install-probe.sh <dist-dir>}
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
arch=${platform#linux-}
version=$(ichor_version "$root")
expected="ichor $version"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

check_version() {
    got=$("$1" --version 2>&1) || {
        echo "install-probe: $2: $1 --version failed:" >&2
        printf '%s\n' "$got" | sed 's/^/install-probe:   /' >&2
        return 1
    }
    [ "$got" = "$expected" ] || {
        echo "install-probe: $2: said '$got', expected '$expected'" >&2
        return 1
    }
    echo "install-probe: $2: ok" >&2
}

# 1. The tarball, unpacked where a user would put it.
tgz="$dist/ichor-$version-$platform.tar.gz"
[ -f "$tgz" ] || { echo "install-probe: no such file: $tgz" >&2; exit 1; }
mkdir -p "$work/tarball"
tar -xzf "$tgz" -C "$work/tarball"
payload="$work/tarball/ichor-$version-$platform"
[ -f "$payload/lib/libwgpu_native.so" ] || {
    echo "install-probe: the tarball has no lib/libwgpu_native.so" >&2
    exit 1
}
check_version "$payload/ichor" "tarball"

# 2. The Homebrew layout: bin/ and lib/ under one prefix, exactly as
#    Formula/ichor.rb installs them. The rpath has to reach one directory up
#    from the binary, which is a different path from the tarball's.
mkdir -p "$work/brew/bin" "$work/brew/lib"
cp "$payload/ichor" "$work/brew/bin/ichor"
cp "$payload/lib/libwgpu_native.so" "$work/brew/lib/"
check_version "$work/brew/bin/ichor" "homebrew layout"

# 3. The AppImage, run as it ships. No FUSE in a container, so it extracts
#    itself first, which is what appimagetool's own runtime does on request.
image="$dist/Ichor-$version-$arch.AppImage"
[ -f "$image" ] || { echo "install-probe: no such file: $image" >&2; exit 1; }
cp "$image" "$work/Ichor.AppImage"
chmod +x "$work/Ichor.AppImage"
if ! got=$(cd "$work" && APPIMAGE_EXTRACT_AND_RUN=1 ./Ichor.AppImage --version 2>&1); then
    echo "install-probe: appimage: --version failed:" >&2
    printf '%s\n' "$got" | sed 's/^/install-probe:   /' >&2
    exit 1
fi
# The runtime prints its own lines when it extracts, so match rather than equal.
case "$got" in
    *"$expected"*) echo "install-probe: appimage: ok" >&2 ;;
    *)
        echo "install-probe: appimage: said '$got', expected '$expected'" >&2
        exit 1 ;;
esac

echo "install-probe: all three install shapes run" >&2
