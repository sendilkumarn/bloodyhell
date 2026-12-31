# Known issues

Findings, recorded so they are visible rather than buried. Each says what is
established, what is not, and how to pick it up.

| # | Finding | Status |
|---|---|---|
| 1 | `clot_lines` is a byte budget, not a line count | addressed by `clot_bytes`; the conversion itself is `vt`'s |
| 2 | Unreproduced fuzz rejection in key-byte structure | closed |
| 3 | Flaky PTY spawn tests under sanitizers | addressed |
| 4 | Mouse selection coordinates | closed, via issue 5 |
| 5 | Wide glyphs rendered narrower than their cells | fixed, verified on screen |
| 6 | A soft reset hid a running command from the close question | fixed |
| 7 | Search marks and rows pinned below a scrolling region | fixed |
| 8 | The write-order test read a grid two writers share | fixed |
| 9 | Private-use glyphs need the family naming | addressed by `font_symbols` |
| 10 | What is not covered by a test, and why | a recorded floor |

Three of these need something `ichor` does not own to close completely: a row
cap in `vt` (1), a glyph-coverage query in `ui` (9), and a headless window host
in `ui` (10). Each says so where it is described.

## 1. `clot_lines` is a byte budget, not a line count

**Status:** addressed by `clot_bytes`, with the part that is `vt`'s still open.
Never a leak.

`marrow`'s `clot_lines = N` is passed to `vt` as `Scrollback.Lines(N)`, which `vt`
converts **once** into a byte budget at the configured terminal width. Narrow rows
are cheap, so a narrow grid retains far more rows than the nominal line count.

Measured:

| `clot_lines` | grid | lines fed | rows retained |
|---|---|---|---|
| 1 | 1x1 | 500 | 500 |
| 1 | 1x1 | 20000 | 20000 |
| 100 | 24x80 | 2000 | 928 |
| 100 | 24x80 | 20000 | 928 |
| 100 | 24x1 | 200000 | (bounded) |

**Memory is bounded** - 512 KiB to 1 MiB across all of the above, including 200000
lines into a 1-column grid (768 KiB). So this is a naming and contract problem, not
unbounded growth: `clot_lines` behaves as a floor expressed in bytes, not a cap
expressed in lines.

`vt.Terminal` exposes no public trim (`clear_scrollback` is all-or-nothing) and
no way to set the scrollback after construction — `vt.Config` takes it once and
`vt.Screen.new` takes the byte budget. So ichor cannot enforce an exact line
cap, and cannot re-derive the budget when a pane is resized. Found by the
property test in `vein_tests.blood`, which asserts the real contract: a
disabled clot keeps nothing, and allocation stays under a ceiling.

**What was done about it.** `marrow` now has `clot_bytes`, which is the unit
`vt` actually enforces and therefore the one that does not drift: a budget
given there is the budget, whatever width the pane ends up at. `clot_lines`
keeps its meaning and its default, and a byte budget wins when both are set,
because it is the one the emulator can keep to. Zero means unset rather than
"no clot", so `clot_lines = 0` is still how the clot is turned off — otherwise
"unset" and "none" would be the same word.

That gives anyone who cares about retention a setting that says what it does.
It does not make `clot_lines` mean lines, and nothing in ichor can: the
conversion happens inside `vt` at construction, and only a row cap there would
close it.

## 2. Unreproduced fuzz rejection in key-byte structure

**Status:** closed. Validator bug, not an encoder defect.

The fuzz property in `pulse_tests.blood` previously rejected a key payload that
the deterministic sweep never produced. The cause was legacy Alt-prefix
encoding: when `OptionAsAlt` is active (`.Left`, `.Right`, or `.Both`),
pressing `Option+'['` or `Option+'O'` emits the exact 2-byte sequence
`ESC [` or `ESC O`. Those are complete Alt-key payloads, not truncated CSI or
SS3 sequences. The deterministic sweep never hit them because it always passed
`OptionAsAlt.None`.

`is_well_formed_key_bytes` now recognises 2-byte `ESC [` and `ESC O` only when
`OptionAsAlt` is active for that key side and the input key is literally `'['`
or `'O'` (or `Shift+'o'`), so a genuinely truncated CSI/SS3 for any other key
is still rejected. Byte-structure checking is re-enabled in the fuzz property
and verified across 500 fuzz cases.

## 3. Flaky PTY spawn tests under sanitizers

**Status:** addressed. The cause is removed; the original flake was never
reproduced, so this is not proof it is gone.

The three tests that drive a real child (`/bin/echo`, `/bin/cat`) waited on a
fixed count of 100 pump attempts. That is a bet on how fast the machine is:
under the slower `--asan` / `--ubsan` builds one of them failed once in four
runs, having run out of attempts while the child was merely slow, not wrong.
Sanitizers reported no diagnostic.

They now wait on a ten-second wall-clock deadline taken from
`std.perf.now_ns()`, which needs no service and so works in the `/bin/cat`
test that provides no clock. A deadline fails only when the work genuinely did
not happen; ten seconds is far longer than any of these children need even
under a sanitizer, so a failure now means something is actually wrong.

Evidence: 13 sanitizer runs after the change (6 x `--asan -k spawn`,
4 x `--ubsan -k pumping`, 3 x `--asan -k pumping`) all passed. The honest
caveat is that the flake was not reproduced beforehand, so these runs show the
tests are stable, not that the specific failure is impossible.

Closed, and separate: `blood lint` reported `sleep_in_test` on the 2 ms yield
inside two of those loops (`ichor.vein.spawn /bin/echo ...` and
`ichor.heart.pumping a live vein ...`). Both yields are gone and `blood lint`
is clean.

A fake clock was never the answer — these tests wait on a real `waitpid`, which
no clock can hurry — but the yield was not buying anything either, because
there are two phases and only one of them ever waits:

- **Up to EOF**, `Vein.pump_within` blocks on the PTY master. That already *is*
  the event itself, and the yield sat outside it.
- **Past EOF**, there is no descriptor left to block on: EOF *is* the child
  having closed the slave, so the only thing still outstanding is `waitpid`
  catching up with an exit that has already happened. `pump_within` asks on
  every call, so asking again straight away is quicker than sleeping 2 ms first
  and no less certain.

`pty` exposes no blocking child wait — `Pty.try_wait` is `WNOHANG`, and
`Pty.close` reaps but consumes the `Pty`, which these tests still need — so
that last stretch is a poll either way. The ten-second deadline above is still
what turns a child that never exits into a failure, and it bounds the poll too.

## 4. Mouse selection: resolved by reading, not by dragging

**Status:** closed. The coordinate question was answered and guarded by a test;
the cell-metrics question it left open was answered by issue 5, and was the
half that was broken.

The worry was that `point_to_abs_cell` offsets by the window padding but not
the chrome strip. It does not need to, and the reason is structural rather
than arithmetic:

1. `View.on_input` attaches to **the node just closed**, not to the enclosing
   container.
2. In `draw`, the node closed immediately before the `on_input` call is the
   `TERMINAL_KEY` stack (opened at `heart.blood:795`, closed at `894`), not the
   `ROOT_KEY` column.
3. `ui.InputEvent` documents `x` and `y` as "in logical points relative to
   `rect` (the node's unclipped presented rect)".
4. `TERMINAL_KEY` is the second child of a `col` whose first child is the vein
   bar, so its presented rect already begins below the chrome.
5. `active_rect` is in the same space: `pane_frame` lays out into
   `window_h - vein_bar_height()`.

So pointer coordinates and pane rects share an origin, and subtracting the bar
height as well would double-count it.

A test pins this: *"pointer mapping shares the terminal stack's origin and adds
no chrome offset"* splits vertically so `r.y` is non-zero, then asserts that a
point three rows and two columns into the lower pane resolves exactly there.
Adding `vein_bar_height()` to the calculation makes it fail. That was checked
by injecting the offset: **the other 112 tests all still passed**, so nothing
previously covered this. The pre-existing split test only covers a horizontal
split, where `r.y` stays 0 and the vertical path is never exercised.

The honest limit: this establishes the origin is right. It does not establish
that `cell_width` and `cell_height` match the advance the font actually renders
at, which is the other way selection could drift.

That half is now settled, and badly: see issue 5. `cell_width` matches the
advance for ASCII and does not for anything drawn from a fallback face, so
selection on a row containing CJK, Hangul or emoji does pick the wrong cell.
The origin was never the problem.

## 5. Wide glyphs rendered narrower than the cells reserved for them

**Status:** fixed, and verified on screen the same way it was found.

Somebody finally looked at the glass. A sheet was rendered in which every
payload is exactly 8 columns by `vt`'s own reckoning — measured by feeding each
one into a `vt.Terminal` and reading the cursor column, not by guessing — and
each payload was bracketed by `|`. Every row's opening `|` sits at the same
place, so every closing `|` must too. Cascadia Code at 22pt, cell width
25.78px.

| Row | Payload | Closing `|` | Span | Error |
|---|---|---|---|---|
| ascii | `abcdefgh` | 464 | 9.03 cells | — |
| combine | `é` x8 | 464 | 9.03 | none |
| lig-arr | `=>` x4 | 464 | 9.03 | none |
| lig-neq | `!=` x4 | 464 | 9.03 | none |
| lig-dash | `->` x4 | 464 | 9.03 | none |
| cjk | 世界世界 | 434 | 7.86 | **−1.17 cells** |
| kana | こんにち | 434 | 7.86 | **−1.17 cells** |
| hangul | 한국어글 | 410 | 6.93 | **−2.10 cells** |
| emoji | 😀 x4 | 450 | 8.48 | **−0.55 cells** |
| zwj family | 👨‍👩‍👧‍👦 x4 | 450 | 8.48 | **−0.55 cells** |
| flag | 🇯🇵 x4 | 450 | 8.48 | **−0.55 cells** |
| skin tone | 👍🏽 x4 | 450 | 8.48 | **−0.55 cells** |

Per glyph: a CJK ideograph draws at about 85% of the two columns reserved for
it, a Hangul syllable at about 74%, an emoji at about 93%. **Ligatures are
fine** — all four ASCII rows land exactly where ASCII does, so shaping that
merges glyphs still preserves the run's total advance.

**Root cause**, in `perfuse_paint.blood:205`: a run of same-styled cells is
handed to `paint_text` as one string at one origin.

```
let run_x: f32 = opts.origin_x + (run.start_col.to_f32() * m.cell_width)
let _ = v.paint_text(run.text, ui.PaintText { at: ui.Rect { x: run_x, ... } ... })
```

The run's *start* is cell-positioned correctly. Every glyph after it inside the
run is positioned by the text engine using the font's own advances. For ASCII in
a monospace font the advance equals `cell_width` and nothing shows; for a glyph
that came from a fallback face — Cascadia Code has no CJK, no Hangul and no
emoji — the advance is whatever that face uses, and the rest of the row slides
left by the accumulated difference. The error is cumulative, so a row of prose
containing CJK drifts further the further along it goes.

What this costs: any full-screen program drawing a box around text that contains
CJK or emoji has its right-hand border in the wrong column, `ls` output with
emoji misaligns, and mouse selection on such a row picks the wrong cell — which
is the half of issue 4 that could not be settled by reasoning about origins.

**The fix** is not "position every cell separately", which would give up the
single-draw fast path that makes an ASCII row cheap. `coalesce_row` now ends a
run at any cell that is not printable ASCII in a narrow cell, so such a cell
gets a run to itself; since the paint pass already places a run at
`start_col * cell_width`, a solo run lands on its own column by construction and
the paint pass did not change at all.

Re-rendered and re-measured: every closing delimiter now sits at 476, on every
row.

| Row | Before | After |
|---|---|---|
| ascii, combining, ligatures | 464 | 476 |
| cjk, kana | 434 (−1.17 cells) | **476** |
| hangul | 410 (−2.10 cells) | **476** |
| emoji, zwj family, flag, skin tone | 450 (−0.55 cells) | **476** |

The private-use row lands at 478, two pixels out, which is the ink edge of the
replacement box rather than a delimiter; all eight of its glyphs now render
where only four did before. They are still boxes: see issue 9.

**What it costs**, measured against the same commit without the change:
coalescing an all-ASCII viewport goes from 182.0 us to 188 us (+3%), and a
viewport of wide and emoji text from 213.0 us to 247.1 us (+16%), which is the
extra draw calls doing their job. An idle frame is unchanged at 30 ns.
`bench_render_coalesce_viewport_wide` was added so the second number stays
visible.

A first version of the predicate cost +7.9% on the ASCII path because it ran on
cells that are skipped as blanks; moving it below the skip recovered that.

**Still unverified:** how this behaves with a font that covers CJK natively. The
advances measured here came from fallback faces, and a font with its own CJK may
differ -- though the fix no longer depends on the advance being right, only on
the glyph being alone in its run.

## 6. A soft reset hid a running command from the close question

**Status:** fixed. One honest limit remains, below.

`ichor.confirm.work_to_lose` read `vt`'s retained OSC 133 semantic region to
know whether a command is running. A soft reset (`CSI ! p` / `DECSTR`) clears
that region along with the rest of the pen state, so a command that reset the
terminal and then kept working looked idle, and closing its pane asked nothing.
A full reset (`RIS`) lost it the same way.

The backstop that does not work is reading the prompt *marks* instead, which
outlive the pen. `PromptMarks` records `A`, `B` and `C` as marks but keeps a `D`
only as the exit code on the preceding `.Prompt` mark, and a bare `OSC 133;D`
with no code is indistinguishable from no `D` at all. Shell integrations that
emit a bare `D` are common, so a marks-based rule would report those panes as
busy for ever: a question on every single close, which is the one failure mode
the whole design is built to avoid.

What does work is the *event* stream, which the marks list is not. A bare `D`
arrives as `PromptEvent.CommandEnd { exit_code: .None }` — a distinct event, not
an absence — so folding the lifecycle out of the drained marks distinguishes
exactly the case the retained marks cannot. `Pane.command_running` now holds
that fold: set by `C`, cleared by any `D` and by the `A` or `B` of the next
prompt. It lives outside the emulator, so a reset does not reach it, and
`work_to_lose` takes it as a third piece of positive evidence beside the
semantic region and the alternate screen.

The two signals are kept side by side because each is blind where the other
sees, and the fold does **not** replace the region:

- The region survives a flooded event queue. The queue is bounded, and marks
  really are dropped: feeding `A`, then 800 bells, then `C` and draining once
  yields **one** prompt mark, not two. Eviction is oldest-first — the `C`
  is the one that survives — so the mark nearest a close is the mark that
  arrives.
- The fold survives a soft reset, which no amount of reading the emulator can.

**The limit:** a `D` buried under enough later events to be evicted inside a
single frame leaves the pane reported busy until the next prompt event. Unlike
the marks rule this is self-correcting — the next `A`, `B`, `C` or `D` puts the
flag right, and in a shell that is the very next thing that happens — so it
costs at most one extra question, not a question for ever. The one case neither
signal covers is a `D` lost to a flood *and* a soft reset in the same pane.

Covered by `confirm_tests.blood`: a unit test over the predicate (`DECSTR` and
`RIS` each clearing the region while the fold holds, and the fold never making
an idle pane busy), and an end-to-end test through a real `Body` — a command
that soft-resets mid-flight still raises the question, and then ends with a
bare `D` and closes without a word. Both fail if the fold is removed.

## 7. Search marks and rows pinned below a scrolling region

**Status:** fixed. One honest limit remains, below.

The selected search match is remembered as a *lifetime row* — rows the clot has
already evicted, plus the row the match sits on — which is stable across
eviction, and compared only within one reflow generation, which makes it stable
across resets and rewraps.

That was not stable for a row pinned below a partial scrolling region. A program
that sets a region from the top of the screen to just above a status line makes
`vt.screen_scroll_up_ext` append to the clot and copy the pinned rows to higher
absolute rows, so a match on that status line got a new lifetime row without
moving on screen. A rescan read that as "the selected match is gone", placed the
selection after it, and under continuous output Enter could keep landing on it
instead of moving on.

`search` now records the region with each group — the screen's height, the last
row of its scrolling region, and the clot length that turns an absolute row into
a screen row. A `Mark` taken on a row below a region that ends above the last
row keeps the *screen* row it sits on, and `Results.anchor_row` resolves that
screen row against the clot as it is at restore time, so the pinned row is found
where it actually is. Every other match is still named by its lifetime row.

`vt.RowId` is no help here, and not only because `Terminal.row_id` addresses the
viewport: `PageList.copy_row_within` keeps the *destination* row's id, so a
pinned row's identity does not travel with its contents.

The limit: a screen row only names the match while the row is still pinned on a
screen of the same height. Narrowing the region is fine — `DECSTBM` moves
nothing by itself, so a row pinned below the old region is pinned below the
narrower one too — but widening it, putting it back over the whole screen, or
resizing hands the row back to ordinary scrolling at a moment nothing in
`search` can see. The mark then falls back to its lifetime row, which places the
selection rather than matching it: the same answer a width change gets, and for
the same reason. Closing that too would need either a row identity in `vt` that
survives being copied, or a signal when the region changes.

Covered by `search_tests.blood`: four unit tests over the placement itself
(pinned rows anchored across region scrolls, region-internal matches still
following their lifetime rows, duplicate occurrences on one pinned cell, and
each way a region can move), and three through a real `vt` — a `DECSTBM` status
line that Enter no longer repeats, `CSI r` plus `CSI S` putting the region back,
and a resize under one.

## 8. The write-order test read a grid two writers share

**Status:** fixed, by moving the assertion rather than patching the test.

`ichor.vein.writes queued behind a backlog reach the child in the order they
were made` spawns `/bin/cat`, writes 300 numbered lines and then one more, and
asserts that `mark-0`, `mark-299` and `mark-last` appear in that order in
`format_plain`. It failed once on CI with `5181 >= 3902` — `mark-last` found
before `mark-299` — and has not been reproduced since.

What was measured while looking into it:

- **Every marker reaches the grid twice.** `std.text.count` reports exactly 2
  for each of the three. The line discipline echoes a line as it accepts it, and
  `cat` writes the same line back after reading it. The assertion compares
  *first* occurrences, which are the echo copies, so what it mostly checks is
  that the host echoed in order — not, as its name says, that the child received
  in order.
- **The two writers concatenate on a row.** 300 lines plus one arrive as about
  600 logical lines but leave 484 scrollback rows, because neither writer agrees
  with the other about where a line ends. At 80 columns a row can therefore
  overflow, and a marker that straddles the wrap is no longer in the text at
  all: one run showed `mark-299` with a single copy while `mark-0` and
  `mark-last` both had two. A substring search then silently compares a position
  from one stream against a position from the other, which is what a result like
  `5181 >= 3902` looks like.

So the failure is a property of reading a shared grid for substrings, not
evidence that the outbox reordered anything. `pty` exposes `echo_state` but no
way to turn echo off, so the second writer cannot be removed from the test.

**What was tried first, and why none of it worked.** Waiting for both copies of
every marker rather than the first sight of one times out under load. Widening
the grid so no row can wrap makes the dump large enough that scanning it once
per poll starves the ten-second budget. Asserting each marker's copy count turns
a rare ordering failure into a frequent one. Writing `\n` instead of `\r`, on
the theory that a bare carriage return was not being taken as a line delimiter,
left 542 rows rather than 556 — fewer, not the ~602 the theory predicted. Over
eight full-suite runs the original passed eight times and every variant failed in
most, so each attempt was reverted.

**The fix.** The assertion moved to where ichor owns the guarantee. `Outbox` —
the queue of bytes owed to the child — is now tested directly: 300 writes plus
one more behind them, drained in uneven pieces of 1 to 37 bytes so the drain
crosses the compaction threshold at a different offset each lap, with the output
compared to the input byte for byte. No child, no line discipline, no grid, so
nothing that can reorder or hide a byte except the queue under test. A second
test covers a partial drain, a refill behind the remainder, over-asking, and a
clear.

The integration test stays, under a name that says what it can establish — that
a write larger than the line discipline accepts is delivered whole — and asserts
that the first and last markers both came back, which `cat` could not do without
reading everything between them. It no longer reads order out of the grid, and
the comment there says why.

Mutations confirm the new tests bite: making `advance` lose a byte of its offset
fails 2, and making `push` prepend rather than append fails all 3.

## 9. Private-use glyphs need the family naming

**Status:** addressed by `font_symbols`, with a limit that is not ichor's to
close.

A row of powerline and Nerd Font glyphs (`U+E0B0`, `U+F015`, `U+F09B`,
`U+E0A0`, `U+F121`) rendered as replacement boxes under
`font_family = Cascadia Code`, which has no private-use area.

A private-use code point is one Unicode assigns no meaning to, so nothing can
pick a font for it the way a system picks one for 世 or é: the family that
defines the glyph has to be named. `marrow` now has `font_symbols` for exactly
that, and `coalesce_row` marks a cell whose text is entirely private-use so the
paint pass draws it from that family instead. The ranges routed are the BMP
area at `U+E000..U+F8FF` and the two supplementary planes Nerd Fonts v3 uses.

Verified with `font_symbols = Cascadia Code NF`: the row draws real glyphs, and
the closing delimiter on all thirteen rows of the sheet sits at the same pixel,
spread zero.

Bold and italic are not consulted for such a run. A private-use glyph is an
icon and the family that has it rarely has a bold cut of it, so asking would
get a synthesised slant over an icon, or nothing.

**The limit.** This is not a general fallback chain, and cannot be one here.
Choosing a family per glyph needs a way to ask whether a family covers a code
point, and `ui` exposes none — `Window.font` binds a family to a face slot and
that is the whole surface. For the same reason a `font_symbols` naming a family
that is not installed cannot be reported: registration answers nothing, so the
glyphs stay boxes exactly as if the setting were unset. Closing either properly
means a coverage query in `ui`.

## 10. What is not covered by a test, and why

**Status:** a floor, recorded so it is a decision rather than an oversight.

Every function in the package was worked through. 499 of 540 are now called
directly by a test; this is what the remaining 41 are. Blood has no coverage
instrumentation — no `coverage` verb, no flag on `test` or `build` — so there
is no line or branch figure to quote and none is claimed here. "Covered" below
means a test names the function and asserts something about what it returns or
changes.

### Cannot be reached from a test (15)

**Needs a window.** `ui.WindowHost` is an `extern service` bound to C symbols,
not a Blood service a test layer can stand in for, and implementing one would
mean the raw FFI this package does not allow. `ui.FakeShell` is a headless
*backend*, which the scene tests use, but it is not a host. So: `ichor.main`,
`ichor.launch`, `ichor.quick.install`,
`ichor.heart.run`, `step_runner_turn`, `sync_host_font_metrics`,
`sync_host_images`, `flush_host_clipboard`, and the `ImageCache` window
methods `release_all_window`, `flush_releases_window`, `sync_vein_window`.
Each needs `ui.WindowHost`, and `ui` publishes no headless or fake host, so
nothing can drive them where the suite runs.

**Needs a `ui.View` and a `Body` at once.** A view exists only inside
`ui.Scene.step_with`, whose app type must be `Discard` — and `Body` is not,
because a pane holds a linear PTY guard. The checker refuses it.

This turned out to be ichor's coupling rather than a `ui` limitation, and three
of the five were fixed by removing it. The confirmation panel read seven values
from the `Body`, the telemetry pill three and the tab badges five — none of
them panes or PTYs — so each now takes a small plain-data input
(`PanelInput`, `HudInput`, `BadgeInput`) and is drawn in a headless scene by a
test. The thin function that gathers those values from the `Body` is what is
left uncovered, and it is now field reads and nothing else.

`draw_vein_bar` and `draw_new_vein` were not split. The first reaches into the
layout and the notice, the second into the panes themselves to spawn a vein, so
neither is the same small gather; splitting them would be a larger change than
the testability is worth today.

The paint pass proper *is* covered the same way, in `perfuse_paint.blood`,
because it always took a view and a terminal rather than a view and a `Body`.

`resolve_placement_anchor` is a third kind: reachable in principle, but calling
it means building a `vt.KittyPlacement`, whose `Absolute` anchor carries a
`vt.RowId` that only `vt` can construct. It is exercised through placements fed
as real protocol instead.

### Exercised, but never named (the rest)

The measure asks whether a test *calls* a function. These are run by every
test that goes through the layer above them, and several are run by tests
written specifically to drive them — they simply are not named:

`vein.set_nonblocking` (runs on every spawn), `panes.rebind` (runs inside
`restore`, which is covered), `quick.draw` (passed to a scene as a value rather
than called), `heart.append_vein`, `apply_transfusion_symptom`, `dispatch_pulse`
and `apply_fake_actions`, the `perfuse_paint` layers `paint_rows_and_overlays`,
`paint_run_with_bleed`, `paint_underline` and `flush_run_as` (all driven by the
headless scene tests), and the `ichor.search` scan functions `scan`, `rebuild`,
`rescan_stale`, `take_reusable_matches` and `locate`, which the session tests
call from the `ichor.heart` half of the same file and so are counted against
the other namespace.

Naming them would mean adding accessors to production code, or writing a test
whose only effect is to mention a function. Neither makes the code more
correct, so neither was done.

### What this cost, and what it found

The exercise was worth more than the number. It found a crash — a marrow line
as ordinary as `bind = cmd+é = copy` took ichor down at launch, because `pulse`
folded case by pushing bytes into a text builder (fixed). It found dead code,
once `draw_viewport` became tested and `blood lint` could see that nothing
reached it (removed). And it corrected a dozen assumptions about ichor's own
behaviour that were written down wrongly before being measured — among them
that `clamp01` treats infinity as 1.0 (it is 0.0), that `mix_u64` can tell its
arguments apart (XOR is commutative), that `reveal` reports whether a row got
on screen (it reports where the search bar must go), and that scrolling margins
are per-screen (they survive the alternate-screen switch, as in xterm).
