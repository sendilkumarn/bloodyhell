#!/bin/sh
# Move the tree to a new version, in every place that records one.
#
#   ./scripts/bump-version.sh 0.2.0
#
# Touches package.blood, main.blood's VERSION constant and CHANGELOG.md. It
# does not commit, tag or push: the release-prep workflow opens a pull request
# with the result, so a version change is reviewed like any other change.
set -eu

next=${1:?usage: bump-version.sh <version>}
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

case "$next" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) echo "bump: '$next' is not MAJOR.MINOR.PATCH" >&2; exit 1 ;;
esac
# Blood refuses a package version whose parts exceed 65535, because Windows
# VERSIONINFO cannot hold them.
for part in $(printf '%s\n' "$next" | tr '.' ' '); do
    case "$part" in
        *[!0-9]*) echo "bump: '$next' has a non-numeric part" >&2; exit 1 ;;
    esac
    if [ "$part" -gt 65535 ]; then
        echo "bump: '$next' has a part above 65535, which Blood refuses" >&2
        exit 1
    fi
done

current=$(ichor_version "$root")
if [ "$current" = "$next" ]; then
    echo "bump: the tree is already at $next" >&2
    exit 1
fi

# Sort -V puts the lower version first; if that is not the current one, the
# bump goes backwards.
lower=$(printf '%s\n%s\n' "$current" "$next" | sort -V | head -1)
if [ "$lower" != "$current" ]; then
    echo "bump: $next is not above the current $current" >&2
    exit 1
fi

cd "$root"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

sed "s/^\([[:space:]]*version:[[:space:]]*\)\"$current\"/\1\"$next\"/" \
    package.blood > "$tmp/package.blood"
mv "$tmp/package.blood" package.blood

sed "s/^pub const VERSION: str = \"$current\"/pub const VERSION: str = \"$next\"/" \
    main.blood > "$tmp/main.blood"
mv "$tmp/main.blood" main.blood

# Re-read through the same check the packaging scripts use, so a sed that
# silently matched nothing is caught here and not at release time.
written=$(ichor_version "$root")
if [ "$written" != "$next" ]; then
    echo "bump: after editing, the tree reads $written, not $next" >&2
    exit 1
fi

# The changelog section lists what landed since the last release, as a starting
# point for the pull request to edit by hand.
previous_tag=$(git tag --list 'v*' --sort=-v:refname | head -1)
if [ -n "$previous_tag" ]; then
    range="$previous_tag..HEAD"
else
    range=HEAD
fi
{
    printf '## %s - %s\n\n' "$next" "$(date -u +%Y-%m-%d)"
    git log --no-merges --pretty='- %s' "$range" 2>/dev/null || true
    printf '\n'
    if [ -f CHANGELOG.md ]; then
        # Keep the heading at the top and the released sections under the new one.
        awk 'NR == 1 && /^# / { next } { print }' CHANGELOG.md
    fi
} > "$tmp/body.md"
{
    printf '# Changelog\n\n'
    cat "$tmp/body.md"
} > CHANGELOG.md

echo "bump: $current -> $next"
