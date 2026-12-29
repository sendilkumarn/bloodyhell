#!/bin/sh
# Write the body of a GitHub Release to stdout.
#
#   ./scripts/release-notes.sh <version> <SHA256SUMS.txt>
#
# The changelog section for the version is used when CHANGELOG.md has one, so
# the notes say what changed rather than only how to install it.
set -eu

version=${1:?usage: release-notes.sh <version> <SHA256SUMS.txt>}
sums=${2:?usage: release-notes.sh <version> <SHA256SUMS.txt>}
root=$(cd "$(dirname "$0")/.." && pwd)
repo=${ICHOR_REPO:-sendilkumarn/bloodyhell}
# Homebrew addresses a tap by its repository name minus the homebrew- prefix,
# so sendilkumarn/homebrew-tap is installed from as sendilkumarn/tap.
tap_repo=${HOMEBREW_TAP_REPO:-sendilkumarn/homebrew-tap}
tap_owner=${tap_repo%%/*}
tap_name=${tap_repo#*/}
tap="$tap_owner/${tap_name#homebrew-}"

if [ -f "$root/CHANGELOG.md" ]; then
    section=$(awk -v v="## $version" '
        $0 ~ "^" v " " || $0 == v { inside = 1; next }
        inside && /^## / { exit }
        # Drop the blank lines that sit between the heading and the first item,
        # so the notes do not open on empty lines.
        inside && started == 0 && /^[[:space:]]*$/ { next }
        inside { started = 1; print }
    ' "$root/CHANGELOG.md")
    if [ -n "$(printf '%s' "$section" | tr -d '[:space:]')" ]; then
        printf '%s\n\n' "$section"
    fi
fi

cat <<MD
## Install

Homebrew, on Apple silicon macOS and on Linux:

\`\`\`sh
brew install $tap/ichor
\`\`\`

Or take an artifact below. On Linux, mark the AppImage executable first
(\`chmod +x\`) — GitHub release downloads never carry the bit.

## Artifacts

| Platform | File | Notes |
|---|---|---|
| macOS (Apple silicon) | \`Ichor-$version-macos-arm64.dmg\` | drag to Applications |
| macOS (Apple silicon) | \`ichor-$version-macos-arm64.zip\` | the app bundle and docs |
| Linux x86_64 | \`ichor-$version-linux-x86_64.tar.gz\` | binary, uses the host's libraries |
| Linux x86_64 | \`ichor-$version-linux-x86_64.AppImage\` | one file, desktop entry included |
| Linux arm64 | \`ichor-$version-linux-arm64.tar.gz\` | binary, uses the host's libraries |
| Linux arm64 | \`ichor-$version-linux-arm64.AppImage\` | one file, desktop entry included |

There is no Intel Mac build. Blood publishes no \`macos-x86_64\` toolchain and
\`blood build --target\` offers no such triple, so one cannot be produced from
any machine.

## macOS and Gatekeeper

The app is ad-hoc signed but is **not** signed with a Developer ID and **not**
notarized. A copy that arrives quarantined — from the DMG or the zip — is
refused on first launch. Right-click it and choose Open, or clear the flag:

\`\`\`sh
xattr -dr com.apple.quarantine /Applications/Ichor.app
\`\`\`

Installing through Homebrew does not set that flag, so that route needs none of
this. Homebrew stopped accepting casks that fail Gatekeeper checks on
2026-09-01, which is why Ichor ships as a formula rather than a cask.

## Linux runtime libraries

The binary links the host's windowing and text stack. On Debian or Ubuntu:

\`\`\`sh
sudo apt install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 \\
  libharfbuzz0b libfontconfig1 libfreetype6 libdbus-1-3
\`\`\`

\`DEPENDENCIES.txt\` inside each tarball records what that build actually links.

## Provenance

Every artifact carries a signed build attestation naming the workflow and the
commit that produced it. Verify one with the GitHub CLI:

\`\`\`sh
gh attestation verify ichor-$version-linux-x86_64.tar.gz --repo $repo
\`\`\`

## Checksums

\`\`\`
$(cat "$sums")
\`\`\`

---

Ichor is an experiment, not a product. See
[KNOWN-ISSUES.md](https://github.com/$repo/blob/v$version/KNOWN-ISSUES.md).
MD
