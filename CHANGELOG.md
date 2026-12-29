# Changelog

## 0.1.0 - 2026-12-29

The first release. Ichor is an experiment, not a product.

### The terminal

- An original terminal emulator: `vt` for the emulation, `pty` for the child
  shell, `ui` for a native window. Nothing is vendored from another terminal.
- Palettes (serums) drawn from real heme chemistry, with `arterial` as the
  default: straw plasma on packed-cell maroon, and arterial red rationed to
  the cursor.
- Split panes, terminal search, named workspaces, and the macOS Quick
  Terminal on `Control-Option-Space`.
- Opt-in Circulation session recovery and tab shortcuts.
- OSC 133 shell integration, the flatline cue, and inline images through both
  the Kitty graphics protocol and DEC Sixel.
- `--version` and `--help`.

### Distribution

- Disk image and zip for Apple silicon macOS; tarball and AppImage for Linux
  x86_64 and arm64. There is no Intel Mac build: Blood publishes no
  `macos-x86_64` toolchain, so one cannot be produced.
- A Homebrew formula, rather than a cask. Homebrew stopped accepting casks
  that fail Gatekeeper checks on 2026-09-01, and Ichor is ad-hoc signed
  without a Developer ID. Formula installs set no quarantine flag, so the app
  launches without the right-click-Open dance.
- Signed build provenance on every artifact, verifiable with
  `gh attestation verify`.
- The app icon is the centrifuged vial the palette is named for, with its
  three real bands.

### Measured

- Performance, for the first time: 1.93 GB/s on plain output, a 210 us full
  viewport rebuild, and a 32 ns idle frame, which confirms that dirty-word
  tracking really does make an idle frame free. See
  [docs/performance.md](docs/performance.md) for what this does and does not
  cover.
- Mouse hit-testing resolved and guarded by a test: pointer coordinates and
  pane rects share an origin, so no chrome-strip offset is wanted.

### Known gaps

Wide CJK, emoji and ligature *rendering* are unverified on screen, as are the
cell metrics against the font's real advance. GPU submission and on-screen
frame time are unmeasured. See [KNOWN-ISSUES.md](KNOWN-ISSUES.md).
