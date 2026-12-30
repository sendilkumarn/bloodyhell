# Known issues

Open findings, recorded so they are visible rather than buried. Each says what is
established, what is not, and how to pick it up.

## 1. `clot_lines` is a byte budget, not a line count

**Status:** real, understood, documented. Not a leak.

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

`vt.Terminal` exposes no public trim (`clear_scrollback` is all-or-nothing), so
ichor cannot enforce an exact line cap without discarding the whole clot. Found by
the property test in `vein_tests.blood`, which now asserts the real contract: a
disabled clot keeps nothing, and allocation stays under a ceiling.

## 2. Unreproduced fuzz rejection in key-byte structure

**Status:** open. Not known to be a defect.

A fuzz case in `pulse_tests.blood` reports a key payload its structural validator
rejects. What is established:

- The encoder **never traps**, under any input tried.
- It **never leaks a reflex** to the child - verified across all 32 kitty keyboard
  flag values x 3 `modifyOtherKeys` modes x 16 modifier combinations x every
  binding x press/repeat/release.
- It **never returns an empty payload**.
- An exhaustive deterministic sweep of ~140k encodings (every kitty flag, every
  modifier combination, all named keys, F0-F40, the full 7-bit character range,
  all three key actions) finds **no** structurally malformed payload. That sweep
  ships as a test.

What is not established: whether the fuzz case reflects a genuine encoder defect
or a remaining flaw in the validator. The validator has already been wrong twice -
it assumed a payload is exactly one CSI (a concatenation of complete sequences is
equally valid), and it required valid UTF-8 (the fuzzer deliberately draws lone
surrogates and scalars above 0x10FFFF, which no UI layer can produce, and whose
encoding is not a desync hazard). Both were fixed.

Because a third unverified assumption is not worth asserting, the fuzz property now
checks only the invariants above, and byte structure is asserted by the
deterministic sweep instead.

To resume: the failing case is reachable from the tape, and bisecting showed it
lands in the byte-structure branch rather than the reflex branches. The dimensions
the deterministic sweep does **not** cover are `KeySide.Right`, the non-`None`
`OptionAsAlt` variants, DECCKM, LNM, and the alternate screen - in combination.
Note that adding `dbg` to a fuzz target makes it require native execution and it
will be refused, so instrument by bisecting branches instead.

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

**Status:** the coordinate question is answered and guarded by a test. What
remains unverified is rendering, not hit-testing.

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
that `cell_width` and `cell_height` match the advance the font actually
renders at, which is the other way selection could drift, and which needs
measuring on screen.

## 5. Unverified on screen

Rendering, not logic. `vt` handles these and `perfuse` has coalescing tests for
them, but nobody has confirmed what reaches the glass:

- **Wide CJK and emoji.** Run coalescing is tested — including ZWJ sequences,
  skin-tone modifiers and regional-indicator flags, with exact column spans. The
  untested part is whether the rendered advance matches the two columns the
  grid reserves.
- **Ligatures and complex shaping.** Untested entirely. Cascadia Code is a
  reasonable font to try, since it has programming ligatures.

Settling either means looking at a window, so neither can be closed from a
test suite.

## 6. A soft reset hides a running command from the close question

[Closing something that is busy](README.md#closing-something-that-is-busy) reads
`vt`'s retained OSC 133 semantic region to know whether a command is running. A
soft reset (`CSI ! p` / `DECSTR`) clears that region along with the rest of the
pen state, so a command that resets the terminal and then keeps working looks
idle, and closing its pane asks nothing.

The obvious backstop — reading the prompt marks instead, which outlive the pen —
does not work. `PromptMarks` records `A`, `B` and `C` as marks but keeps a `D`
only as the exit code on the preceding `.Prompt` mark, and a bare `OSC 133;D`
with no code is indistinguishable from no `D` at all. Shell integrations that
emit a bare `D` are common, so a marks-based rule would report those panes as
busy for ever: a question on every single close, which is the one failure mode
the whole design is built to avoid.

Missing a command that soft-resets mid-flight is the rarer and smaller harm, so
that is the trade this takes. Closing the window or a tab still asks whenever
any *other* pane in it has evidence, and a full-screen program is still caught by
the alternate screen regardless of its marks.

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
