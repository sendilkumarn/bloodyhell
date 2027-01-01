#!/bin/sh
# Check a built AppImage against the rules appimage.github.io's catalog test
# applies, so it tells us nothing we could have found ourselves.
#
#   ./scripts/appimage-lint.sh dist/Ichor-0.1.2-x86_64.AppImage
#
# Every rule here is one the catalog reported against a real release of Ichor
# (AppImage/appimage.github.io#14906), or one its appdir-lint.sh applies. The
# catalog is the authority; this is a local copy of its reasoning, not a
# replacement for its test.
set -eu

image=${1:?usage: appimage-lint.sh <appimage>}
[ -f "$image" ] || { echo "appimage-lint: no such file: $image" >&2; exit 1; }

name=$(basename "$image")
status=0
fail() { echo "appimage-lint: $*" >&2; status=1; }

# 1. "should not contain 'Linux', since all AppImages are for Linux".
case "$name" in
    *[Ll]inux*) fail "'$name' contains 'linux'; every AppImage is for Linux" ;;
esac

# 2. An all-lowercase name marks a command line tool, and the catalog checks it
#    against the desktop file's Terminal key rather than taking it on trust.
lower=$(printf '%s' "${name%%-*}" | tr '[:upper:]' '[:lower:]')
all_lower=false
[ "${name%%-*}" = "$lower" ] && all_lower=true

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM
image_abs=$(cd "$(dirname "$image")" && pwd)/$name
chmod +x "$image_abs"
if ! ( cd "$work" && "$image_abs" --appimage-extract ) >"$work/extract.log" 2>&1; then
    echo "appimage-lint: --appimage-extract failed:" >&2
    sed 's/^/appimage-lint:   /' "$work/extract.log" >&2
    exit 1
fi
root="$work/squashfs-root"

desktop=$(find "$root" -maxdepth 1 -name '*.desktop' | head -1)
[ -n "$desktop" ] || fail "no .desktop file at the top of the AppDir"

if [ -n "$desktop" ]; then
    terminal=$(sed -n 's/^Terminal=\(.*\)$/\1/p' "$desktop" | head -1)
    if [ "$all_lower" = true ] && [ "$terminal" != true ]; then
        fail "'$name' is all-lowercase, which marks a command line tool, but" \
             "$(basename "$desktop") does not set Terminal=true"
    fi
    for key in Type Name Exec Icon Categories; do
        grep -q "^$key=" "$desktop" || fail "$(basename "$desktop") has no $key="
    done
    # The catalog reads the name it lists from here, so an empty one is fatal
    # to the entry rather than cosmetic.
    [ -n "$(sed -n 's/^Name=\(.*\)$/\1/p' "$desktop" | head -1)" ] || \
        fail "$(basename "$desktop") has an empty Name="
fi

[ -x "$root/AppRun" ] || fail "AppRun is missing or not executable"

# .DirIcon is what thumbnailers and desktop integration read.
if [ ! -s "$root/.DirIcon" ]; then
    fail ".DirIcon is missing or empty"
elif command -v file >/dev/null 2>&1; then
    file -L "$root/.DirIcon" | grep -qiE 'image|SVG' || \
        fail ".DirIcon is not an image"
fi

if [ "$status" -eq 0 ]; then
    echo "appimage-lint: ok, '$name' passes the catalog's name and AppDir rules" >&2
fi
exit "$status"
