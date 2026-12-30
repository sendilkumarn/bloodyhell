# Performance

The README said for a long time that performance had not been measured under
load. It has now. `bench.blood` holds the benchmarks; run them with:

```sh
blood bench                    # everything
blood bench -k feed            # one path
blood bench --save main        # record a baseline
blood bench --compare main     # fail if it regressed
```

Baselines land in `.blood/bench/`, which is not committed — they are specific
to the machine that produced them, and comparing across machines is noise.

## Results

Apple M1, macOS 27.4, Blood 0.0.25, `-O3`, on a 50x160 grid. Each feed
benchmark pushes 256 lines, around 20 KB, per iteration.

| Benchmark | median | throughput |
|---|---|---|
| `feed_plain` | 10.4 us | 1.93 GB/s |
| `feed_sgr` | 29.3 us | 524 MB/s |
| `feed_wide` | 54.1 us | 455 MB/s |
| `render_coalesce_viewport` | 210 us | — |
| `render_cache_sync_after_one_line` | 248 us | — |
| `render_cache_sync_idle` | **32 ns** | — |
| `key_encode` | 24 ns | — |

## What the numbers say

**Parsing is not the bottleneck.** 20 KB of plain output parses in about ten
microseconds. Building one frame costs twenty times that. Anything that gets
slower here will get slower on the render side first.

**The idle frame really does rebuild nothing.** The README has claimed that
dirty-word tracking makes an idle frame free; at 32 ns against 210 us for a
full rebuild, that is a factor of about 6,600, and the claim is now a
measurement rather than a promise.

**A scroll is a full rebuild, and that is correct.** Feeding one line into a
full screen scrolls every row, so every row is dirty: 248 us, which is a full
coalesce plus the feed. Dirty tracking buys idle frames, not scrolling ones.
There is no bug here — the rows really did all move.

**There is a lot of headroom.** A 60 Hz frame budget is 16.7 ms. A full rebuild
at 210 us is 1.3% of it, so Ichor could rebuild the whole viewport about 79
times per frame and still make the deadline. At this grid size rendering is
nowhere near a limit.

**Styled and wide text cost what you would expect.** Colour roughly halves feed
throughput, because every SGR escape is a state change the parser cannot skip.
Wide and combining scalars cost about four times plain ASCII, because a wide
cell occupies two columns and writes a spacer beside itself.

**Keystroke encoding is irrelevant to latency** at 24 ns. If typing ever feels
slow, it is not this.

## What these numbers do not cover

This is the honest limit of the measurement. A `blood bench` function may not
declare `needs`, so every benchmark here runs against a `vt.Terminal` in
memory. None of the following is measured:

- GPU submission and compositing
- font rasterization and shaping
- the PTY read path and its syscalls
- actual on-screen frame time, which is what a user feels

So this establishes that the emulator and the render-plan construction are
fast, and that neither is a plausible bottleneck. For live on-screen telemetry
inside a running window (real runner frame turns and PTY pump durations),
toggle the built-in timing HUD with `Cmd+Shift+I` or launch with
`ICHOR_STATS=1 ./ichor`. The HUD uses a fixed 64-sample ring buffer with zero
per-frame heap allocations and zero overhead when closed.

## Variance

Most benchmarks are stable to within a fraction of a percent across runs.
`feed_plain` is the exception: the first run in a session lands around 12-19 us
and settles to about 10.4 us once warm. Quote the warm figure, and warm up
before comparing.
