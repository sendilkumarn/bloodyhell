# Security

## Reporting a vulnerability

Please use [GitHub private vulnerability reporting](https://github.com/sendilkumarn/ichor/security/advisories/new)
when available. If the form is unavailable, ask the maintainer for a private
contact channel in a public issue. Keep exploit details, logs, screenshots and
session files private. Include the version, operating system, package format
and minimal reproduction with dummy data in the private report.

## Clipboard and remote sessions

Programs on an SSH connection can send the same terminal sequences as local
programs. The default `clipboard_write = focused` allows OSC 52 writes from the
active pane while the window has focus. A remote command in that pane can
replace text you intend to paste. To allow only manual copies, set this in
`marrow` and restart Ichor.

```ini
clipboard_write = deny
save_session = false
```

Clipboard reads via OSC 52 are refused. Review clipboard contents before
pasting commands into a privileged shell.

## Session data

Enabling `save_session` saves displayed text in plaintext. Echoed commands,
tokens, private paths and remote output can all appear there. Ichor does not
record raw keystrokes. Named workspaces and tmux can persist layout and
directory metadata even when transcripts are disabled.

Session files live at `~/.ichor/session.json` or
`~/.ichor/workspace-NAME/session.json`. Treat them and their backups as
sensitive. Disable saving and close Ichor before removing an old snapshot.
Disabling transcript saving alone does not clear a running tmux server's
history or the shell's own history.

## Distribution

Use the [release artifacts](https://github.com/sendilkumarn/ichor/releases)
and verify their checksums and GitHub provenance. macOS packages use an
ad-hoc signature and have no Apple notarization. Verify the archive before
launching it.
