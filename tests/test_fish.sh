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
# The options of vmtool against vmtool.fish, the help and the manual: each
# letter of its getopts string is in all three, and no other. Where fish is
# installed, fish reads the file and completes some command lines.
set -u
cd "$(dirname "$0")/.." || exit 1
file=vmtool.fish
fail=0
lines=0
problem() { print -ru2 -- "test_fish: $*"; fail=1; }
export LC_ALL=C

# The letters of all the commands, and those of create
optstring=$(sed -n 's/^[[:space:]]*while getopts \([^ ]*\) opt; do$/\1/p' vmtool |
    tr -d '\n')
create=$(sed -n '/^create() {/,/^}/s/^[[:space:]]*while getopts \([^ ]*\) opt; do$/\1/p' vmtool)
letters() { tr -d ':' | fold -w 1 | sort -u | tr -d '\n'; }
want=$(print -nr -- "$optstring" | letters)
[ ${#want} -ge 5 ] || problem "no getopts string read from vmtool"

have=$(sed -n 's/^complete -c vmtool .*-s \(.\) .*/\1/p' $file | sort -u | tr -d '\n')
[ "$want" = "$have" ] ||
    problem "the options are \"$want\", but $file completes \"$have\""
have=$(ksh ./vmtool -h | sed -n 's/^  -\(.\) .*/\1/p' | sort -u | tr -d '\n')
[ "$want" = "$have" ] ||
    problem "the options are \"$want\", but -h shows \"$have\""
have=$(sed -n 's/^\.It Fl \(.\).*/\1/p' vmtool.8 | sort -u | tr -d '\n')
[ "$want" = "$have" ] ||
    problem "the options are \"$want\", but vmtool.8 has \"$have\""

# An option takes a value in the script if it does so in fish
for o in $(print -nr -- "$want" | fold -w 1); do
	value=no fish=no
	case $optstring in *$o:*) value=yes ;; esac
	grep -q "^complete -c vmtool .*-s $o -x " $file && fish=yes
	[ $value = $fish ] ||
	    problem "-$o takes a value: $value in vmtool, $fish in $file"
done

if ! command -v fish >/dev/null 2>&1; then
	[ $fail = 0 ] || exit 1
	print "test_fish: no fish, so only the tables were checked: ${#want} options"
	exit 0
fi

fish --no-execute $file || problem "fish cannot read $file"
if command -v fish_indent >/dev/null 2>&1; then
	fish_indent --check $file ||
	    problem "$file is not laid out as fish_indent lays it out"
fi

tmp=$(mktemp -d /tmp/vmtool-fish.XXXXXXXXXX) || exit 1
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/none" "$tmp/work" "$tmp/work/iso" "$tmp/bin"
# vmtool list, as it is on a machine with two VMs
cat >"$tmp/bin/vmtool" <<'EOF'
#!/bin/sh
[ "$1" = list ] || exit 1
echo "NAME   STATE     CORES  RAM     DISK    USED     BOOT  ADDRESS"
echo "web01  running   1      1 GB    20 GB   2 GB     no    100.64.1.3"
echo "db01   stopped   1      1 GB    20 GB   2 GB     no    -"
EOF
chmod +x "$tmp/bin/vmtool"
: >"$tmp/work/install80.iso"
: >"$tmp/work/notes.txt"
: >"$tmp/work/id.pub"
: >"$tmp/work/iso/install79.iso"

# fish sources the file: fish 4.2 does not autoload completions for
# complete -C in fish -c. fish_complete_path is an empty folder, so that no
# installed copy is loaded beside it.
expect() {
	lines=$((lines + 1))
	got=$(cd "$tmp/work" && XDG_CONFIG_HOME=$tmp/c XDG_DATA_HOME=$tmp/d \
	    PATH="$tmp/bin:$top/tests/bin:$PATH" fish --no-config -c \
	    'set fish_complete_path $argv[1]; source $argv[3]; complete -C $argv[2]' \
	    "$tmp/none" "$1" "$top/$file" 2>"$tmp/err" |
	    cut -f 1 | sort | tr '\n' ' ')
	got=${got% }
	[ ! -s "$tmp/err" ] ||
	    problem "\"$1\": fish wrote errors: $(cat "$tmp/err")"
	[ "$got" = "$2" ] || problem "\"$1\" gives \"$got\", not \"$2\""
}
top=$PWD

expect "vmtool " "adopt change console create list remove start stop"
expect "vmtool -" "-V -h"
expect "vmtool cr" "create"
expect "vmtool create -" "$(print -nr -- "$create" | tr -d ':' | fold -w 1 |
    sed 's/^/-/' | sort | tr '\n' ' ' | sed 's/ $//')"
expect "vmtool remove -" "-T -V -h -k -r -y"
expect "vmtool change -" "-B -I -N -T -V -b -h -i -m -p -r -y"
expect "vmtool change -I " "none"
expect "vmtool change " "db01 web01"
expect "vmtool change -i " "install80.iso iso/"
expect "vmtool adopt -" "-V -h -r -y"
expect "vmtool remove " "db01 web01"
expect "vmtool adopt " "db01 web01"
expect "vmtool start -" "-I -V -c -h"
expect "vmtool stop -" "-V -f -h"
expect "vmtool console -" "-V -h"
expect "vmtool start " "db01 web01"
expect "vmtool console " "db01 web01"
expect "vmtool st" "start stop"
expect "vmtool create " ""
expect "vmtool list " ""
expect "vmtool create -d " "iso/"
expect "vmtool create -i " "install80.iso iso/"
expect "vmtool create -i iso/" "iso/install79.iso"
expect "vmtool create -yi " "install80.iso iso/"
expect "vmtool create -p " "1 2 3 4"
expect "vmtool create -N " "lan none private"
expect "vmtool create -a " "auto"
expect "vmtool create -P " "none"
expect "vmtool create -k " "id.pub iso/"
expect "vmtool create -n " ""

[ $fail = 0 ] || exit 1
print "test_fish: ${#want} options, $lines command lines completed as expected"
