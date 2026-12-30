#!/bin/sh
# Build Ichor.app, a double-clickable macOS bundle.
#
#   ./scripts/bundle.sh            -> ./Ichor.app
#   ./scripts/bundle.sh /Applications
#
# The bundle carries an ad-hoc signature, which is what lets it run on Apple
# silicon, but it is not signed with a Developer ID and not notarized. macOS
# Gatekeeper therefore refuses it on first launch when it arrives quarantined
# (a browser download, or the DMG). Right-click the app and choose Open, or:
#   xattr -dr com.apple.quarantine Ichor.app
# A `brew install` of the formula does not quarantine, so that route is clean.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

dest=${1:-$root}
app="$dest/Ichor.app"
version=$(ichor_version "$root")

ichor_build "$root"
cd "$root"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp ichor "$app/Contents/MacOS/ichor"
chmod +x "$app/Contents/MacOS/ichor"
[ -f docs/Ichor.icns ] && cp docs/Ichor.icns "$app/Contents/Resources/Ichor.icns"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Ichor</string>
  <key>CFBundleDisplayName</key><string>Ichor</string>
  <key>CFBundleIdentifier</key><string>io.github.sendilkumarn.ichor</string>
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

# Seal the bundle so Contents/ is covered, not just the linker's ad-hoc
# signature on the inner executable. Without a Developer ID this is the most a
# build can do; CODESIGN_IDENTITY overrides it once a certificate exists.
identity=${CODESIGN_IDENTITY:--}
if command -v codesign >/dev/null 2>&1; then
    codesign --force --sign "$identity" --identifier io.github.sendilkumarn.ichor \
        --options runtime --timestamp=none "$app" >/dev/null 2>&1 ||
        codesign --force --sign "$identity" --identifier io.github.sendilkumarn.ichor "$app" >/dev/null 2>&1 ||
        echo "bundle: codesign failed; the bundle stays unsigned" >&2
    codesign --verify --deep --strict "$app" >/dev/null 2>&1 ||
        echo "bundle: codesign --verify did not pass" >&2
else
    echo "bundle: no codesign on PATH; the bundle stays unsigned" >&2
fi

touch "$app"
echo "built $app"
