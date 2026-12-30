<img src="docs/images/ichor-icon.png" alt="" width="104" align="right">

# ichor

A native, windowed terminal emulator written in Blood.

![ichor demo](docs/images/ichor-demo.gif)

*Animation rendered from the shipped values — the `arterial` serum, Menlo at the
real cell metrics, and the systole envelope with its dicrotic notch. Not a screen
capture; the screenshots below are.*

![ichor running a shell session](docs/images/ichor-session.png)

The `arterial` serum: straw plasma on packed-cell maroon, with the vein bar
above and the cursor beating at 72 bpm.

| Several veins | A single vein |
|---|---|
| ![three veins open](docs/images/ichor-veins.png) | ![one vein](docs/images/ichor-single-vein.png) |

The chrome strip is always reserved, even for one vein, so the first grid row is
never drawn beneath the macOS window buttons.

## Inspired by Ghostty

This project was inspired by **[Ghostty](https://github.com/ghostty-org/ghostty)**,
the terminal emulator by [Mitchell Hashimoto](https://github.com/mitchellh).
Ghostty is what set the bar here: a fast, native, GPU-accelerated terminal that
treats correctness of the escape-sequence surface as a feature rather than an
afterthought. If you want a terminal to actually use day to day, use Ghostty.

`ichor` is an independent implementation written from scratch in Blood. It shares
**no source code, assets, configuration format or branding** with Ghostty — only
the ambition. The two necessarily agree on the public terminal standards (ECMA-48 / DEC VT /
xterm sequences, the Kitty keyboard protocol, OSC 8 / 52 / 133), because those
are open specifications that every terminal implements. What a terminal does
with `OSC 52` once it has parsed it is a policy question, and ichor answers it
its own way: see [Clipboard Access](#clipboard-access-osc-52).

Ghostty is MIT licensed; none of it is vendored, copied or translated here.

## Install

Homebrew, on Apple silicon macOS and on Linux:

```sh
brew install sendilkumarn/tap/ichor
ichor --version
```

Or take an artifact from the [latest release](https://github.com/sendilkumarn/bloodyhell/releases/latest):

| Platform | File |
|---|---|
| macOS (Apple silicon) | `Ichor-<version>-macos-arm64.dmg` — drag to Applications |
| Linux x86_64 | `ichor-<version>-linux-x86_64.AppImage` or the `.tar.gz` |
| Linux arm64 | `ichor-<version>-linux-arm64.AppImage` or the `.tar.gz` |

**There is no Intel Mac build.** Blood publishes no `macos-x86_64` toolchain and
`blood build --target` offers no such triple, so one cannot be produced.

On macOS, the app is ad-hoc signed but not notarized, so a copy that arrives
quarantined — from the DMG, or a browser download — is refused on first launch.
Right-click it and choose Open, or:

```sh
xattr -dr com.apple.quarantine /Applications/Ichor.app
```

Installing through Homebrew sets no quarantine flag, so that route needs none of
this. Ichor ships as a formula rather than a cask because Homebrew stopped
accepting casks that fail Gatekeeper checks on 2026-09-01.

On Linux, the binary links the host's windowing and text stack:

```sh
sudo apt install libwayland-client0 libxkbcommon0 libxcb1 libxcb-randr0 \
  libharfbuzz0b libfontconfig1 libfreetype6 libdbus-1-3
```

Mark a downloaded AppImage executable first (`chmod +x`); GitHub release
downloads never carry the bit.

## Architecture

| Layer | Package | Role |
|---|---|---|
| Emulator core | `vt` (`pkg/vt`) | Parser, screen grid, scrollback, modes, selection, input encodings |
| Child process | `pty` (`pkg/pty`) | Pseudo-terminal spawning, I/O, resize, and teardown |
| Window & GPU UI | `ui` + `ui.app` (`pkg/ui`, `pkg/ui/app`) | Native desktop window, scene/draw pipeline, fonts, clipboard, input |
| Application | `ichor.*` (this package) | Marrow, serums, veins, pulse dispatch, perfusion, heart, entry point |

`ichor` contains no `std.Unsafe` and no raw FFI; all OS and graphics
bindings live in `pty` and `ui`.

## How it works

A terminal emulator is two pipes and a grid. `ichor` is the glue around Blood's
`vt` core, which already implements the emulator proper.

**Output — child process to screen:**

```
shell (sh, zsh)  ->  pty.Pty  ->  vein.pump()  ->  vt.Terminal.feed(bytes)
                                                          |
                                                          v
                                                   cell grid + clot
                                                          |
             window  <-  ui paint marks  <-  perfuse.draw_viewport_cached()
```

`heart` polls each vein every 16 ms. `vein.pump()` drains whatever the PTY has
and feeds it to `vt.Terminal`, which runs the escape-sequence state machine and
writes cells into the grid. `perfuse` then walks the viewport, coalesces runs of
cells that share a style, and emits paint marks. `vt.Terminal.generation()` and
`dirty_words()` mean an idle frame rebuilds nothing.

**Input — keystroke to child:**

```
key event  ->  pulse.handle_key()  ->  Reflex?  ->  heart handles it (copy, new vein, ...)
                                    \
                                     ->  vt.Terminal.encode_key()  ->  pty write  ->  shell
```

`pulse` checks the binding table first, so `Aspirate` (copy) and `Draw` (new
vein) never reach the child. Anything else is encoded by `vt` into the exact
bytes the terminal's current modes call for — application cursor keys, the Kitty
keyboard protocol, mouse tracking — and written to the PTY.

A PTY master takes very little at a time - on macOS the line discipline stops
at 1022 bytes once the child stops reading - so a write is not assumed to land.
Each vein keeps an outbound queue, bounded at 8 MiB, which `heart` drains on its
poll cadence and faster while there is a backlog. Once anything is queued, later
writes go behind it rather than down the descriptor, so order is kept. A write
that will not fit is refused whole rather than truncated, which keeps a paste's
bracketed-paste markers with the text they wrap, and ichor says so at the right
of the vein bar instead of losing the input silently.

**What the child reports back** arrives as `Symptom` values drained from the
terminal: `Titled` (OSC 0/2), `Palpitation` (the bell), `Transfusion` (OSC 52
clipboard), `Cwd` (OSC 7), `Prompt` (OSC 133 prompt/command lifecycle and exit
codes), and `Flatline` when the child exits. Replies the terminal owes the
child, such as cursor-position reports, are written straight back to the PTY
and never surface to the app.

A `Transfusion` is a request, not an instruction: `heart` judges it against
[`clipboard_write`](#clipboard-access-osc-52) before any of it reaches the
system clipboard, and never answers a clipboard *read*.

## Building and Running

Ensure `/usr/bin` precedes the Blood toolchain (and any Swift `clang` shim such
as `~/.swiftly/bin/clang`) on `PATH` so `clang` resolves to `/usr/bin/clang`:

```sh
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
```

Check, lint, build, and run:

```sh
blood check
blood lint
blood build
./ichor
```

`blood build` compiles `ichor.main` to the `./ichor` binary in the package
root. On startup, `ichor` loads its marrow settings, resolves the serum, spawns
the configured shell in a PTY (advertising `TERM=xterm-256color` and
`COLORTERM=truecolor`), and launches a 900×580 (minimum 240×160) native window.

### Where a shell opens

A new shell starts in the directory its pane already reports through OSC 7, so
a new tab or split opens where you were working. When that is unknown — at
startup, or with a shell that emits no OSC 7 — it starts in the directory
`ichor` itself was started from, and failing that in `$HOME`. Each candidate
has to be a directory that can still be opened *and* entered, so a pane whose
directory has since been deleted, unmounted or made unsearchable still opens a
tab. A relative `shell` path (`./my-shell`) is resolved against the directory
`ichor` was started from rather than the pane's.

Only a command that means the same file from any directory is moved this way:
a plain interactive shell (`shell_args` empty or `-l`) whose program is an
absolute path, an anchorable relative path, or a bare name on a `PATH` with no
relative entries. Anything else — `-c "cd src && make"`, `startup.sh`, `zsh`
with `PATH=./bin:…` — keeps `ichor`'s own working directory, is passed exactly
as written, and is never rewritten. A Dock, Finder or
`launchd` start reports `/` as its working directory; `ichor` discards that and
uses `$HOME`, so a double-clicked Ichor opens at home rather than at the root of
the disk.

Exit codes:

- `0`: clean exit (last vein clamped or window closed)
- `1`: failed to spawn the initial shell vein
- `2`: failed to open the native desktop window

### Named workspaces

Use `--workspace NAME` or set `ICHOR_WORKSPACE` to keep projects separate.
Names take 1–40 characters from `a-z`, `0-9`, `-` and `_`.

```sh
./ichor --workspace api-dev
ICHOR_WORKSPACE=api-dev ./ichor
./ichor --list-workspaces
```

Running the same command again brings that workspace forward. Use
`Cmd+Ctrl+Left` and `Cmd+Ctrl+Right` to cycle through open named projects
alphabetically. Quick Terminal has its own global shortcut.

On clean window close, Ichor saves the tab and pane layout and known local
working directories in `~/.ichor/workspace-NAME/session.json`. Reopen the same
workspace to restore them. Transcripts require `save_session = true`. With
[tmux enabled](#circulation), each workspace uses its own server. For example,
run `tmux -L ichor-api-dev list-sessions` to inspect the shells for `api-dev`.

On macOS, run `./ichor --quick` to start the floating `quick` workspace.
Press `Control+Option+Space` to hide or summon it while Ichor runs.
See [Quick Terminal](docs/quick-terminal.md) for setup and shortcut conflicts.

## Building the distributable artifacts

To get a double-clickable app with the icon, in the Dock and in Spotlight:

```sh
./scripts/bundle.sh               # -> ./Ichor.app
./scripts/bundle.sh /Applications # or install it
```

To build everything a release ships for the host platform — on macOS the disk
image and the zip, on Linux the tarball and the AppImage — plus their checksums:

```sh
./scripts/dist.sh                 # -> dist/
```

Releases themselves go through pull requests: run the **Prepare a release**
workflow, edit the changelog on the branch it opens, and merging it tags the
version and publishes. See [docs/releasing.md](docs/releasing.md) for the whole
pipeline, the Homebrew tap setup, and what it would take to notarize.

## Marrow (Configuration)

`ichor` resolves its marrow file from environment variables in this order:

1. `$ICHOR_MARROW` (when set and non-empty)
2. `$ICHOR_CONFIG` (when set and non-empty)
3. `$HELLTERM_CONFIG` (legacy fallback, when set and non-empty)
4. `$XDG_CONFIG_HOME/ichor/marrow` (with fallback to `ichor/config` and `hellterm/config` when `XDG_CONFIG_HOME` is set and non-empty)
5. `$HOME/.config/ichor/marrow` (with fallback to `ichor/config` and `hellterm/config` when `HOME` is set and non-empty)

If none of these is set or the file does not exist, `ichor` uses its defaults
quietly.

### File Format

- Plain `key = value` lines.
- Blank lines and `#` comments (full-line or inline outside quotes) are ignored.
- Leading and trailing whitespace around keys and values is trimmed.
- Keys are case-insensitive and hyphens (`-`) are normalized to underscores
  (`_`), so `confirm-on-clamp` and `confirm_on_clamp` are equivalent.
- Values may be unquoted, single-quoted (`'...'`, literal), or double-quoted
  (`"..."`, supporting `\"`, `\\`, `\n`, and `\t`).
- Unknown keys are logged as warnings to `stderr` without failing.
- A malformed line or an invalid value costs you that line and nothing else: it
  is logged to `stderr`, the setting it names keeps the value it already had,
  and every other line in the file still applies.
- `shell` and `shell_args` are one setting in two keys, because arguments
  written for one program must never be handed to another. A file that sets
  either of them and has any line rejected keeps neither: both go back to the
  values they had, and a warning on `stderr` names the shell that will actually
  run. Setting `shell` without `shell_args` clears the arguments rather than
  inheriting the previous shell's.
- A leading UTF-8 byte order mark is ignored.
- A marrow file that cannot be read, or that is not valid UTF-8, is logged to
  `stderr` and `ichor` starts from defaults.

### Supported Keys

| Key | Aliases | Default | Accepted Values |
|---|---|---|---|
| `font_family` | — | `"Menlo"` | Any non-empty font family name (the literal `"monospace"` selects the built-in `ui.FACE_MONO` face; any other name registers regular and bold faces with the host) |
| `font_size` | — | `14.0` | Float in `4.0..=256.0` (points) |
| `serum` | `theme` | `"arterial"` | `arterial`, `venous`, `plasma`, `oxide` (case-insensitive; unknown names warn on `stderr` with the available serums and fall back to `"arterial"`) |
| `clot_lines` | `clot`, `scrollback_lines` | `10000` | Integer in `0..=10000000` (`0` disables the clot) |
| `cursor_shape` | — | `block` | `block`, `underline`, `bar` (alias: `beam`) |
| `cursor_blink` | — | `true` | Boolean: `true`/`yes`/`on`/`1` or `false`/`no`/`off`/`0` |
| `window_padding` | — | `12.0` | Float in `0.0..=256.0` (points, applied on all four sides) |
| `shell` | — | `"/bin/sh"` | Non-empty path or program name to spawn |
| `shell_args` | — | *(empty)* | Whitespace-separated arguments (supports `'...'` and `"..."` with `\"` and `\\` escapes) |
| `option_as_alt` | — | `none` | `none` (`false`), `left`, `right`, `both` (`true`) |
| `tmux_path` | — | *(empty)* | Absolute path to a tmux executable for live sessions |
| `save_session` | — | `false` | Save a local transcript and tab layout on clean window close |
| `confirm_on_close` | `confirm_on_clamp` | `true` | Boolean: `true`/`yes`/`on`/`1` or `false`/`no`/`off`/`0`. Ask before a close that would stop a running command — see [Closing something that is busy](#closing-something-that-is-busy) |
| `motion` | — | `full` | `full` (systole, bleed, flush and clamp), `calm` (systole cursor beat only), `still` (no animation at all) |
| `clipboard_write` | `osc52_write`, `transfusion_write` | `focused` | `deny` (aliases `never`, `off`, `false`, `none`), `focused` (aliases `focused_only`, `active`), `allow` (aliases `always`, `on`, `true`) — who may replace the system clipboard through `OSC 52`. Clipboard *reads* are always refused and have no setting. See [Clipboard Access](#clipboard-access-osc-52) |

Example marrow file:

```ini
# ~/.config/ichor/marrow
font_family = "JetBrains Mono"
font_size = 15
serum = arterial
clot_lines = 25000
cursor_shape = bar
cursor_blink = true
window_padding = 12
shell = /bin/zsh
shell_args = -l
option_as_alt = left
motion = full
clipboard_write = focused
```

## The mark

The icon is the same centrifuged vial the palette is named for. Spin a sample
and it separates into three bands, and the icon shows them in their real order
and roughly their real proportions: straw plasma on top at about 55% of the
volume, the thin pale buffy coat between, and packed red cells sunk to the
bottom. Arterial red is spent in one place, as the palette asks.

`docs/images/ichor-icon.svg` is the source. After editing it, run
`./scripts/icons.sh` to regenerate the PNGs and `docs/Ichor.icns`; the rasters
are committed so that building Ichor needs no SVG renderer.

## Built-in Serums

Each serum provides 16 ANSI palette entries, foreground, background, cursor,
selection foreground/background, the chrome tokens the window itself is drawn
with (`packed_deep`, `buffy`, `venous`, `arterial`), and a light/dark
`vt.ColorScheme`:

| Name | Scheme | Background | Foreground | Cursor | Selection BG / FG |
|---|---|---|---|---|---|
| `arterial` *(default)* | Dark | `#2A0A12` | `#E3D9B0` | `#F0434F` | `#5A1020` / `#F2EBD8` |
| `venous` | Dark | `#1B0914` | `#D8D2B8` | `#E84660` | `#441530` / `#ECE6D8` |
| `plasma` | Light | `#F2EBD4` | `#260910` | `#D22A3A` | `#DFB8BC` / `#1E070D` |
| `oxide` | Dark | `#241818` | `#D4CAB4` | `#C45056` | `#4A2B2E` / `#E6DFCE` |

`arterial` is the centrifuged sample itself: straw plasma on packed-cell
maroon. `venous` is the same blood deoxygenated — cooler and darker. `plasma`
inverts it into daylight, and `oxide` is the dried, muted iron-oxide version.

Serum lookup trims whitespace and is case-insensitive. There are no aliases; a
name outside the four above warns on `stderr` and falls back to `arterial`.

## Circulation

Both settings are optional. To use live shells and disk recovery together,
add these lines to your marrow file. Use the absolute path from `command -v tmux`.

```ini
tmux_path = /opt/homebrew/bin/tmux
save_session = true
```

- **Live sessions** use one tmux session per Ichor pane on a separate server
  (`tmux -L ichor list-sessions`). Close the window to detach. Reopen Ichor
  to reconnect to surviving shells. **Cmd+W terminates the focused pane’s
  tmux session. The tab × terminates every session in that tab.**
  The server starts with an empty tmux configuration. Standard tmux behavior
  applies, including `Ctrl+B` then `[` for history and `q` to leave copy mode.
  Programs see tmux's terminal capabilities. Use an empty `tmux_path` for direct PTYs.
- **Disk recovery** saves the layout, focused pane, local directories when known,
  and up to 500 history rows plus the screen per pane on clean window close.
  Direct shells report directories via OSC 7. Direct alternate screens are skipped.
  After a reboot, Ichor starts fresh shells and restores the transcript into
  Ichor's primary screen. A tmux client can cover that screen while attached.
  Saved text is never sent as shell input. Live sessions take precedence over
  saved transcripts. A crash can leave the disk copy out of date.
- **Privacy** matters. The unencrypted snapshot (`~/.ichor/session.json` by default) can
  include secrets printed by programs. It is created with owner-only permissions.
  Disable `save_session` and delete the file to forget it. Closing the final tab
  explicitly clears the snapshot when saving is enabled. Saves exceeding 64 panes
  or 8 MiB leave the previous snapshot in place.
- Use empty `shell_args` or `-l` for recovery. Other arguments disable it to
  avoid repeating startup commands. A second instance opens independently while
  the first holds the session lock.

Run the optional live integration tests with
`ICHOR_TEST_TMUX="$(command -v tmux)" BLOOD_NO_VERDICT_CACHE=1 blood test -k 'tmux '`.
Each test uses an isolated server.

## Default Keybindings and Mouse Behavior

Reflex keybindings are checked before key encoding and swallowed on key
release so they never leak bytes to the child process (even when Kitty keyboard
event-type reporting is active). Non-repeatable reflexes ignore OS key
auto-repeat.

| Shortcut | Reflex | Repeatable | Notes |
|---|---|---|---|
| `Cmd+C` | `Aspirate` | No | Copies the active terminal selection to the clipboard |
| `Cmd+A` | `SelectAll` | No | Selects the full active screen and retained history. Press `Cmd+C` to copy |
| `Cmd+Shift+C` | `CopyViewport` | No | Copies the rows currently in view and keeps your selection and scroll position |
| `Cmd+V` | `Transfuse` | No | Pastes clipboard text into the active vein (honours bracketed paste) |
| `Cmd+T` | `Draw` | No | Creates a new tab and activates it |
| `Cmd+1` through `Cmd+8` | `VeinAt` | No | Switches to the numbered tab, counting from the left. Missing positions do nothing |
| `Cmd+9` | `LastVein` | No | Switches to the rightmost tab |
| `Cmd+J` | `RecentVein` | No | Toggles between the current pane and the previously active pane if it is still open |
| `Cmd+W` | `Clamp` | No | Closes the focused pane, asking first if it is busy. Closing the last pane in a tab closes that tab. Closing the final tab quits |
| `Cmd+Shift+]` (or `Cmd+Shift+}`) | `NextVein` | Yes | Switches to the next tab (wraps around) |
| `Cmd+Shift+[` (or `Cmd+Shift+{`) | `PrevVein` | Yes | Switches to the previous tab (wraps around) |
| `Cmd+=`, `Cmd++`, `Cmd+Shift+=`, `Cmd+Shift++` | `Dilate` | Yes | Increases font size by `1.0` pt (up to `256.0` pt) |
| `Cmd+-` | `Constrict` | Yes | Decreases font size by `1.0` pt (down to `4.0` pt) |
| `Cmd+0` | `Normalize` | No | Resets font size to `marrow.font_size` |
| `Shift+PageUp` | `ScrollPageUp` | Yes | Scrolls up one viewport page into the clot |
| `Shift+PageDown` | `ScrollPageDown` | Yes | Scrolls down one viewport page |
| `Shift+Home` or `Cmd+Home` | `ScrollToTop` | No | Jumps to the top of the clot |
| `Shift+End` or `Cmd+End` | `ScrollToBottom` | No | Jumps to the bottom (live screen) |
| `Cmd+Up` | `PrevPrompt` | Yes | Scrolls up to the previous OSC 133 prompt row in the clot (no-op without marks) |
| `Cmd+Down` | `NextPrompt` | Yes | Scrolls down to the next OSC 133 prompt row or returns to the live screen (no-op without marks) |
| `Cmd+Shift+A` | `SelectLastOutput` | No | Selects the output region of the most recent finished OSC 133 command and copies it via `Aspirate` (no-op without marks) |
| `Cmd+K` | `Flush` | No | Clears the clot (scrollback history) |

### Split panes

Each pane runs its own shell (a vein). Split the focused pane again to nest
splits. Click a pane to focus it and drag a divider to resize adjacent panes.

| Shortcut | Action |
|---|---|
| `Cmd+D` | Split side by side |
| `Cmd+Shift+D` | Stack panes vertically |
| `Cmd+Option` + arrow key | Focus the neighboring pane in that direction |
| `Cmd+Shift+Enter` | Zoom the focused pane to fill the tab or restore the split layout |
| `Cmd+W` | Close just the focused pane |
| Tab `×` | Close the entire tab, including all its panes |

### Closing something that is busy

With `confirm_on_close = true` (the default), closing the focused pane
(`Cmd+W`), closing a tab (the `×`) and closing the window all stop and ask when
they would interrupt work. Nothing is asked when there is nothing to lose: a
shell sitting at its prompt closes as quietly as it always did.

**What counts as work.** One pane at a time, on either of two pieces of positive
evidence:

- **A command is running**, exactly as [shell
  integration](#shell-integration-osc-133) reports it: from `OSC 133;C` (a
  command started running) until the next `A`, `B` or `D` (a new prompt, a line
  being read, or the command finishing). A missing `D` is not fatal — the next
  prompt ends the command too. This is the only signal that sees a command which
  prints nothing and leaves the screen alone, and it is read from the emulator's
  own retained state, so a pane that floods its output cannot lose the mark and
  be closed without a word.
- **The alternate screen is active**, which `vim`, `less`, `htop` and friends
  switch to and a shell at its prompt never does. This is all `ichor` has to go
  on with no shell integration at all, and it still catches a full-screen program
  whose `C` was lost to a flood of other output.

Nothing else counts. `ichor` cannot see the process table from inside the
emulator, so a pane on the primary screen with no shell integration is taken to
be idle: a `make` running under a shell without integration closes without a
question. Install shell integration if you want the exact rule; `ichor` would
rather close quietly than ask every time.

The decision is made on what the panes are doing at that instant: a close drains
every pane's pending output first, so a command that has only just started still
stops the close.

Closing a tab or the window asks once, counting every busy pane in what would
close. [With tmux enabled](#circulation), closing the window only detaches and
every shell keeps running, so nothing is lost and nothing is asked; closing a
pane or a tab stops its shell for real and still asks.

A tab is named in the question, shortened to 28 columns, because the `×` of a
tab you are not looking at closes work the panel is covering — and a title is the
child's to choose, so it is never allowed to push the buttons off the window. The running count stays live: a command that
finishes while the question is up stops being claimed. The question still waits
until you answer it, even once nothing is running — a panel that closed itself
would hand your next keystroke to a shell you were not looking at.

| Key | Action |
|---|---|
| `Enter` | Close (or quit), stopping what is running |
| `Esc` | Cancel and change nothing |

Only a bare, fresh press counts: `Cmd+Shift+Enter` is the zoom shortcut, and an
auto-repeat from a key you were already holding when the question appeared is
not an answer. `Cancel` and `Close` buttons do the same with the pointer. While
the question is up, no keystroke, paste or click reaches the shell underneath
it — not even the release of the key that answered it, and a click on the vein
bar hands the keyboard straight back to the question; output keeps arriving and
keeps scrolling behind the panel. The panel is drawn in the active serum's
colours, and under `motion = full` it fades in over `140 ms`; under `calm` and
`still` it is simply there. In a window too short for the roomy layout it
tightens up and drops the key hint, so the buttons are always reachable.

Answering `Enter` on the window's question quits exactly as closing the window
always did, session snapshot included. Cancelling writes nothing at all.

### Links

`Cmd`+click opens the link under the pointer: the hyperlink a program declared
with OSC 8 if there is one, otherwise a URL read out of the row. It works while
a program is tracking the mouse, because that is the only way to say it.

Only `http`, `https`, `mailto` and `ftp` are opened. `file:` reaches anything on
disk, `data:` and `javascript:` execute, and a scheme nobody recognises is
whatever happens to be registered for it on this machine — so a link a program
printed cannot talk ichor into any of them. A bare `example.com` is text, not a
link: guessing that a word is a host is how a terminal opens a browser at
something you only meant to read.

The URL is handed to `open` (macOS) or `xdg-open` (Linux) as a single argument.
No shell is involved at any point.

### Search

Press `Cmd+F` to search the focused pane’s screen and scrollback, or
`Cmd+Shift+F` to search every pane in every tab. Type or paste with `Cmd+V`.
Results refresh as you edit. Literal search ignores ASCII case by default.

| While searching | Action |
|---|---|
| `Cmd+I` | Toggle case sensitivity |
| `Cmd+R` | Toggle Blood regular expressions |
| `Enter`, `Cmd+G` or `Down` | Next match, wrapping to the first |
| `Shift+Enter`, `Cmd+Shift+G` or `Up` | Previous match, wrapping to the last |
| `Esc` | Close search |

Regular expressions match one trimmed display row at a time. Matches must
contain at least one character and cannot span rows.

### Shell Integration (OSC 133)

When your shell emits FinalTerm / OSC 133 semantic prompt marks (`A` prompt
start, `B` command input start, `C` command execution / output start, `D;<code>`
command finished), `ichor` enables four features:

- **Prompt jumping** (`Cmd+Up` / `Cmd+Down`): jumps across prompt rows in the
  clot and clamps cleanly at the earliest prompt and live bottom.
- **Select & copy last command output** (`Cmd+Shift+A`): locates the most recent
  finished command's `SemanticKind.Output` cells from the marks, selects the
  exact output region, and puts it on the clipboard via `Aspirate`.
- **Flatline failure cue**: when a command finishes with a non-zero exit code
  (`OSC 133;D;<code>`), the cursor tints to `venous` (`#6E1423` in `arterial`)
  until the next command starts (`OSC 133;C`) in every motion mode — including
  `calm` and `still`. Under `motion = full`, the systole pulse also flatlines at
  its baseline alpha (`0.35`, no upstroke or dicrotic notch) for `600 ms` before
  resuming its normal beat.
- **Exact close confirmation**: a pane is known to be busy between `C` and the
  next `A`, `B` or `D`, so
  [closing something that is busy](#closing-something-that-is-busy) also sees a
  command that prints nothing, not only a program that takes over the screen.

Shells without OSC 133 integration keep working: prompt jumping and
select-last-output degrade to strict no-ops, the cursor behaves normally, and the
close confirmation is left with the alternate screen as its only evidence.

Mouse and vein bar interactions:

- When terminal mouse tracking (`?9`, `?1000`, `?1002`, `?1003` with X10, SGR,
  SGR-pixel, or URXVT encoding) or alternate scroll (`?1007` on the alternate
  screen) is active, pointer and wheel events are encoded and sent to the child.
- Otherwise, left-drag selects characters, double-click selects a word,
  triple-click selects a line, `Option`+drag starts a block selection, and the
  mouse wheel scrolls the clot by 3 lines per notch.
- The vein bar has clickable tab titles, a `×` to close each tab and a `+` to create a tab.

### Clipboard Access (OSC 52)

`OSC 52` lets a program ask the terminal to put something on the system
clipboard, or to hand the clipboard back. Both halves are a security problem,
because anything that can print to a terminal can print `OSC 52`: a `cat` of a
file someone else wrote, a prompt built from a branch name, a remote host at the
far end of an `ssh`, a build running in a tab nobody is looking at.

**Writes** are governed by [`clipboard_write`](#supported-keys):

| Value | Who may replace the clipboard |
|---|---|
| `deny` | Nobody. Only your own `Cmd+C` (`Aspirate`) writes the clipboard |
| `focused` *(default)* | Only the pane you are looking at: ichor's window has keyboard focus **and** the request came from the active pane inside it |
| `allow` | Any pane, foreground or background |

The default is `focused` rather than `deny` because `OSC 52` has one
overwhelmingly common honest use — a `tmux` or an editor on a remote host
copying into your local clipboard while you watch it happen — and `deny` would
break it for everyone to stop an attack that `focused` already stops. It is
`focused` rather than `allow` because nothing legitimate writes your clipboard
from a pane you cannot see. An explicit clear (`OSC 52;Pc;`) counts as a write:
wiping what you were about to paste costs you just as much as replacing it.

"Focused" is settled by stable pane identity, not by position: a pane that
flatlines is closed while its neighbours are still being read, which promotes
one of them and renumbers the rest. A write that neighbour queued while it was
still in the background stays refused — it is judged against the pane that had
your attention when the read began, not against the promotion you have not seen
yet.

A refused write is counted on `Body.clipboard_writes_denied` and reported once
per run on `stderr`, naming the current policy — enough for whoever is debugging
a remote copy that stopped working, and quiet enough that a program looping on
`OSC 52` cannot bury every other message.

**Reads** (`OSC 52;Pc;?`, a program asking the terminal to send the clipboard
back) are refused always, from every pane, with no setting to turn them on. A
reply would hand whatever you last copied — a password, a token, a recovery
phrase — to whatever printed the query, and over `ssh` that is a machine you may
not own. A write at worst costs you a paste; a read is exfiltration. `vt`
reports the request and never answers one itself, so the refusal is silence:
nothing is written back to the child. Refusals are counted on
`Body.clipboard_reads_denied` and reported once per run on `stderr`.

`OSC 5522` (the Kitty multi-MIME clipboard protocol) is parsed by `vt` and
deliberately not wired to the system clipboard at all, so it is not a way around
either rule.

### Progress Bars (OSC 9;4)

A program can report how far along its own work is with ConEmu's
`OSC 9;4;<state>[;<percentage>]`, and `ichor` draws it as a thin rule along the
bottom edge of that program's tab slot in the vein bar — never as a pop-up, and
never anywhere it can push the tabs around.

| State | Sequence | How it is drawn |
|---|---|---|
| Normal | `OSC 9;4;1;<pct>` | `plasma`, filling the slot in proportion |
| Error | `OSC 9;4;2;<pct>` | ANSI `arterial` (`#C8202F`), same geometry |
| Indeterminate | `OSC 9;4;3` | a travelling segment, a third of the slot wide |
| Paused | `OSC 9;4;4;<pct>` | `bilirubin` (`#D9A62E`), same geometry |
| Hidden | `OSC 9;4;0` | nothing — the indicator is taken off the bar |

A percentage out of range is clamped to `0..=100`, and a state sent without one
(`OSC 9;4;1`) is drawn the indeterminate way in that state's colour, because a
full bar would be claiming a completion the program never reported.

The indeterminate sweep honours [`motion`](#supported-keys): under `full` the
segment travels out and back across the slot every `1400 ms`; under `calm` and
`still` it is a steady dimmed rule across the whole slot, so the state is still
legible and nothing on screen moves. A bar with a percentage on it never
animates in any mode — it moves when the program says it moved.

The bright `arterial` accent stays rationed to the cursor: the error bar spends
the ANSI arterial slot instead, which is a different red on purpose. A tab shows
the indicator of the pane you have selected inside it, or of a background split
if that is the only one with work running.

### Notifications (OSC 9, OSC 777, OSC 99)

Three notification protocols are accepted and all three land in the same place:

- `OSC 9;<body>` — the plain ConEmu notification, a body with no title.
  (`OSC 9;4` and `OSC 9;9` are the numeric subcommands above and the working
  directory, and are never read as notification text.)
- `OSC 777;notify;<title>;<body>` — title and body.
- `OSC 99;<metadata>;<payload>` — the Kitty desktop-notification protocol, with
  `p=title` (the default) and `p=body` payloads, and `e=1` base64 payloads.
  Chunks that carry no text (`p=alive`, `p=close`, `p=icon`, `p=buttons`, `p=?`)
  are accepted and produce nothing. A base64 payload that does not decode to
  control-free UTF-8 is dropped rather than painted into the chrome.

`ichor` does not raise a desktop notification — it has no business taking over
your screen on a program's say-so. What it does is quieter:

- **A dot on the tab.** The tab whose pane raised the notification gets a small
  `buffy` dot above its pill, and it stays there until you look at that tab.
  Looking is what clears it: switching to the tab, or giving the window the
  keyboard back when the notification arrived while you were in another
  application.
- **A notice in the vein bar.** The text appears at the right of the bar for
  five seconds, the same mechanism that reports input `ichor` could not deliver.
  It is elided to 64 columns: the text belongs to the program, and a 2 KiB
  "title" must not push your tabs off the bar.

Nothing is raised at all for a pane you are already looking at. The program that
asked has just printed whatever it is about on the screen in front of you, and
repeating it in the chrome is the noise the dot exists to avoid. Split siblings
count as in view, because they are drawn at the same time as the focused pane.

Only the most recent notification is kept per pane — a badge is a badge however
many arrived behind it. A Kitty notification streamed as a `p=title` chunk and
then a `p=body` chunk is joined back into one notification rather than two dots.

## Module Layout

The core modules live in the package root.

- [`marrow.blood`](marrow.blood) (`ichor.marrow`) — `Marrow` defaults,
  `key = value` parser (`parse`, `parse_over`, `load_file`), warning collection,
  and typed `ParseError`.
- [`links.blood`](links.blood) (`ichor.links`) — what counts as a link in a
  row of terminal text, which schemes may be opened, and the column-to-byte
  mapping a click needs; plus the `ichor.heart` glue that resolves the link
  under the pointer and hands it to the desktop.
- [`serum.blood`](serum.blood) (`ichor.serum`) — `Serum` definition,
  `vt.Palette` conversion, built-in serums (`arterial`, `venous`, `plasma`,
  `oxide`), `names`, and `lookup`.
- [`vein.blood`](vein.blood) (`ichor.vein`) — `Vein` combining a `pty.Pty` and
  `vt.Terminal`: spawning, non-blocking/timed `pump`, safe `write`,
  `resize_with_pixels` / `resize_terminal`, `drain` / `drain_terminal_events`
  (`Titled`, `Palpitation`, `Transfusion`, `Cwd`, `Flatline`, and automatic VT
  reply forwarding), and graceful `close`.
- [`pulse.blood`](pulse.blood) (`ichor.pulse`) — data-driven `Binding` table,
  `Reflex` matching, `Impulse` routing, modifier/key/pointer translation, and
  `handle_input_event` routing through `vt.Terminal.encode_key`, `encode_mouse`,
  and `encode_focus`.
- `ichor.perfuse` — everything between a `vt.Terminal` and the window, in five
  files of one namespace:
  - [`perfuse.blood`](perfuse.blood) — font/cell metrics, window-to-grid
    sizing, SGR style resolution (`map_style`), per-row styled run coalescing
    (`coalesce_row`), the incremental `PerfusionCache` keyed by
    `vt.Terminal.generation()` and `dirty_words()`, selection rectangles and
    cursor geometry.
  - [`perfuse_paint.blood`](perfuse_paint.blood) — the paint pass itself:
    memoized `ui.View` painting (`draw_viewport_cached`), backgrounds, text,
    decorations, cursor and image layers.
  - [`perfuse_motion.blood`](perfuse_motion.blood) — the cardiac and reactive
    curves (systole, bleed, flush, clamp, flatline) as pure functions of
    elapsed nanoseconds.
  - [`perfuse_images.blood`](perfuse_images.blood) — the `ImageCache` keyed on
    vt's graphics revisions, and placement-to-rectangle geometry.
  - [`perfuse_png.blood`](perfuse_png.blood) — `vt.KittyImage` decoding and the
    PNG reader behind `f=100`.
- [`confirm.blood`](confirm.blood) (`ichor.confirm`) — the close confirmation:
  the `work_to_lose` predicate over `vt`'s retained OSC 133 semantic region and
  the alternate screen, the `Confirm` panel state and its text, plus the panel's
  own drawing, focus trapping and key handling.
- [`pane.blood`](pane.blood) (`ichor.heart`) — `Pane`: one shell and
  everything ichor keeps beside it (render cache, title, working directory,
  id, cursor and flatline state), so there is one list and one index rather
  than seven kept in step by hand.
- [`heart.blood`](heart.blood) (`ichor.heart`) — `Body`, `Signal`, `draw`, `on`,
  `shell`, and `run` integrating `ui.app.Runner`, multi-vein lifecycle, vein
  bar, host font metrics, clipboard sync and the `OSC 52` clipboard policy,
  pointer selection/clot scrolling, and PTY fd / timer wakeups.
- [`main.blood`](main.blood) (`ichor`) — marrow path resolution
  (`resolve_marrow_path`), marrow loading (`load_marrow`), serum resolution
  (`resolve_serum`), and `main`.

## Measuring performance

```sh
blood bench                 # every benchmark in bench.blood
blood bench -k feed         # just the feed path
blood bench --save main     # record a baseline, then --compare main
```

Results and what they mean are in [docs/performance.md](docs/performance.md).
The benchmarks are dead code in a release build: including them changes the
binary by seven bytes.

## Running the Tests

With the `PATH` configured as above:

```sh
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
blood test
```

`blood test` caches passing verdicts; pass `BLOOD_NO_VERDICT_CACHE=1` to force a
full re-run of every test:

```sh
BLOOD_NO_VERDICT_CACHE=1 blood test
```

All tests run headless without opening a desktop window, exercising marrow
parsing, serum palettes, VT/PTY veins (including live `/bin/echo` and
`/bin/cat` round-trips), key and mouse pulse encoding, row coalescing and
dirty-row caching, vein lifecycle transitions, and a `ui.Scene` draw pass
via `ui.FakeShell` and `ui.OutlineText`.

## Known issues

See [KNOWN-ISSUES.md](KNOWN-ISSUES.md). The one most likely to surprise you:
**`clot_lines` is converted to a byte budget at your terminal's width**, so a
narrow window retains considerably more lines than the number you set. Memory
stays bounded (512 KiB - 1 MiB); the line count does not.

## Disclaimer

**Use at your own risk.**

`ichor` is an experiment, not a product. It is young, lightly exercised, and has
had no security review. Expect bugs, including ones that lose output or drop a
session. Do not rely on it for anything that matters, and do not run anything
through it you could not afford to lose or to have rendered incorrectly.

It is provided as is, without warranty of any kind, express or implied. You are
responsible for whatever happens in a shell you open with it.

If you want a terminal to depend on, use [Ghostty](https://github.com/ghostty-org/ghostty).

## What is not implemented

Inline images are rendered for both the **Kitty graphics protocol** (direct
`t=d` transmission in RGB24, RGBA32, and PNG `f=100`, z-index layering above
cell backgrounds and beneath the cursor, source cropping, viewport clipping,
grid scrolling, relative placements, `U+10EEEE` Unicode placeholders, and
multi-frame animation playback with partial sub-frame compositing) and
**DEC Sixel** (routed through `vt`'s unified graphics store), backed by a
per-vein GPU texture cache keyed on `vt.Terminal.kitty_revision()`.

**Deliberate security refusal — Kitty external transfer media (`t=f`, `t=t`, `t=s`):**
`ichor` intentionally accepts **only direct (`t=d`)** image data and will not
read local files or POSIX shared memory on a child's behalf. Allowing a remote
host (e.g. over `ssh`) to request local file paths via Kitty graphics turns the
terminal's error replies into a file-existence and file-size oracle against the
user's machine. A regression test pins that `t=f`, `t=t`, and `t=s` never load
images and emit identical replies for existing and missing paths.

Remaining graphics gaps and other missing or unverified features:

- **Sixel pixel aspect ratio.** `vt` currently decodes Sixel at a 1:1 pixel
  ratio (`P1` and raster aspect attributes are ignored).
- **Automatic shell integration injection.** `ichor` handles OSC 133 marks
  emitted by your shell (prompt jumping, last-output selection, and the
  flatline failure cue), but does not auto-inject integration scripts into
  `zsh`/`bash`/`fish`; configure your shell to emit OSC 133 sequences.
- **Ligatures and complex shaping** are untested.
- **Mouse selection** hit-testing is settled and guarded by a test: `on_input`
  binds to the terminal stack, not the root column, so pointer coordinates and
  pane rects share an origin and no chrome offset is wanted. What is still
  unverified is whether the cell metrics match the advance the font renders at.
  See [KNOWN-ISSUES.md](KNOWN-ISSUES.md) #4.
- **Wide CJK and emoji** are handled by `vt` but have not been checked on screen.
- **GPU submission, font rasterization and on-screen frame time** are not
  measured. The emulator and render-plan paths are: see
  [docs/performance.md](docs/performance.md), which records 1.93 GB/s on plain
  output, a 210 us full viewport rebuild, and a 32 ns idle frame.

## License

[MIT](LICENSE), the same licence as [Ghostty](https://github.com/ghostty-org/ghostty).
