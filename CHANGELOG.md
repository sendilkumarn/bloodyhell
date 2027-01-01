# Changelog

## 0.1.4 - 2027-01-01

Reloading a theme now preserves the named tmux socket, shell hooks and
launch command. New panes follow local working directories, including paths
with spaces, percent signs and Unicode.

- Use the user's shell by default and check foreground jobs before closing.
- On Linux, Super+D opens a split and Ctrl+D reaches the shell. Load fish
  integration from its vendor directory and restore the original data path.
- Restore tmux layouts by session ID, checkpoint sessions every 30 seconds
  and leave unreadable snapshots untouched.
- Show configuration diagnostics in the window, reload font faces and reject
  malformed clipboard permissions.
- Keep bundled library paths out of AppImage child shells. Verify the renderer
  during installation and include its MIT notice.
- Require platform tests and a packaged window check before publishing.

## 0.1.3 - 2027-01-01

**Linux: the window opens in a plain session too.** 0.1.2 built the renderer
in, and then the AppImage hid it from itself.

### Fixed

- The AppImage no longer hides the host's Vulkan drivers. `AppRun` prepended
  its own directory to `XDG_DATA_DIRS`, which *replaces* the default
  `/usr/local/share:/usr/share` when the variable is unset rather than adding
  to it. The Vulkan loader finds drivers through that variable — an ICD
  manifest lives in `/usr/share/vulkan/icd.d` — so on any session that does not
  set it, Ichor reported `no Vulkan graphics adapter` and exited without a
  window, on a machine with a perfectly good driver installed. A desktop
  session sets `XDG_DATA_DIRS`, which is why this survived 0.1.2: it works
  where it is tested by hand and fails in minimal sessions and sandboxes.
- The Homebrew formula installs the renderer. It installed the binary and
  nothing from `lib/`, so a `brew install` of 0.1.2 would have produced a
  binary that could not load at all. The tarball's rpath now covers both
  shapes it gets unpacked into — beside `lib/`, and Homebrew's `bin/` with
  `lib/` one level up — so the formula rewrites nothing.
- The Homebrew caveats say a Vulkan driver is required, with the error Ichor
  prints without one.

### Inside

- CI opens a window. `scripts/window-probe.sh` runs the real AppImage under a
  virtual X server with a software Vulkan driver, waits for a window the way
  [appimage.github.io](https://appimage.github.io)'s own test does, and
  screenshots it. **It found the `AppRun` bug above on its first run** — the
  same two lines the catalog reported, hours apart.
- CI installs the artifacts the way a user does:
  `scripts/install-probe.sh` unpacks them in a bare container holding only the
  apt packages the README names, and runs the tarball, the Homebrew layout and
  the AppImage. It reproduced the formula bug above against a real artifact.
  Installing only the documented list means the documentation is tested too.
- `scripts/appimage-lint.sh` applies the catalog's own name and AppDir rules
  locally, so its verdict is no longer the first we hear of a problem.
- The release build and the rehearsal that runs on every change share one
  definition. They were separate copies kept in step by hand, and two releases
  in a row failed on a step the rehearsal did not have.

## 0.1.2 - 2027-01-01

**Linux: the window actually opens.** Every Linux build before this one,
0.1.0 and 0.1.1 included, shipped a binary that could not draw one.

### Fixed

- The Linux binaries are built with a renderer. `pkg/ui` draws through
  wgpu-native and links it only when its headers are on the include path —
  otherwise it compiles the renderer out and the build still succeeds. Nothing
  installed wgpu-native, so every Linux release shipped a binary that started,
  answered `--version`, ran every test, and then exited 2 the moment it tried
  to open a window, saying only `ui linux: built without the wgpu-native v29
  renderer`. 0.1.0's glibc crash happened earlier in startup and hid it; fixing
  that in 0.1.1 is what brought it into view.
- Nothing had been checking, which is the more useful half of this. Three
  checks now refuse a renderer-less Linux build, and they ask the artifact
  rather than the build log: one on every build, one on the AppImage's AppDir,
  one on the tarball. The release's own check used to confirm only `ichor
  --version`, which answers perfectly well without a renderer — that check
  passed for 0.1.1.

### Distribution

- `libwgpu_native.so` ships beside the binary, in `lib/` in the tarball and
  `usr/lib/` in the AppImage, and the executables are pointed at it, so neither
  artifact needs `LD_LIBRARY_PATH`. The AppImage grows by about 9 MB.
- **Linux now needs a Vulkan driver at runtime**, because the renderer asks for
  a Vulkan adapter and nothing else. On Debian and Ubuntu that is `libvulkan1`
  with `mesa-vulkan-drivers`, which covers Intel, AMD and llvmpipe for software
  rendering. Without one Ichor reports `ui wgpu: no Vulkan graphics adapter`
  and exits.
- Linux builds use Clang 19, `pkg/ui`'s stated minimum, rather than 18.

### Inside

- Building for Linux from source takes one extra step,
  `scripts/install-wgpu-native.sh`, described in the README and in
  [docs/releasing.md](docs/releasing.md#the-renderer) along with why it installs
  into a system prefix rather than a private one.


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
