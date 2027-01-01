#!/bin/sh
# Build every release artifact for the host platform into dist/.
#
#   ./scripts/dist.sh             -> dist/
#   ./scripts/dist.sh /tmp/out
#
# On macOS arm64:   Ichor-<v>-macos-arm64.dmg, ichor-<v>-macos-arm64.zip
# On Linux:         ichor-<v>-linux-<arch>.tar.gz, Ichor-<v>-<arch>.AppImage
#
# Each run also writes SHA256SUMS-<platform>.txt; the release workflow
# concatenates the per-platform files into one SHA256SUMS.txt.
#
# There is deliberately no macOS x86_64 output: Blood publishes no
# macos-x86_64 toolchain and offers no such --target, so Intel Macs cannot be
# built for from any machine.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
version=$(ichor_version "$root")
out=${1:-$root/dist}
mkdir -p "$out"

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT HUP INT TERM
payload="$staging/ichor-$version-$platform"
mkdir -p "$payload"

echo "dist: ichor $version for $platform"

case "$platform" in
macos-arm64)
    "$root/scripts/bundle.sh" >/dev/null
    cp -R "$root/Ichor.app" "$payload/Ichor.app"
    cp "$root/LICENSE" "$root/README.md" "$payload/"

    zip="$out/ichor-$version-$platform.zip"
    rm -f "$zip"
    # zip -y -X, not ditto: ditto needs --sequesterRsrc to keep the signature
    # verifiable, and that adds a __MACOSX entry which both litters the archive
    # and costs Homebrew its single root-directory strip. Plain zip carries the
    # executable bits (-y keeps symlinks, -X drops the extra attributes) and
    # `codesign --verify --deep --strict` still passes on the round trip,
    # because the signature lives in the Mach-O and Contents/_CodeSignature.
    (cd "$staging" && zip -q -r -y -X "$zip" "ichor-$version-$platform")
    echo "dist: built $zip"

    "$root/scripts/dmg.sh" "$out" >/dev/null
    echo "dist: built $out/Ichor-$version-$platform.dmg"
    ;;
linux-*)
    ichor_build "$root"
    cd "$root"

    cp ichor "$payload/ichor"
    chmod +x "$payload/ichor"
    cp LICENSE packaging/LICENSE.wgpu-native README.md "$payload/"

    # The renderer travels with the binary so the tarball runs where it is
    # unpacked. Without it ichor answers --version and then exits 2 without a
    # window; ichor_build has already refused a build with no renderer at all,
    # so this only has to find what it linked.
    #
    # The build links it from /usr/lib and records no rpath, which is right for
    # the build machine and useless on anyone else's, so the copy in the
    # tarball is repointed. Two entries, because the tarball is unpacked into
    # two different shapes: as it ships, `ichor` sits beside `lib/`; Homebrew
    # installs the binary into `bin/` and the library into `lib/`, one level
    # up. One rpath list covers both and keeps the formula from having to
    # rewrite anything. patchelf rather than a link flag: Blood allows
    # -Wl,-rpath only for system directories and refuses $ORIGIN outright, so
    # this cannot be asked of the linker.
    wgpu=$(ldd ichor | awk '$1 ~ /^libwgpu_native/ { print $3 }' | head -1)
    if [ -z "$wgpu" ] || [ ! -f "$wgpu" ]; then
        echo "dist: cannot resolve libwgpu_native.so from the binary" >&2
        exit 1
    fi
    mkdir -p "$payload/lib"
    cp -L "$wgpu" "$payload/lib/"
    # shellcheck disable=SC2016 # $ORIGIN is for the loader, not the shell
    ichor_set_rpath "$payload/ichor" '$ORIGIN/lib:$ORIGIN/../lib'
    cp docs/images/ichor-icon.png "$payload/ichor-icon.png"
    cp packaging/ichor.desktop "$payload/ichor.desktop"

    # Record what the binary actually needs rather than documenting a guess.
    {
        echo "Shared libraries ichor $version links on $platform."
        echo "These come from the host; install your distribution's packages for them."
        echo
        ldd ichor 2>/dev/null || echo "(ldd unavailable at build time)"
    } > "$payload/DEPENDENCIES.txt"

    tgz="$out/ichor-$version-$platform.tar.gz"
    rm -f "$tgz"
    tar -czf "$tgz" -C "$staging" "ichor-$version-$platform"
    echo "dist: built $tgz"

    "$root/scripts/appimage.sh" "$out" >/dev/null
    echo "dist: built $out/Ichor-$version-${platform#linux-}.AppImage"
    ;;
*)
    echo "dist: nothing to build for $platform" >&2
    exit 1
    ;;
esac

sums="$out/SHA256SUMS-$platform.txt"
rm -f "$sums"
cd "$out"
for file in *; do
    case "$file" in
        SHA256SUMS*) continue ;;
    esac
    [ -f "$file" ] || continue
    printf '%s  %s\n' "$(ichor_sha256 "$file")" "$file" >> "$sums"
done

echo "dist: wrote $sums"
cat "$sums"
