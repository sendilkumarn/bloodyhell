#!/bin/sh
# Build Ichor.app, a double-clickable macOS bundle.
#
#   ./scripts/bundle.sh            -> ./Ichor.app
#   ./scripts/bundle.sh /Applications
#
# The bundle is unsigned: macOS Gatekeeper will refuse it on first launch.
# Right-click the app and choose Open, or clear the quarantine attribute:
#   xattr -dr com.apple.quarantine Ichor.app
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
dest=${1:-$root}
app="$dest/Ichor.app"

cd "$root"
./build.sh build >/dev/null
[ -f ichor ] || { echo "bundle: build produced no ichor binary" >&2; exit 1; }

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp ichor "$app/Contents/MacOS/ichor"
chmod +x "$app/Contents/MacOS/ichor"
[ -f docs/Ichor.icns ] && cp docs/Ichor.icns "$app/Contents/Resources/Ichor.icns"

version=$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)".*/\1/p' package.blood | head -1)
version=${version:-0.1.0}

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Ichor</string>
  <key>CFBundleDisplayName</key><string>Ichor</string>
  <key>CFBundleIdentifier</key><string>lol.bloodyhell.ichor</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleExecutable</key><string>ichor</string>
  <key>CFBundleIconFile</key><string>Ichor</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
</dict>
</plist>
PLIST

touch "$app"
echo "built $app"
