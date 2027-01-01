#!/usr/bin/env python3
"""Measure a real terminal's PTY round trips and sustained output consumption."""
import argparse
import json
import math
import os
import re
import select
import statistics
import termios
import time
import tty

REPORT = re.compile(rb"\x1b\[([0-9]+);([0-9]+)R")


def exchange(payload):
    """Wait for a cursor report after the payload to include parser backlog."""
    started = time.monotonic_ns()
    data = memoryview(payload)
    while data:
        data = data[os.write(1, data):]
    os.write(1, b"\x1b[6n")
    reply = bytearray()
    while len(reply) < 1024:
        remaining = 10 - (time.monotonic_ns() - started) / 1e9
        if remaining <= 0 or not select.select([0], [], [], remaining)[0]:
            raise TimeoutError("no cursor report from terminal")
        chunk = os.read(0, 256)
        if not chunk:
            raise EOFError("terminal closed")
        reply.extend(chunk)
        if REPORT.search(reply):
            return time.monotonic_ns() - started
    raise ValueError("unexpected terminal input")


def measure(samples, lines):
    size = os.get_terminal_size(1)
    results = {"columns": size.columns, "rows": size.lines, "samples": samples,
               "lines_per_sample": lines}
    for _ in range(10):
        exchange(b"")
    times = sorted(exchange(b"") / 1e6 for _ in range(100))
    results["query_ms"] = {"median": statistics.median(times),
                           "p95": times[math.ceil(len(times) * .95) - 1]}
    for name, line in [
        ("plain", b"0123456789 worker completed a batch of records in 14ms\r\n"),
        ("sgr", b"\x1b[32mok\x1b[0m \x1b[1;34msrc/module\x1b[0m completed in 14ms\r\n"),
        ("wide", ("漢字 こんにちは e\u0301 " * 4 + "\r\n").encode()),
    ]:
        payload = line * lines
        exchange(payload)
        runs = [exchange(payload) for _ in range(samples)]
        results[name + "_MB_s"] = round(len(payload) * 1000 / statistics.median(runs), 2)
    if os.get_terminal_size(1) != size:
        raise RuntimeError("window changed size during measurement")
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--samples", type=int, default=7)
    parser.add_argument("--lines", type=int, default=4096)
    parser.add_argument("--output", help="write JSON to a new file")
    args = parser.parse_args()
    if not os.isatty(0) or not os.isatty(1):
        parser.error("run inside the terminal under test")
    if args.samples < 1 or not 1 <= args.lines <= 100000:
        parser.error("use positive samples and 1 to 100000 lines")
    previous = termios.tcgetattr(0)
    try:
        tty.setcbreak(0)
        # Keep Ctrl-C enabled and send CRLF without output translation.
        attrs = termios.tcgetattr(0)
        attrs[1] &= ~termios.OPOST
        termios.tcsetattr(0, termios.TCSANOW, attrs)
        os.write(1, b"\x1b[?1049h")
        time.sleep(.5)
        results = measure(args.samples, args.lines)
    finally:
        termios.tcsetattr(0, termios.TCSANOW, previous)
        os.write(1, b"\x1b[0m\x1b[?1049l")
    report = json.dumps(results, indent=2)
    print(report)
    if args.output:
        with open(args.output, "x", encoding="utf-8") as output:
            print(report, file=output)


if __name__ == "__main__":
    main()
