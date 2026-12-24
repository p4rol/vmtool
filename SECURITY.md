# Security

## Reporting a vulnerability

Please report a vulnerability privately: on GitHub, open the repository's
Security tab and choose "Report a vulnerability". Do not open a public
issue for it. Say which version you used (`vmtool -V`), what you did, and
what happened.

## Supported versions

Only the latest release gets security fixes.

## What vmtool can do

vmtool is a script for OpenBSD's `ksh`, and it is not setuid. It runs as
the user who starts it, usually an ordinary user. It needs root's rights
only for the commands that change the machine, and runs those with
doas(1).

- `create`, `change`, `adopt` and `remove` show the commands first, and
  run them only when you say yes, or with `-r`. With `-y` alone they only
  print them. When a command fails, vmtool runs no more of them and shows
  the commands that undo the change.
- `start`, `stop` and `console` run `vmctl` at once, and show its command
  line first.
- Before each change, vmtool keeps a copy of `/etc/vm.conf` and of the
  entry file. It never deletes these copies.
- `remove` deletes a disk only after you type the name of the VM.
- Names and paths go into the commands, so vmtool refuses each character
  that the shell, `vm.conf` or `sed` reads in a way of its own.

vmtool itself opens no network connection. With `-N lan` or `-I`, it runs
dhcptool, unboundtool and netboot as steps, with every value as an option.
