# Shared helpers for Ichor's packaging scripts. Source this, don't run it:
#
#   root=$(cd "$(dirname "$0")/.." && pwd)
#   . "$root/scripts/lib.sh"
#
# Every function writes diagnostics to stderr and its answer to stdout, so a
# caller can use `v=$(ichor_version "$root")` under `set -e` safely.

# The version both package.blood and main.blood must agree on. Packaging a tree
# where they disagree would ship a binary whose --version lies about the
# release, so this refuses instead of guessing which one is right.
ichor_version() {
    ichor_lib_root=$1
    ichor_lib_pkg=$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)".*/\1/p' \
        "$ichor_lib_root/package.blood" | head -1)
    ichor_lib_src=$(sed -n 's/^pub const VERSION: str = "\([^"]*\)".*/\1/p' \
        "$ichor_lib_root/main.blood" | head -1)

    if [ -z "$ichor_lib_pkg" ]; then
        echo "lib: no version field in package.blood" >&2
        return 1
    fi
    if [ -z "$ichor_lib_src" ]; then
        echo "lib: no VERSION constant in main.blood" >&2
        return 1
    fi
    if [ "$ichor_lib_pkg" != "$ichor_lib_src" ]; then
        echo "lib: package.blood says $ichor_lib_pkg but main.blood says $ichor_lib_src" >&2
        echo "lib: bump both together, then re-run" >&2
        return 1
    fi
    printf '%s\n' "$ichor_lib_pkg"
}

# The platform slug used in every artifact name: macos-arm64, linux-x86_64 or
# linux-arm64. Blood publishes no macos-x86_64 toolchain and `blood build
# --target` offers no such triple, so Intel Macs cannot be built for at all.
ichor_platform() {
    ichor_lib_os=$(uname -s)
    ichor_lib_arch=$(uname -m)

    case "$ichor_lib_os" in
        Darwin) ichor_lib_os=macos ;;
        Linux) ichor_lib_os=linux ;;
        *) echo "lib: unsupported operating system: $ichor_lib_os" >&2; return 1 ;;
    esac
    case "$ichor_lib_arch" in
        arm64 | aarch64) ichor_lib_arch=arm64 ;;
        x86_64 | amd64) ichor_lib_arch=x86_64 ;;
        *) echo "lib: unsupported architecture: $ichor_lib_arch" >&2; return 1 ;;
    esac
    if [ "$ichor_lib_os" = macos ] && [ "$ichor_lib_arch" != arm64 ]; then
        echo "lib: Blood ships no macos-x86_64 toolchain; Intel Macs are not supported" >&2
        return 1
    fi

    printf '%s-%s\n' "$ichor_lib_os" "$ichor_lib_arch"
}

# sha256 of one file, bare hex, on both macOS and Linux.
ichor_sha256() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | cut -d' ' -f1
    elif command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        echo "lib: neither shasum nor sha256sum is available" >&2
        return 1
    fi
}

# Download $1 to $2 and refuse it unless it hashes to $3.
ichor_fetch_verified() {
    ichor_lib_url=$1
    ichor_lib_dest=$2
    ichor_lib_want=$3

    if [ -f "$ichor_lib_dest" ] && [ "$(ichor_sha256 "$ichor_lib_dest")" = "$ichor_lib_want" ]; then
        return 0
    fi
    curl --fail --silent --show-error --location --retry 3 \
        --output "$ichor_lib_dest.part" "$ichor_lib_url"

    ichor_lib_got=$(ichor_sha256 "$ichor_lib_dest.part")
    if [ "$ichor_lib_got" != "$ichor_lib_want" ]; then
        rm -f "$ichor_lib_dest.part"
        echo "lib: $ichor_lib_url hashed to $ichor_lib_got, wanted $ichor_lib_want" >&2
        return 1
    fi
    mv "$ichor_lib_dest.part" "$ichor_lib_dest"
}

# Build the release binary at the package root. ICHOR_BUILD_FLAGS is passed
# through so CI can add --frozen without every script growing a flag of its
# own; it is deliberately unquoted so several flags can be given at once.
ichor_build() {
    # shellcheck disable=SC2086 # deliberate: several flags may be given at once
    ( cd "$1" && ./build.sh build --release ${ICHOR_BUILD_FLAGS:-} ) >/dev/null
    if [ ! -f "$1/ichor" ]; then
        echo "lib: the build produced no ichor binary" >&2
        return 1
    fi
    ichor_require_renderer "$1/ichor"
}

# Refuse a Linux binary built without pkg/ui's renderer.
#
# pkg/ui links wgpu-native as `optional=wgpu_native`: present only when its
# headers were found, and the build succeeds either way. A binary without it
# starts, answers --version, and then exits 2 the moment it tries to open a
# window, saying only "ui linux: built without the wgpu-native v29 renderer".
# Every Linux release up to and including 0.1.1 shipped exactly that, and
# nothing in the pipeline noticed, because --version is all it ever checked.
#
# The externally visible difference is one NEEDED entry, so that is what this
# looks at: the question "can this binary draw a window" answered against the
# artifact rather than against the build log.
ichor_require_renderer() {
    [ "$(uname -s)" = Linux ] || return 0   # macOS draws through Metal

    if ! command -v objdump >/dev/null 2>&1; then
        echo "lib: no objdump on PATH; cannot confirm $1 has a renderer" >&2
        echo "lib: install binutils rather than shipping an unchecked build" >&2
        return 1
    fi
    if objdump -p "$1" | awk '/NEEDED/ { print $2 }' | grep -q '^libwgpu_native'; then
        return 0
    fi

    echo "lib: $1 was built without pkg/ui's wgpu-native renderer" >&2
    echo "lib: it would answer --version and then exit 2 without a window" >&2
    echo "lib: run scripts/install-wgpu-native.sh, then build with" >&2
    echo "lib: BLOOD_CC=\$PWD/scripts/wgpu-clang (docs/releasing.md)" >&2
    return 1
}

# Point a shipped Linux binary at the copy of libwgpu_native.so that travels
# beside it. The build links the renderer from /usr/lib and records no rpath,
# which is correct on the build machine and useless anywhere else.
#
#   ichor_set_rpath dist/payload/ichor '$ORIGIN/lib'
#
# patchelf rather than a link flag, because Blood accepts -Wl,-rpath only for
# system directories (/usr/lib, /usr/local/lib, /opt/homebrew/lib) and refuses
# $ORIGIN on Linux outright, so the linker cannot be asked for this.
ichor_set_rpath() {
    command -v patchelf >/dev/null 2>&1 || {
        echo "lib: patchelf is not on PATH; cannot point $1 at its own lib/" >&2
        return 1
    }
    patchelf --set-rpath "$2" "$1"
    # patchelf writes DT_RUNPATH, which the loader consults after
    # LD_LIBRARY_PATH rather than before it, so an AppRun or a user can still
    # override the bundled library.
    if ! patchelf --print-rpath "$1" | grep -qF "$2"; then
        echo "lib: setting the rpath of $1 to $2 did not take" >&2
        return 1
    fi
}

# Homebrew addresses a tap by its repository name minus the `homebrew-` prefix:
# sendilkumarn/homebrew-tap is installed from as sendilkumarn/tap.
ichor_tap_ref() {
    ichor_lib_owner=${1%%/*}
    ichor_lib_name=${1#*/}
    printf '%s/%s\n' "$ichor_lib_owner" "${ichor_lib_name#homebrew-}"
}
