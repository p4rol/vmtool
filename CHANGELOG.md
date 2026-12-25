# Changes

## 0.11.0 (2026-12-25)

`create -I` finds the folder of netboot 4.0.0 and later.

- vmtool looks for the OpenBSD versions that netboot serves in
  `serve/tftp/openbsd` of netboot's folder. That folder is NB_ROOT of
  `/etc/netboot/netboot.conf`, else of netboot's defaults, else
  `/var/netboot`. Until 0.11.0 it was always `/cache/netboot`.
- The README links netboot's repository.

## 0.10.4 (2026-12-24)

vmtool is free software under the ISC licence.

- `LICENSE` has the licence, and each script, the manual and the Makefile
  start with its notice. `tests/test_licence.sh` checks that they do.
- `SECURITY.md` says how to report a vulnerability. The manual names the
  author.
- The examples and the test data use made-up names and addresses. The
  documents of the plan are no longer in the repository.

## 0.10.3 (2026-12-23)

`create -I` takes care that you can log in to the new VM.

- The suggested SSH key is first one whose private key is next to it in
  `~/.ssh`. Until 0.10.3 it was the first public key, with or without its
  private key.
- When the private key of the key file is not on this machine, the review
  and the notes at the end say so: log in from the machine that has it.
- With `-T`, `-u` and no `-k`, the line to build the VM again had an empty
  `-k`. Now it has no `-k`.

## 0.10.2 (2026-12-23)

vmtool says in so many words whether a VM netboots.

- When the installer goes out of the entry, by `change -I none` or by
  vmtool itself at the end of an install, vmtool says that the VM does not
  netboot now, and starts from its disk.
- `change -I none` on a VM whose entry has no installer says that the VM
  does not netboot. Until 0.10.2 it showed the review, then said only
  "Nothing to change.". With other options, vmtool makes those changes and
  says the same.

## 0.10.1 (2026-12-23)

At the end of an install with netboot, vmtool takes the installer out of
the entry, so that the next start does not install the VM again.

- The installer says that it reboots, but vmd stops a VM whose entry has
  `boot device`: it does not start it again. When the console was open to
  the end, `create -I` and `start -c -I` then run `change -I none`
  themselves. With `-b`, the VM then starts at boot.
- `vmtool start`, without `-I`, on a VM whose disk an install has written:
  vmtool asks whether to take the installer out first, and then starts the
  VM from its disk. Without a terminal, it refuses, and says what to run.
  Until 0.10.1, it refused with the same message for each such VM.
- An install has written the disk when it holds more than 100 MB. A new disk
  holds less than 1 MB.
- The notes after `create -I` say that the installer's "rebooting" ends in
  a stop.

## 0.10.0 (2026-12-22)

vmtool runs netboot, dhcptool and unboundtool for a VM on the LAN, as steps
that it shows first, as all its steps.

- `vmtool create -I` adds the VM to netboot, which gives it its fixed
  address, its name in DNS and its install. Then it starts the VM, so that
  the install begins in the same run.
- `vmtool create -N lan`, without `-I`, runs `dhcptool add` for the fixed
  address, then `dhcptool export hosts` and `unboundtool import` for the name
  in DNS.
- The step runs `dhcpd -n`, restarts dhcpd and reloads unbound, as netboot
  does. The tools get every value as an option, with `< /dev/null`, so that
  they ask nothing.
- `vmtool remove` takes the host of a VM on the LAN out of dhcpd.conf and
  DNS, or out of netboot too (`netboot remove -r`) if netboot made it.
  `vmtool change -N` does the same off the LAN, and adds a host onto it.
- New options of `create`: `-a address` (or `auto`, the suggestion), and for
  `-I`: `-u user`, `-k keyfile` and `-P hash` (`none`, the key only, is the
  suggestion). The review shows them as rows 10 and 11.
- `VT_USER` and `VT_KEY` in `/etc/vmtool.conf` give the user and the key.
  Without them, vmtool suggests the user who runs it, and a key in
  `~/.ssh`.
- vmtool refuses a name or a fixed address that `dhcpd.conf` has already.
- `-T` on `create`, `change` and `remove` only prints the tools' commands,
  as 0.9.0 does. vmtool prints them too when a tool is not there.

## 0.9.0 (2026-12-21)

A VM on the LAN can install with netboot: `vmtool create -I`.

- The entry gets the newest `bsd.rd` that netboot serves on this machine, and
  `boot device net`, in the place of the ISO image. The network is `lan`.
- vmtool does not start the VM. It prints the `netboot add` command, with the
  name, the MAC address and the OpenBSD version, and the commands after it.
- `vmtool change -I none` takes the two lines out after the install. It is
  row 6 of the review. During the install, `vmtool change` refuses the VM.
- Each start with these lines runs the installer, which can erase the disk.
  So `vmtool start` refuses such a VM without `-I`, and `vmtool list` has a
  note on it.
- Such a VM does not start at boot. With `create -I -b`, the printed
  `vmtool change` command has `-b`.
- `vmtool start -I` refuses a VM with no address in `/etc/dhcpd.conf`, and
  prints the `netboot add` command.
- `vmtool start` refuses a VM whose entry only root can read. It could not
  tell whether the start would erase the disk.
- The error for a wrong answer to a question has no `?:` in it any more.

## 0.8.0 (2026-12-21)

A VM can join the LAN of this machine: `-N lan` in `vmtool create` and
`vmtool change`.

- The LAN needs a `veb(4)` switch with the LAN address of this machine on a
  `vport(4)`. vmtool finds it with `ifconfig`, and does not make it. Without
  one, or with more than one, it says why, and `lan` is not offered.
- For the first VM on the LAN, vmtool adds the switch `lan` on the veb to
  `/etc/vm.conf`, as a step after the copy of the file. The switch has
  `locked lladdr`, so a VM cannot use the MAC address of another machine. A
  switch `lan` on another interface makes vmtool stop.
- The entry of a VM on the LAN has an `interface` block on the switch `lan`,
  with a new MAC address. vmtool prints the `dhcptool add` command that gives
  the VM a fixed address in `/etc/dhcpd.conf`, and no rules for `pf.conf`.
- `vmtool list` and `vmtool start` show the address that `dhcpd.conf` gives
  to the MAC address of a VM on the LAN.
- `vmtool list`, and `vmtool` alone, say when a switch of `vm.conf` is on an
  interface that this machine does not have. vmd does not start then, and
  `vmd -n` does not say so.
- `vmtool change -N` changes a VM between `private`, `lan` and `none`.

## 0.7.0 (2026-12-19)

A VM can have no network: `vmtool create` asks for the network, and
`vmtool change` changes it.

- The new question is "Network, private or none". `private` is vmd's
  private network behind this machine, as before, and the suggestion.
  `-N private` and `-N none` give the answer without the question.
- The review of `vmtool create` shows the network as row 9, and that of
  `vmtool change` as row 5.
- A VM with no network has no interface in its entry. vmtool then prints no
  rules for `pf.conf`, and no note on them.
- `vmtool change -N none` takes the private interface out of the entry.
  `-N private` puts one in, with a new MAC address that no other VM has, and
  prints the rules for `pf.conf` if they are missing. vmtool does not change
  a network of another kind, such as a switch.
- `vmtool list` shows "none" as the address of a VM with no network, and
  `vmtool start` says that only its console reaches it.
- The manual may have 2000 words of prose, not 1500.

## 0.6.0 (2026-12-19)

vmtool starts and stops VMs, and opens their consoles: `vmtool start`,
`vmtool stop` and `vmtool console`.

- Each runs `vmctl` at once, with `doas` if you are not root, and shows its
  command line first. They work with each VM, also those that vmtool did
  not make.
- `vmtool start` shows the address of the VM on the private network. `-c`
  opens the console after the start. It refuses a VM whose ISO image is not
  there, and says how to take the image out of the entry.
- `vmtool stop` waits until the VM stops. `-f` stops it at once.
- `vmtool console` reminds you how to leave the console.
- A VM that runs already, or one that is stopped already, gets a message,
  not an error of `vmctl`.
- `vmtool` alone, and the notes of `vmtool create`, show these commands in
  place of the `vmctl` commands.

## 0.5.0 (2026-12-19)

`vmtool change NAME` changes the cores, the RAM or the ISO image of a VM,
or whether it starts at boot.

- It shows the values as the review of `vmtool create` does, and each
  changes by its number. `-p`, `-m`, `-i`, `-b` and `-B` change them without
  questions.
- `-i none` takes the ISO image out of the entry, for after the install.
- It keeps a copy of the entry file, and writes it again: the lines that it
  does not change stay as they are.
- A VM that runs stops first, and starts again at the end.
- It works on the VMs that vmtool made or adopted, as `vmtool remove` does.
- `vmctl reload` starts each VM that starts at boot and is stopped. When a
  command loads `/etc/vm.conf`, vmtool says which VMs then start. The entry
  that `vmtool change -b` writes keeps `disable` until after the reload, as
  the entry of `vmtool create -b` does.
- `vmtool list` makes each column as wide as its widest value. A RAM of
  1536 MB moved the rest of its row to the right.
- The tests of more than one line now find the lines only as a whole, in
  their order. Before, each line was a test of its own.

## 0.4.0 (2026-12-19)

vmtool removes VMs: `vmtool remove` stops a VM, takes it out of
`/etc/vm.conf`, and deletes its disk.

- Each VM that `vmtool create` builds has an entry file of its own,
  `/etc/vmtool/NAME.conf`, which `/etc/vm.conf` includes.
- `vmtool remove NAME` keeps a copy of `/etc/vm.conf` and of the entry file.
  It deletes the disk after you type the name of the VM; `-k` keeps it. A
  disk that another VM also has stays.
- `vmtool adopt NAME` moves an entry of `/etc/vm.conf` into an entry file,
  such as the entries that vmbuild 0.1.0 wrote. vmtool changes no other
  entry.
- `vmtool list` and `vmtool create` read the files that `/etc/vm.conf`
  includes.
- With vmd on and no VMs, `vmtool list` no longer says that only root can
  ask vmd: `vmctl status` exits 1 when it has no VMs.
- After a run, `Done.` is on a line of its own again. 0.3.0 and 0.3.1 put a
  tab in front of it.

## 0.3.1 (2026-12-19)

- `make test` passes in the release of 0.3.0 too: `tests/bin/vmctl` lacked
  its x bit there, so the tests read the real `vmctl`. A test now checks
  each program in `tests/bin`.

## 0.3.0 (2026-12-19)

vmtool has commands: `vmtool create` builds a VM, and `vmtool list` lists
them.

- `vmtool create` does what `vmtool` did. Its options come after the
  command, and without it they give an error.
- `vmtool list` shows each VM with its state, cores, RAM, disk, the room
  that the disk takes, whether it starts at boot, and its address.
- `vmtool` alone shows the list, and the commands to use next.
- The manual says when the address of a VM changes: when vmd starts again.
- The completions offer the commands first.
- `make install` removes the `vmbuild` link of 0.2.0.

## 0.2.0 (2026-12-19)

vmbuild is now vmtool, as it is to become a manager of VMs. It does the same
as 0.1.0.

- The script is `vmtool`, the manual `vmtool(8)` and the settings
  `/etc/vmtool.conf`. The settings start with `VT_`, such as `VT_ISO_DIR`.
- `make install` removes the files of vmbuild. It leaves `vmbuild` as a link
  to `vmtool`, for this release only.
- Move `/etc/vmbuild.conf` to `/etc/vmtool.conf`, and change `VB_` to `VT_` in
  it. vmtool does not read the old file.

## 0.1.0 (2026-12-17)

The first release: vmbuild asks what an OpenBSD VM needs, prints the commands
that build it under `vmd(8)` on this machine, and offers to run them.

- It asks for the name, the ISO image, the cores, the RAM, the disk's folder,
  name and size, and whether the VM starts at boot. Each question but the
  name has a suggestion that fits this machine.
- A review shows all the values, and changes each by its number.
- Each value has an option. `-y` asks nothing, and `-r` runs the commands.
- If standard output is a file, it is a script that builds the VM, and that
  stops at its first failed command.
- If a step fails, or Ctrl-C stops it, vmbuild stops and shows the commands
  that undo the build.
- It prints the rules that `pf.conf` needs for the VMs to reach the internet,
  with the names and addresses of this machine.
- `/etc/vmbuild.conf` changes the suggestions.
- With it come the manual, `vmbuild(8)`, and completions for the fish shell.
