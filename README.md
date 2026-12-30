<img src="docs/images/ichor-icon.png" alt="" width="104" align="right">

# ichor

**A native, GPU-accelerated terminal emulator written from scratch in [Blood](https://github.com/anomalyco/blood).**

![ichor demo](docs/images/ichor-demo.gif)

*Rendered from the shipped values — the `arterial` serum, Menlo at real cell
metrics, and the 72 bpm systole cursor curve with its dicrotic notch.*

![ichor running a shell session](docs/images/ichor-session.png)

| Several veins | A single vein |
|---|---|
| ![three veins open](docs/images/ichor-veins.png) | ![one vein](docs/images/ichor-single-vein.png) |

---

## Highlights

- **Original Blood stack** — `vt` for terminal emulation, `pty` for child shells, `ui` + `ui.app` for native GPU windows. Zero `std.Unsafe` and zero raw FFI in `ichor` itself.
- **Heme-chemistry serums** — `arterial` (default), `venous`, `plasma`, and `oxide`, plus per-pane dynamic `OSC 4/10/11/12` palette overrides and `#RRGGBB` config overrides.
- **Restrained cardiac motion** — `systole` cursor beat, `bleed` fresh-output fade, `flush` bell warmth, `clamp` tab underline glide, and `flatline` non-zero exit cue (`motion = full | calm | still`).
- **Panes, tabs, and workspaces** — nested horizontal/vertical splits, keyboard resize & equalize, pane zoom, tab reordering, named workspaces, macOS Quick Terminal (`Control-Option-Space`), and opt-in `tmux` Circulation recovery.
- **Automatic shell integration** — out-of-the-box `OSC 133` + `OSC 7` injection for `zsh`, `bash`, and `fish` (prompt jumping, select-last-output, flatline failure cue, CWD inheritance, and busy-pane close confirmation).
- **Rich terminal protocols** — `OSC 9;4` progress bars in the vein bar, `OSC 9` / `777` / `99` notifications with unread tab badges, `Cmd`+hover link underlining & `Cmd`+click `OSC 8`/URL opening, `OSC 22` pointer shapes, Kitty graphics (including multi-frame animations and `U+10EEEE` placeholders), and DEC Sixel.
- **Live customization & telemetry** — live `marrow` config reload (`Cmd+Shift+,`), custom `bind` overrides, and an opt-in zero-allocation runtime frame-timing HUD (`Cmd+Shift+I` or `ICHOR_STATS=1`).

---

## Inspired by Ghostty

This project was inspired by **[Ghostty](https://github.com/ghostty-org/ghostty)**
by [Mitchell Hashimoto](https://github.com/mitchellh). If you want a battle-tested
terminal to rely on every day, use Ghostty.

`ichor` is an independent implementation written from scratch in Blood. It shares
**no source code, assets, configuration format, or branding** with Ghostty — only
the open terminal standards (ECMA-48 / DEC VT / xterm, Kitty keyboard & graphics,
OSC 7 / 8 / 9 / 22 / 52 / 99 / 133 / 777, Sixel) and the MIT license.

---

## Install

### Homebrew (Apple silicon macOS & Linux)

```sh
brew install sendilkumarn/tap/ichor
ichor --version
```

### Release artifacts

Download from the [latest release](https://github.com/sendilkumarn/ichor/releases/latest):

| Platform | Artifact | Notes |
|---|---|---|
| macOS (Apple silicon) | `Ichor-<version>-macos-arm64.dmg` / `.zip` | Ad-hoc signed; strip quarantine with `xattr -dr com.apple.quarantine /Applications/Ichor.app` if downloaded via browser |
| Linux `x86_64` | `ichor-<version>-linux-x86_64.AppImage` / `.tar.gz` | `chmod +x` the AppImage |
| Linux `arm64` | `ichor-<version>-linux-arm64.AppImage` / `.tar.gz` | `chmod +x` the AppImage |

*(There is no Intel Mac build because Blood does not publish a `macos-x86_64` toolchain.)*

### Native packaging (out of the box)

Each packaging target lives in its own directory under `packaging/`:

| Target | Directory | Quick start |
|---|---|---|
| **macOS** (`.app`, `.dmg`, Homebrew) | [`packaging/macos/`](packaging/macos/) | `./packaging/macos/build-app.sh` |
| **Flatpak** (Freedesktop 24.08) | [`packaging/flatpak/`](packaging/flatpak/) | `flatpak-builder --user --install --force-clean build-flatpak packaging/flatpak/io.github.sendilkumarn.ichor.yml` |
| **Snap** (`core24`, classic) | [`packaging/snap/`](packaging/snap/) | `snapcraft pack --directory packaging/snap` |
| **Nix** (flake + derivation + devShell) | [`packaging/nix/`](packaging/nix/) | `nix develop ./packaging/nix` or `nix build ./packaging/nix` |

On Debian/Ubuntu Linux when running the standalone binary, install the host
windowing and text stack:

```sh
sudo apt install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 \
  libharfbuzz0b libfontconfig1 libfreetype6 libdbus-1-3
```

---

## Building from Source

Requires the [Blood](https://github.com/anomalyco/blood) toolchain (pinned in
[`.github/blood-toolchain.env`](.github/blood-toolchain.env)). On macOS, keep
`/usr/bin` ahead of any Swift toolchain `clang` shim so Blood's store sandbox
accepts `pkg/ui`'s C sources:

```sh
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
./build.sh build --frozen
./ichor --version
```

Run tests and lints (headless — no desktop window needed):

```sh
blood check --frozen
blood lint
BLOOD_NO_VERDICT_CACHE=1 blood test --frozen
```

---

## Marrow (Configuration)

Ichor reads a `key = value` configuration file (`marrow`) from the first present
location:

1. `$ICHOR_MARROW` / `$ICHOR_CONFIG`
2. `$XDG_CONFIG_HOME/ichor/marrow`
3. `$HOME/.config/ichor/marrow`

Reload live at any time with **`Cmd+Shift+,`** without interrupting running shells.

### Example `marrow`

```ini
# Appearance
serum = arterial              # arterial | venous | plasma | oxide
font_family = Menlo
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
clot_lines = 10000
cursor_shape = block          # block | bar | underline
cursor_blink = true
option_as_alt = none          # none | left | right | both
confirm_on_close = true
clipboard_write = focused     # deny | focused | allow
shell_integration = true      # auto-inject OSC 133 + OSC 7 for zsh/bash/fish

# Custom keybinding overrides (highest precedence)
# bind = cmd+shift+r = reload_marrow
```

---

## Keybindings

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
| `Control-Option-Space` | Summon / hide macOS Quick Terminal (`./ichor --quick`) |

---

## Security Policy

A terminal renders untrusted bytes from remote hosts, build logs, and `cat`ted
files. Ichor makes two deliberate, tested security refusals:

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

---

## Project Layout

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

## Performance & Diagnostics

- **Microbenchmarks:** `blood bench` (see [docs/performance.md](docs/performance.md) — `1.93 GB/s` plain feed, `210 us` full viewport rebuild, `32 ns` idle frame).
- **Live runtime telemetry:** press `Cmd+Shift+I` or run `ICHOR_STATS=1 ./ichor` to toggle the 64-sample rolling frame/pump latency HUD (zero overhead when closed).

---

## Known Issues & Disclaimer

See [KNOWN-ISSUES.md](KNOWN-ISSUES.md) for open findings (notably: `clot_lines`
is a byte budget converted once at width, and on-screen wide CJK/emoji/ligature
rendering awaits visual verification).

`ichor` is an experimental project under active development. Use at your own
risk.

## License

[MIT](LICENSE)
