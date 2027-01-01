#!/bin/sh
# Run a built AppImage under a virtual X server and fail unless a window
# appears. Writes a screenshot beside it either way.
#
#   ./scripts/window-probe.sh dist/Ichor-0.1.2-x86_64.AppImage
#   ./scripts/window-probe.sh dist/Ichor-0.1.2-x86_64.AppImage /tmp/out
#
# This is the only check here that asks the question a user asks. Every other
# one reads the artifact: that the renderer is linked, that the library
# travelled, that the glibc floor holds. None of them can tell you the window
# opens, which is how 0.1.0 and 0.1.1 both shipped unable to open one — the
# release checked `ichor --version` and nothing else.
#
# Needs: xvfb, xdotool, x11-utils, imagemagick, a Vulkan loader and driver.
# Deliberately close to what appimage.github.io's own worker does, so its
# verdict is not the first time we hear about a problem.
set -eu

image=${1:?usage: window-probe.sh <appimage> [out-dir]}
out=${2:-$(dirname "$image")}
[ -f "$image" ] || { echo "window-probe: no such file: $image" >&2; exit 1; }

for tool in Xvfb xdotool xwininfo import; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "window-probe: $tool is not on PATH" >&2
        echo "window-probe: needs xvfb, xdotool, x11-utils and imagemagick" >&2
        exit 1
    }
done
if ! ldconfig -p 2>/dev/null | grep -q 'libvulkan\.so\.1'; then
    echo "window-probe: no Vulkan loader; install libvulkan1 and a driver" >&2
    echo "window-probe: (mesa-vulkan-drivers provides llvmpipe, for no GPU)" >&2
    exit 1
fi

mkdir -p "$out"
shot="$out/window-probe.png"
rm -f "$shot"

image_abs=$(cd "$(dirname "$image")" && pwd)/$(basename "$image")
chmod +x "$image_abs"

work=$(mktemp -d)
display=:99
cleanup() {
    if [ -n "${app_pid:-}" ]; then kill "$app_pid" 2>/dev/null || true; fi
    if [ -n "${xvfb_pid:-}" ]; then kill "$xvfb_pid" 2>/dev/null || true; fi
    rm -rf "$work"
}
trap cleanup EXIT HUP INT TERM

Xvfb "$display" -screen 0 1280x800x24 >"$work/xvfb.log" 2>&1 &
xvfb_pid=$!
export DISPLAY=$display
for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    xdpyinfo >/dev/null 2>&1 && break
done
xdpyinfo >/dev/null 2>&1 || {
    echo "window-probe: Xvfb did not come up:" >&2
    sed 's/^/window-probe:   /' "$work/xvfb.log" >&2
    exit 1
}

# No FUSE in a container, so the runtime extracts itself first.
echo "window-probe: starting $(basename "$image_abs")" >&2
( cd "$work" && APPIMAGE_EXTRACT_AND_RUN=1 "$image_abs" ) >"$work/app.log" 2>&1 &
app_pid=$!

# A window, by name or by class with a title: the same two questions the
# catalog's has_window() asks, because a mapped helper window with no title is
# not content.
has_window() {
    xdotool search --onlyvisible --name '.' >/dev/null 2>&1 && return 0
    for w in $(xdotool search --onlyvisible --class '.' 2>/dev/null); do
        xprop -id "$w" _NET_WM_NAME 2>/dev/null | grep -q '= "[^"]' && return 0
    done
    return 1
}

found=false
for _ in $(seq 1 30); do
    sleep 1
    if ! kill -0 "$app_pid" 2>/dev/null; then
        echo "window-probe: it exited before showing a window:" >&2
        sed 's/^/window-probe:   /' "$work/app.log" >&2
        exit 1
    fi
    if has_window; then
        found=true
        break
    fi
done

sleep 2   # let it finish drawing before the shot
import -window root "$shot" 2>/dev/null || true

if [ "$found" != true ]; then
    echo "window-probe: no window appeared within 30 seconds:" >&2
    sed 's/^/window-probe:   /' "$work/app.log" >&2
    [ -f "$shot" ] && echo "window-probe: screenshot of the empty screen: $shot" >&2
    exit 1
fi

echo "window-probe: a window appeared; screenshot in $shot" >&2
if [ -s "$work/app.log" ]; then
    echo "window-probe: it also said:" >&2
    sed 's/^/window-probe:   /' "$work/app.log" >&2
fi
