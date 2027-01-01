#!/bin/sh
# Render one frame with pkg/ui's renderer and refuse a build that cannot.
#
#   ./scripts/render-probe.sh            -> dist/render-probe.png
#   ./scripts/render-probe.sh /tmp/out
#
# ichor_require_renderer asks whether the renderer is *linked*. This asks
# whether it *works*: pkg/ui's own smoke target renders to a PNG with no
# display at all (ui.app.Runner.open_headless), so a Vulkan driver is the only
# thing needed beyond the build itself. If the renderer cannot start, ui.run
# returns 2 and the smoke binary exits non-zero — which is exactly the failure
# that reached users in 0.1.0 and 0.1.1, where nothing past `--version` ever
# ran.
#
# Linux only. macOS draws through Metal and is covered by the macOS packaging
# check.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/scripts/lib.sh"

platform=$(ichor_platform)
case "$platform" in
    linux-*) ;;
    *) echo "render-probe: Linux only, not $platform" >&2; exit 1 ;;
esac

out=${1:-$root/dist}
mkdir -p "$out"
png="$out/render-probe.png"
rm -f "$png"

if ! ldconfig -p 2>/dev/null | grep -q 'libvulkan\.so\.1'; then
    echo "render-probe: no Vulkan loader (libvulkan.so.1) on this system" >&2
    echo "render-probe: install libvulkan1 and a driver, e.g." >&2
    echo "render-probe: mesa-vulkan-drivers, which provides llvmpipe" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT HUP INT TERM

echo "render-probe: building pkg/ui's smoke target" >&2
( cd "$root" && ./build.sh build ui.smoke.main -o "$work/smoke" ) >/dev/null

# Two frames: the first proves the device and swapchain came up, the second
# that a frame can follow another, which is where a surface misconfiguration
# tends to show.
echo "render-probe: rendering two frames headlessly" >&2
if ! ( cd "$work" && ./smoke --headless-render "$png" --frames 2 ) >"$work/log" 2>&1; then
    echo "render-probe: the smoke binary could not render:" >&2
    sed 's/^/render-probe:   /' "$work/log" >&2
    exit 1
fi
# It can fail without failing: pkg/ui reports a missing renderer on stderr and
# still exits 0 on some paths, so the complaint itself is the signal.
if grep -qE 'built without the wgpu-native|no Vulkan graphics adapter|no adapter|no device' "$work/log"; then
    echo "render-probe: the renderer refused to start:" >&2
    sed 's/^/render-probe:   /' "$work/log" >&2
    exit 1
fi

[ -f "$png" ] || { echo "render-probe: no $png was written" >&2; exit 1; }

# A PNG, and one with pixels in it: a frame of pkg/ui's smoke scene at 640x400
# compresses to several KB, so a file of a few hundred bytes means the renderer
# produced nothing worth drawing.
case "$(head -c 8 "$png" | od -An -tx1 | tr -d ' \n')" in
    89504e470d0a1a0a) ;;
    *) echo "render-probe: $png is not a PNG" >&2; exit 1 ;;
esac
size=$(wc -c < "$png" | tr -d ' ')
if [ "$size" -lt 1024 ]; then
    echo "render-probe: $png is only $size bytes; the frame looks empty" >&2
    exit 1
fi

echo "render-probe: ok, rendered $size bytes to $png" >&2
