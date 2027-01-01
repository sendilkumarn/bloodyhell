#!/usr/bin/env python3
"""Exercise real shell startup inside a packaged Ichor using disposable profiles."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def profiles(home):
    # The outer prompt runs after the user startup file and Ichor's own hooks.
    write(home / ".bashrc", r'''
if [[ -n $NESTED ]]; then echo nested >> "$HOME/events"; return; fi
trap 'user_debug=ok' DEBUG
user_prompt() {
    echo "$user_debug" >> "$HOME/events"
    type _ichor_precmd >/dev/null && echo integrated >> "$HOME/events"
    NESTED=1 /bin/bash -ic true
    exit
}
if (( BASH_VERSINFO[0] >= 5 && BASH_VERSINFO[1] >= 1 )); then
    PROMPT_COMMAND=(user_prompt)
else
    PROMPT_COMMAND=user_prompt
fi
''')
    write(home / ".bash_profile", r'''
echo login >> "$HOME/events"
PS1='$(type _ichor_precmd >/dev/null && echo integrated >> "$HOME/events")'
''')
    # Ubuntu's global compinit may prompt about shared runner directories.
    # Run it in the test profile and ignore insecure completion paths.
    write(home / "dots/.zshenv", 'skip_global_compinit=1\necho env >> "$HOME/events"\n')
    write(home / "dots/.zprofile", 'echo login >> "$HOME/events"\n')
    write(home / "dots/.zshrc", r'''
if [[ -n $NESTED ]]; then echo nested >> "$HOME/events"; return; fi
user_prompt() {
    [[ $ZDOTDIR == "$HOME/dots" ]] && echo ok >> "$HOME/events"
    (( $+functions[_ichor_precmd] )) && echo integrated >> "$HOME/events"
    NESTED=1 /bin/zsh -ic true
    exit
}
autoload -Uz add-zsh-hook compinit
compinit -i -D
add-zsh-hook precmd user_prompt
''')
    write(home / ".config/fish/config.fish", r'''
if set -q NESTED
    functions -q _ichor_prompt; and echo leaked >> "$HOME/events"
    echo nested >> "$HOME/events"
else
    function fish_prompt
        # System vendor_conf.d entries (such as Ubuntu's snapd) may append to XDG_DATA_DIRS
        # after ichor restores the original value.
        if string match -q "/usr/local/share:/usr/share*" -- "$XDG_DATA_DIRS"; and not string match -q "*$XDG_STATE_HOME*" -- "$XDG_DATA_DIRS"; and not set -q ICHOR_ORIG_XDG_DATA_DIRS
            echo ok >> "$HOME/events"
        else
            echo "bad-xdg:$XDG_DATA_DIRS" >> "$HOME/events"
        end
        functions -q _ichor_prompt; and echo integrated >> "$HOME/events"
        env NESTED=1 fish -ic true
        exit
    end
end
''')


def probe(binary, shell, login, tmux):
    with tempfile.TemporaryDirectory() as tmp:
        home = Path(tmp).resolve()
        profiles(home)
        cfg = ("shell_args = -l\n" if login else "")
        if tmux:
            cfg += f"tmux_path = {shutil.which('tmux')}\n"
        write(home / "marrow", cfg)
        env = dict(os.environ, HOME=str(home), SHELL=shell, ZDOTDIR=str(home/"dots"),
                   XDG_DATA_DIRS="/usr/local/share:/usr/share", XDG_CONFIG_HOME=str(home/".config"), XDG_STATE_HOME=str(home/"state"),
                   ICHOR_MARROW=str(home/"marrow"), TMUX_TMPDIR=str(home),
                   APPIMAGE_EXTRACT_AND_RUN="1")
        for var in ["TMUX", "TMUX_PANE", "NESTED", "ICHOR_WORKSPACE", "BASH_ENV", "ENV"]:
            env.pop(var, None)
        expected = ["ok", "integrated", "nested"]
        # Login Bash reads .bash_profile instead of .bashrc. Capture PS1 after
        # PROMPT_COMMAND, then stop only this disposable terminal instance.
        bash_login = login and shell.endswith("/bash")
        if bash_login:
            expected = ["login", "integrated"]
        elif login:
            expected.insert(0, "login")
        if shell.endswith("/zsh"):
            expected = ["env", *expected[:-1], "env", "nested"]
        process = subprocess.Popen([binary], cwd=home, env=env)
        try:
            events = home/"events"
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                if events.exists() and events.read_text().splitlines() == expected:
                    break
                if process.poll() is not None:
                    break
                time.sleep(.1)
            got = events.read_text().splitlines() if events.exists() else []
            print(shell, "login", login, "tmux", tmux, got, flush=True)
            if got != expected:
                raise RuntimeError(f"expected {expected}, got {got}")
        finally:
            if process.poll() is None:
                process.terminate()
            process.wait(timeout=5)
            socket = home / f"tmux-{os.getuid()}" / "ichor"
            if tmux and socket.is_socket():
                subprocess.run(["tmux", "-S", str(socket), "kill-server"], env=env,
                               stderr=subprocess.DEVNULL, timeout=5)


if __name__ == "__main__":
    executable = str(Path(sys.argv[1]).resolve(strict=True))
    for name in ("bash", "zsh", "fish"):
        shell = shutil.which(name)
        if not shell:
            print("SKIP missing", name)
            continue
        for login in ([False, True] if name != "fish" else [False]):
            for use_tmux in ([False, True] if shutil.which("tmux") else [False]):
                probe(executable, shell, login, use_tmux)
