# Ichor — design

Ichor is a terminal emulator. The name is the old word for the blood of gods.

Everything here is original: the name, the lexicon, the palette and the motion.
It implements the public terminal standards, but its look is its own.

## The reference

Not horror-film red. **A centrifuged blood sample.** Spin a vial and it
separates into three bands: packed red cells sunk to the bottom, a thin pale
buffy coat, and straw-yellow plasma floating on top. Blood is 55% plasma, and
plasma is straw — so the *foreground* of this terminal is straw, and the ground
beneath it is packed cell maroon. Warm, not neutral; a spun vial or an old
anatomical plate, not a hacker console.

The deliberate rejection: a near-black ground with one bright red accent. That
is where every blood theme lands and it reads as generic. Ichor's ground is a
deep venous maroon with a measurable red cast (#2A0A12, not #0B0B0B), and the
bright arterial red is rationed to exactly one job — the cursor.

## Palette: the `arterial` serum (default)

Base, named for the bands in the vial:

| Token | Hex | Role |
|---|---|---|
| `packed` | `#2A0A12` | background — packed red cells |
| `packed_deep` | `#1A050B` | recessed chrome, inactive veins |
| `plasma` | `#E3D9B0` | foreground — straw |
| `buffy` | `#B8AE97` | dim foreground — the buffy coat |
| `venous` | `#6E1423` | chrome, borders, the vein bar |
| `arterial` | `#D22A3A` | the one accent — spend it only on the cursor |

The sixteen ANSI slots come from real heme chemistry, which is what keeps this
palette from being invented. Hemoglobin breaking down really does pass through
green and yellow — biliverdin then bilirubin — and oxygen starvation really does
go blue.

| # | Name | Hex | Grounding |
|---|---|---|---|
| 0 | packed deep | `#1A050B` | settled cells |
| 1 | arterial | `#C8202F` | oxygenated |
| 2 | biliverdin | `#4F7A38` | green heme breakdown product |
| 3 | bilirubin | `#D9A62E` | yellow heme breakdown product |
| 4 | cyanosis | `#3C5A8A` | blue of oxygen starvation |
| 5 | hemolysis | `#A33C6E` | pink of burst cells |
| 6 | methemoglobin | `#3F8A86` | teal of oxidised heme |
| 7 | buffy | `#D8D2C4` | the pale coat |
| 8 | clot | `#4A2028` | congealed |
| 9 | fresh | `#F0434F` | just drawn |
| 10 | biliverdin bright | `#6F9E52` | |
| 11 | bilirubin bright | `#F0C254` | |
| 12 | cyanosis bright | `#5C7CB0` | |
| 13 | hemolysis bright | `#C75C92` | |
| 14 | methemoglobin bright | `#5FB0AA` | |
| 15 | plasma bright | `#F2EBD8` | |

Cursor `#F0434F`. Selection `#5A1020` under `#F2EBD8`.
Plasma on packed is roughly 11:1 — comfortably legible.

Other serums: `venous` (cooler, darker), `plasma` (inverted — straw ground, dark
text, for daylight), `oxide` (dried and muted, low saturation).

## Motion

Restraint: one memorable moment, everything else quiet. The boldness is spent
entirely on the cursor. No fade-and-slide on anything.

1. **Systole** — the hero. The cursor does not blink on a square wave; it beats
   on a cardiac curve at 72 bpm (833 ms). Alpha over normalised phase:
   sharp systolic upstroke 0.35 → 1.0 across the first 90 ms, fall to 0.55 by
   260 ms, a small secondary rise to 0.68 at 320 ms — the dicrotic notch, where
   the aortic valve snaps shut — then decay to 0.35 by 620 ms and hold.
   Piecewise linear over the phase; it is the valve notch that makes it read as
   a pulse rather than a throb.

2. **Bleed** — freshly written cells arrive at `fresh` `#F0434F` and settle to
   their true colour over 180 ms, ease-out cubic. Fresh blood drying. This
   answers an action (output landed) and shows what changed, so it earns itself.

3. **Flush** — the bell does not flash. The ground warms toward `venous` and
   back over 420 ms, ease-in-out: blood rising to the skin.

4. **Clamp** — switching veins slides the active underline, 160 ms ease-out.

5. **Flatline** — when a shell with OSC 133 integration reports a non-zero exit
   code (`OSC 133;D;<code>`), the systole envelope drops flat at its baseline
   alpha (0.35 — no upstroke, no dicrotic notch) for 600 ms, then resumes the
   normal 833 ms beat from phase zero. In every motion mode — including `calm`
   and `still` — the cursor also shifts to `venous` (`#6E1423` in `arterial`)
   until the next command begins (`OSC 133;C`), so the failure cue remains
   legible when motion is turned off.

`motion = full | calm | still` in marrow. `calm` keeps systole only; `still`
holds the cursor steady. Honour it everywhere.

## Lexicon

Rename from the body outward. Our own code only — `vt.*`, `pty.*` and `ui.*`
keep their names, they are dependencies.

| Was | Is | Why |
|---|---|---|
| `hellterm` | `ichor` | the blood itself |
| `config.blood` | `marrow.blood` | marrow makes blood; settings originate there |
| `theme.blood` | `serum.blood` | themes are serums |
| `session.blood` | `vein.blood` | one vessel carries one shell |
| `input.blood` | `pulse.blood` | keystrokes as beats |
| `render.blood` | `perfuse.blood` | perfusion is blood reaching tissue |
| `app.blood` | `heart.blood` | it pumps every vein |
| `Session` | `Vein` | |
| `Config` | `Marrow` | |
| `Theme` | `Serum` | |
| `State` | `Body` | the organism |
| `Msg` | `Signal` | nerve signal |
| `Effect` | `Symptom` | what the body reports |
| `Action` | `Reflex` | involuntary, fires before thought |
| `InputResult` | `Impulse` | nerve impulse |
| `RenderCache` | `PerfusionCache` | |
| scrollback | clot | congealed history |

Symptoms: `Titled`, `Palpitation` (bell), `Transfusion` (clipboard), `Cwd`,
`Flatline` (child exited).

Reflexes, from real phlebotomy and vascular vocabulary:
`Aspirate` (copy — to draw fluid out), `Transfuse` (paste — to put blood in),
`Draw` (new vein), `Clamp` (close vein), `NextVein`, `PrevVein`,
`Dilate` / `Constrict` (font size — vasodilation and vasoconstriction),
`Normalize` (reset size), `Flush` (clear the clot), and the scroll reflexes.

One line that is deliberately *not* in the lexicon: a new tab is `Draw`, never
"open vein." The pun is available and it is about self-harm. It stays out.

## The mark

The icon is the systole curve drawn as the line of text on a command line:
flat baseline, the sharp upstroke, the fall, then the dicrotic notch, with a
straw plasma block cursor sitting on the same baseline at the end. It is the
hero motion standing still — the one thing worth putting on the tile.

Arterial red on packed ground, no gloss, no drop. It survives 32px with the
notch merging into the fall, which is acceptable: the spike and the cursor are
what carry it at that size.

## Quality floor

Legible contrast in every serum. `motion = still` genuinely still. The straw
foreground never drops below 7:1 on its ground. No colour carries meaning
alone — the cursor is a shape as well as a beat.
