<img src="docs/images/ichor-icon.png" alt="" width="104" align="right">

# ichor

**A native, GPU-accelerated terminal emulator written from scratch in [Blood](https://github.com/anomalyco/blood).**

[![Test Ichor](https://github.com/sendilkumarn/ichor/actions/workflows/ichor.yml/badge.svg)](https://github.com/sendilkumarn/ichor/actions/workflows/ichor.yml)
[![Lint CI](https://github.com/sendilkumarn/ichor/actions/workflows/lint.yml/badge.svg)](https://github.com/sendilkumarn/ichor/actions/workflows/lint.yml)
[![Latest release](https://img.shields.io/github/v/release/sendilkumarn/ichor?label=release)](https://github.com/sendilkumarn/ichor/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Ichor is a whole terminal — VT emulation, splits, tabs, workspaces, shell
integration, inline images — standing on three Blood packages and nothing else:
`vt` does the emulation, `pty` runs the child shell, `ui` opens a native GPU
window. Ichor's own code contains zero `std.Unsafe` and zero raw FFI.

It also looks like nothing else. The palette is a centrifuged blood sample —
straw plasma over packed-cell maroon, the sixteen ANSI slots named for real heme
chemistry — and the cursor does not blink on a square wave but beats at 72 bpm
on a cardiac curve, dicrotic notch included. The reasoning is in
[DESIGN.md](DESIGN.md).

![ichor demo](docs/images/ichor-demo.gif)

*Rendered from the shipped values — the `arterial` serum, Menlo at real cell
metrics, and the 72 bpm systole cursor curve with its dicrotic notch.*

![ichor running a shell session](docs/images/ichor-session.png)

| Several veins | A single vein |
|---|---|
| ![three veins open](docs/images/ichor-veins.png) | ![one vein](docs/images/ichor-single-vein.png) |

**Contents** — [Quick start](#quick-start) · [Highlights](#highlights) ·
[Vocabulary](#vocabulary) · [Marrow](#marrow-configuration) ·
[Keybindings](#keybindings) · [Command line](#command-line) ·
[Install](#install) · [Building](#building-from-source) ·
[Security](#security-policy) · [Layout](#project-layout) · [Docs](#documentation)

> **Inspired by [Ghostty](https://github.com/ghostty-org/ghostty)** by
> [Mitchell Hashimoto](https://github.com/mitchellh). If you want a
> battle-tested terminal to rely on every day, use Ghostty. Ichor is an
> independent implementation written from scratch in Blood: it shares **no
> source code, assets, configuration format, or branding** with Ghostty — only
> the open terminal standards (ECMA-48 / DEC VT / xterm, Kitty keyboard &
> graphics, OSC 7 / 8 / 9 / 22 / 52 / 99 / 133 / 777, Sixel) and the MIT license.

---

## Quick start

```sh
brew install sendilkumarn/tap/ichor   # or grab a release artifact, below
ichor                                 # opens a window on the arterial serum
```

Then, to make it yours:

```sh
mkdir -p ~/.config/ichor
printf 'serum = venous\nfont_size = 15\n' > ~/.config/ichor/marrow
```

Press **`Cmd+Shift+,`** in a running window and the new settings apply without
interrupting the shells. Nothing else needs configuring: shell integration for
`zsh`, `bash`, and `fish` is injected automatically, so prompt jumping
(`Cmd+Up` / `Cmd+Down`), CWD inheritance for new panes, and the `flatline`
failure cue work on first launch.

---

## Highlights

**Original Blood stack.** `vt` for terminal emulation, `pty` for child shells,
`ui` + `ui.app` for native GPU windows. No `std.Unsafe`, no raw FFI in `ichor`
itself.

**Heme-chemistry serums.** `arterial` (default), `venous`, `plasma`, and
`oxide`, plus per-pane dynamic `OSC 4/10/11/12` palette overrides and
`#RRGGBB` config overrides.

**Restrained cardiac motion.** `systole` cursor beat, `bleed` fresh-output fade,
`flush` bell warmth, `clamp` tab underline glide, and `flatline` non-zero exit
cue. All of it obeys `motion = full | calm | still`, and `still` is genuinely
still.

**Panes, tabs, and workspaces.** Nested horizontal/vertical splits, keyboard
resize and equalize, pane zoom, tab reordering, named workspaces, macOS Quick
Terminal (`Control-Option-Space`), and opt-in `tmux` Circulation recovery.

**Automatic shell integration.** `OSC 133` + `OSC 7` injection for `zsh`,
`bash`, and `fish` — prompt jumping, select-last-output, the flatline failure
cue, CWD inheritance, and busy-pane close confirmation, with no dotfile edits.

**Rich terminal protocols.** `OSC 9;4` progress bars in the vein bar, `OSC 9` /
`777` / `99` notifications with unread tab badges, `Cmd`+hover link underlining
and `Cmd`+click `OSC 8`/URL opening, `OSC 22` pointer shapes, Kitty graphics
(multi-frame animations and `U+10EEEE` placeholders included), and DEC Sixel.

**Live customization and telemetry.** Live `marrow` reload (`Cmd+Shift+,`),
custom `bind` overrides, and an opt-in zero-allocation frame-timing HUD
(`Cmd+Shift+I` or `ICHOR_STATS=1`).

---

## Vocabulary

Ichor names its parts from the body outward. The words are not decoration —
they are what the config file, the key actions, and the source tree are called.

| Term | Means |
|---|---|
| **marrow** | the configuration file — marrow is where blood originates |
| **serum** | a color theme |
| **vein** | one pane: one shell in one pseudo-terminal |
| **clot** | scrollback — congealed history |
| **pulse** | input — keystrokes as beats |
| **perfuse** | rendering — perfusion is blood reaching tissue |
| **heart** | the app loop that pumps every vein |
| **systole, bleed, flush, clamp, flatline** | the five motions |
| **draw / clamp** | open a new vein / close one |
| **aspirate / transfuse** | copy / paste |
| **dilate / constrict** | grow / shrink the font |
| **circulation** | opt-in session recovery, `tmux`-backed |

The full lexicon, and the one pun deliberately left out of it, are in
[DESIGN.md](DESIGN.md#lexicon).

---

## Marrow (configuration)

Ichor reads a `key = value` file (`marrow`) from the first location present:

1. `$ICHOR_MARROW` / `$ICHOR_CONFIG`
2. `$XDG_CONFIG_HOME/ichor/marrow`
3. `$HOME/.config/ichor/marrow`

Ichor shows a configuration diagnostic in the window and logs details to stderr.
An invalid `clipboard_write` value denies writes at startup. Reload with
**`Cmd+Shift+,`**. Errors and warnings leave the running configuration intact.
Restart to change the shell, shell integration, tmux backend or session saving.

Without an explicit shell, Ichor tries `$SHELL`, the account’s login shell and
finally `/bin/sh`. The default font is Menlo on macOS and monospace on Linux.

```ini
# Appearance
serum = arterial              # arterial | venous | plasma | oxide
# font_family = Menlo
# font_symbols = Cascadia Code NF   # family for powerline / Nerd Font glyphs
font_size = 14
window_padding = 12
motion = full                 # full | calm | still

# Optional per-token hex color overrides
# color_bg = #102030
# color_fg = #e3d9b0
# color_cursor = #ff00aa
# color_selection_bg = #5a1020
# color_selection_fg = #f2ebd8

# Behavior & security
clot_lines = 10000             # lines at the width the pane opened at
# clot_bytes = 1048576         # or say it in the unit vt actually enforces
cursor_shape = block          # block | bar | underline
cursor_blink = true
option_as_alt = none          # none | left | right | both
confirm_on_close = true
clipboard_write = focused     # deny | focused | allow
shell_integration = true      # auto-inject OSC 133 + OSC 7 for zsh/bash/fish

# The child process
# shell = /bin/zsh
# shell_args = -l

# Circulation (session recovery) — both are off by default
# save_session = true         # restore each tab's clot text on relaunch
# tmux_path = /opt/homebrew/bin/tmux   # back veins with tmux, surviving a quit

# Custom keybinding overrides (highest precedence)
# bind = cmd+shift+r = reload_marrow
```

Ichor saves enabled sessions every 30 seconds and on normal exit. If a snapshot
is unreadable, Ichor leaves it untouched and disables saving for that run.

Session recovery needs a plain interactive shell: leave `shell_args` empty or
set it to `-l`, otherwise Ichor says so and opens an independent shell.

---

## Keybindings

`Cmd` is `ui`'s super modifier — Command on macOS, Super on Linux.

| Shortcut | Action |
|---|---|
| `Cmd+T` / `Cmd+W` | New tab (`Draw`) / Close focused pane (`Clamp`, asks if busy) |
| `Cmd+1`–`Cmd+8`, `Cmd+9`, `Cmd+J` | Jump to tab 1–8, rightmost tab, or previous pane |
| `Cmd+Shift+]` / `Cmd+Shift+[` | Next / previous tab |
| `Cmd+Opt+Shift+]` / `Cmd+Opt+Shift+[` | Reorder current tab right / left |
| `Cmd+D` / `Cmd+Shift+D` | Split side-by-side / stack vertically |
| `Cmd+Opt+Arrow` | Focus neighboring pane |
| `Cmd+Opt+Shift+Arrow` | Resize focused pane |
| `Cmd+Shift+E` | Equalize all split ratios in the active tab |
| `Cmd+Shift+Enter` | Zoom / unzoom focused pane |
| `Cmd+F` / `Cmd+Shift+F` | Search focused pane / all panes (`Cmd+I` case, `Cmd+R` regex) |
| `Cmd+C` / `Cmd+V` / `Cmd+A` / `Cmd+Shift+C` | Copy / Paste / Select all / Copy viewport |
| `Cmd+=` / `Cmd+-` / `Cmd+0` | Increase / decrease / reset font size |
| `Shift+PageUp` / `PageDown` / `Home` / `End` | Scroll clot (scrollback) |
| `Cmd+Up` / `Cmd+Down` | Jump to previous / next `OSC 133` prompt |
| `Cmd+Shift+A` | Select & copy last `OSC 133` command output |
| `Cmd+K` | Clear clot (scrollback) |
| `Cmd+Shift+,` | Live-reload `marrow` configuration |
| `Cmd+Shift+I` | Toggle runtime frame-timing telemetry HUD |
| `Cmd+click` (`Cmd+hover` underlines) | Open `OSC 8` hyperlink or URL (`http`/`https`/`mailto`/`ftp`) |
| `Control-Option-Space` | Summon / hide macOS Quick Terminal (`ichor --quick`) |

Any of these can be overridden with `bind = <chord> = <action>` in marrow.

---

## Command line

```text
usage: ichor [OPTIONS]

options:
  --workspace NAME   open or focus the named workspace (1-40 chars of a-z, 0-9, - or _)
  --quick            open the floating quick workspace (macOS)
  --list-workspaces  print the names of saved workspaces, one per line
  --version, -V      print the version and exit
  --help, -h         print this message and exit

environment:
  ICHOR_WORKSPACE    the workspace to open, when --workspace is absent
  ICHOR_MARROW       path to the marrow settings file, before ICHOR_CONFIG

exit codes:
  0  clean exit
  1  invalid arguments or startup failure
  2  failed to open the native desktop window
```

Two more environment variables are read but not listed by `--help`:
`ICHOR_CONFIG` (a fallback for `ICHOR_MARROW`) and `ICHOR_STATS=1` (start with
the frame-timing HUD open).

---

## Install

### Homebrew (Apple silicon macOS & Linux)

```sh
brew install sendilkumarn/tap/ichor
ichor --version
```

A formula, not a cask: Homebrew stopped accepting casks that fail Gatekeeper
checks, and Ichor is ad-hoc signed without a Developer ID. Formula installs set
no quarantine flag, so there is no right-click-Open dance.

### Release artifacts

Download from the [latest release](https://github.com/sendilkumarn/ichor/releases/latest).
Every artifact carries signed build provenance, verifiable with
`gh attestation verify`.

| Platform | Artifact | Notes |
|---|---|---|
| macOS (Apple silicon) | `Ichor-<version>-macos-arm64.dmg` / `.zip` | Ad-hoc signed; strip quarantine with `xattr -dr com.apple.quarantine /Applications/Ichor.app` if downloaded via browser |
| Linux `x86_64` | `Ichor-<version>-x86_64.AppImage` / `ichor-<version>-linux-x86_64.tar.gz` | `chmod +x` the AppImage; both carry the renderer and need a Vulkan driver |
| Linux `arm64` | `Ichor-<version>-arm64.AppImage` / `ichor-<version>-linux-arm64.tar.gz` | `chmod +x` the AppImage; both carry the renderer and need a Vulkan driver |

*(There is no Intel Mac build because Blood does not publish a `macos-x86_64` toolchain.)*

On Debian/Ubuntu, the standalone binary needs the host windowing and text
stack, plus a Vulkan driver — Ichor draws through wgpu-native, which asks for a
Vulkan adapter and nothing else:

```sh
sudo apt install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 \
  libharfbuzz0b libfontconfig1 libfreetype6 libdbus-1-3 \
  libvulkan1 mesa-vulkan-drivers
```

### Native packaging (out of the box)

Each packaging target lives in its own directory under `packaging/`:

| Target | Directory | Quick start |
|---|---|---|
| **macOS** (`.app`, `.dmg`, Homebrew) | [`packaging/macos/`](packaging/macos/) | `./packaging/macos/build-app.sh` |
| **Flatpak** (Freedesktop 24.08) | [`packaging/flatpak/`](packaging/flatpak/) | `flatpak-builder --user --install --force-clean build-flatpak packaging/flatpak/io.github.sendilkumarn.ichor.yml` |
| **Snap** (`core24`, classic) | [`packaging/snap/`](packaging/snap/) | `snapcraft pack --directory packaging/snap` |
| **Nix** (flake + derivation + devShell) | [`packaging/nix/`](packaging/nix/) | `nix develop ./packaging/nix` or `nix build ./packaging/nix` |

---

## Building from source

Requires the [Blood](https://github.com/anomalyco/blood) toolchain pinned in
[`package.blood`](package.blood). CI uses the same version and release checksums
from [`.github/blood-toolchain.env`](.github/blood-toolchain.env). On macOS, keep
`/usr/bin` ahead of any Swift toolchain `clang` shim so Blood's store sandbox
accepts `pkg/ui`'s C sources:

```sh
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
./build.sh build --frozen
./ichor --version
```

**On Linux, a build that is meant to open a window needs one more step.**
`pkg/ui` draws through wgpu-native and links it only when its headers are on
the include path; without them the build still succeeds, and the binary then
answers `--version` and exits 2 instead of opening a window. Clang 19 or newer
is required too:

```sh
sudo ./scripts/install-wgpu-native.sh     # -> /usr, beside the Wayland headers
./build.sh build --frozen
```

It goes into a system prefix because that is where `pkg/ui`'s `__has_include`
looks, the same as for the Wayland and XCB headers; a private prefix reached
with `BLOOD_CC -I` is refused by Blood's store sandbox for a package that only
depends on `ui`.

`scripts/lib.sh` refuses to package a Linux binary without a renderer, so
`scripts/dist.sh` will tell you if this step was missed. See
[docs/releasing.md](docs/releasing.md#the-renderer).

Tests and lints run headless — no desktop window needed, and no renderer:

```sh
blood check --frozen
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
```

`blood check` and `blood test` are expected to be green on every commit; CI runs
both, plus `actionlint` and `shellcheck` over the workflows and packaging
scripts. Contributions should keep all four green and respect the rules in
[AGENTS.md](AGENTS.md) and [SPEC.md](SPEC.md) — in particular: `pkg/vt` is a
complete emulator and is never reimplemented here, and this package adds no
`std.Unsafe` or raw FFI.

---

## Security policy

A terminal renders untrusted bytes from remote hosts, build logs, and `cat`ted
files. Ichor makes three deliberate, tested refusals:

1. **Clipboard (`OSC 52` & `OSC 5522`)**
   - **Reads (`OSC 52;Pc;?`) are always refused** with no toggle — a remote
     program cannot exfiltrate whatever you last copied.
   - **Writes** default to `clipboard_write = focused` (only the active pane in
     the focused window, verified by stable pane identity). Set `deny` or
     `allow` in `marrow`.
   - `OSC 5522` (Kitty multi-MIME clipboard) is not wired to the system clipboard.
2. **Kitty graphics external transfer media (`t=f`, `t=t`, `t=s`)**
   - Ichor accepts **only direct (`t=d`)** image transmissions and never reads
     local files or POSIX shared memory on a child's behalf.
   - Allowing remote programs (e.g. over `ssh`) to request local file paths turns
     graphics error replies into a file-existence and file-size oracle. A
     regression test pins that `t=f`, `t=t`, and `t=s` load nothing and emit
     byte-for-byte identical replies for existing vs. missing paths.
3. **Clickable links (`OSC 8` & URLs)**
   - Only `http://`, `https://`, `mailto:`, and `ftp://` are opened, passed as a
     single direct argument to `/usr/bin/open` or `xdg-open` with no shell.

**Saved transcripts can contain secrets.** With `save_session = true`, displayed
text can include echoed commands, tokens and remote output. Ichor does not
record the input stream or execute saved escape sequences. Leave transcript
saving off on sensitive systems. See [SECURITY.md](SECURITY.md) for storage
locations, clipboard guidance and private reporting.

---

## Performance & diagnostics

- **Microbenchmarks** — `blood bench` measures parsing, keyboard encoding and
  viewport preparation. A one-line scroll took 7.6 µs on a 160 × 50 grid.
- **Live PTY benchmarks** — run `python3 scripts/pty-bench.py --lines 32768`
  inside a terminal to measure output throughput and cursor-query round trips.
  See [the benchmark method and Ghostty comparison](docs/performance.md).
- **Live telemetry:** press `Cmd+Shift+I` or run `ICHOR_STATS=1 ichor` for a
  64-sample rolling frame/pump latency HUD. Zero overhead when closed.

---

## Project layout

```text
package.blood            Package manifest & Blood dependencies
package.lock             Locked dependency graph
main.blood               CLI entry point, marrow resolution, launch
src/
  config/                marrow.blood, serum.blood, shell_integration.blood
  terminal/              vein.blood, pulse.blood, circulation.blood, workspaces.blood, quick.blood
  perfuse/               perfuse.blood, perfuse_paint.blood, perfuse_motion.blood,
                         perfuse_images.blood, perfuse_png.blood
  ui/                    heart.blood, pane.blood, pane_host.blood, panes.blood,
                         confirm.blood, search.blood, links.blood, hud.blood
tests/                   Headless unit, property, and fuzz test suites (*_tests.blood)
benches/                 Statistical benchmarks (bench.blood)
packaging/               ichor.desktop + macos/, flatpak/, snap/, nix/
scripts/                 Build, bundle, DMG, AppImage, dist, and release scripts
docs/                    Performance measurements, Quick Terminal, releasing, icons
```

---

## Documentation

| Document | What's in it |
|---|---|
| [DESIGN.md](DESIGN.md) | The palette, the motion curves, the lexicon, the mark, the quality floor |
| [SPEC.md](SPEC.md) | Layer boundaries and the contract of each module |
| [CHANGELOG.md](CHANGELOG.md) | What shipped, release by release |
| [KNOWN-ISSUES.md](KNOWN-ISSUES.md) | Open findings, honestly listed |
| [docs/performance.md](docs/performance.md) | Benchmark method and limits |
| [docs/quick-terminal.md](docs/quick-terminal.md) | macOS Quick Terminal setup |
| [docs/releasing.md](docs/releasing.md) | The release process |

---

## Known issues & disclaimer

See [KNOWN-ISSUES.md](KNOWN-ISSUES.md) for every finding and its status. The
one worth knowing before you install:

- **`clot_lines` is a byte budget** converted once at the width the pane opened
  at, so a pane later made narrower keeps more rows and one made wider keeps
  fewer. Set `clot_bytes` instead to say what is actually enforced.

Private-use glyphs (powerline, Nerd Fonts) need `font_symbols` set to a family
that has them; there is no general per-glyph fallback, because `ui` exposes no
way to ask whether a family covers a code point.

Run `blood test` for the current test count. Coverage limits are listed in [KNOWN-ISSUES.md](KNOWN-ISSUES.md#10-what-is-not-covered-by-a-test-and-why).

`ichor` is an experimental project under active development. Use at your own
risk.

## License

[MIT](LICENSE)
