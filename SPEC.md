# ichor

A native, windowed terminal emulator written in Blood.

This is an **original** terminal emulator. It implements the public terminal
standards (ECMA-48 / DEC VT / xterm sequences, the kitty keyboard and graphics
protocols, OSC 8/52/133, sixel) the same way every terminal does, but it is its
own program with its own name, serum, keybindings and layout. No code, name,
branding or asset from any other terminal is copied into it.

## Layers

| Layer | Source |
|---|---|
| Emulator core (parser, grid, scrollback, modes, selection, encodings) | `pkg/vt` — already complete, do **not** reimplement |
| Child process in a pseudo-terminal | `pkg/pty` |
| Window, GPU draw, input, fonts | `pkg/ui` + `pkg/ui/app` |
| Everything else — the app | this package, namespace `ichor.*` |

`pkg/vt` is a whole emulator without a window: `vt.Terminal.new(rows, cols)`,
`t.feed(bytes)`, `t.cell(row, col)`, `t.style_at(row, col)`, `t.encode_key(ev, opt)`,
`t.drain_events(out)`, `t.resize(rows, cols)`. The job of this package is to put a
PTY on one side of it and a window on the other.

## Modules

1. `marrow.blood` — `ichor.marrow`
   `Marrow` with defaults: font family/size, serum name, clot lines,
   cursor shape/blink, window padding, shell program + args, `option_as_alt`,
   confirm-on-close. A small `key = value` parser (`#` comments, trims
   whitespace, unknown keys collected as warnings rather than failing).

2. `serum.blood` — `ichor.serum`
   Named serums to a `vt.Palette`: 16 ANSI colors + fg, bg, cursor, selection.
   Ships `"arterial"` (the default), `"venous"`, `"plasma"` and `"oxide"`.
   Lookup by name returns `Option`.

3. `vein.blood` — `ichor.vein`
   `Vein` = one `pty.Pty` + one `vt.Terminal`. Spawn the configured shell at
   a grid size, `pump()` reads available PTY bytes and feeds the terminal,
   `write(bytes)` queues bytes for the child in order and `flush_out()` hands
   them over as the PTY takes them, `resize_with_pixels(rows, cols, px)` resizes
   both, `drain()` turns `vt.Event`s into body-level `Symptom`s (`Titled`,
   `Palpitation`, `Transfusion`, `Cwd`, `Flatline`). Must survive EOF and a dead
   child without trapping.

4. `pulse.blood` — `ichor.pulse`
   `ui` key and mouse events to `vt.KeyEvent` / `vt.MouseEvent`, then through
   `Terminal.encode_*` to `Impulse` bytes for the child. Reflex bindings are
   checked first (`Aspirate`, `Transfuse`, `Draw`, `Clamp`, `NextVein`,
   `PrevVein`, `Dilate`, `Constrict`, `Normalize`, scroll page/top/bottom,
   `Flush`).

5. `perfuse*.blood` — `ichor.perfuse`
   Perfuses the viewport: one pass over rows building styled runs of equal style,
   then cursor, then selection. Uses `PerfusionCache` with
   `Terminal.dirty_words`/`generation` so a quiet frame draws nothing new. Cell
   metrics come from the measured font; grid size is derived from window size
   minus padding. Split by concern across one namespace: `perfuse.blood`
   (metrics, styles, runs, cache), `perfuse_paint.blood` (the paint pass),
   `perfuse_motion.blood` (the motion curves), `perfuse_images.blood` (the GPU
   image cache and placement geometry) and `perfuse_png.blood` (decoding).

6. `confirm.blood` — `ichor.confirm`
   The close confirmation behind `marrow.confirm_on_close`: `PaneWork` folding
   the OSC 133 prompt/command lifecycle per pane, the `work_to_lose` predicate
   (exact under shell integration, the alternate screen as its only fallback),
   and the in-window panel — serum colours, `motion`-aware fade, `Enter` closes
   and `Esc` cancels, and nothing underneath it is live.

7. `heart.blood` — `ichor.heart`
   `ui.app` wiring: `Body` (veins, active vein, marrow, palette, font size),
   `Signal`, `draw`, `on`. Veins draw, clamp, and switch; clamping the last vein
   quits.

8. `main.blood` — entry point: load marrow, build body, run the window.

## Rules

- `blood check` and `blood test` stay green after every module.
- Every module ships tests; `vein`, `pulse` and `perfuse` tests must run
  without a window (use a `vt.Terminal` fed by hand).
- No `std.Unsafe`, no raw FFI in this package — `pkg/pty` and `pkg/ui` own that.
- Read the real API with `blood map --sig 'vt.*'` / `blood show`, never guess.
