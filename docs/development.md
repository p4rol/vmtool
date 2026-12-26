# Development

How vmtool works and how it is tested. vmtool was vmbuild until 0.2.0, and
the history below uses the new name. The rules for the text people read
are in [writing.md](writing.md).

## Make targets

| Command         | What it runs                                                |
|-----------------|-------------------------------------------------------------|
| `make test`     | `test_vmtool.sh`, `test_fish.sh`, `test_docs.sh`, `test_style.sh`, `test_licence.sh` |
| `make lint-man` | `mandoc -Tlint` on the manual                               |

`make test` runs on OpenBSD, as an ordinary user, and changes nothing outside
a folder in `/tmp`. Every bug fix comes with a test that fails without it.

## How the script is written

- The first word is the command. `create` is a function that has what the
  script was until 0.3.0, with its options; `list_vms` and `home` are the
  others. The functions of `start`, `stop` and `console` are `start_vm`,
  `stop_vm` and `console_vm`: OpenBSD's ksh has an alias `stop`
  (`kill -STOP`), so a function `stop` gives a syntax error.
- `vmctl status` exits 1 when it has no VMs, so `list_notes` looks for its
  heading to know whether vmd answered.
- `entries` reads `vm.conf` as words, with the braces as words of their own,
  so that nested blocks (`interface { ... }`) and `switch` blocks do not
  count as VMs. `vmd_says` reads `vmctl status`. `list_vms` takes the cores
  and the RAM from vmd if it answers, else from `vm.conf`.
- `conf_text` gives `vm.conf` with each included file in the place of its
  `include` line (awk, with `getline`, five levels at most). `conf_values`,
  `entries` and `new_mac` read that, so a name, disk or MAC address in an
  entry file counts.
- `owned` says whether vmtool made a VM: `/etc/vmtool/NAME.conf` defines it,
  and `vm.conf` has the exact line `include "/etc/vmtool/NAME.conf"`.
  `remove` works only on such VMs. `inline_block` gives an entry of `vm.conf`
  itself that `sed` can replace as a whole, for `adopt`.
- `remove` takes the include line out, checks and reloads, and only then
  moves the entry file away and deletes the disk: `vmd -n` fails on an
  include line whose file is gone. It stops the VM only if it runs, as
  `vmctl stop` fails on a stopped VM. Without vmd, it leaves `vmctl reload`
  out.
- `change` writes the entry file again with `new_entry`, an awk that reads
  the file twice: first to know which lines it has, then to write it with
  the new values. A line that the file lacks comes after the line of `vm`.
  `settings` and `machine` are the parts of `create` that `change` also
  needs.
- `net_kind` says whether an entry has only the private interface, only an
  interface on the switch `lan`, no interface, or another kind. For a new
  network, `new_entry` takes out each interface of the old one with its
  block, by counting the braces. For `-N private`, it puts
  `local interface { lladdr MAC }` before the last `}`, and for `-N lan` an
  `interface` block with `switch "lan"` and the MAC, on lines of their own:
  `vmd -n` refuses `;` between them. The MAC comes from `new_mac`. `change`
  refuses `-N` for another kind.
- `find_lan` (0.8.0) reads `ifconfig` once: the vebs (group `veb`), their
  ports (the lines of a tab, a name and `flags=`), and the vports (group
  `vport`) with an address. It wants exactly one veb with such a vport, and
  says why in `$lan_err` otherwise. `switches` gives the `switch` blocks of
  `vm.conf`; a switch `lan` on another interface makes `find_lan` refuse.
  `lan_switch_step` adds the switch after the copy of `vm.conf`, so that the
  undo lines put the copy back.
- The check for the veb uses `ifconfig`, not `vmd -n`: a switch on an
  interface that does not exist stops vmd from starting, with every VM, and
  `vmd -n` still says the configuration is OK (found in a trial,
  2026-12-20).
  `list_notes` names such a switch.
- `entries` gives the kind of the first interface and its MAC. `list_vms`
  and `say_address` look the MAC up in `dhcpd.conf` (`lan_address`), as
  `tr` puts each statement on a line of its own.
- Installs with netboot (0.9.0): `newest_rd` takes the `bsd.rd` of the newest
  version folder of netboot's tftp tree, and the printed `netboot add` has
  that version, so the kernel and the sets agree. `create` leaves out its
  last step, the start: dhcpd and netboot must know the MAC address first,
  and vmtool 0.9.0 did not run `netboot add`.
- `net_boots` is true while the entry has `boot device net`. Each start then
  runs the installer, also one that vmd makes at boot or at `vmctl reload`.
  So such an entry keeps `disable`: `create -I -b` leaves `-b` to the
  `change` command that it prints, and `change -b` refuses. `check_install`
  guards `vmtool start`; it cannot guard `vmctl start`.
- The tools (0.10.0): `dhcp_add_step`, `netboot_step` and
  `host_remove_step` make the steps that run netboot, dhcptool and
  unboundtool, each with `< /dev/null` and every value as an option.
  `dhcpd_cmds` and `dns_cmds` add `dhcpd -n`, the restart of dhcpd, the
  export into a file (OpenBSD's ksh does not see a failure in the first
  part of a pipe) and the reload of unbound, as netboot does: dhcptool and
  unboundtool only offer them. `has_tool` (with `-T` never) decides between
  a step and a printed command. `dhcp_hosts` reads the hosts of
  `dhcpd.conf`; a host with a boot file is one that netboot made, so
  `remove` runs `netboot remove -r` for it.
- The tests put `tests/tools`, the stand-ins of the three tools, in PATH
  only for their own section, and leave `/usr/local` out of PATH: on a
  machine that has the real tools, they are there. In OpenBSD's ksh, `VAR=x function` keeps VAR
  after the call, so the tests set and restore PATH by hand.
- `change` refuses such a VM while it runs. Its steps would stop the VM in
  the middle of the install, and start the installer again.
- The end of an install (0.10.1): at the installer's reboot, vmd stops a VM
  with `boot device` instead of starting it again (`vmd_dispatch_vmm` in
  vmd.c tests `vmc_bootdevice`). So `vmctl start -c` returns when the
  install ends. `end_install` then checks that the VM is stopped and that
  `is_written` (the disk holds more than 100 MB), and runs `change -r -y
  -I none` in a subshell, with OPTIND reset. A console left with `~.`
  during the install finds the VM running, and changes nothing.
- An install that fails part-way can leave more than 100 MB. vmtool then
  takes the installer out, and the VM does not boot: `remove` and `create
  -I` again lose nothing.
- The tests: `tests/bin/vmctl` stops a VM of `$STUB/installs` at its start,
  and `tests/bin/du` gives its disk 3 GB, so no test writes a large file.
- The size of a qcow2 disk is in its header, at byte 24, which only root can
  read on most machines. The room that it takes comes from `du`, which needs
  no rights to the file.

- `ask` asks one question. It takes a check, such as `is_ram`, which says in
  `$why` what is wrong. An option's value goes through the same check.
- The `q_` functions ask for one value each. The review screen calls them
  again, with the present value as the default.
- `make_steps` puts the commands in an array with `step`, each with a title
  and the commands that undo it. `show_steps` prints that array and
  `run_steps` runs it, so what is shown is what runs.

Some rules that are easy to break:

- **Each step runs in `/bin/ksh -e -c`.** `set -e` does not reach into `eval`
  in OpenBSD's ksh, not even in a subshell: a step went on after its first
  command failed (found on 2026-12-17, before 0.1.0).
- **No `&&` between the commands of a step.** A saved script has `set -e`,
  which ignores a failure on the left of `&&`.
- **No pipe into `while read` for values that are used later.** ksh runs the
  last part of a pipe in a subshell.
- **The checks keep the shell safe.** Names and paths go into the commands
  without quotes. `is_name`, `is_path` and `is_file` refuse each character
  that the shell, `vm.conf` or `sed` reads in a way of its own.
- **The entry has `disable`, also with `-b`.** Without it, `vmctl reload`
  starts the VM at once, before its console is open. With `-b`, a later step
  removes the line from the file only.

## Why the VM starts from the ISO image

`vm.conf` gives the VM its disk and the ISO image, and no `boot device`. The
BIOS tries the disk first. An empty disk is not bootable, so it goes on to
the ISO image; after the install the disk starts. With `boot device cdrom`
the installer would start again each time.

## Tests

- `tests/test_vmtool.sh`: the commands, `list` and `vmtool` alone, with a
  `vm.conf` written by hand and `tests/bin/vmctl` for `vmctl status`; the
  questions, the review, the checks, the
  suggestions, the options, the commands, a run, a failed run and its undo
  commands, a saved script, and the rules for `pf.conf`. vmtool reads its
  files from the `VMTOOL_` variables at its top, which only the tests set.
  `VMTOOL_TEST_TTY` makes it ask whether to run the commands without a
  terminal. The programs in `tests/bin` stand in for the system's, with the
  answers of one machine. Where the real `vmctl`, `vmd` and `pfctl` are
  installed, they check the disks, the entries and the rules. `has TEXT`
  finds a text of more lines only as a whole, with its lines in their
  order. Do not give `grep -F` such a text: it takes each line as a text of
  its own.
- `tests/test_fish.sh`: each option of the script is in `vmtool.fish`, in
  the help and in the manual. Where fish is installed, it completes some
  command lines.
- `tests/test_docs.sh`: the README, the manual and these documents (see
  [writing.md](writing.md#checks)).
- `tests/test_style.sh`: no line of the scripts is longer than 80 columns.
- `tests/test_licence.sh`: each script, the manual and the Makefile start
  with the notice in `LICENSE`.

## Screenshots

`docs/images/screenshots.sh` makes the pictures in the README. It runs
vmtool in a `tmux` pane on the made-up machine of the tests, with the
programs of `tests/bin`, and draws the pane as SVG. Run it on OpenBSD,
from the top directory, after a change to what `vmtool` or
`vmtool create` shows.

## When a VM's address changes

vmd gives the VM the address 100.64.ID.3, so the address changes with the
ID. On 2026-12-19, vmtool 0.3.0 built three VMs on a trial host
(OpenBSD 8.0 with its 35 syspatch updates). What their IDs did:

- a stop and a start, and `vmctl reload`, keep the ID;
- when an entry goes, the other VMs keep theirs, and a new entry takes the
  next number (4, after 1 to 3);
- `rcctl restart vmd` numbers the VMs again from 1, in the order of
  `vm.conf`. The same comes after a restart of the machine.

`ifconfig` showed this machine's side as 100.64.ID.2 on each `tap`
interface, in each case. On the same host, `vmtool list` showed the right
states, sizes and addresses as root, and as a user in the group wheel, who
cannot read the disks. A VM built with `-b` started when the host started.

## Real trial

On 2026-12-17 the last mock-up before 0.1.0, with the same commands, built
two VMs on an OpenBSD 8.0 host with 35 syspatch updates. That host was itself
a VM, on Proxmox. These passed:

- an empty disk goes on to the ISO image, and the install needs no internet;
- the VM restarts from its disk, and has the address 100.64.ID.3;
- `~.` leaves the console, and vmtool ends;
- behind a `pf.conf` that blocks all, the VM reaches the internet with the
  printed rules, and does not without them;
- with `-b`, the VM starts when the host starts. Without it, it does not.

The same day, 0.1.0 itself built a VM on a host of that kind, from the
questions to `~.`. These passed too:

- without the rules, the VM reaches nothing. With them it reaches the internet,
  but not a LAN of the host, which the host reaches. Without the `block` rule,
  the VM reaches that LAN;
- unbound refuses the VM without the printed `access-control` line, and answers
  it with that line;
- when a step fails, vmtool stops there and prints the undo commands;
- the host and the VM did not crash in the 70 minutes of the test.

The trial found one bug: vmtool took an interface in another routing domain
for a LAN of the host. The test data now has one.

With the rules, a VM can reach the host itself, such as its SSH server, at
100.64.ID.2. Not tried: a host that is not itself a VM, and VMs at work for
hours.

0.4.0 on the same host, 2026-12-19: vmbuild 0.1.0 built a VM, and
`vmtool adopt` moved its entry, and three others, into entry files, two of
them while their VMs ran; they ran on with the same IDs. `vmtool create`
wrote an entry file. `vmtool remove` stopped a running VM at a terminal, as
an ordinary user with doas, after a wrong name and then the right one, and
deleted its disk; `-k` kept one. An adopted VM with `-b` started when the
host started. The last `remove` printed the commands that turn vmd off.
Found: with vmd on and no VMs, `list` said that only root could ask vmd.

0.5.0 on the same host, 2026-12-19: `vmtool change` gave a running VM 2
cores and 2 GB, and it started again with them. At a terminal, as an
ordinary user with doas, the review changed the cores, the RAM and the
start at boot. After a restart of the host, the VM with `-b` ran, and the
VM with `-B` did not. Found:

- `vmctl reload` starts each VM that starts at boot and is stopped, also
  one that the user stopped. With `-b`, `change` wrote the entry without
  `disable` before the reload, so the reload started the VM, and its last
  step failed. The entry now keeps `disable` until after the reload, and
  vmtool says which other VMs the reload starts.
- In `vmtool list`, a RAM of 1536 MB moved the rest of its row to the
  right.
- The tests of more than one line found any one of their lines.

0.6.0 on the same host, 2026-12-19, as an ordinary user with doas:
`vmtool stop` stopped a VM and waited, and said so when the VM was stopped
already; `-f` stopped one at once. `vmtool start` showed the address that
`vmtool list` then showed. `start` refused a VM whose ISO image was gone, and
`console` a stopped VM. At a terminal, `start -c` and `console` opened the
consoles, and `~.` left them, with status 0.

0.7.0 on the same host, 2026-12-19, as an ordinary user with doas:
`vmtool create -N none` built a VM whose entry has no interface. It ran with
no tap on the host, `list` showed "none" as its address, and `start` said
that only its console reaches it. `vmtool change -N private` stopped it,
gave it the private network, and started it again: it had a tap and the
address 100.64.1.3. `change -N none` took the network away again.

0.8.0 on the same host, 2026-12-21, as root, with a `veb0` and a `vport0`
that had 10.99.0.1, and dhcpd on `vport0` with fixed addresses only.
Before the veb was there, `-N lan` said why it could not. With it:

- `vmtool create -N lan` added the switch `lan`, and `vmctl reload` made it
  in vmd: the tap of the VM joined `veb0` at its first start, in the group
  `vms`. The installer got the fixed address of its MAC address from dhcpd,
  "via vport0", and this machine reached it. `list` and `start` showed it.
- `vmtool change -N lan` put the switch after the include line of the VM in
  `vm.conf`. The tap joined `veb0` all the same, and the VM got its address.
- `change -N private` gave the VM its private network, off the veb, and
  `change -N none` took the interface away.
- With `veb0` gone, `list` said that vmd does not start with the switch.

0.9.0 on the same host, 2026-12-21, as root, on the same kind of veb. A
stand-in for netboot took the printed `netboot add` command, and wrote the
host for dhcpd and the answer file; httpd served the sets.

- `create -r -I -b` made the entry and did not start the VM, and
  `vmctl reload` did not start it either. `start` refused it without `-I`,
  and with `-I` until dhcpd had its address. `change -b` was refused.
- `start -I` installed OpenBSD 8.0 with no questions, and the installer
  stopped the VM, in less than 30 minutes. `change` was refused meanwhile.
- After the install, `start` was refused until the printed
  `change -b -I none` had run. The VM then started from its disk, with its
  fixed address, and SSH answered. It did not ask for the answer file again.

0.10.0 on a router with the real tools, 2026-12-22, as an ordinary user
with doas: the real dhcptool and unboundtool on copies
of dhcpd.conf and unbound's files in /tmp, and the real netboot with `-n`
only. A doas stand-in logged rcctl, netboot and `vmctl start` without running
them, and gave unboundtool `-o` with the copy: with `-f` alone, unboundtool
names the live imported-hosts.conf, which the copy of unbound.conf includes
by its full path.

- `create -r -N lan` added the host with the first free address, and DNS
  had its name; `dhcpd -n` checked the copy. `remove -r` took both out.
- A name in use and an address in use were refused.
- `netboot -n` accepted the command line of `create -I` as vmtool ran it.
- `change -N lan` added a host, and `change -N none` took it out.
- The live dhcpd.conf, unbound files and vm.conf did not change, and no
  temporary file was left.

An installer that starts from the ISO image waits at its first question.
Only `(A)utoinstall` or an answer makes it ask dhcpd.
