#!/bin/sh
# Regenerate every raster form of the icon from docs/images/ichor-icon.svg.
#
#   ./scripts/icons.sh
#
# Writes docs/images/ichor-icon.png (512), docs/images/ichor-icon-128.png and
# docs/Ichor.icns. Run it after editing the SVG; the rasters are committed so
# that building Ichor needs no SVG renderer.
#
# Needs rsvg-convert (brew install librsvg) and iconutil (macOS).
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
svg="$root/docs/images/ichor-icon.svg"

command -v rsvg-convert >/dev/null 2>&1 || {
    echo "icons: rsvg-convert is not on PATH (brew install librsvg)" >&2
    exit 1
}

render() {
    rsvg-convert -w "$1" -h "$1" "$svg" -o "$2"
}

render 512 "$root/docs/images/ichor-icon.png"
render 128 "$root/docs/images/ichor-icon-128.png"
echo "icons: wrote docs/images/ichor-icon.png and ichor-icon-128.png"

if ! command -v iconutil >/dev/null 2>&1; then
    echo "icons: no iconutil (macOS only); leaving Ichor.icns alone" >&2
    exit 0
fi

# An .icns needs every slot Finder, the Dock and Spotlight ask for; a missing
# one silently falls back to a blurry upscale.
set="$root/docs/Ichor.iconset"
rm -rf "$set"
mkdir -p "$set"
render 16 "$set/icon_16x16.png"
render 32 "$set/icon_16x16@2x.png"
render 32 "$set/icon_32x32.png"
render 64 "$set/icon_32x32@2x.png"
render 128 "$set/icon_128x128.png"
render 256 "$set/icon_128x128@2x.png"
render 256 "$set/icon_256x256.png"
render 512 "$set/icon_256x256@2x.png"
render 512 "$set/icon_512x512.png"
render 1024 "$set/icon_512x512@2x.png"

iconutil --convert icns --output "$root/docs/Ichor.icns" "$set"
rm -rf "$set"
echo "icons: wrote docs/Ichor.icns"
