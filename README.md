# vmtool

vmtool builds, lists, starts, stops, changes and removes the OpenBSD VMs of
an OpenBSD machine, with OpenBSD's own `vmd(8)`. It asks what a new VM needs, and prints the
commands that build it. Then it offers to run them.

It is one script for OpenBSD's `ksh`, and needs nothing from packages. The
manual, `vmtool(8)`, gives every option and rule.

## Example

`vmtool create` builds a VM. Each question has a suggestion, and Enter takes
it:

```
$ vmtool create
Name: web01
ISO image [/home/iso/install80.iso]:
Cores, 1 to 4 [1]: 2
RAM in GB, 11 free [1]: 2
Folder for the disk [/home/vm]:
Name of the disk [web01.qcow2]:
Size of the disk in GB, 108 free [20]:
Start it when this machine boots? [no]:
Network, private or none [private]:

  1  Name         web01
  2  ISO image    /home/iso/install80.iso (OpenBSD 8.0)
  3  Cores        2
  4  RAM          2 GB
  5  Disk folder  /home/vm
  6  Disk name    web01.qcow2
  7  Disk size    20 GB
  8  At boot      no
  9  Network      private, behind this machine

Enter to go on, or a number to change it:
```

vmtool then shows the commands:

```
# 1. Turn on vmd, which is off now
doas rcctl enable vmd
doas rcctl start vmd

# 2. Make the disk, 20 GB
doas mkdir -p /home/vm
doas vmctl create -s 20G /home/vm/web01.qcow2

# 3. Add web01 to /etc/vm.conf
doas tee -a /etc/vm.conf > /dev/null <<'END'
...
Run these 5 steps now? [no]: yes
```

The last step starts the VM, and the OpenBSD installer asks its questions in
the same terminal. Type `~.` to leave the VM's console.

With options, vmtool asks less. With `-y` it asks nothing, and with `-r` it
runs the commands:

```
$ vmtool create -y -r -n db01 -p 2 -m 4 -s 40
```

`vmtool list` shows the VMs. `vmtool` alone shows them too, with the
commands to use next:

```
$ vmtool list
NAME   STATE     CORES  RAM     DISK    USED     BOOT  ADDRESS
web01  running   2      2 GB    20 GB   2.5 GB   no    100.64.1.3
db01   stopped   2      4 GB    40 GB   1.9 GB   yes   -
```

A VM on the LAN can install with [netboot](https://github.com/p4rol/netboot),
if this machine serves OpenBSD with it. vmtool adds the VM to netboot, and
starts it. The installer then asks nothing:

```
$ vmtool create -y -r -n web03 -I -u alice -k ~/.ssh/id_ed25519.pub
...
# 6. Add web03 to netboot: its address, its name in DNS, its install
doas netboot add -y -n web03 -m fe:e1:ba:00:03:01 -o openbsd -v 8.0 \
    -a auto -u alice -k /home/alice/.ssh/id_ed25519.pub -p none -A yes < /dev/null
...
# web03 does not netboot now: it starts from its disk.
# To start it:  vmtool start -c web03
# Let this first boot finish before you stop it.
```

At the end, the installer says that it reboots, but vmd stops the VM. With
the console open, vmtool then takes the installer out of the entry.

For a VM on the LAN that installs from the ISO image, vmtool runs dhcptool
and unboundtool. They give the VM its fixed address and its name in DNS.
`vmtool remove` takes them away again.

## Commands and options

| Command          | What it does                                                 |
|------------------|--------------------------------------------------------------|
| `vmtool`         | shows the VMs, and the commands to use next                  |
| `vmtool create`  | builds a VM                                                  |
| `vmtool list`    | lists the VMs                                                |
| `vmtool start`   | starts a VM, and shows its address; `-c` opens its console   |
| `vmtool stop`    | stops a VM, and waits until it stops; `-f` stops it at once  |
| `vmtool console` | opens the console of a VM that runs                          |
| `vmtool change`  | changes the values of a VM, such as its cores or network     |
| `vmtool remove`  | stops a VM, takes it out of `vm.conf`, deletes its disk      |
| `vmtool adopt`   | gives a VM of `vm.conf` an entry file, for `vmtool remove`   |

The options of `vmtool create`:

| Option      | What it gives                                                    |
|-------------|------------------------------------------------------------------|
| `-n name`   | the name of the VM                                               |
| `-a address`| the fixed address of a VM on the LAN, or `auto`                  |
| `-i iso`    | the `installNN.iso`, or a folder that has one                    |
| `-I`        | install the VM with netboot, over the LAN: no ISO image          |
| `-u user`   | with `-I`: the user on the VM                                    |
| `-k keyfile`| with `-I`: the SSH public key of that user                       |
| `-P hash`   | with `-I`: a password hash, or `none` for the key only           |
| `-p cores`  | the number of cores                                              |
| `-m ram`    | the RAM in GB, or such as `512M`                                 |
| `-N net`    | `private` for the network behind this machine, `lan`, or `none`  |
| `-d folder` | the folder for the disk                                          |
| `-f disk`   | the name of the disk                                             |
| `-s size`   | the size of the disk in GB                                       |
| `-b`        | start the VM when this machine boots                             |
| `-T`        | do not run netboot, dhcptool and unboundtool: print their commands |
| `-y`        | take the suggestions, and ask nothing                            |
| `-r`        | run the commands, without asking first                           |
| `-h`, `-V`  | show the commands and options, or the version                    |

`vmtool change` takes `-b`, `-i`, `-m`, `-N`, `-p`, `-r`, `-T` and `-y` as
above, and `-B`. `-i none` takes the ISO image out of the entry. `-I none` takes the
installer of netboot out, after the install.

`vmtool start -I` installs a VM with netboot, which erases its disk. Without
`-I`, vmtool refuses a start that would do that. If the install looks done,
it offers to take the installer out first.

The other options of `vmtool change`, `vmtool remove` and `vmtool adopt`:

| Option | What it does                                                          |
|--------|-----------------------------------------------------------------------|
| `-B`   | does not start the VM when this machine boots (`change` only)          |
| `-k`   | keeps the disk (`remove` only)                                        |
| `-T`   | does not run netboot, dhcptool and unboundtool (`change` and `remove`) |
| `-r`   | runs the commands, without asking first                               |
| `-y`   | asks nothing: without `-r`, vmtool only prints the commands           |

## What it does with your files

- vmtool changes nothing until you tell it to run the commands.
- Each VM that it builds has an entry file of its own,
  `/etc/vmtool/NAME.conf`, which `/etc/vm.conf` includes. vmtool changes no
  other entry. `vmtool adopt` moves an entry of `vm.conf` into such a file.
- It keeps `/etc/vm.conf` as `vm.conf.YYYY-MM-DD-HHMMSS.bak` before each
  change. `vmtool remove` keeps the entry file in the same way. It never
  deletes these backups.
- `vmtool remove` deletes the disk only after you type the name of the VM.
- It refuses a VM name or a disk that is in use.
- If a command fails, it stops, and shows the commands that undo the build.
- It never changes `/etc/pf.conf`. If the VMs need rules there to reach the
  internet, it prints them.
- It changes `/etc/dhcpd.conf` and unbound only through dhcptool, unboundtool
  and netboot, which keep their own backups. Then it restarts dhcpd and
  reloads unbound.

## Limits

- It installs OpenBSD only, from an `installNN.iso` or with netboot.
- vmtool runs netboot, dhcptool and unboundtool only if this machine has
  them. Otherwise, or with `-T`, it prints their commands.
- Each VM has a private network behind this machine, the LAN of this
  machine, or no network. Other networks need a change to `/etc/vm.conf` by
  hand.
- A VM on the LAN needs a `veb(4)` switch with the LAN address of this
  machine on a `vport(4)`. vmtool does not make it: `vmtool(8)` shows the
  files.
- The printed `pf.conf` rules keep the VMs out of the LANs of this machine. The
  VMs can still reach the machine itself, such as its SSH server.
- `vmtool change` cannot make a disk larger: `vmctl(8)` cannot.

Programs on the host crashed in tests on 16 December 2026, with several VMs
at work for hours. That host was itself a VM, so the cause is not known. Try
vmd on a test machine before you use it on one that matters.

## Install

1. Run `make test`.
2. Run `doas make install`.
3. Copy `/usr/local/share/examples/vmtool/vmtool.conf` to `/etc` if you
   want other suggestions.

vmtool was vmbuild until 0.2.0. `make install` removes the files of vmbuild,
and the link that 0.2.0 left. Move `/etc/vmbuild.conf` to `/etc/vmtool.conf`,
and change `VB_` to `VT_` in it.

The script goes in `/usr/local/sbin`, and the manual in `/usr/local/man`. The
completions for the fish shell go in
`/usr/local/share/fish/vendor_completions.d`.
vmtool is tested on OpenBSD 8.0.

## Development

`make test` runs the tests of the script, of the fish completions and of the
documents. `make lint-man` checks the manual. Every bug fix comes with a test
that fails without it.

[docs/development.md](docs/development.md) describes how vmtool works and
how it is tested. [docs/writing.md](docs/writing.md) gives the rules for the
text that people read. [CHANGELOG.md](CHANGELOG.md) lists the changes in each
release.

## Plans

A private switch with fixed addresses waits until it is needed.

## Bugs

Report bugs in [GitHub Issues](https://github.com/p4rol/vmtool/issues).
Report a vulnerability privately, as [SECURITY.md](SECURITY.md) describes.

## Licence

vmtool is free software under the ISC licence, the licence OpenBSD prefers
for new code: see [LICENSE](LICENSE). Each script has the same notice, and
`make test` checks that it does.
