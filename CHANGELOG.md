# Changelog

## 0.1.2 - 2027-01-01

- fix: build the Linux renderer in, and refuse a build without one (#74)


## 0.1.1 - 2027-01-01

Everything from pull requests #13 to #70. One of these matters more than the
rest: the Linux AppImage in 0.1.0 did not start at all.

### Distribution

- **The Linux AppImage starts.** 0.1.0's was built on Ubuntu 24.04, so it
  asked every host for `GLIBC_2.38` and `GLIBC_ABI_DT_RELR` and exited before
  opening a window on anything older — which is most systems in use, and is
  how [appimage.github.io](https://appimage.github.io) tests. glibc is forward-
  but not backward-compatible and `libc` has to come from the host, so the
  Linux artifacts are now built in an `ubuntu:22.04` container, the oldest LTS
  in standard support. The built AppImage now tops out at `GLIBC_2.34`.
- Nothing had been checking that, which is why it shipped:
  `scripts/glibc-floor.sh` now reads the glibc version references of every
  file in the AppDir and fails the build above the floor. `appimage.sh` calls
  it before packaging, so releases, CI and a local `dist.sh` are all covered.
  See [docs/releasing.md](docs/releasing.md), "The glibc floor".
- The AppImage is named `Ichor-<version>-<arch>.AppImage`. It carried `linux`,
  which says nothing — every AppImage is for Linux — and its lowercase name
  marked it a command line tool, which a terminal emulator with a window is
  not.
- Snap, Flatpak and a Nix flake, packaged out of the box.
- Repository URLs and the bundle and Flatpak identifiers are `ichor`, not the
  `bloodyhell` the project started as.

### The terminal

- `marrow` reloads live, keybindings are configurable, and colours can be
  overridden in hex.
- Shell integration injects itself: OSC 133 and OSC 7 for zsh, bash and fish,
  with no setup.
- OSC 9;4 progress bars, and notifications through OSC 9, 777 and 99.
- Links: Cmd+click opens the one under the pointer, Cmd+hover underlines it,
  and OSC 22 sets the pointer shape.
- Ichor asks before a close that would stop a running command, and decides on
  what is running now rather than what ran once. Never under tmux.
- Palette overrides per pane, through OSC 4, 10, 11 and 12.
- Keyboard pane resize, split equalization and tab reorder.
- `font_symbols`, a family for private-use glyphs.
- Kitty graphics animation playback, with a direct-only media policy.
- OSC 52 clipboard access is a decision, not a default.
- An opt-in frame-timing telemetry HUD.

### Fixed

- A non-ASCII bind chord no longer crashes Ichor on launch.
- A pane survives a transient PTY read error instead of freezing, and PTY
  input is queued rather than dropped when the kernel will not take it.
- A bad `marrow` line costs that line, not the file. `shell` and `shell_args`
  are read as one setting, so a line that means "shell" but does not parse as
  one no longer splits them apart.
- A shell opens where you would expect, not at the root of the disk. `PATH` is
  read strictly, an empty `PATH` means "here", and a command is anchored only
  to a program that is actually there.
- Search tells the truth across eviction, scrolling, reflow and loss: marks
  keep the order they were taken in, duplicates land after, two matches on one
  cell are told apart, and a lost match is placed by its neighbours in the
  direction the user is travelling.
- Wide and fallback glyphs get their own cell.
- A soft reset no longer hides a running command from the close question.
- Search marks anchor correctly on rows pinned below a partial scrolling
  region.
- A repeated failure is reported once, not on every poll.

### Performance

- PTY reads are batched and scrolled rows reused.
- An idle terminal no longer polls sixty times a second.

### Inside

- Sources are organised into `src/`, `tests/` and `benches/`.
- One `Pane`, instead of seven lists indexed in lockstep, and `perfuse` split
  into five files along what it actually does.
- Test coverage reaches 92%, with a recorded floor and the two files that
  cannot be covered written down.
- Blood 0.0.30, and no lint warnings.
- macOS builds on `macos-26`: runner capacity is per image, and `macos-15`
  twice failed to acquire a runner at all while releasing 0.1.0.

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
