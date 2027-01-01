# Performance

## Compare running terminals

Run the following command directly in each terminal, outside tmux or SSH.
Use the same grid, font, and point size. Leave the window visible and avoid
typing or resizing during the run. Python 3 and a POSIX terminal are required.

```sh
python3 scripts/pty-bench.py --lines 32768 --samples 7
```

Add `--output run.json` to save a report to a new file. The script enters the
alternate screen, warms up the terminal, then times 100 consecutive cursor
position requests. For each output workload it writes one warm-up batch and
seven measured batches. A cursor report after each batch confirms that the
terminal processed the preceding bytes. The script restores the screen and
TTY settings on exit.

The following run used macOS 27.4 on arm64, Menlo 14, 103 columns and 31 rows.
Both Ichor builds used Blood 0.0.28 with `--release`. Ghostty 1.4.0 ran with
default config files disabled and window state restoration off. Check the
reported dimensions because saved window geometry can override launch options.

| Metric | Ichor e8d75f3 | Ichor with batching and row reuse | Ghostty 1.4.0 |
|---|---:|---:|---:|
| Repeated query median, ms | 16.584 | 0.055 | 0.030 |
| Repeated query p95, ms | 17.062 | 0.091 | 0.059 |
| Plain output, MB/s | 7.59 | 14.04 | 229.62 |
| Styled output, MB/s | 9.06 | 33.87 | 153.05 |
| Wide and combining text, MB/s | 22.49 | 34.79 | 154.19 |

These are single-run results. Scheduling and system load affect throughput.
Repeated requests benefit from handling a child's follow-up query within the
same pump. A query after a long idle period can take longer. These measurements
cover PTY transfer, parsing and replies. They cannot establish keyboard-to-screen
latency, display refresh rate or GPU presentation time.

## Microbenchmarks

Run from the package root with the system compiler first on PATH.

```sh
export PATH="/usr/bin:$HOME/.blood/bin:$PATH"
blood bench
blood bench -k render
blood bench --save main
blood bench --compare main
```

Baselines live in `.blood/bench/` and are machine-specific. Repeat runs after
warm-up, especially for plain text. The in-memory benchmarks use a 160-column,
50-row terminal. One feed iteration contains 256 lines.

The median one-line scroll in this run fell from 206.4 µs to 7.6 µs. With
per-cell animation tracking enabled the new benchmark measured 9.9 µs.
The cache checks VT row identity and generation before moving styled runs,
cell snapshots and animation timestamps. It rebuilds from the first changed
row onward. Changes to palette, geometry, viewport offset or reverse video
still require a full rebuild.

## Scheduling and diagnostics

Ichor combines duplicate pump notifications within a dispatch batch. The UI
shares a soft 5 ms read budget across panes. Each pane gets a first read even
if the budget has expired. A bulk writer can refill the PTY briefly between
reads. Event handling runs between chunks and preserves reply order. An
individual read, parser call or OS wait can exceed the budget.

Background shells continue processing output, notifications and terminal
queries. Hidden tabs and zoomed-out siblings retain dirty rows for their next
reveal. Hiding the quick terminal suspends its motion timer.

Press `Cmd+Shift+I` or launch with `ICHOR_STATS=1 ./ichor` to see the rolling
64-sample HUD. It times runner turns and PTY pumps, including waits inside
those turns. Use a display profiler to measure presentation deadlines.
