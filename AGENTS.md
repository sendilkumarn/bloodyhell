This is a Blood package (`package.blood` + `.blood` files).
Run `blood guide` for syntax/laws, `blood guide std` for typed stdlib signatures, and `blood guide list` for all topics.
Run `blood check` and `blood test` after edits (both auto-sync disk).

## ichor

Read `DESIGN.md` and `SPEC.md` first. ichor is an original terminal emulator:
`pkg/vt` is the emulator core (already complete — never reimplement it),
`pkg/pty` runs the child shell, `pkg/ui` + `pkg/ui/app` own the window.

Toolchain: `export PATH="$HOME/.blood/bin:$PATH"` before any `blood` command.

Before writing against a package API, read it for real:
`blood map --sig 'vt.*'`, `blood map --sig 'pty.*'`, `blood map --sig 'ui.*'`,
`blood show <symbol>`, `blood guide language|std|ownership|effects|ui`.
Never guess a signature.

`blood check` and `blood test` must both be green when you finish.

### Build environment

`clang` must resolve to `/usr/bin/clang`. A Swift toolchain shim earlier on PATH
(`~/.swiftly/bin/clang`) pulls headers from outside the package root and `pkg/ui`'s
C sources are then refused by the store sandbox. Always run:

    export PATH="/usr/bin:$HOME/.blood/bin:$PATH"

`blood test` caches verdicts; use `BLOOD_NO_VERDICT_CACHE=1 blood test` to force a
real re-run.
