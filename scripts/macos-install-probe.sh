#!/bin/sh
# Test the signed payload after extraction and on the mounted read-only image.
set -eu
dist=${1:-dist}
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"
version=$(ichor_version "$root")
work=$(mktemp -d)
mounted=false
cleanup() {
    if [ "$mounted" = true ]; then hdiutil detach -quiet "$work/mount" || return 1; fi
    rm -rf "$work"
}
trap cleanup EXIT
check_app() {
    codesign --verify --deep --strict "$1"
    result=$("$1/Contents/MacOS/ichor" --version)
    [ "$result" = "ichor $version" ]
    echo "Verified $result in $1"
}
unzip -q "$dist/ichor-$version-macos-arm64.zip" -d "$work/zip"
check_app "$work/zip/ichor-$version-macos-arm64/Ichor.app"
mkdir "$work/mount"
hdiutil attach -nobrowse -readonly -quiet -mountpoint "$work/mount" "$dist/Ichor-$version-macos-arm64.dmg"
mounted=true
test -L "$work/mount/Applications"
check_app "$work/mount/Ichor.app"
