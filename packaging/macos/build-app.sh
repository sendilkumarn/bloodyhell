#!/bin/sh
# Build Ichor.app and Ichor-<version>-macos-arm64.dmg on Apple silicon macOS.
#
#   ./packaging/macos/build-app.sh          -> ./Ichor.app + ./dist/Ichor-<version>-macos-arm64.dmg
#   ./packaging/macos/build-app.sh /Applications
set -eu

root=$(cd "$(dirname "$0")/../.." && pwd)
dest=${1:-$root}

"$root/scripts/bundle.sh" "$dest"
if [ "$dest" = "$root" ]; then
    "$root/scripts/dmg.sh"
fi
