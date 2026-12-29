#!/bin/sh
# Build a distributable disk image around Ichor.app.
#
#   ./scripts/dmg.sh              -> dist/Ichor-<version>-macos-arm64.dmg
#   ./scripts/dmg.sh /tmp/out
#
# The image holds Ichor.app beside a symlink to /Applications, so the window
# that opens on mount is a drag-to-install window. The app inside is ad-hoc
# signed only: see scripts/bundle.sh for what that means on first launch.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
[ "$platform" = macos-arm64 ] || { echo "dmg: macOS only, not $platform" >&2; exit 1; }

version=$(ichor_version "$root")
out=${1:-$root/dist}
dmg="$out/Ichor-$version-$platform.dmg"

"$root/scripts/bundle.sh" >/dev/null

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT HUP INT TERM

cp -R "$root/Ichor.app" "$staging/Ichor.app"
ln -s /Applications "$staging/Applications"
cp "$root/LICENSE" "$staging/LICENSE"
# mktemp makes the staging directory private; the volume root inherits those
# bits, and a 0700 root would hide the app from every other account.
chmod 755 "$staging"

mkdir -p "$out"
rm -f "$dmg"
hdiutil create \
    -volname "Ichor $version" \
    -srcfolder "$staging" \
    -fs HFS+ \
    -format UDZO \
    -ov -quiet \
    "$dmg"

echo "built $dmg"
