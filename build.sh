#!/bin/sh
# Blood's store sandbox refuses pkg/ui's C sources when a Swift toolchain clang
# shim precedes /usr/bin on PATH, so pin the toolchain here rather than relying
# on the caller's environment.
set -eu
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
exec blood "${@:-build}"
