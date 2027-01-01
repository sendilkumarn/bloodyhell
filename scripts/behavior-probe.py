#!/usr/bin/env python3
"""Run only on a private Xvfb display. Usage: xvfb-run -a python3 scripts/behavior-probe.py /path/to/ichor"""
import json
import math
import os
from pathlib import Path
import signal
import subprocess as sp
import sys
import tempfile
import time
from contextlib import contextmanager

from Xlib import X, XK, display
from Xlib.ext import xtest


def wait_for(label, check, timeout=12, interval=.05):
    until = time.monotonic() + timeout
    while time.monotonic() < until:
        result = check()
        if result:
            return result
        time.sleep(interval)
    raise RuntimeError("Timed out waiting for " + label)


def xdo(*args):
    return sp.check_output(["xdotool", *map(str, args)], text=True, timeout=4).strip()


def command(text):
    xdo("type", "--delay", "40", text)
    xdo("key", "Return")


@contextmanager
def launch(binary, home, screen):
    env = dict(os.environ, HOME=str(home), SHELL="/bin/bash", ICHOR_MARROW=str(home/"marrow"),
               XDG_STATE_HOME=str(home/"state"), APPIMAGE_EXTRACT_AND_RUN="1")
    proc = sp.Popen([binary, "--workspace", "probe"], cwd=home, env=env, start_new_session=True)
    try:
        def window():
            if proc.poll() is not None:
                raise RuntimeError(f"Exited early with status {proc.returncode}")
            return next((w for w in screen.root.query_tree().children
                         if w.get_attributes().map_state == X.IsViewable
                         and w.get_geometry().width > 200), None)

        win = wait_for("mapped application", window, 30)
        xdo("windowfocus", "--sync", win.id)
        yield win, proc
    finally:
        if proc.poll() is None:
            os.killpg(proc.pid, signal.SIGTERM)
            proc.wait(timeout=10)


# This helper runs on the terminal's own PTY. No escape sequences are sent
# through the test runner's keyboard emulation.
PAINT = r'''
import os, termios, tty
previous = termios.tcgetattr(0)
try:
    tty.setraw(0)
    for n in range(41):
        if n and os.read(0, 1) != b"x":
            raise ValueError("unexpected key")
        color = "255;0;255" if n % 2 else "0;255;0"
        print("\x1b[H\x1b[48;2;" + color + "m" + (" " * 24 + "\r\n") * 7 + "\x1b[0m", end="", flush=True)
finally:
    termios.tcsetattr(0, termios.TCSANOW, previous)
'''


def latency(conn, win):
    def painted(green):
        # Xvfb's 24-bit TrueColor pixels are stored BGRX on little-endian Linux.
        b, g, r = win.get_image(80, 90, 1, 1, X.ZPixmap, 0xffffff).data[:3]
        return g > 220 and r < 30 and b < 30 if green else g < 30 and min(r, b) > 220

    command("paint")
    wait_for("green command output", lambda: painted(True))
    key = conn.keysym_to_keycode(XK.string_to_keysym("x"))
    samples = []
    for i in range(40):
        start = time.monotonic_ns()
        xtest.fake_input(conn, X.KeyPress, key)
        xtest.fake_input(conn, X.KeyRelease, key)
        conn.flush()
        wait_for("rendered key response", lambda: painted(i % 2 == 1), 3, .001)
        samples.append((time.monotonic_ns() - start) / 1e6)
        time.sleep(.025)
    print("XTest to Xvfb pixel p95 (40 samples): %.2f ms" %
          sorted(samples)[math.ceil(len(samples) * .95) - 1], flush=True)


def exercise(binary, home):
    conn = display.Display()
    screen = conn.screen()
    if any(w.get_attributes().map_state == X.IsViewable for w in screen.root.query_tree().children):
        raise SystemExit("Use a fresh, private Xvfb display")
    target = home/"test % #λ"
    target.mkdir()
    (home/"paint.py").write_text(PAINT)
    (home/"marrow").write_text("save_session = true\nmotion = still\n")
    (home/".bashrc").write_text(r'''
printf '%s\n' "$PWD" >> "$HOME/startups"
paint() { python3 "$HOME/paint.py"; }
record() { stty size >> "$HOME/sizes"; }
project() { cd "$HOME/test % #λ"; }
mark() { printf 'RESTORED-%s\n' 'TRANSCRIPT'; }
''')

    def lines(name):
        p = home/name
        return p.read_text().splitlines() if p.exists() else []

    with launch(binary, home, screen) as (win, _):
        wait_for("initial shell", lambda: lines("startups"))
        latency(conn, win)
        command("record")
        wait_for("initial grid", lambda: lines("sizes"))
        xdo("windowsize", "--sync", win.id, 680, 420)
        time.sleep(.6)
        command("record")
        wait_for("resized PTY", lambda: len(lines("sizes")) == 2 and len(set(lines("sizes"))) == 2)
        command("project")
        time.sleep(.5)
        xdo("key", "--delay", "100", "Super_L+d")
        wait_for("split in project directory", lambda: lines("startups") == [str(home), str(target)])
        xdo("key", "--delay", "100", "Super_L+w")
        time.sleep(.7)
        command("mark")
        snapshot = home/".ichor/workspace-probe/session.json"

        def checkpoint():
            if not snapshot.exists():
                return False
            tabs = json.loads(snapshot.read_text())["tabs"]
            return (len(tabs) == 1 and tabs[0]["cwd"] == str(target)
                    and "RESTORED-TRANSCRIPT" in tabs[0]["text"])

        wait_for("single-pane checkpoint with transcript", checkpoint, 65)
    # The AppImage launcher can exit before the X server retires the old
    # window. Wait before a new process can reuse the same X resource ID.
    wait_for("old X window to disappear",
             lambda: all(w.id != win.id for w in screen.root.query_tree().children))
    # The first process was terminated without a normal save on exit.
    with launch(binary, home, screen) as (_, proc):
        wait_for("recovered shell", lambda: lines("startups") == [str(home), str(target), str(target)])
        # .bashrc logs a startup before readline is ready. Exercise the
        # restored PTY first so EOF cannot race shell initialization.
        command("record")
        wait_for("responsive restored shell", lambda: len(lines("sizes")) == 3)
        time.sleep(.35)
        xdo("key", "--delay", "100", "ctrl+d")
        if proc.wait(timeout=12) != 0:
            raise RuntimeError("Control-D did not exit cleanly")
    print("Rendered command, resize, split, close, checkpoint and recovery passed")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        exercise(str(Path(sys.argv[1]).resolve(strict=True)), Path(work))
