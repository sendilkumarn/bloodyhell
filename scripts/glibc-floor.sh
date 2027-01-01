#!/bin/sh
# Check that nothing Ichor ships asks the host for a newer glibc than the
# floor, and fail if it does.
#
#   ./scripts/glibc-floor.sh Ichor.AppDir
#   ./scripts/glibc-floor.sh dist/Ichor-0.1.0-x86_64.AppImage 2.35
#
# Takes an AppDir or a built AppImage; scripts/appimage.sh runs it over the
# AppDir before packaging, so every build is checked without unpacking
# anything.
#
# This guards the one thing that silently breaks the appimage.github.io
# catalog entry. A dynamically linked binary can only ask for the glibc it was
# linked against, libc has to come from the host, and the catalog tests on the
# oldest Ubuntu LTS still in standard support: build anywhere newer and it
# exits with `GLIBC_2.38' not found before it opens a window, with nothing in
# the build log to say so. See docs/releasing.md, "The glibc floor".
#
# The floor tracks the Ubuntu release the Linux artifacts are built in, which
# the workflows name; raise both together.
#
# Every line goes to stderr, as in the other packaging scripts: dist.sh runs
# appimage.sh with stdout redirected, and a check nobody can see passing is
# not much of a check.
set -eu

ICHOR_GLIBC_FLOOR_DEFAULT=2.35

target=${1:?usage: glibc-floor.sh <appdir-or-appimage> [max-glibc-version]}
floor=${2:-$ICHOR_GLIBC_FLOOR_DEFAULT}

command -v objdump >/dev/null 2>&1 || {
    echo "glibc-floor: objdump is not on PATH; install binutils" >&2
    exit 1
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

if [ -d "$target" ]; then
    root=$target
elif [ -f "$target" ]; then
    # --appimage-extract needs no FUSE, which CI runners do not have. Keep its
    # output: when it fails it is the only thing that says why.
    target=$(cd "$(dirname "$target")" && pwd)/$(basename "$target")
    chmod +x "$target"
    if ! ( cd "$work" && "$target" --appimage-extract ) >"$work/extract.log" 2>&1; then
        echo "glibc-floor: $target --appimage-extract failed:" >&2
        sed 's/^/glibc-floor:   /' "$work/extract.log" >&2
        exit 1
    fi
    root="$work/squashfs-root"
    [ -d "$root" ] || {
        echo "glibc-floor: $target extracted no squashfs-root" >&2
        exit 1
    }
else
    echo "glibc-floor: no such AppDir or AppImage: $target" >&2
    exit 1
fi

# Highest GLIBC_x.y anything in the payload asks the host for. Version
# references, not symbols: this is what the loader checks and refuses on.
worst=
worst_file=
relr=
checked=0

for file in "$root/usr/bin"/* "$root/usr/lib"/*; do
    [ -f "$file" ] || continue
    objdump -p "$file" >"$work/hdr" 2>/dev/null || continue
    grep -q 'required from' "$work/hdr" || continue
    checked=$((checked + 1))

    if grep -q 'GLIBC_ABI_DT_RELR' "$work/hdr"; then
        relr="$relr $(basename "$file")"
    fi

    # This file's own highest, then keep it if it beats everything so far.
    # sort -V orders 2.2.5 before 2.14 before 2.35, which a string sort does not.
    highest=$(sed -n 's/.*GLIBC_\([0-9][0-9.]*\).*/\1/p' "$work/hdr" | sort -V | tail -1)
    [ -n "$highest" ] || continue
    if [ -z "$worst" ]; then
        worst=$highest
        worst_file=$(basename "$file")
    elif [ "$highest" != "$worst" ] && \
         [ "$(printf '%s\n%s\n' "$worst" "$highest" | sort -V | tail -1)" = "$highest" ]; then
        worst=$highest
        worst_file=$(basename "$file")
    fi
done

if [ "$checked" -eq 0 ]; then
    echo "glibc-floor: found nothing dynamically linked under $root to check" >&2
    exit 1
fi
if [ -z "$worst" ]; then
    echo "glibc-floor: $checked files checked, none reference glibc at all" >&2
    exit 0
fi

echo "glibc-floor: $checked files checked; highest is GLIBC_$worst, from $worst_file" >&2

status=0
if [ "$(printf '%s\n%s\n' "$worst" "$floor" | sort -V | tail -1)" != "$floor" ]; then
    echo "glibc-floor: GLIBC_$worst is above the floor of GLIBC_$floor" >&2
    echo "glibc-floor: $worst_file was linked on too new a system; build the" >&2
    echo "glibc-floor: Linux artifacts on an older base (docs/releasing.md)" >&2
    status=1
fi

# GLIBC_ABI_DT_RELR is not a version but a marker that the linker packed
# relative relocations, which no glibc before 2.36 understands. It rides along
# with a too-new build and is worth naming separately, because the floor check
# alone would not explain the second error the loader prints.
if [ -n "$relr" ]; then
    echo "glibc-floor: packed relative relocations (GLIBC_ABI_DT_RELR) in:$relr" >&2
    echo "glibc-floor: link without -z pack-relative-relocs, or build older" >&2
    status=1
fi

[ "$status" -eq 0 ] && echo "glibc-floor: ok, at or below GLIBC_$floor" >&2
exit "$status"
