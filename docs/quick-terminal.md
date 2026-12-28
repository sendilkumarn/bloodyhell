# Quick Terminal on macOS

Start the dedicated quick workspace from the project directory after building Ichor.

```sh
./ichor --quick
```

You can also use `ICHOR_WORKSPACE=quick ./ichor`. The window opens immediately. Drag its title bar to place it and resize it
using its edges. It floats above ordinary windows. Press **Control–Option–Space**
to hide it, then press the same shortcut from another app to bring it back
and give it keyboard focus. The shortcut works while this Ichor process runs.

Hiding keeps the window, veins and PTYs alive. Output continues to arrive.
To check, run `sleep 5 && echo ready`, hide the window for five seconds and
summon it again. The same shell should show `ready` and retain its scrollback.
Closing the last vein quits Ichor and releases the shortcut.

Only one process can own the shortcut. If registration fails, Ichor prints
a warning to stderr and keeps the window usable at its normal level. Check
for another quick instance or a conflicting keyboard shortcut, then relaunch.
The window follows macOS Spaces behavior for standard windows.
