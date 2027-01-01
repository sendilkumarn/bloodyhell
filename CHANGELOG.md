# Changelog

## 0.1.1 - 2027-01-01

- ci: build Linux on the oldest supported LTS, and rename the AppImage (#70)
- perf: batch PTY reads and reuse scrolled rows (#69)
- refactor: let the panel, pill and badges be drawn without a Body (#68)
- docs: bring the issue statuses up to date and summarise them (#67)
- feat: clot_bytes, retention in the unit vt actually enforces (#66)
- test: finish the reachable coverage at 92%, and record the floor (#65)
- test: cover heart's helpers, dispatchers and reflexes, 51% -> 86% (#64)
- test: cover the close question, 34% -> 97% (#63)
- test: cover search's placement arithmetic, 20% -> 59% (#62)
- test: run the paint pass headlessly, and drop a dead export it found (#61)
- test: finish terminal/ coverage — pulse to 100%, vein to 98% (#60)
- fix: a non-ASCII bind chord no longer crashes ichor on launch (#59)
- test: cover the small files, and record the two that cannot be (#58)
- feat: font_symbols, a family for private-use glyphs (#57)
- fix: place wide and fallback glyphs on their own cell (#56)
- docs: wide glyphs render short, measured on screen (#55)
- test: cover every function in config/, the hand-written-file parsers (#53)
- fix: test the write-order guarantee where ichor owns it, not in the grid (#54)
- test: cover every function in links.blood, scanning rules first (#52)
- docs: record why the write-order test's one CI failure was not fixed (#51)
- test: cover the PNG decoder's spec arithmetic and every malformed shape (#50)
- fix: a soft reset no longer hides a running command from the close question (#47)
- test: cover the paint pass's run trimming, cell decoding, and blending (#49)
- test: cover the telemetry HUD's ring buffer, formatting, and clock edges (#48)
- docs: give the README an entry path and a glossary
- chore: rename repo URLs and bundle/Flatpak IDs from bloodyhell to ichor
- refactor: organize Blood sources into src/, tests/, and benches/
- docs: makeover README.md for current ichor features, packaging, and layout
- feat: live marrow config reload, custom keybindings, and hex color overrides
- feat: automatic OSC 133 and OSC 7 shell integration injection for zsh, bash, and fish
- feat: add opt-in runtime frame-timing telemetry HUD
- feat: add keyboard pane resize, split equalization, and tab reorder shortcuts
- feat: wire OSC 9;4 progress bars and OSC 9/777/99 notifications
- feat: add Cmd+hover link underline and OSC 22 pointer cursor shapes
- chore(packaging): add out-of-the-box Nix flake and derivation
- chore(packaging): add out-of-the-box Flatpak packaging
- chore(packaging): add out-of-the-box Snap packaging
- chore(packaging): organize macOS packaging assets under packaging/macos
- feat: wire dynamic OSC 4/10/11/12 palette overrides per pane
- fix: anchor search marks on rows pinned below a partial scrolling region
- feat: add Kitty graphics animation playback and pin direct-only media policy
- fix: accept legacy Alt+[ and Alt+O in key-encoding fuzz validator
- chore: resolve all 8 blood lint warnings
- chore: move to Blood 0.0.28
- test: wait for the clamp instead of assuming one pump does both jobs
- docs: list pane.blood in the module layout
- refactor: one Pane, instead of seven lists indexed in lockstep
- fix: the two tests CI was failing before the toolchain moved
- ci: install Blood 0.0.26, which the lockfile now requires
- test: wait for the clamp instead of assuming one pump does both jobs
- chore: move to Blood 0.0.26
- chore: relock packages for toolchain 0.0.26
- perf: stop polling sixty times a second at an idle terminal
- docs: write down the link gesture, and put the issues back in order
- feat: Cmd+click opens the link under the pointer
- Believe only the live screen, and keep the panel answerable
- Read the lifecycle from vt, and bind each answer to its own question
- Decide a close on what is running now, and let nothing past the question
- Hold the keyboard, and keep the question honest
- Answer the close question only deliberately, and never under tmux
- Ask before a close that would stop a running command
- fix: show a rescan's choice, and rescan a pane that focusing rewrapped
- fix: keep the order a pending mark was taken with, and place duplicates after
- fix: compare reflow generations, and tell apart two matches on one cell
- fix: keep the mark the user is heading for, and find it by bisection
- fix: place a lost match by its neighbours, and move what is reused
- fix: rescan only what changed, and place a lost match by identity
- Paint the notice where it can be seen, and test against the cap, not the kernel
- fix: resolve a lost match in the direction the user is travelling
- Say a repeated failure once, not on every poll
- Queue PTY input instead of dropping what the kernel will not take
- fix: name the failure a half-typed regex raises
- feat: decide who may touch the clipboard through OSC 52
- fix: keep search results honest across eviction, scrolling and loss
- fix: search tells the truth, and pane navigation uses the real layout
- fix: survive a transient PTY read error instead of freezing the pane
- refactor: split perfuse into five files along what it actually does
- fix: a PATH set to the empty string means "here"
- fix: read PATH strictly, and anchor only to a program that is there
- fix: move a command only when it names the same file anywhere
- fix: move only the command that can be moved
- fix: anchor the whole command, and require a directory we can enter
- fix: check each candidate directory, and pin a relative shell
- fix: strip the comment before looking for the assignment
- fix: one invariant for the shell pair, instead of a growing list of cases
- fix: decide the shell pair by a rule, not by guessing at spellings
- fix: close the class of lines that mean "shell" but do not parse as one
- fix: read the leading key as an identifier, not up to a space
- fix: hold the shell pair together even when the line is unsplittable
- fix: recover `shell` and `shell_args` as one setting
- fix: open a shell where you would expect, not at the root of the disk
- test: pin the marrow example the README publishes
- fix: a bad marrow line costs that line, not the file
- docs: name the serums the code actually ships
- ci: build macOS on macos-26, not macos-15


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
