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
# Make the screenshots in the README: run the vmtool of this directory in a
# tmux(1) pane on a made-up machine and draw what the pane shows as SVG.
# The machine is the one of tests/test_vmtool.sh: its files are in a new
# temporary folder (the VMTOOL_ variables), and the programs of tests/bin
# stand in for vmctl, doas, ifconfig, sysctl and the others, with a df that
# gives the disk folder 108 GB free. So vmd and the files of this machine
# are never asked or changed. The pictures show the folder's paths as the
# ones of a real machine: /home/iso, /home/vm and /etc/dhcpd.conf. Run it
# from the top directory, on OpenBSD:
#
#   ksh docs/images/screenshots.sh
set -eu
top=$(pwd)
[ -f "$top/vmtool" ] && [ -d "$top/tests/bin" ] ||
    { echo "run it from the top directory" >&2; exit 1; }
out=$top/docs/images
d=$(mktemp -d /tmp/vmtool-shots.XXXXXXXXXX)
sock=vmtool-shots-$$
trap 'tmux -L "$sock" kill-server 2>/dev/null || true; rm -rf "$d"' EXIT

# The made-up machine: 4 cores, 32 GB, its LAN on veb0 and vport0
mkdir -p "$d/iso" "$d/vm" "$d/home" "$d/vmtool" "$d/bin"
cat >"$d/bin/df" <<'END'
#!/bin/sh
echo "Filesystem  1024-blocks      Used     Avail Capacity  Mounted on"
echo "/dev/sd0k     206000000  92751872 113246208    45%    /home"
END
chmod +x "$d/bin/df"
: >"$d/iso/install80.iso"
: >"$d/vmm-bios"
: >"$d/log"
print "vmm0 at mainbus0: VMX/EPT" >"$d/dmesg"
print "nameserver 192.168.10.1" >"$d/resolv.conf"
print "block all" >"$d/pf.conf"
print "VT_ISO_DIR=$d/iso\nVT_DISK_DIR=$d/vm" >"$d/vmtool.conf"
cp tests/data/login.conf "$d/login.conf"
cp tests/data/ifconfig-veb "$d/ifconfig"
print "# /etc/vm.conf" >"$d/vm.conf"
print "subnet 192.168.10.0 netmask 255.255.255.0 {\n}" >"$d/dhcpd.conf"

export LC_ALL=C TZ=UTC HOME=$d/home STUB=$d VMD=enabled
export PATH=$top:$d/bin:$top/tests/bin:/bin:/sbin:/usr/bin:/usr/sbin
export VMTOOL_CONF=$d/vmtool.conf VMTOOL_VM_CONF=$d/vm.conf
export VMTOOL_PF_CONF=$d/pf.conf VMTOOL_RESOLV_CONF=$d/resolv.conf
export VMTOOL_LOGIN_CONF=$d/login.conf VMTOOL_FIRMWARE=$d/vmm-bios
export VMTOOL_DMESG=$d/dmesg VMTOOL_DIR=$d/vmtool
export VMTOOL_DHCPD_CONF=$d/dhcpd.conf VMTOOL_NETBOOT=$d/tftp

# Three VMs, made by vmtool itself. -T: the tools are not on this machine.
made() {
	ksh "$top/vmtool" create -y -r -T "$@" </dev/null >"$d/made.log" 2>&1 ||
	    { cat "$d/made.log" >&2; exit 1; }
}
print "   ID   PID VCPUS  MAXMEM  CURMEM     TTY        OWNER    STATE NAME" \
    >"$d/status"
made -n dns01 -p 2 -m 2 -b
made -n db01 -m 4 -s 40
made -n web02 -N lan -a 192.168.10.30

# Their disks: a qcow2 header with the size at byte 24, and 3 GB written
qcow2() {
	{ printf 'QFI\373'; dd if=/dev/zero bs=20 count=1 2>/dev/null
	  printf "\\000\\000\\000\\$2\\000\\000\\000\\000"; } >"$d/vm/$1.qcow2"
	print "$1" >>"$d/written"
}
qcow2 dns01 005
qcow2 db01 012
qcow2 web02 005

# web02's fixed address, as dhcptool add would give it
mac=$(sed -n 's/^[[:space:]]*lladdr //p' "$d/vmtool/web02.conf")
print "subnet 192.168.10.0 netmask 255.255.255.0 {
	host web02 { hardware ethernet $mac; fixed-address 192.168.10.30; }
}" >"$d/dhcpd.conf"

cat >>"$d/status" <<'EOF'
    1 41213     2    2.0G    1.1G   ttyp0         root  running dns01
    2     -     1    4.0G       -       -         root  stopped db01
    3 52906     1    1.0G    412M   ttyp2         root  running web02
EOF

T() { tmux -L "$sock" -f /dev/null "$@"; }
T new-session -d -x 80 -y 60 -c "$d/home" "env PS1='\$ ' /bin/sh"
T set-option -g status off
sleep 1

# Type a line and press Enter; an empty line is Enter alone.
type() {
	[ -z "$1" ] || T send-keys -l "$1"
	T send-keys Enter
	sleep "${2:-1}"
}

# The pane as SVG, without the last prompt and the blank lines after it.
svg() {
	T capture-pane -p -J | sed "s|$d/iso|/home/iso|g; s|$d/vm|/home/vm|g;
	    s|$d/dhcpd.conf|/etc/dhcpd.conf|g" | awk -v title="$1" '
	function esc(s) {
		gsub(/&/, "\\&amp;", s)
		gsub(/</, "\\&lt;", s)
		gsub(/>/, "\\&gt;", s)
		gsub(/ /, "\\&#160;", s)	# spaces that no renderer joins
		return s
	}
	function expand(s,	r, i, c) {
		r = ""
		for (i = 1; i <= length(s); i++) {
			c = substr(s, i, 1)
			if (c == "\t")
				do r = r " "; while (length(r) % 8)
			else
				r = r c
		}
		return r
	}
	{ line[NR] = expand($0); if ($0 != "" && $0 != "$ ") n = NR }
	END {
		cols = 0
		for (i = 1; i <= n; i++)
			if (length(line[i]) > cols)
				cols = length(line[i])
		cw = 8.45; lh = 19; pad = 20; bar = 34
		w = int(2 * pad + cols * cw + 0.5)
		h = bar + 18 + (n - 1) * lh + pad
		printf "<svg xmlns=\"http://www.w3.org/2000/svg\" " \
		    "width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\" " \
		    "role=\"img\">\n", w, h, w, h
		printf "<title>%s</title>\n", esc(title)
		printf "<rect width=\"%d\" height=\"%d\" rx=\"8\" " \
		    "fill=\"#1f2328\"/>\n", w, h
		printf "<circle cx=\"20\" cy=\"17\" r=\"6\" fill=\"#ff5f56\"/>\n"
		printf "<circle cx=\"40\" cy=\"17\" r=\"6\" fill=\"#ffbd2e\"/>\n"
		printf "<circle cx=\"60\" cy=\"17\" r=\"6\" fill=\"#27c93f\"/>\n"
		printf "<g font-family=\"ui-monospace, SFMono-Regular, Menlo, " \
		    "Consolas, &quot;Liberation Mono&quot;, monospace\" " \
		    "font-size=\"14\" fill=\"#e6edf3\">\n"
		for (i = 1; i <= n; i++) {
			y = bar + 18 + (i - 1) * lh
			s = line[i]
			if (s ~ /^\$ /)
				printf "<text x=\"%d\" y=\"%d\"><tspan " \
				    "fill=\"#7ee787\">$</tspan><tspan " \
				    "font-weight=\"bold\">%s</tspan></text>\n",
				    pad, y, esc(substr(s, 2))
			else if (s != "")
				printf "<text x=\"%d\" y=\"%d\">%s</text>\n",
				    pad, y, esc(s)
		}
		printf "</g>\n</svg>\n"
	}'
}

type clear
type vmtool
svg "vmtool alone lists the VMs and gives the next commands" \
    >"$out/home.svg"

type clear
type 'vmtool create'
for a in web01 "" 2 2 "" "" "" "" ""; do
	type "$a"
done
svg "vmtool create asks what the new VM needs, then shows a review" \
    >"$out/create.svg"
T send-keys C-c
sleep 1

echo "wrote $out/home.svg and $out/create.svg"
