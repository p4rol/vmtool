#!/bin/ksh
#
# Copyright (c) 2026 p4rol
#
# Permission to use, copy, modify, and distribute this software for any
# purpose with or without fee is hereby granted, provided that the above
# copyright notice and this permission notice appear in all copies.
#
# THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
# WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
# MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
# ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
# WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
# ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
# OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
#
# vmtool itself: its commands, list, questions, suggestions, checks,
# the commands that it prints, and runs.
# Nothing here changes the machine: vmtool gets its own vm.conf and the
# other files it reads, and tests/bin/doas stands in for doas(1). Where they
# are installed, the real vmctl, vmd -n and pfctl -n check what it prints.
set -u
cd "$(dirname "$0")/.." || exit 1
top=$PWD
fail=0
checks=0
export LC_ALL=C

t=$(mktemp -d /tmp/vmtool-test.XXXXXXXXXX) || exit 1
trap 'rm -rf "$t"' EXIT
trap 'exit 1' HUP INT TERM

problem() {
	print -ru2 -- "test_vmtool: $*"
	fail=1
}

# has WHAT TEXT: the last output has this text, all its lines in this
# order. hasnt: it has not. (grep -F takes each line as a text of its own.)
contains() {
	case $out in
	*"$1"*) return 0 ;;
	esac
	return 1
}

has() {
	checks=$((checks + 1))
	contains "$2" || {
		problem "$1: no \"$2\" in:"
		print -r -- "$out" | sed 's/^/    /' >&2
	}
}

hasnt() {
	checks=$((checks + 1))
	! contains "$2" || {
		problem "$1: \"$2\" in:"
		print -r -- "$out" | sed 's/^/    /' >&2
	}
}

is() {
	checks=$((checks + 1))
	[ "$2" = "$3" ] || problem "$1: \"$2\", not \"$3\""
}

# cmd ARGUMENTS...: vmtool, with the output and the errors in $out, the
# status in $rc. run OPTIONS...: vmtool create. answers ANSWER...: what they
# type, one a line.
typed=
answers() {
	typed=$(printf '%s\n' "$@"; print x)
	typed=${typed%x}
}
cmd() {
	out=$(print -nr -- "$typed" | ksh "$top/vmtool" "$@" 2>&1)
	rc=$?
	typed=
}
run() {
	cmd create "$@"
}

# A small router: 4 cores, 32 GB, a LAN, unbound; vmd is off
fresh() {
	rm -rf "$t/w"
	mkdir -p "$t/w/iso/old" "$t/w/vm" "$t/w/home"
	: >"$t/w/iso/install80.iso"
	: >"$t/w/iso/old/install79.iso"
	: >"$t/w/iso/alpine-virt-3.23.4-x86_64.iso"
	: >"$t/w/vmm-bios"
	: >"$t/w/log"
	print "vmm0 at mainbus0: VMX/EPT" >"$t/w/dmesg"
	print "nameserver 192.168.10.9" >"$t/w/resolv.conf"
	print "block all" >"$t/w/pf.conf"
	print "VT_ISO_DIR=$t/w/iso\nVT_DISK_DIR=$t/w/vm" >"$t/w/vmtool.conf"
	cp tests/data/login.conf "$t/w/login.conf"
	cp tests/data/ifconfig "$t/w/ifconfig"
	rm -f "$t/w/status"
	unset FAIL VMD UNBOUND FORWARD ROOT VMTOOL_TEST_TTY
}
# Not /usr/local: netboot, dhcptool and unboundtool are not there for
# vmtool, but where tests/tools is in PATH
export HOME=$t/w/home STUB=$t/w PATH=$top/tests/bin:/bin:/sbin:/usr/bin:/usr/sbin
export VMTOOL_CONF=$t/w/vmtool.conf VMTOOL_VM_CONF=$t/w/vm.conf
export VMTOOL_PF_CONF=$t/w/pf.conf VMTOOL_RESOLV_CONF=$t/w/resolv.conf
export VMTOOL_LOGIN_CONF=$t/w/login.conf VMTOOL_FIRMWARE=$t/w/vmm-bios
export VMTOOL_DMESG=$t/w/dmesg VMTOOL_DIR=$t/w/vmtool
export VMTOOL_DHCPD_CONF=$t/w/dhcpd.conf VMTOOL_NETBOOT=$t/w/tftp

# ---- The helpers: a text of more lines matches only as a whole. Until
# 0.5.0, has took each line of it as a text of its own.
out="one
two [x] *
three"
is "has: the lines in order" "$(contains "two [x] *
three" && echo yes)" yes
is "has: not the lines in another order" "$(contains "three
two [x] *" || echo no)" no
is "has: not one line of the text" "$(contains "one
four" || echo no)" no

# ---- The stand-ins: each must run, or the system's own answers. 0.3.0
# shipped tests/bin/vmctl without x, and its tests read the real vmctl.
for f in tests/bin/*; do
	is "$f can run" "$([ -x "$f" ] && echo yes)" yes
	is "$f stands in" "$(command -v "${f##*/}")" "$top/$f"
done

# ---- The command first
fresh
cmd -n web01
is "an option without a command: status" $rc 1
has "an option without a command" \
    "options come after a command, such as: vmtool create -n web01"
cmd frobnicate
is "no such command: status" $rc 1
has "no such command" 'no command "frobnicate"'
has "no such command: the usage" "vmtool create [-brTy]"
cmd list extra
is "list takes no arguments" $rc 1
cmd list -h
has "list -h" "vmtool list     list the VMs"
cmd -h
has "-h: the commands" "vmtool create   build a VM"
has "-h: start" "vmtool start    start a VM"
cmd -V
is "-V" "$out" "vmtool $(sed -n 's/^VERSION=//p' vmtool)"

# ---- vmtool alone, and list
fresh
cmd
is "no VMs: status" $rc 0
has "no VMs" "No VMs yet."
has "what to do next" "To build a VM:      vmtool create"
has "what to do next: start" "To start one:       vmtool start -c NAME
To stop one:        vmtool stop NAME
To open a console:  vmtool console NAME"
has "vmd is off" "Note: vmd is off, so no VM runs."
cmd list
has "list: no VMs" "No VMs yet."
hasnt "list: no next commands" "To build a VM"

# A disk of each kind: qcow2 of 20 GB, raw of 1 MB, and one that is gone
{ printf 'QFI\373'; dd if=/dev/zero bs=20 count=1 2>/dev/null
  printf '\000\000\000\005\000\000\000\000'; } >"$t/w/vm/web.qcow2"
dd if=/dev/zero of="$t/w/vm/db.img" bs=1024 count=1024 2>/dev/null
# Hand-written: comments, a switch, a VM on it, defaults, enable
cat >"$t/w/vm.conf" <<EOF
# made by hand
switch "uplink" {
	interface veb0
}
vm "web" {
	disable
	cpus 2
	memory 2G
	disk "$t/w/vm/web.qcow2"
	local interface { lladdr fe:e1:ba:00:00:01 }
}
vm "db" {
	memory 512M	# small
	disk "$t/w/vm/db.img"
	interface { switch "uplink" }
	local interface
}
vm "gone" {
	enable
	disk "$t/w/vm/gone.qcow2"
	local interface
}
EOF
export VMD=enabled
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1  5499     2    2.0G    182M   ttyp1         root  running web
  300  5500     1    512M     30M   ttyp2         root  running db
    3     -     1    1.0G       -       -         root  stopped gone
    4  5600     1    1.0G     20M   ttyp3         root  running loose
EOF
cmd list
is "list: status" $rc 0
row() {
	print -r -- "$out" | awk -v n="$1" '$1 == n' | tr -s ' '
}
has "list: the heading" "NAME   STATE     CORES  RAM     DISK    USED     BOOT  ADDRESS"
is "a VM of vmtool's" "$(row web | cut -d ' ' -f 1-7,10-)" \
    "web running 2 2 GB 20 GB no 100.64.1.3"
is "a raw disk; the private network second" \
    "$(row db | cut -d ' ' -f 1-7,10-)" "db running 1 512 MB 1 MB yes -"
is "no disk; stopped" "$(row gone)" "gone stopped 1 1 GB none none yes -"
is "a VM that only vmd knows" "$(row loose)" "loose running 1 1 GB - - - -"
is "a switch is not a VM" "$(row uplink)" ""
has "a switch on an interface that is not there" \
    "Note: the switch \"uplink\" of $t/w/vm.conf is on veb0, which this machine does not have. vmd does not start with such a switch."
hasnt "no notes on vmd" "Note: vmd"
has "entries to adopt" \
    "Note: vmtool remove needs a file of its own for each VM. To give one to web db gone: vmtool adopt NAME"
sed -i '/^	interface { switch/d' "$t/w/vm.conf"
cmd list
is "an ID over 255" "$(row db | awk '{ print $NF }')" "100.65.44.3"
# RAM of 1.5 GB is "1536 MB", wider than the heading: the columns stay
# in line. Until 0.5.0, the rest of the row moved right.
print "    5  5700     1    1.5G     20M   ttyp4         root  running wide" \
    >>"$t/w/status"
cmd list
is "a wide value: the RAM" "$(row wide | cut -d ' ' -f 4-5)" "1536 MB"
is "a wide value: the columns line up" "$(print -r -- "$out" | awk '
	/^NAME / { c = index($0, "ADDRESS") }
	$1 ~ /^(web|db|gone|loose|wide)$/ && length($0) - length($NF) + 1 != c {
		bad = bad " " $1
	}
	END { print (bad == "" ? "yes" : "no:" bad) }')" yes
sed -i '/ wide$/d' "$t/w/status"

export VMD=on
cmd list
has "vmd not at boot" "Note: vmd does not start when this machine boots"
mv "$t/w/status" "$t/w/status.off"
cmd list
has "vmd does not answer" \
    "Note: only root and the group wheel can ask vmd, so the states"
is "vmd does not answer: the state" "$(row web | cut -d ' ' -f 2)" "-"
is "vmd does not answer: the cores of vm.conf" \
    "$(row web | cut -d ' ' -f 3-5)" "2 2 GB"
unset VMD
cmd list
is "vmd is off: the RAM of vm.conf" "$(row db | cut -d ' ' -f 4-5)" "512 MB"
is "vmd is off: no cores in vm.conf" "$(row db | cut -d ' ' -f 3)" "-"
if [ "$(id -u)" != 0 ]; then
	chmod 000 "$t/w/vm/web.qcow2"
	cmd list
	is "a disk that only root reads" "$(row web | cut -d ' ' -f 6)" "-"
	has "a disk that only root reads: the note" \
	    "Note: only root can read the disks"
	chmod 600 "$t/w/vm/web.qcow2"
	chmod 000 "$t/w/vm.conf"
	cmd list
	has "a vm.conf that only root reads" \
	    "Note: only root can read $t/w/vm.conf, so its VMs are missing."
	chmod 600 "$t/w/vm.conf"
fi
cmd
has "vmtool alone: the list" "NAME  STATE"
has "vmtool alone: what next" "To build a VM:      vmtool create"

# ---- The questions, all with Enter but the name
fresh
answers web01 "" "" "" "" "" "" "" "" ""
run
is "questions: status" $rc 0
has "the ISO" "ISO image [$t/w/iso/install80.iso]: "
has "the cores" "Cores, 1 to 4 [1]: "
has "the RAM" "RAM in GB, 11 free [1]: "
has "the folder" "Folder for the disk [$t/w/vm]: "
has "the disk's name" "Name of the disk [web01.qcow2]: "
has "the disk's size" "free [20]: "
has "at boot" "Start it when this machine boots? [no]: "
has "the network" "Network, private or none [private]: "
has "the review" "  2  ISO image    $t/w/iso/install80.iso (OpenBSD 8.0)"
has "the review: the network" "  9  Network      private, behind this machine"
has "the note on pf" "Note: the internet needs rules in pf.conf."
has "the private network" "	local interface { lladdr fe:e1:ba:"
has "where its address is" "# Its address:        vmtool list shows it"
has "step 1" "# 1. Turn on vmd, which is off now
doas rcctl enable vmd
doas rcctl start vmd"
has "step 2" "doas vmctl create -s 20G $t/w/vm/web01.qcow2"
has "step 5" "doas vmctl start -c web01"
hasnt "no question without a terminal" "Run these"
is "nothing was run" "$(cat "$t/w/log")" ""

# ---- The review: each row asks again, and the disk's name follows
answers web01 "" "" "" "" "" "" "" "" 1 db 3 2 4 0.5 7 40 8 yes ""
run
has "a new name" "  1  Name         db"
has "the disk follows the name" "  6  Disk name    db.qcow2"
has "new cores" "	cpus 2"
has "new RAM" "	memory 512M"
has "a new size" "vmctl create -s 40G $t/w/vm/db.qcow2"
has "at boot" "sed -i '/^[[:space:]]*disable\$/d' $t/w/vmtool/db.conf"
answers web01 "" "" "" "" data.img "" "" "" 1 db 5 "$t/w/new" 0 ""
run
has "your own disk name stays" "  6  Disk name    data.img"
has "a new folder" "doas mkdir -p $t/w/new
doas vmctl create -s 20G $t/w/new/data.img"
has "a row that is not there" "type a number from 1 to 9, or only Enter"
: >"$t/w/vm/data.img"
mkdir "$t/w/new"
answers web01 "" "" "" "$t/w/new" data.img "" "" "" 5 "$t/w/vm" "" ""
run
has "your own name in use in the new folder" \
    "  $t/w/vm/data.img is in use already"
has "then the suggestion" "  6  Disk name    web01.qcow2"
# No network: no interface, no address, no rules for pf.conf
answers web01 "" "" "" "" "" "" "" "" 9 none ""
run
has "row 9: no network" "  9  Network      none"
has "row 9: no network, then the note on pf" "  9  Network      private"
is "row 9: no network: the note on pf goes" \
    "$(print -r -- "$out" | grep -c 'Note: the internet needs')" 1
hasnt "no network: no interface" "interface"
hasnt "no network: no address" "Its address"
hasnt "no network: no rules for pf.conf" "nat-to"
has "no network: the command line" "-N none"

# ---- Wrong answers ask again, and say why
fresh
answers "Web 1" 1web web- web01 \
    alpine-virt-3.23.4-x86_64.iso install70.iso /nope /etc "$t/w/iso/old" \
    0 5 x 2 0.1 99 1.2.3 abc 17 2 \
    "my vms" relative /etc/passwd "$t/w/vm" \
    "a b" .x "" 0 0.5 10 maybe n x lan p ""
run
is "wrong answers: status" $rc 0
is "wrong names" "$(print -r -- "$out" | grep -c 'use a letter, then')" 3
has "not an install ISO" "not the name of an OpenBSD installNN.iso: alpine"
has "an ISO that is not there" "there is no file"
has "a folder without one" "there is no installNN.iso in /etc"
has "a folder that has one" "  $t/w/iso/old/install79.iso"
has "its version" "(OpenBSD 7.9)"
is "wrong cores" "$(print -r -- "$out" | grep -c 'use a number from 1 to 4')" 3
has "too little RAM" "use 0.25 GB or more"
has "not a size" "use a number of GB, such as 2 or 0.5"
has "the limit of vmd's login class" "a VM here can have at most 16 GB"
has "a path with a space" "use a full path of letters, digits"
has "a file as the folder" "/etc/passwd is there, and is not a folder"
has "a disk's name with a space" "use letters, digits, and . _ + -"
has "too small a disk" "use 1 GB or more"
has "not yes or no" "type yes or no"
has "not private or none" "type private or none"
has "lan without a veb" \
    "this machine has no veb(4) with an address on a vport(4), so a VM cannot join its LAN. vmtool(8) says what it needs"
answers web01 ""
run
is "the input ends: status" $rc 1
has "the input ends" "no answer, so nothing was made"

# ---- Suggestions
fresh
: >"$t/w/iso/old/install100.iso"
run -y -n a
has "the newest OpenBSD, not the last name" "install100.iso"
has "OpenBSD 10.0" "disk, OpenBSD 10.0"
print "VT_ISO_DIR=/none" >"$t/w/vmtool.conf"
: >"$t/w/home/install80.iso"
run -y -n a
has "an ISO in the home folder" "cdrom \"$t/w/home/install80.iso\""
has "the folder with no VMs" "/home/vm/a.qcow2"
rm "$t/w/home/install80.iso"
run -y -n a
is "no ISO: status" $rc 1
has "no ISO: where to get one" \
    "ftp https://cdn.openbsd.org/pub/OpenBSD/8.0/amd64/install80.iso"
fresh
print "VT_ISO_DIR=$t/w/iso" >"$t/w/vmtool.conf"
cat >"$t/w/vm.conf" <<END
vm "a" { disk "/srv/one/a.qcow2" }	# { disk "/no/comment" }
vm b {
	disk "$t/w/vm/b.qcow2"
	disk "$t/w/vm/c+d.qcow2"
}
vm "b" instance "i" {
	disk "$t/w/vm/i.qcow2"
}
END
run -y -n c
has "the folder that most disks are in" "create -s 20G $t/w/vm/c.qcow2"
: >"$t/w/vm/c.qcow2"
run -y -n c
has "a disk that is there" "create -s 20G $t/w/vm/c-2.qcow2"
for n in a b i; do
	run -y -n $n
	is "$n is taken: status" $rc 1
	has "$n is taken" "vm.conf has a VM with this name already"
done
run -y -n x -f c+d
has "a disk of another VM, with a + in its name" "c+d.qcow2 is in use already"
run -y -n x -f cXd
is "only that name is in use" $rc 0
print "VT_CORES=2 VT_RAM=2G VT_DISK=30G" >>"$t/w/vmtool.conf"
run -y -n x
has "sizes of the settings" "# x: 2 core(s), 2 GB RAM, 30 GB disk"
print "VT_RAM=lots" >>"$t/w/vmtool.conf"
run -y -n x
has "a wrong setting" "VT_RAM is not a size: lots"

# ---- Options
fresh
run -y
is "-y without a name: status" $rc 1
has "-y without a name" "Name: -y needs an option for this one"
for o in "-p 9" "-m 17" "-s 0" "-d rel" "-f .x" "-i /no/install80.iso" \
    "-n Bad" "-N lan"; do
	run -y -n a $o
	is "$o: status" $rc 1
	hasnt "$o" "vmctl create"
done
run -z
is "an unknown option: status" $rc 1
has "an unknown option" "usage: vmtool"
run -y -n a more
is "an argument: status" $rc 1
run -V
is "-V" "$out" "vmtool $(sed -n 's/^VERSION=//p' vmtool)"
run -h
is "-h: status" $rc 0
for o in a b d f I i k m N n P p r s T u y h V; do
	has "-h has -$o" "  -$o "
done

# ---- The command line that it prints builds the same
fresh
mac='s/fe:e1:ba:..:..:../MAC/'
run -y -n db01 -p 2 -m 1.5 -s 12 -f data.img -b -i install80.iso
first=$(print -r -- "$out" | sed "$mac")
again=$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$s/^# *//p' |
    tr -d '\\\n' | sed 's/^vmtool create//')
has "1.5 GB as MB" "	memory 1536M"
run $again
is "the same again" "$(print -r -- "$out" | sed "$mac")" "$first"
run -y -n db02 -N none
first=$out
again=$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$s/^# *//p' |
    tr -d '\\\n' | sed 's/^vmtool create//')
run $again
is "the same again, without a network" "$out" "$first"

# ---- A run, with the stand-in for doas
fresh
run -y -r -b -n web01
is "a run: status" $rc 0
has "a run" "Done."
has "no terminal, no console" "doas vmctl start web01"
is "what was run" "$(cat "$t/w/log")" "rcctl enable vmd
rcctl start vmd
vmctl create -s 20G $t/w/vm/web01.qcow2
mkdir -p $t/w/vmtool
tee $t/w/vmtool/web01.conf
tee -a $t/w/vm.conf
vmd -n -f $t/w/vm.conf
vmctl reload
sed -i /^[[:space:]]*disable\$/d $t/w/vmtool/web01.conf
vmctl start web01"
is "a run: Done. on a line of its own" \
    "$(print -r -- "$out" | grep -c '^Done\.$')" 1
is "vm.conf includes the entry" "$(cat "$t/w/vm.conf")" \
    "include \"$t/w/vmtool/web01.conf\""
is "its entry, without disable" "$(sed "$mac" "$t/w/vmtool/web01.conf")" \
    "# Made by vmtool(8). vmtool remove web01 removes it.
vm \"web01\" {
	cpus 1
	memory 1G
	disk \"$t/w/vm/web01.qcow2\"
	cdrom \"$t/w/iso/install80.iso\"
	local interface { lladdr MAC }
}"
: >"$t/w/vm/web01.qcow2"
cp "$t/w/vm.conf" "$t/w/before"
cp "$t/w/vmtool/web01.conf" "$t/w/before.web01"
run -y -r -n web02
is "a second run: status" $rc 0
is "vm.conf includes both" "$(cat "$t/w/vm.conf")" \
    "include \"$t/w/vmtool/web01.conf\"
include \"$t/w/vmtool/web02.conf\""
is "the first VM's entry stays" "$(cat "$t/w/vmtool/web01.conf")" \
    "$(cat "$t/w/before.web01")"
is "web02 does not start at boot" \
    "$(grep -c disable "$t/w/vmtool/web02.conf")" 1
is "the copy of vm.conf" "$(cat "$t"/w/vm.conf.*.bak)" "$(cat "$t/w/before")"
run -y -n web01
has "a name in an included file is in use" \
    "Name: $t/w/vm.conf has a VM with this name already"
run -y -n web03 -f web01.qcow2
has "a disk in an included file is in use" "web01.qcow2 is in use already"
: >"$t/w/vmtool/web03.conf"
run -y -n web03
has "an entry file that is there already" \
    "Name: $t/w/vmtool/web03.conf is there already"

# ---- A step that fails stops the run, and the undo lines take it back
fresh
export FAIL="rcctl enable"
run -y -r -n a
is "the first command of a step fails: status" $rc 1
is "nothing after it runs" "$(cat "$t/w/log")" "rcctl enable vmd"
fresh
print 'vm "old" {\n\tdisk "/srv/old.qcow2"\n}' >"$t/w/vm.conf"
cp "$t/w/vm.conf" "$t/w/before"
export FAIL="vmctl reload"
run -y -r -n a
is "a failed step: status" $rc 1
has "a failed step" "vmtool: step 5 failed (exit status 1)"
hasnt "a failed step" "Done."
is "the VM was not started" "$(grep -c "vmctl start" "$t/w/log")" 0
unset FAIL
print -r -- "$out" | sed -n '/^To undo/,$s/^  //p' >"$t/w/undo"
is "undo lines" "$(grep -c . "$t/w/undo")" 6
ksh -e "$t/w/undo" >/dev/null 2>&1
is "undo puts vm.conf back" "$(cat "$t/w/vm.conf")" "$(cat "$t/w/before")"
has "undo removes the disk" "  doas rm $t/w/vm/a.qcow2"
[ ! -e "$t/w/vmtool/a.conf" ] || problem "undo leaves the entry of a"
has "undo turns vmd off" "  doas rcctl disable vmd"

# Ctrl-C during a step. Until 0.1.0 it ended vmtool with no undo lines.
fresh
export FAIL="interrupt create"
run -y -r -n a
is "Ctrl-C: status" $rc 1
has "Ctrl-C" "vmtool: step 2 was interrupted, so the rest was not run."
has "Ctrl-C: undo" "  doas rm $t/w/vm/a.qcow2"
unset FAIL

# ---- The question at the end
fresh
export VMTOOL_TEST_TTY=1
answers a "" "" "" "" "" "" "" "" "" ""
run
has "Enter runs nothing" "Nothing was run."
is "Enter runs nothing: the log" "$(cat "$t/w/log")" ""
answers a "" "" "" "" "" "" "" "" "" perhaps yes
run
has "the question" "Run these 5 steps now? [no]: "
has "yes runs it" "Done."
is "yes runs it: the log" "$(grep -c . "$t/w/log")" 9

# ---- vmtool remove
fresh
export VMD=enabled
run -y -r -n web01
run -y -r -n web02
for f in web01 web02; do
	vmctl_create=$(sed -n 's/^vmctl create -s 20G //p' "$t/w/log" | grep "/$f.qcow2")
	dd if=/dev/zero of="$vmctl_create" bs=1024 count=8 2>/dev/null
done
: >"$t/w/log"
cp "$t/w/vm.conf" "$t/w/before"
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1  5499     1    1.0G    182M   ttyp1         root  running web01
    2     -     1    1.0G       -       -         root  stopped web02
EOF
cmd remove
is "remove without a name" $rc 1
cmd remove nope
has "remove: no such VM" "vmtool: $t/w/vm.conf has no VM nope"
cmd remove -y web01
is "remove -y: status" $rc 0
has "remove: the heading" "# Remove web01, and delete its disk"
has "remove: a running VM stops" "# 1. Stop web01
doas vmctl stop -w web01"
has "remove: the include line goes" \
    "doas sed -i '\,^include \"$t/w/vmtool/web01.conf\"\$,d' $t/w/vm.conf"
has "remove: the entry is kept" "doas mv $t/w/vmtool/web01.conf $t/w/vmtool/web01.conf."
has "remove: the disk goes" "doas rm $t/w/vm/web01.qcow2"
hasnt "remove: another VM is left" "No VM is left"
is "remove -y runs nothing" "$(cat "$t/w/log")" ""
export VMTOOL_TEST_TTY=1
answers ""
cmd remove web01
has "remove: the question" "Type web01 to remove it, and delete its disk: "
has "remove: Enter runs nothing" "Nothing was run."
answers web02 web01
cmd remove web01
has "remove: another name is not the answer" "  type web01, or only Enter to keep the VM"
has "remove: the name runs it" "Done."
unset VMTOOL_TEST_TTY
is "remove: what was run" "$(sed 's/\.[0-9-]*\.bak/.BAK/' "$t/w/log")" \
    "vmctl stop -w web01
cp -p $t/w/vm.conf $t/w/vm.conf.BAK
sed -i \\,^include \"$t/w/vmtool/web01.conf\"\$,d $t/w/vm.conf
vmd -n -f $t/w/vm.conf
vmctl reload
mv $t/w/vmtool/web01.conf $t/w/vmtool/web01.conf.BAK
rm $t/w/vm/web01.qcow2"
is "remove: vm.conf" "$(cat "$t/w/vm.conf")" "include \"$t/w/vmtool/web02.conf\""
[ ! -e "$t/w/vm/web01.qcow2" ] || problem "remove leaves the disk"
is "remove: the entry is kept" "$(ls "$t"/w/vmtool/web01.conf.*.bak | wc -l | tr -d ' ')" 1
# web02: stopped, and -k keeps its disk; it is the last VM
: >"$t/w/log"
cmd remove -y -r -k web02
is "remove -k: status" $rc 0
hasnt "a stopped VM does not stop" "vmctl stop"
hasnt "-k keeps the disk" "rm $t/w/vm/web02.qcow2"
has "-k: the note" "# The disk stays: $t/w/vm/web02.qcow2"
has "the last VM" "# No VM is left. To turn vmd off:"
head -n 1 "$t/w/status" >"$t/w/status.1"
mv "$t/w/status.1" "$t/w/status"
cmd list
has "vmd has no VMs" "No VMs yet."
hasnt "vmd has no VMs: it answered" "only root and the group wheel"
[ -e "$t/w/vm/web02.qcow2" ] || problem "remove -k deletes the disk"
is "the last VM: vm.conf" "$(grep -c . "$t/w/vm.conf")" 0
# A disk that another VM also has stays
fresh
export VMD=on
run -y -r -n a
cat >>"$t/w/vm.conf" <<EOF
vm "c" {
	disk "$t/w/vm/a.qcow2"
}
EOF
: >"$t/w/vm/a.qcow2"
cmd remove -y a
has "a disk that another VM has" "# The disk stays: $t/w/vm/a.qcow2"
hasnt "a disk that another VM has: no rm" "rm $t/w/vm/a.qcow2"
# vmd off: no reload
unset VMD
cmd remove -y a
hasnt "vmd off: no reload" "vmctl reload"
has "vmd off: a check" "# 3. Check $t/w/vm.conf
doas vmd -n -f $t/w/vm.conf"
# A step that fails: the undo lines put it back
export VMD=on FAIL="vmctl reload"
cp "$t/w/vm.conf" "$t/w/before"
cmd remove -y -r a
is "remove: a failed step" $rc 1
print -r -- "$out" | sed -n '/^To undo/,$s/^  //p' >"$t/w/undo"
unset FAIL
ksh -e "$t/w/undo" >/dev/null 2>&1
is "remove: undo puts vm.conf back" "$(cat "$t/w/vm.conf")" "$(cat "$t/w/before")"
# Entries that vmtool did not make
fresh
print 'vm "hand" {\n\tdisk "/srv/hand.qcow2"\n\tlocal interface\n}' >"$t/w/vm.conf"
print 'vm "far" {\n\tdisk "/srv/far.qcow2"\n}' >"$t/w/far.conf"
print "include \"$t/w/far.conf\"" >>"$t/w/vm.conf"
cmd remove hand
is "remove: an entry of vm.conf itself" $rc 1
has "remove: an entry of vm.conf itself" \
    "hand is in $t/w/vm.conf itself. To give it a file of its own: vmtool adopt hand"
cmd remove far
has "remove: an entry that vmtool did not make" \
    "vmtool did not make far, so it leaves it alone"

# ---- vmtool adopt
cp "$t/w/vm.conf" "$t/w/before"
cmd adopt far
is "adopt: not in vm.conf itself" $rc 1
has "adopt: not in vm.conf itself" \
    "vmtool cannot read the entry of far in $t/w/vm.conf in full"
cmd adopt -y hand
is "adopt -y: status" $rc 0
has "adopt: the heading" "# Adopt hand: its entry goes into a file of its own"
has "adopt: the note" "# vmtool remove hand can then remove it."
export VMD=on
cmd adopt -y -r hand
is "adopt: status" $rc 0
is "adopt: vm.conf" "$(cat "$t/w/vm.conf")" "include \"$t/w/vmtool/hand.conf\"
include \"$t/w/far.conf\""
is "adopt: the entry" "$(cat "$t/w/vmtool/hand.conf")" \
    "# Made by vmtool(8) from $t/w/vm.conf. vmtool remove hand removes it.
vm \"hand\" {
	disk \"/srv/hand.qcow2\"
	local interface
}"
is "adopt: the copy" "$(cat "$t"/w/vm.conf.*.bak)" "$(cat "$t/w/before")"
cmd list
is "adopt: list" "$(print -r -- "$out" | awk '$1 == "hand" { print $1 }')" hand
hasnt "adopt: no more to adopt" "vmtool adopt NAME"
cmd adopt hand
has "adopt: twice" "hand has a file of its own already: $t/w/vmtool/hand.conf"
cmd remove -y hand
is "an adopted VM can go" $rc 0
# Entries that sed cannot replace as a whole
for e in 'vm "x" {\n\tinterface {\n}\n}' 'vm "x" { disk "/x" }' \
    'vm "x" {\nEND\n}' '  vm "x" {\n}'; do
	print "$e" >"$t/w/vm.conf"
	cmd adopt x
	is "adopt refuses: $e" $rc 1
done

# ---- vmtool change
fresh
export VMD=enabled
run -y -r -n web01
e=$t/w/vmtool/web01.conf
iso=$t/w/iso/install80.iso
: >"$t/w/log"
cmd change
is "change without a name" $rc 1
cmd change nope
has "change: no such VM" "vmtool: $t/w/vm.conf has no VM nope"
cmd change -y web01
is "change: nothing: status" $rc 0
has "change: nothing" "Nothing to change."
cmd change -y -p 2 -m 2 -i none -b web01
is "change -y: status" $rc 0
has "change: the heading" \
    "# Change web01: cores 1 to 2, RAM 1 GB to 2 GB, ISO image $iso to none, at boot no to yes"
hasnt "change: a stopped VM does not stop" "vmctl stop"
hasnt "change: vmd starts at boot already" "rcctl enable"
is "change -y runs nothing" "$(cat "$t/w/log")" ""
cmd change -y -r -p 2 -m 2 -i none -b web01
is "change: status" $rc 0
has "change: Done." "Done."
is "change: the new entry" "$(sed "$mac" "$e")" \
    "# Made by vmtool(8). vmtool remove web01 removes it.
vm \"web01\" {
	cpus 2
	memory 2G
	disk \"$t/w/vm/web01.qcow2\"
	local interface { lladdr MAC }
}"
is "change: what was run" "$(sed 's/\.[0-9-]*\.bak/.BAK/' "$t/w/log")" \
    "cp -p $e $e.BAK
tee $e
vmd -n -f $t/w/vm.conf
vmctl reload
sed -i /^[[:space:]]*disable\$/d $e"
# vmctl reload starts a VM whose entry lacks disable, so disable goes after
is "change: disable stays until after the reload" "$(print -r -- "$out" |
    sed -n "\,^doas tee $e ,,/^END\$/p" | grep -c '^	disable$')" 1
is "change: the copy" "$(ls "$e".*.bak | wc -l | tr -d ' ')" 1
# Back: lines that the entry lacks come after the line of "vm"
cmd change -y -r -B -i "$iso" -m 0.5 web01
is "change: lines come back" "$(sed -n '2,5p' "$e")" "vm \"web01\" {
	cdrom \"$iso\"
	disable
	cpus 2"
has "change: the RAM" "	memory 512M"
# A running VM stops first, and starts again
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1  5499     2    512M    182M   ttyp1         root  running web01
EOF
cmd change -y -p 3 web01
has "change: a running VM stops first" "# 1. Stop web01
doas vmctl stop -w web01"
has "change: and starts again" "Start web01 again
doas vmctl start web01"
cmd change -y -b web01
has "change -b: a running VM starts again after disable goes" \
    "doas vmd -n -f $t/w/vm.conf
doas vmctl reload

# 5. Let web01 start when this machine boots
doas sed -i '/^[[:space:]]*disable\$/d' $e

# 6. Start web01 again"
rm "$t/w/status"
# A reload starts the VMs that start at boot and are stopped
print 'vm "other" {\n\tdisk "/srv/other.img"\n}' >"$t/w/vmtool/other.conf"
print "include \"$t/w/vmtool/other.conf\"" >>"$t/w/vm.conf"
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1     -     1    512M       -       -         root  stopped web01
    2     -     1    512M       -       -         root  stopped other
EOF
cmd change -y -b web01
has "change: a reload starts other VMs" \
    "# Note: vmctl reload also starts the stopped VMs that start at boot: other"
cmd change -y -p 2 other
hasnt "change: not the VM that changes" "reload also starts"
cmd remove -y other
hasnt "remove: not the VM that goes" "reload also starts"
rm "$t/w/status" "$t/w/vmtool/other.conf"
sed -i '/other\.conf/d' "$t/w/vm.conf"
# vmd does not start at boot
export VMD=on
cmd change -y -b web01
has "change: vmd at boot" "Let vmd start when this machine boots
doas rcctl enable vmd"
# Wrong values
for o in "-p 9" "-m 64" "-i /no/install80.iso" "-i alpine.iso"; do
	cmd change -y $o web01
	is "change $o: status" $rc 1
	hasnt "change $o" "tee"
done
# The questions at a terminal
export VMTOOL_TEST_TTY=1
answers 1 3 9 "" yes
cmd change web01
has "change: the review" "  1  Cores        2"
has "change: a new value" "  1  Cores        3 (was 2)"
has "change: the rows" "  type a number from 1 to 5, or only Enter to go on"
has "change: the network" "  5  Network      private"
has "change: the question" "Run these 3 steps now? [no]: "
has "change: yes runs it" "Done."
has "change: the result" "	cpus 3"
unset VMTOOL_TEST_TTY
grep -q "cpus 3" "$e" || problem "change at a terminal did not write cpus 3"
# A step that fails: the undo lines put the entry back
cp "$e" "$t/w/before"
export FAIL="vmctl reload"
cmd change -y -r -p 1 web01
is "change: a failed step" $rc 1
print -r -- "$out" | sed -n '/^To undo/,$s/^  //p' >"$t/w/undo"
unset FAIL
ksh -e "$t/w/undo" >/dev/null 2>&1
is "change: undo puts the entry back" "$(cat "$e")" "$(cat "$t/w/before")"
# An entry file with enable, and without cpus and memory
print 'vm "lean" {\n\tenable\n\tdisk "/srv/lean.img"\n}' >"$t/w/vmtool/lean.conf"
print "include \"$t/w/vmtool/lean.conf\"" >>"$t/w/vm.conf"
cmd change -y -r -B -p 2 lean
is "change: enable becomes disable" "$(cat "$t/w/vmtool/lean.conf")" \
    "vm \"lean\" {
	cpus 2
	memory 512M
	disable
	disk \"/srv/lean.img\"
}"
# The network: none takes out the private interface
cp "$e" "$t/w/before"
cmd change -y -r -N none web01
is "change -N none: status" $rc 0
has "change -N none: the heading" "# Change web01: network private to none"
is "change -N none: the entry" "$(cat "$e")" \
    "$(grep -v 'local interface' "$t/w/before")"
hasnt "change -N none: no rules for pf.conf" "nat-to"
cmd list
is "list: no network" "$(print -r -- "$out" | awk '$1 == "web01" { print $NF }')" \
    none
cmd change -y -N none web01
has "change -N none again: nothing" "Nothing to change."
# private puts one in, at the end, with a MAC that no other VM has
cmd change -y -r -N private web01
has "change -N private: the heading" "network none to private"
is "change -N private: the entry" "$(sed "$mac" "$e" | tail -n 2)" \
    "	local interface { lladdr MAC }
}"
has "change -N private: the rules for pf.conf" "nat-to (egress:0)"
is "change -N private: a new MAC" \
    "$(grep -c "$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/before")" "$e")" 0
# A private interface on more lines goes as a whole
cat >"$t/w/vmtool/many.conf" <<EOF
vm "many" {
	disk "/srv/many.img"
	local interface {	# the private network
		lladdr fe:e1:ba:00:00:02
	}
	memory 1G
}
EOF
print "include \"$t/w/vmtool/many.conf\"" >>"$t/w/vm.conf"
cmd change -y -r -N n many
is "change -N none: more lines" "$(cat "$t/w/vmtool/many.conf")" \
    "vm \"many\" {
	cpus 1
	disk \"/srv/many.img\"
	memory 1G
}"
# A network of another kind stays
cat >"$t/w/vmtool/many.conf" <<EOF
vm "many" {
	disk "/srv/many.img"
	interface { switch "uplink" }
}
EOF
cmd change -y -N none many
is "change -N: another kind: status" $rc 1
has "change -N: another kind" \
    "many has a network of another kind, which vmtool does not change. To change it, edit $t/w/vmtool/many.conf"
cmd change -y -N lan web01
is "change -N lan without a veb: status" $rc 1
has "change -N lan without a veb" "Network: this machine has no veb(4)"
cmd change -y -N wire web01
is "change -N wire: status" $rc 1
has "change -N wire" "Network: type private or none"
export VMTOOL_TEST_TTY=1
answers 5 "" ""
cmd change many
has "change: another kind in the review" \
    "  5  Network      another kind, in $t/w/vmtool/many.conf"
has "change: row 5 of another kind" "  many has a network of another kind"
unset VMTOOL_TEST_TTY
rm "$t/w/vmtool/many.conf"
sed -i '/many\.conf/d' "$t/w/vm.conf"
# Entries that vmtool did not make
print 'vm "hand" {\n\tdisk "/srv/hand.qcow2"\n}' >>"$t/w/vm.conf"
cmd change -y -p 2 hand
is "change: an entry of vm.conf itself" $rc 1
has "change: an entry of vm.conf itself" "vmtool adopt hand"
cmd
has "vmtool alone: change" "To change one:      vmtool change NAME"

# ---- The LAN (0.8.0): -N lan puts a VM on the switch "lan" of vm.conf,
# on the veb that has the LAN address of this machine on its vport
fresh
export VMD=enabled
run -y -n lan1 -N lan
is "lan without a veb: status" $rc 1
has "lan without a veb" \
    "Network: this machine has no veb(4) with an address on a vport(4)"
hasnt "lan without a veb: nothing" "vmctl create"
answers lan1 "" "" "" "" "" "" "" "" ""
run
has "no veb: lan is not offered" "Network, private or none [private]: "
# The router with its LAN on veb0 and vport0, as vmtool(8) shows
cp tests/data/ifconfig-veb "$t/w/ifconfig"
answers lan1 "" "" "" "" "" "" "" wire lan ""
run
is "lan: status" $rc 0
has "lan is offered" "Network, private, lan or none [private]: "
has "lan: a wrong answer" "type private, lan or none"
has "lan: the review" "  9  Network      lan, through veb0"
has "lan: the switch first" \
    "Note: $t/w/vm.conf gets the switch \"lan\" on veb0 first."
has "lan: the step of the switch" \
    "Add the switch \"lan\" on veb0 to $t/w/vm.conf
doas tee -a $t/w/vm.conf > /dev/null <<'END'
switch \"lan\" {
	interface veb0
	locked lladdr
	group vms
}
END"
has "lan: the interface" "	interface {
		switch \"lan\"
		lladdr fe:e1:ba:"
hasnt "lan: no private interface" "local interface"
hasnt "lan: no rules for pf.conf" "nat-to"
hasnt "lan: no note on pf.conf" "Note: the internet"
has "lan: the address" "# Its address: dhcpd on this machine gives it the one that
# $t/w/dhcpd.conf has for its MAC address. To add one:
#   doas dhcptool add -n lan1 -m fe:e1:ba:"
has "lan: the command line" " -N lan "
# The command line that it prints builds the same
first=$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$p')
again=$(print -r -- "$first" | sed 's/^# *//' | tr -d '\\\n' |
    sed 's/^vmtool create//')
run $again
is "lan: the same again" "$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$p')" \
    "$first"
# A run: the switch, then the include line of the entry
run -y -r -n lan1 -N lan
is "lan: a run: status" $rc 0
is "lan: vm.conf gets the switch" "$(cat "$t/w/vm.conf")" "switch \"lan\" {
	interface veb0
	locked lladdr
	group vms
}
include \"$t/w/vmtool/lan1.conf\""
is "lan: the entry" "$(sed "$mac" "$t/w/vmtool/lan1.conf" | tail -n 5)" \
    "	interface {
		switch \"lan\"
		lladdr MAC
	}
}"
# The switch is there now: no step, no note
run -y -r -n lan2 -N lan
is "lan: a second VM: status" $rc 0
hasnt "lan: the switch once" "Add the switch"
hasnt "lan: the switch once: no note" "gets the switch"
is "lan: one switch" "$(grep -c '^switch' "$t/w/vm.conf")" 1
# list and start: the address that dhcpd.conf gives to the MAC
m1=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/lan1.conf")
m2=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/lan2.conf")
cat >"$t/w/dhcpd.conf" <<EOF
subnet 192.168.10.0 netmask 255.255.255.0 {
	host other { hardware ethernet 52:54:00:00:00:09; fixed-address 192.168.10.9; }
	host lan1 {	# upper case
		hardware ethernet $(print -r -- "$m1" | tr a-f A-F);
		fixed-address 192.168.10.61;
	}
}
EOF
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1     -     1    1.0G       -       -         root  stopped lan1
    2     -     1    1.0G       -       -         root  stopped lan2
EOF
cmd list
is "list: on the LAN, the address of dhcpd.conf" \
    "$(print -r -- "$out" | awk '$1 == "lan1" { print $2, $NF }')" \
    "stopped 192.168.10.61"
is "list: on the LAN, with no address in dhcpd.conf" \
    "$(print -r -- "$out" | awk '$1 == "lan2" { print $NF }')" lan
hasnt "list: the switch is on an interface that is there" "does not have"
cmd start lan1
has "start: on the LAN" \
    "It is on the LAN. Its address: 192.168.10.61, from $t/w/dhcpd.conf."
cmd start lan2
has "start: on the LAN, no address" \
    "It is on the LAN, but $t/w/dhcpd.conf has no address for its MAC address, $m2. To add one: doas dhcptool add -n lan2 -m $m2"
rm "$t/w/status"
# veb0 goes: vmd would not start with the switch, so list says so
cp tests/data/ifconfig "$t/w/ifconfig"
cmd list
has "list: the switch on an interface that is not there" \
    "Note: the switch \"lan\" of $t/w/vm.conf is on veb0, which this machine does not have. vmd does not start with such a switch."
cp tests/data/ifconfig-veb "$t/w/ifconfig"
# The switch "lan" on another interface: vmtool leaves it alone
cp "$t/w/vm.conf" "$t/w/before.lan"
sed -i 's/interface veb0/interface veb1/' "$t/w/vm.conf"
run -y -n lan3 -N lan
is "a switch lan elsewhere: status" $rc 1
has "a switch lan elsewhere" \
    "Network: $t/w/vm.conf has the switch \"lan\" on veb1, not on veb0, which has the LAN, so vmtool leaves it alone"
cp "$t/w/before.lan" "$t/w/vm.conf"
# Two vebs with an address on a vport: vmtool does not guess
sed -n '/^veb0:/,$p' tests/data/ifconfig-veb |
    sed 's/veb0/veb1/; s/vport0/vport1/g; s/ixl0/em1/g; s/192\.168\.10\./10.30.0./g' \
    >>"$t/w/ifconfig"
run -y -n lan3 -N lan
is "two LANs: status" $rc 1
has "two LANs" \
    "more than one veb(4) with an address on a vport(4): veb0 veb1. vmtool does not know which is the LAN"
cp tests/data/ifconfig-veb "$t/w/ifconfig"
# A veb with no address on its vport is not a LAN
sed '/^vport0:/,$s/^	inet .*//' tests/data/ifconfig-veb >"$t/w/ifconfig"
run -y -n lan3 -N lan
has "a vport without an address" "Network: this machine has no veb(4)"
cp tests/data/ifconfig-veb "$t/w/ifconfig"

# change: private to lan, to private, to none; the switch only once
fresh
export VMD=enabled
cp tests/data/ifconfig-veb "$t/w/ifconfig"
run -y -r -n web01
e=$t/w/vmtool/web01.conf
cmd change -y -N lan web01
has "change to lan: the heading" "# Change web01: network private to lan"
has "change to lan: a copy of vm.conf" "Keep a copy of $t/w/vm.conf"
has "change to lan: the switch" "Add the switch \"lan\" on veb0 to $t/w/vm.conf"
cmd change -y -r -N lan web01
is "change to lan: status" $rc 0
is "change to lan: the entry" "$(sed "$mac" "$e" | tail -n 5)" "	interface {
		switch \"lan\"
		lladdr MAC
	}
}"
is "change to lan: no private interface" "$(grep -c 'local interface' "$e")" 0
is "change to lan: the switch in vm.conf" "$(grep -c '^switch "lan"' "$t/w/vm.conf")" 1
has "change to lan: the address" "#   doas dhcptool add -n web01 -m fe:e1:ba:"
hasnt "change to lan: no rules for pf.conf" "nat-to"
export VMTOOL_TEST_TTY=1
answers "" ""
cmd change web01
has "change: lan in the review" "  5  Network      lan, through veb0"
unset VMTOOL_TEST_TTY
cmd change -y -N lan web01
has "change: lan again" "Nothing to change."
run -y -r -n web02
cmd change -y -N lan web02
hasnt "change to lan: the switch is there" "Add the switch"
hasnt "change to lan: no copy of vm.conf" "Keep a copy of $t/w/vm.conf"
cmd change -y -r -N private web01
has "lan to private" "network lan to private"
is "lan to private: the entry" "$(sed "$mac" "$e" | tail -n 2)" \
    "	local interface { lladdr MAC }
}"
is "lan to private: the switch goes from the entry" "$(grep -c switch "$e")" 0
cmd change -y -r -N lan web01
cmd change -y -r -N none web01
has "lan to none" "network lan to none"
is "lan to none: no interface" "$(grep -c interface "$e")" 0
# An entry with the switch "lan" and another interface is of another kind
cat >"$t/w/vmtool/two.conf" <<EOF
vm "two" {
	disk "/srv/two.img"
	interface { switch "lan" }
	local interface
}
EOF
print "include \"$t/w/vmtool/two.conf\"" >>"$t/w/vm.conf"
cmd change -y -N none two
has "lan and private: another kind" "two has a network of another kind"

# ---- Installs with netboot (0.9.0): the VM starts the bsd.rd that netboot
# serves, with "boot device net". Each start with these lines installs, and
# erases the disk, so vmtool start refuses it without -I.
fresh
export VMD=enabled
tftp=$t/w/tftp
run -y -n nb1 -I
is "-I without a veb: status" $rc 1
has "-I without a veb" "vmtool: this machine has no veb(4)"
cp tests/data/ifconfig-veb "$t/w/ifconfig"
run -y -n nb1 -I
is "-I: netboot serves no OpenBSD: status" $rc 1
has "-I: netboot serves no OpenBSD" "there is no bsd.rd in $tftp, so netboot(8)"
# The newest version, by number; 10.1 has no bsd.rd
mkdir -p "$tftp/7.9" "$tftp/8.0" "$tftp/10.0" "$tftp/10.1"
: >"$tftp/7.9/bsd.rd"
: >"$tftp/8.0/bsd.rd"
: >"$tftp/10.0/bsd.rd"
run -y -n nb1 -I
has "-I: the newest OpenBSD" "	boot \"$tftp/10.0/bsd.rd\""
rm -r "$tftp/10.0" "$tftp/10.1"
run -y -n nb1 -I -i "$t/w/iso"
is "-I and -i: status" $rc 1
has "-I and -i" "use -I or -i, not both"
for n in private none; do
	run -y -n nb1 -I -N $n
	is "-I -N $n: status" $rc 1
	has "-I -N $n" "Network: netboot installs a VM on the LAN only"
done
# The questions: none on the ISO image or the network, and the review
answers nb1 "" "" "" "" "" yes 2 9 none lan ""
run -I
is "-I: status" $rc 0
hasnt "-I: no question on the ISO image" "ISO image ["
has "-I: the review" "  2  Installer    netboot (OpenBSD 8.0)"
has "-I: the review: at boot" "  8  At boot      yes, after the install"
has "-I: the review: row 2" "With -I, netboot installs OpenBSD 8.0"
has "-I: the review: the network" "  netboot installs a VM on the LAN only"
has "-I: the entry" "	boot \"$tftp/8.0/bsd.rd\"
	boot device net
	interface {
		switch \"lan\""
hasnt "-I: no ISO image in the entry" "cdrom"
hasnt "-I: the VM does not start by itself yet" "sed -i"
hasnt "-I: vmtool does not start it" "vmctl start"
has "-I: the notes" "# To install nb1:
# 1. Add it to netboot, which asks for its user and SSH key:
#      doas netboot add -n nb1 -m fe:e1:ba:"
has "-I: the notes: the version" " -o openbsd -v 8.0 -A yes
# 2. Start it. The installer asks nothing. At the end, vmd stops nb1,
#    and vmtool takes the installer out of its entry:
#      vmtool start -c -I nb1
# 3. Start it from its disk:
#      vmtool change -b nb1
#      vmtool start -c nb1"
hasnt "-I: netboot adds the address too" "dhcptool"
# vmd off at boot: change -b turns that on after the install, not create
export VMD=on
run -y -n nb1 -I -b
hasnt "-I -b: vmd at boot comes later" "rcctl enable"
export VMD=enabled
run -y -n nb1 -I
has "-I: the notes without -b" "# 3. Start it from its disk:
#      vmtool start -c nb1"
hasnt "-I: the notes without -b: no change" "vmtool change"
first=$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$p')
again=$(print -r -- "$first" | sed 's/^# *//' | tr -d '\\\n' |
    sed 's/^vmtool create//')
run $again
is "-I: the same again" "$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$p')" \
    "$first"
has "-I: the same again: netboot" "boot device net"
# A run starts nothing, and netboot is not called
: >"$t/w/log"
run -y -r -n nb1 -I -b
is "-I: a run: status" $rc 0
is "-I: a run: no start, no netboot" \
    "$(grep -cE 'vmctl start|netboot add' "$t/w/log")" 0
f=$t/w/vmtool/nb1.conf
is "-I: the entry file" "$(sed "$mac" "$f")" \
    "# Made by vmtool(8). vmtool remove nb1 removes it.
vm \"nb1\" {
	disable
	cpus 1
	memory 1G
	disk \"$t/w/vm/nb1.qcow2\"
	boot \"$tftp/8.0/bsd.rd\"
	boot device net
	interface {
		switch \"lan\"
		lladdr MAC
	}
}"
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1     -     1    1.0G       -       -         root  stopped nb1
    2     -     1    512M       -       -         root  stopped web
EOF
print "vm \"web\" {\n\tdisable\n\tdisk \"$t/w/vm/web.qcow2\"\n}" >>"$t/w/vm.conf"
# start: not without -I, and not before netboot knows the VM
: >"$t/w/log"
cmd start nb1
is "start: it would install: status" $rc 1
has "start: it would install" "this start would install nb1 with netboot, and erase its disk. To install it: vmtool start -I nb1"
cmd start -c nb1
is "start -c: it would install: status" $rc 1
m1=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$f")
print "host other { hardware ethernet 52:54:00:00:00:09; fixed-address 192.168.10.9; }" \
    >"$t/w/dhcpd.conf"
cmd start -I nb1
is "start -I: no address: status" $rc 1
has "start -I: no address" "$t/w/dhcpd.conf has no address for nb1, so netboot cannot install it. Run first: doas netboot add -n nb1 -m $m1 -o openbsd -v 8.0 -A yes"
cmd start -I web
is "start -I: a VM with no such entry: status" $rc 1
has "start -I: a VM with no such entry" "netboot does not install web"
# An entry that only root can read: vmtool cannot tell
chmod 000 "$f"
if [ ! -r "$f" ]; then
	cmd start nb1
	is "start: an entry only for root: status" $rc 1
	has "start: an entry only for root" "Run: doas vmtool start nb1"
fi
chmod 644 "$f"
is "start: nothing ran" "$(cat "$t/w/log")" ""
print "host nb1 { hardware ethernet $m1; fixed-address 192.168.10.71; }" \
    >>"$t/w/dhcpd.conf"
mv "$tftp/8.0" "$tftp/gone"
cmd start -I nb1
is "start -I: no bsd.rd: status" $rc 1
has "start -I: no bsd.rd" "the installer of nb1 is not there: $tftp/8.0/bsd.rd"
mv "$tftp/gone" "$tftp/8.0"
cmd list
has "list: a VM that netboot installs" "Note: each start of nb1 installs it with netboot. After the install: vmtool change -I none nb1"
hasnt "list: another VM" "start of web"
cmd start -c -I nb1
is "start -I: status" $rc 0
has "start -I: what comes next" "At the end, vmd stops nb1, and vmtool takes the installer out of its entry."
has "start -I: the command" "doas vmctl start -c nb1"
# 0.10.1: the install goes on, so the installer stays in the entry
hasnt "start -I: the install goes on" "takes it out of the entry now"
out=$(cat "$f")
has "start -I: the install goes on: the entry" "boot device net"
sed -i 's/running nb1/stopped nb1/' "$t/w/status"
cmd start -I nb1
has "start -I: without the console, what comes next" "At the end, vmd stops nb1. Then: vmtool change -I none nb1"
# While it installs, change must not stop it
: >"$t/w/log"
cmd change -y -r -I none nb1
is "change: during the install: status" $rc 1
has "change: during the install" "netboot installs nb1 now"
is "change: during the install: nothing ran" "$(cat "$t/w/log")" ""
sed -i 's/running nb1/stopped nb1/' "$t/w/status"
# Each start erases the disk, so the VM must not start at boot
cmd change -y -b nb1
is "change -b with the installer: status" $rc 1
has "change -b with the installer" "vmtool: Start it when this machine boots: netboot would install nb1 at each boot of this machine."
cmd change -y -I yes nb1
is "change -I yes: status" $rc 1
has "change -I yes" "-I takes only none here"
cmd change -y -I none web
is "change -I none: not of vmtool: status" $rc 1
# Another change keeps the lines
cmd change -y -m 2 nb1
is "change: another value: status" $rc 0
has "change: another value keeps the lines" "	boot \"$tftp/8.0/bsd.rd\"
	boot device net"
# From the review
answers 6 4 yes ""
cmd change nb1
is "change: row 6: status" $rc 0
has "change: the review" "  6  Installer    netboot"
has "change: row 6" "  6  Installer    none (was netboot)"
has "change: row 6: then at boot" "  4  At boot      yes (was no)"
has "change: the header" \
    "# Change nb1: at boot no to yes, installer netboot to none"
hasnt "change: row 6: no lines of boot" "boot device"
answers 4 yes "" ""
cmd change nb1
has "change: at boot, with the installer" "  netboot would install nb1 at each boot"
has "change: at boot, with the installer: nothing" "Nothing to change."
# 0.10.2: whether it netboots, in so many words
cmd change -y -I none nb1
has "change -I none: printed" "# Then nb1 does not netboot: it starts from its disk."
cmd change -y -r -b -I none nb1
is "change -I none: status" $rc 0
has "change -I none: it says so" "nb1 does not netboot now: it starts from its disk. To start it: vmtool start -c nb1"
is "change -I none: the entry" "$(sed "$mac" "$f")" \
    "# Made by vmtool(8). vmtool remove nb1 removes it.
vm \"nb1\" {
	cpus 1
	memory 1G
	disk \"$t/w/vm/nb1.qcow2\"
	interface {
		switch \"lan\"
		lladdr MAC
	}
}"
is "change -I none: the same MAC" "$(grep -c "$m1" "$f")" 1
cmd change -y -I none nb1
is "change -I none: twice: status" $rc 0
has "change -I none: twice" "nb1 does not netboot: its entry has no installer, so it starts from its disk."
hasnt "change -I none: twice: not nothing" "Nothing to change."
# Without -y: no review either (until 0.10.2 it showed one, then said
# "Nothing to change.")
cmd change -I none nb1
is "change -I none: no review: status" $rc 0
hasnt "change -I none: no review" "Enter to go on"
has "change -I none: no review: the line" "nb1 does not netboot: its entry has no installer"
# With another option: that change, and the line
cmd change -y -m 2 -I none nb1
has "change -m -I none: the change" "# Change nb1: RAM 1 GB to 2 GB"
has "change -m -I none: the line" "nb1 does not netboot: its entry has no installer"
cmd change -y -p 1 -I none nb1
has "change -p -I none: nothing else" "Nothing to change.
nb1 does not netboot: its entry has no installer"
answers 6 ""
cmd change nb1
has "change: no row 6 without the installer" "type a number from 1 to 5"
cmd start nb1
is "start: from the disk: status" $rc 0
has "start: from the disk" "Its address: 192.168.10.71"
# 0.10.1: the end of an install. The installer says that it reboots, but
# vmd stops a VM with "boot device"; vmtool then takes the installer out.
# Until 0.10.1, start refused, and only change -I none did that.
for n in nb3 nb4; do
	run -y -r -n $n -I
	m=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/$n.conf")
	print "host $n { hardware ethernet $m; fixed-address 192.168.10.7${n#nb}; }" \
	    >>"$t/w/dhcpd.conf"
	print "    9     -     1    1.0G       -       -         root  stopped $n" \
	    >>"$t/w/status"
done
f=$t/w/vmtool/nb3.conf
# The console is left while the install goes on: the disk is written, but
# the VM runs, so the installer stays
: >"$t/w/vm/nb3.qcow2"
print nb3 >"$t/w/written"
cmd start -c -I nb3
is "start -c -I: left during the install: status" $rc 0
hasnt "start -c -I: left during the install" "takes it out of the entry now"
out=$(cat "$f")
has "start -c -I: left during the install: the entry" "boot device net"
sed -i 's/running nb3/stopped nb3/' "$t/w/status"
# start, with a disk that an install wrote: no terminal, no question
: >"$t/w/log"
cmd start nb3
is "start: the install looks done: status" $rc 1
has "start: the install looks done" "vmtool: the entry of nb3 still starts the installer, but its disk holds 3 GB: the install looks done. To take the installer out: vmtool change -I none nb3"
export VMTOOL_TEST_TTY=1
answers no
cmd start nb3
is "start: the install looks done: no: status" $rc 0
has "start: the install looks done: the question" "The install of nb3 looks done: its disk holds 3 GB.
Take the installer out of its entry, and start it from its disk? [yes]: "
has "start: the install looks done: no" "Nothing was run."
is "start: the install looks done: nothing ran" "$(cat "$t/w/log")" ""
answers ""
cmd start nb3
is "start: the install looks done: yes: status" $rc 0
has "start: the install looks done: yes" "# Change nb3: installer netboot to none"
has "start: the install looks done: then the start" "doas vmctl start nb3"
has "start: the install looks done: it says so" "nb3 does not netboot now: it starts from its disk."
hasnt "start: the install looks done: it starts already" "To start it: vmtool start -c nb3"
out=$(cat "$f")
hasnt "start: the install looks done: the entry" "boot device"
unset VMTOOL_TEST_TTY
# The console stays open to the end: vmd stops the VM, and vmtool takes
# the installer out
f=$t/w/vmtool/nb4.conf
print "nb4 $t/w/vm/nb4.qcow2" >"$t/w/installs"
cmd start -c -I nb4
is "start -c -I: to the end: status" $rc 0
has "start -c -I: to the end" "The installer has stopped nb4. vmtool takes it out of the entry now:
"
has "start -c -I: to the end: the change" "[3/3] Check $t/w/vm.conf, and load it"
has "start -c -I: to the end: what comes next" "nb4 does not netboot now: it starts from its disk. To start it: vmtool start -c nb4"
is "start -c -I: to the end: said once" \
    "$(print -r -- "$out" | grep -c 'does not netboot now')" 1
out=$(cat "$f")
hasnt "start -c -I: to the end: the entry" "boot device"
has "start -c -I: to the end: still not at boot" "	disable"

# ---- netboot's folder (0.11.0): with no VMTOOL_NETBOOT, vmtool looks in
# serve/tftp/openbsd of NB_ROOT, as netboot reads it: the site file over the
# defaults, else /var/netboot. Until 0.11.0 it was always /cache/netboot.
fresh
export VMD=enabled
cp tests/data/ifconfig-veb "$t/w/ifconfig"
nbroot=$t/w/nbroot
mkdir -p "$nbroot/serve/tftp/openbsd/8.0" "$t/w/nbdef/serve/tftp/openbsd/7.9"
: >"$nbroot/serve/tftp/openbsd/8.0/bsd.rd"
: >"$t/w/nbdef/serve/tftp/openbsd/7.9/bsd.rd"
print "NB_ROOT=$t/w/nbdef" >"$t/w/nb-defaults.conf"
print "# the site\nNB_ROOT=\"$nbroot\"	# its own partition" >"$t/w/nb-site.conf"
export VMTOOL_NETBOOT= VMTOOL_NB_CONFS="$t/w/nb-defaults.conf $t/w/nb-site.conf"
run -y -n nb1 -I
has "netboot's folder: NB_ROOT of the site file" "	boot \"$nbroot/serve/tftp/openbsd/8.0/bsd.rd\""
VMTOOL_NB_CONFS="$t/w/nb-defaults.conf $t/w/no-site.conf"
run -y -n nb2 -I
has "netboot's folder: NB_ROOT of the defaults, with no site file" \
    "	boot \"$t/w/nbdef/serve/tftp/openbsd/7.9/bsd.rd\""
print "# no NB_ROOT" >"$t/w/nb-none.conf"
VMTOOL_NB_CONFS="$t/w/nb-none.conf $t/w/no-site.conf"
run -y -n nb3 -I
is "netboot's folder: no NB_ROOT: status" $rc 1
has "netboot's folder: else /var/netboot" "there is no bsd.rd in /var/netboot/serve/tftp/openbsd, so"
export VMTOOL_NETBOOT=$t/w/tftp
unset VMTOOL_NB_CONFS

# ---- vmtool runs netboot, dhcptool and unboundtool (0.10.0): steps that
# give a VM on the LAN its address and its name in DNS, and take them away.
# tests/tools has the stand-ins; without it, the tools are not there.
fresh
export VMD=enabled UNBOUND=on USER=tester PATH=$top/tests/tools:$PATH
for f in tests/tools/*; do
	is "$f can run" "$([ -x "$f" ] && echo yes)" yes
	is "$f stands in" "$(command -v "${f##*/}")" "$top/$f"
done
cp tests/data/ifconfig-veb "$t/w/ifconfig"
mkdir -p "$t/w/tftp/8.0" "$t/w/home/.ssh"
: >"$t/w/tftp/8.0/bsd.rd"
print "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAItest tester@pc" \
    >"$t/w/home/.ssh/id_ed25519.pub"
key=$t/w/home/.ssh/id_ed25519.pub
print "host other { hardware ethernet 52:54:00:00:00:09; fixed-address 192.168.10.9; }" \
    >"$t/w/dhcpd.conf"
dc=$t/w/dhcpd.conf
run -y -n web04 -N lan
is "lan: status" $rc 0
has "lan: the step of dhcptool" "Give web04 a fixed address in $dc, and its name in DNS
doas dhcptool add -y -f $dc -n web04 -m fe:e1:ba:"
out=$(print -r -- "$out" | sed 's/fe:e1:ba:[0-9a-f:]*/MAC/g')
has "lan: the commands" "doas dhcptool add -y -f $dc -n web04 -m MAC < /dev/null
doas dhcpd -n -c $dc
doas rcctl restart dhcpd
f=\$(mktemp /tmp/vmtool-hosts.XXXXXXXXXX)
dhcptool export -f $dc hosts > \$f || { rm -f \$f; exit 1; }
doas unboundtool import -y \$f < /dev/null ||
    { rm -f \$f; exit 1; }
rm \$f
doas rcctl reload unbound

# "
has "lan: then the start" "Start web04, with the OpenBSD installer"
hasnt "lan: no hint for dhcptool" "#   doas dhcptool add"
has "lan: the address" "# Its address:        the first free one"
# unbound is off: only the address
unset UNBOUND
run -y -n web04 -N lan
has "lan: without unbound" "Give web04 a fixed address in $dc
doas dhcptool add"
hasnt "lan: without unbound: no DNS" "unboundtool"
export UNBOUND=on
# A run: the host is in dhcpd.conf, and its name in DNS, before the start
: >"$t/w/log"
run -y -r -n web04 -N lan
is "lan: a run: status" $rc 0
m4=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/web04.conf")
is "lan: a run: dhcpd.conf" "$(grep web04 "$dc")" \
    "host web04 { hardware ethernet $m4; fixed-address 192.168.10.77; }"
is "lan: a run: DNS" "$(cat "$t/w/imported")" "192.168.10.9	other
192.168.10.77	web04"
is "lan: a run: what ran" \
    "$(grep -E 'dhcptool|dhcpd|rcctl|unboundtool|vmctl start' "$t/w/log")" \
    "dhcptool add -y -f $dc -n web04 -m $m4
dhcpd -n -c $dc
rcctl restart dhcpd
unboundtool import -y $(grep -o '/tmp/vmtool-hosts[^ ]*' "$t/w/log")
rcctl reload unbound
vmctl start web04"
is "lan: a run: no file left" \
    "$(ls "$(grep -o '/tmp/vmtool-hosts[^ ]*' "$t/w/log")" 2>/dev/null)" ""
has "lan: a run: the address" "# Its address:        192.168.10.77, from $dc"
# The name is in dhcpd.conf now; -T leaves dhcpd.conf alone
run -y -n web04b -N lan -f x.qcow2
is "lan: a free name: status" $rc 0
print "host web05 { hardware ethernet 52:54:00:00:00:05; fixed-address 192.168.10.5; }" \
    >>"$dc"
run -y -n web05 -N lan
is "lan: a name in dhcpd.conf: status" $rc 1
has "lan: a name in dhcpd.conf" "vmtool: $dc has a host web05 already. Give the VM another name, or remove the host: doas dhcptool remove web05"
run -y -n web05 -N lan -T
is "-T: status" $rc 0
hasnt "-T: no step of dhcptool" "dhcptool add -y"
has "-T: the hint" "#   doas dhcptool add -n web05 -m fe:e1:ba:"
has "-T: the same again" " -N lan -T "
# -a: the fixed address
run -y -n web06 -N lan -a 192.168.10.30
has "-a: dhcptool gets it" " -i 192.168.10.30 < /dev/null"
has "-a: the address" "# Its address:        192.168.10.30"
has "-a: the same again" " -N lan -a 192.168.10.30 "
for a in "192.168.10.9:gives 192.168.10.9 to other already" \
    "192.168.10.1:192.168.10.1 is this machine itself" \
    "300.1.1.1:type an IPv4 address" "192.168.10:type an IPv4 address" \
    "1.2.3.4.5:type an IPv4 address"; do
	run -y -n web06 -N lan -a "${a%%:*}"
	is "-a ${a%%:*}: status" $rc 1
	has "-a ${a%%:*}" "${a#*:}"
done
run -y -n web06 -a 192.168.10.30
is "-a without lan: status" $rc 1
has "-a without lan" "-a is for the network lan only"
# A step of dhcptool that fails: the undo lines take the host out again
: >"$t/w/log"
export FAIL="dhcptool add"
run -y -r -n web07 -N lan
unset FAIL
is "lan: dhcptool fails: status" $rc 1
has "lan: dhcptool fails: the undo" "doas dhcptool remove -y -f $dc fe:e1:ba:"
has "lan: dhcptool fails: the undo of DNS" "  dhcptool export -f $dc hosts | doas unboundtool import -y
  doas rcctl reload unbound"
is "lan: dhcptool fails: nothing started" "$(grep -c 'vmctl start' "$t/w/log")" 0
# The review: row 10, and a name in use stops at Enter
answers web05 "" "" "" "" "" "" "" lan "" 1 web08 10 bad 192.168.10.31 ""
run
is "lan: the review: status" $rc 0
has "lan: the review: row 10" " 10  Address      auto, the first free one"
has "lan: the review: the name in use" \
    "  $dc has a host web05 already."
has "lan: the review: a wrong address" "  type an IPv4 address"
has "lan: the review: the address" " 10  Address      192.168.10.31"
has "lan: the review: dhcptool gets it" " -n web08 -m fe:e1:ba:"
answers web09 "" "" "" "" "" "" "" private 11
run
has "private: no row 10" "type a number from 1 to 9"
# -I: netboot gives the address, the name in DNS and the install
run -y -n nb2 -I
is "-I: status" $rc 0
out=$(print -r -- "$out" | sed 's/fe:e1:ba:[0-9a-f:]*/MAC/g')
has "-I: the step of netboot" "Add nb2 to netboot: its address, its name in DNS, its install
doas netboot add -y -n nb2 -m MAC -o openbsd -v 8.0 \\
    -a auto -u tester -k $key -p none -A yes < /dev/null
"
has "-I: then the start" "Start nb2: netboot installs it, then vmd stops it
doas vmctl start -c nb2"
hasnt "-I: netboot does dhcptool's part" "dhcptool add"
has "-I: the notes" "# At the end, the installer says that it reboots, but vmd stops nb2.
# Then take the installer out of its entry, and start it from its disk:
#   vmtool change -I none nb2
#   vmtool start -c nb2
# Let this first boot finish before you stop it."
hasnt "-I: no netboot command to run" "# To install nb2:"
has "-I: the same again" "-N lan \\
#     -u tester -k $key"
first=$(print -r -- "$out" | sed -n '/^# vmtool create -y/,$p')
again=$(print -r -- "$first" | sed 's/^# *//' | tr -d '\\\n' |
    sed 's/^vmtool create//')
run $again
is "-I: the same again builds the same" \
    "$(print -r -- "$out" | sed 's/fe:e1:ba:[0-9a-f:]*/MAC/g' |
    sed -n '/^# vmtool create -y/,$p')" "$first"
hash='$2b$10$abcdefghijklmnopqrstuvABCDEFGHIJKLMNOPQRSTUVWXYZ01234'
run -y -n nb2 -I -a 192.168.10.40 -u admin -k "$key" -P "$hash"
has "-I: the values" "-a 192.168.10.40 -u admin -k $key -p '$hash' -A yes"
has "-I: the password in the same again" " -P '$hash'"
for o in "-u root:User on the VM: use a letter" \
    "-u Bad:User on the VM: use a letter" \
    "-k /no/key.pub:SSH key of tester: cannot read /no/key.pub" \
    "-k $dc:SSH key of tester: $dc is not an SSH public key" \
    "-P secret:-P: use a bcrypt hash"; do
	run -y -n nb2 -I ${o%%:*}
	is "-I ${o%%:*}: status" $rc 1
	has "-I ${o%%:*}" "${o#*:}"
done
run -y -n web10 -u tester
is "-u without -I: status" $rc 1
has "-u without -I" "-u, -k and -P are for -I only"
# The suggestions: VT_USER and VT_KEY, else this user and a key of $HOME
USER=root
run -y -n nb2 -I
USER=tester
is "-I as root: status" $rc 1
has "-I as root" "User on the VM: -y needs an option for this one"
print "VT_USER=ops\nVT_KEY=$dc" >>"$t/w/vmtool.conf"
run -y -n nb2 -I
has "-I: VT_KEY is checked" "SSH key of ops: $dc is not an SSH public key"
print "VT_KEY=$key" >>"$t/w/vmtool.conf"
run -y -n nb2 -I
has "-I: VT_USER and VT_KEY" " -u ops -k $key "
# The questions and the review
answers nb2 "" "" "" "" "" "" ops2 "" 11 ops3 ~/.ssh/id_ed25519.pub ""
run -I
is "-I: the questions: status" $rc 0
has "-I: the user is asked" "User on the VM [ops]: "
has "-I: the key is asked" "SSH key of ops2 [$key]: "
has "-I: row 11" " 11  User         ops2, with the key $key
     Password     none, the key only"
has "-I: row 11 again" " 11  User         ops3, with the key $key"
# 0.10.3: the key of the fixture has no private key next to it
has "-I: the review: no private key" \
    "Note: the private key of $key is not on this machine.
Log in to nb2 from the machine that has it."
# -T: netboot's command is printed, with the user and the key
run -y -n nb2 -I -T -u ops -k "$key"
has "-I -T: printed" "#      doas netboot add -n nb2 -m fe:e1:ba:"
has "-I -T: with the user" " -o openbsd -v 8.0 -u ops -k $key -A yes"
hasnt "-I -T: no step" "doas netboot add -y"
# 0.10.3: the suggestion is first a key with its private key next to it
cp "$t/w/vmtool.conf" "$t/w/conf.keep"
grep -v '^VT_KEY=' "$t/w/conf.keep" >"$t/w/vmtool.conf"
k2=$t/w/home/.ssh/id_ecdsa
print "ecdsa-sha2-nistp256 AAAAE2VjZHNhtest tester@pc" >"$k2.pub"
: >"$k2"
run -y -n nb2 -I -u ops
has "-I: a key with its private key first" " -u ops -k $k2.pub -p none"
hasnt "-I: a key with its private key: no note" "is not on this machine"
rm "$k2"
run -y -n nb2 -I -u ops
has "-I: no private key: the first key" " -u ops -k $key -p none"
has "-I: no private key: the note" "# The private key of $key is not"
: >"${key%.pub}"
run -y -n nb2 -I -u ops
has "-I: two private keys: id_ed25519" " -u ops -k $key -p none"
hasnt "-I: two private keys: no note" "is not on this machine"
rm "${key%.pub}" "$k2.pub"
mv "$t/w/conf.keep" "$t/w/vmtool.conf"
# 0.10.3: -T -u without -k: no empty -k in the line to build it again
run -y -n nb2 -I -T -u ops
has "-I -T -u: the line to build it again" "#     -u ops \\
#     -I"
hasnt "-I -T -u: no empty -k" "-k  "
# A run: netboot, then the start; no console without a terminal
: >"$t/w/log"
run -y -r -n nb2 -I
is "-I: a run: status" $rc 0
mn=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/nb2.conf")
is "-I: a run: what ran" \
    "$(grep -E 'netboot|dhcptool|vmctl start' "$t/w/log")" \
    "netboot add -y -n nb2 -m $mn -o openbsd -v 8.0 -a auto -u ops -k $key -p none -A yes
vmctl start nb2"
# 0.10.1: the console open to the end of the install. vmd stops the VM,
# then vmtool takes the installer out; with -b, the VM then starts at boot
print "nb6 $t/w/vm/nb6.qcow2\nnb7 $t/w/vm/nb7.qcow2" >"$t/w/installs"
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1     -     1    1.0G       -       -         root  stopped nb6
    2     -     1    1.0G       -       -         root  stopped nb7
EOF
run -y -r -n nb6 -I
is "-I: a run to the end: status" $rc 0
has "-I: a run to the end" "The installer has stopped nb6. vmtool takes it out of the entry now:

# Change nb6: installer netboot to none"
has "-I: a run to the end: the notes" "# nb6 does not netboot now: it starts from its disk.
# To start it:  vmtool start -c nb6
# Let this first boot finish before you stop it."
is "-I: a run to the end: said once" \
    "$(print -r -- "$out" | grep -c 'does not netboot now')" 1
hasnt "-I: a run to the end: no old notes" "vmtool change -I none nb6"
out=$(cat "$t/w/vmtool/nb6.conf")
hasnt "-I: a run to the end: the entry" "boot device"
has "-I: a run to the end: not at boot" "	disable"
run -y -r -n nb7 -I -b
is "-I -b: a run to the end: status" $rc 0
has "-I -b: a run to the end" "# Change nb7: at boot no to yes, installer netboot to none"
out=$(cat "$t/w/vmtool/nb7.conf")
hasnt "-I -b: a run to the end: the entry" "boot device"
hasnt "-I -b: a run to the end: at boot" "disable"
rm "$t/w/installs" "$t/w/status"
# remove: the host goes from dhcpd.conf and DNS, or from netboot
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
    1     -     1    1.0G       -       -         root  stopped web04
    2     -     1    1.0G       -       -         root  stopped nb2
EOF
cmd remove -y web04
has "remove: the step of dhcptool" "Take web04 out of $dc and DNS
doas dhcptool remove -y -f $dc $m4 < /dev/null
doas dhcpd -n -c $dc
doas rcctl restart dhcpd"
cmd remove -y -T web04
hasnt "remove -T: no step" "dhcptool remove -y"
has "remove -T: the note" "# web04 stays in $dc. To remove it:
#   doas dhcptool remove web04"
: >"$t/w/log"
: >"$t/w/vm/web04.qcow2"
export FAIL="rm $t/w/vm/web04.qcow2"
cmd remove -y -r web04
unset FAIL
is "remove: a run: status" $rc 1
is "remove: a run: dhcpd.conf" "$(grep -c "$m4" "$dc")" 0
is "remove: a run: DNS" "$(grep -c web04 "$t/w/imported")" 0
is "remove: a run: the host, then the disk" \
    "$(grep -E '^(dhcptool|rm)' "$t/w/log")" \
    "dhcptool remove -y -f $dc $m4
rm $t/w/vm/web04.qcow2"
has "remove: a run: the undo" "  doas dhcptool add -y -f $dc -n web04 -m $m4 -i 192.168.10.77 < /dev/null
  doas rcctl restart dhcpd
  dhcptool export -f $dc hosts | doas unboundtool import -y
  doas rcctl reload unbound"
# A host that netboot made has a boot file; it has another name here
print "host nb2-old {\n\thardware ethernet $mn;\n\tfixed-address 192.168.10.41;\n\tfilename \"obsd-bios/auto_install\";\n}" \
    >>"$dc"
cmd remove -y nb2
has "remove: netboot" "Take nb2-old out of netboot, $dc and DNS
doas netboot remove -r -y nb2-old < /dev/null"
hasnt "remove: netboot does dhcptool's part" "dhcptool remove"
# Without the tools: the notes say what to run
p=$PATH
PATH=${PATH#$top/tests/tools:}
cmd remove -y nb2
has "remove: no netboot" "# nb2-old stays in netboot and $dc. To
# remove it: doas netboot remove -r nb2-old"
run -y -n web11 -N lan
has "lan: no dhcptool" "#   doas dhcptool add -n web11 -m fe:e1:ba:"
PATH=$p
# change: off the LAN the host goes, onto it a new one comes
run -y -r -n ch1 -N lan
mc=$(grep -o 'fe:e1:ba:[0-9a-f:]*' "$t/w/vmtool/ch1.conf")
cmd change -y -r -N none ch1
is "change -N none: status" $rc 0
has "change -N none: the step" "Take ch1 out of $dc and DNS"
is "change -N none: dhcpd.conf" "$(grep -c ch1 "$dc")" 0
cmd change -y -N lan ch1
has "change -N lan: the step" "Give ch1 a fixed address in $dc, and its name in DNS
doas dhcptool add -y -f $dc -n ch1 -m fe:e1:ba:"
has "change -N lan: the address" "# Its address:        the first free one"
cmd change -y -T -N lan ch1
hasnt "change -T: no step" "dhcptool add -y"
has "change -T: the hint" "#   doas dhcptool add -n ch1"
print "host ch1 { hardware ethernet 52:54:00:00:00:11; fixed-address 192.168.10.11; }" \
    >>"$dc"
cmd change -y -N lan ch1
is "change -N lan: a name in use: status" $rc 1
has "change -N lan: a name in use" "$dc has a host ch1 already."
export PATH=${PATH#$top/tests/tools:}
unset UNBOUND USER

# ---- vmtool start, stop and console
fresh
cat >"$t/w/vm.conf" <<EOF
vm "web" {
	disable
	disk "$t/w/vm/web.qcow2"
	local interface
}
vm "db" {
	disk "$t/w/vm/db.qcow2"
	cdrom "$t/w/iso/gone.iso"	# the ISO is not there
}
vm "app" {
	disk "$t/w/vm/app.qcow2"
	cdrom "$t/w/iso/install80.iso"
	interface { switch "uplink" }
}
EOF
cat >"$t/w/status" <<EOF
   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME
  257     -     1    512M       -       -         root  stopped web
    2     -     1    512M       -       -         root  stopped db
    3     -     1    512M       -       -         root  stopped app
EOF
for c in start stop console; do
	cmd $c
	is "$c without a name" $rc 1
	has "$c without a name: the usage" "usage: vmtool"
	cmd $c web
	is "$c: vmd is off" $rc 1
	has "$c: vmd is off" "vmd is off. To turn it on:"
done
export VMD=enabled
for c in start stop console; do
	cmd $c nope
	is "$c: no such VM" $rc 1
	has "$c: no such VM" "vmtool: vmd has no VM nope"
done
cmd start -x web
is "start: a wrong option" $rc 1
cmd stop web
is "stop: a stopped VM" $rc 0
has "stop: a stopped VM" "web is stopped already."
cmd console web
is "console: a stopped VM" $rc 1
has "console: a stopped VM" "vmtool start -c web"
is "nothing ran yet" "$(cat "$t/w/log")" ""
cmd start web
is "start: status" $rc 0
has "start: the command first" "doas vmctl start web
vmctl: start web: running"
has "start: the address" "Its address: 100.65.1.3. This machine is 100.65.1.2 to it."
has "start: the console" "To open its console: vmtool console web"
is "start: what ran" "$(cat "$t/w/log")" "vmctl start web"
cmd start web
is "start: a running VM" $rc 0
has "start: a running VM" "web runs already."
has "start: a running VM: the address" "Its address: 100.65.1.3."
cmd start app
hasnt "start: no address off the private network" "address"
hasnt "start: a network of another kind" "no network"
print "    4     -     1    512M       -       -         root  stopped quiet" \
    >>"$t/w/status"
print "vm \"quiet\" {\n\tdisk \"$t/w/vm/quiet.qcow2\"\n}" >>"$t/w/vm.conf"
cmd start quiet
has "start: no network" "It has no network, so only its console reaches it."
sed -i '/quiet/d' "$t/w/status"
# vmctl says only that it cannot open the ISO image
cmd start db
is "start: no ISO image" $rc 1
has "start: no ISO image" "the ISO image of db is not there: $t/w/iso/gone.iso. To take it out of the entry: vmtool change -i none db"
: >"$t/w/log"
cmd console web
is "console: status" $rc 0
has "console: how to leave it" "type ~. at the start of a line"
has "console: the command" "doas vmctl console web"
cmd start -c web
has "start -c: a running VM opens the console" "web runs already.
To leave the console"
is "console: what ran" "$(cat "$t/w/log")" "vmctl console web
vmctl console web"
: >"$t/w/log"
cmd stop web
is "stop: status" $rc 0
has "stop: the command" "doas vmctl stop -w web"
cmd start -c web
has "start -c" "doas vmctl start -c web"
cmd stop -f web
has "stop -f" "doas vmctl stop -f -w web"
is "stop: what ran" "$(cat "$t/w/log")" "vmctl stop -w web
vmctl start -c web
vmctl stop -f -w web"
# A step that fails: its status
export FAIL="vmctl start"
cmd start web
is "start: vmctl fails" $rc 1
hasnt "start: no address when vmctl fails" "address"
unset FAIL
# As root, no doas
export ROOT=1
cmd start web
has "start as root" "vmctl start web"
hasnt "start as root: no doas" "doas"
unset ROOT
# An ordinary user: vmd does not answer, so vmctl says
rm "$t/w/status"
: >"$t/w/log"
cmd stop web
has "stop: vmd does not answer" "doas vmctl stop -w web"
cmd start nope
has "start: not in vm.conf" "vmtool: $t/w/vm.conf has no VM nope"
# The notes of create name these commands
fresh
run -y -n web01
has "create: the console later" "# Go back to it:      vmtool console web01
# Start web01 later:  vmtool start -c web01"

# ---- A saved script
fresh
print -nr -- "" | ksh "$top/vmtool" create -y -n web01 >"$t/w/web01.sh" \
    2>/dev/null
is "its first lines" "$(head -n 2 "$t/w/web01.sh")" "#!/bin/ksh
set -e"
ksh -n "$t/w/web01.sh" || problem "ksh cannot read the saved script"
export FAIL="vmctl create"
ksh "$t/w/web01.sh" >/dev/null 2>&1
is "it stops at its first failed command" \
    "$(tail -n 1 "$t/w/log")" "vmctl create -s 20G $t/w/vm/web01.qcow2"
[ ! -e "$t/w/vm.conf" ] || problem "the saved script went on after a failure"

# ---- The machine
fresh
export VMD=on
run -y -n a
hasnt "vmd is on" "rcctl"
run -y -b -n a
has "vmd is on, but not at boot" "# 1. Let vmd start when this machine boots"
export VMD=enabled
run -y -b -n a
hasnt "vmd is on, also at boot" "rcctl"
rm "$t/w/vmm-bios"
run -y -n a
has "no BIOS for VMs" "doas fw_update vmm"
export ROOT=1
run -y -n a
hasnt "root needs no doas" "doas "
unset ROOT
: >"$t/w/dmesg"
answers a "" "" "" "" 5000 "" "" ""
run -m 12
has "no vmm(4)" "Note: the kernel found no vmm(4), so no VM can run here."
has "more RAM than is free" "Note: only 11794 MB of RAM is free."
answers a "" "" "" "" "" 900000 "" "" ""
run
has "a disk that is too big" "Note: the disk can outgrow the room"

# ---- The rules for pf.conf
fresh
export UNBOUND=on
run -y -n a
has "each LAN is closed to the VMs" \
    "#       to { ixl0:network em1:network }"
has "DNS from unbound" "rdr-to 192.168.10.1 port domain"
hasnt "a LAN in another routing domain" "pair1"
has "unbound's access-control" "access-control: 100.64.0.0/10 allow"
hasnt "this machine forwards" "net.inet.ip.forwarding"
print -r -- "$out" | sed -n '/^#   match/,/^#   pass in quick on tap inet from/s/^#   //p' \
    >"$t/w/rules"
is "the rules" "$(grep -c . "$t/w/rules")" 6
cat "$t/w/rules" >>"$t/w/pf.conf"
run -y -n a
hasnt "pf.conf has the rules" "nat-to"
sed 's/^/# /' "$t/w/rules" >"$t/w/pf.conf"
run -y -n a
has "pf.conf has them as comments" "nat-to"
unset UNBOUND
export FORWARD=0
sed '/^em1/,$d; /^ixl0/,/inet /d' tests/data/ifconfig >"$t/w/ifconfig"
run -y -n a
hasnt "no LAN" "block in"
hasnt "no LAN" "but not your LAN"
has "DNS from resolv.conf" "rdr-to 192.168.10.9 port domain"
has "this machine does not forward" "#   net.inet.ip.forwarding=1"

# ---- make install, over the files of vmbuild 0.1.0 and the link of 0.2.0
d=$t/inst/usr/local
mkdir -p "$d/sbin" "$d/man/man8" "$d/share/fish/vendor_completions.d" \
    "$d/share/examples/vmbuild"
for f in sbin/vmbuild man/man8/vmbuild.8 share/fish/vendor_completions.d/vmbuild.fish \
    share/examples/vmbuild/vmbuild.conf; do
	: >"$d/$f"
done
ln -s vmtool "$d/sbin/vmbuild.link"
mv "$d/sbin/vmbuild.link" "$d/sbin/vmbuild"
out=$(make -s install DESTDIR="$t/inst" 2>&1) || problem "make install: $out"
is "the script" "$(cmp -s vmtool "$d/sbin/vmtool" && echo same)" same
for f in man/man8/vmtool.8 share/fish/vendor_completions.d/vmtool.fish \
    share/examples/vmtool/vmtool.conf; do
	is "make install puts $f" "$([ -f "$d/$f" ] && echo yes)" yes
done
out=$(cd "$d" && find . -name 'vmbuild*')
is "make install removes the files of vmbuild, and its link" "$out" ""

# ---- The real vmctl, vmd and pfctl, where they are
real=no
if [ -x /usr/sbin/vmctl ] && [ -x /usr/sbin/vmd ]; then
	real=yes
	fresh
	run -y -r -b -n web01
	run -y -r -n web02 -f data.img -m 1.5
	# No network: from create, and from change
	run -y -r -n web03 -N none
	cmd change -y -r -N none web02
	# On the LAN: the switch, from create; an entry, from change
	cp tests/data/ifconfig-veb "$t/w/ifconfig"
	run -y -r -n web04 -N lan
	# With the installer of netboot
	mkdir -p "$t/w/tftp/8.0"
	: >"$t/w/tftp/8.0/bsd.rd"
	run -y -r -n web05 -I
	cmd change -y -r -N lan web01
	cp tests/data/ifconfig "$t/w/ifconfig"
	grep -q '^switch "lan"' "$t/w/vm.conf" ||
	    problem "no switch lan for vmd -n to read"
	for f in web01.qcow2 data.img web03.qcow2 web04.qcow2 web05.qcow2; do
		/usr/sbin/vmctl create -s 1G "$t/w/vm/$f" >/dev/null 2>&1 ||
		    problem "vmctl does not create $f"
	done
	chmod 600 "$t/w/vm.conf"
	out=$(/usr/sbin/vmd -n -f "$t/w/vm.conf" 2>&1)
	has "vmd reads the entries" "configuration OK"
	is "vmd reads an entry with the installer of netboot" \
	    "$(grep -c '^	boot device net$' "$t/w/vmtool/web05.conf")" 1
	is "vmd reads entries with no network" \
	    "$(cat "$t/w/vmtool/web02.conf" "$t/w/vmtool/web03.conf" |
	    grep -c interface)" 0
	# pfctl looks up INTERFACE:network, so it needs one of this machine
	first=$(/sbin/ifconfig | sed -n '1s/:.*//p')
	run -y -n x
	print -r -- "$out" | sed -n '/^#   match/,/^#   pass in quick on tap inet from/s/^#   //p' |
	    sed "s/{ ixl0:network em1:network }/{ $first:network }/" \
	    >"$t/w/rules"
	checks=$((checks + 1))
	/sbin/pfctl -n -f "$t/w/rules" ||
	    problem "pfctl does not take the rules"
fi

[ $fail = 0 ] || exit 1
print "test_vmtool: $checks checks passed (the real vmctl, vmd and pfctl: $real)"
