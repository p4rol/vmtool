#!/bin/sh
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
# The README, the manual and the documents in docs/ against the script and
# the rules of docs/writing.md.
set -eu
cd "$(dirname "$0")/.."
man=vmtool.8
docs="README.md docs/*.md"
man_words=2000
fail=0
problem() { printf 'documentation check failed: %s\n' "$*" >&2; fail=1; }

# Sentences of at most 25 words; steps of one sentence of at most 20
long=$(awk -f tests/md_prose.awk README.md |
    awk -v limit=25 -v name=README.md -f tests/sentence_check.awk)
[ -z "$long" ] || problem "$long"
long=$(awk -v steps=1 -f tests/md_prose.awk README.md |
    awk -v limit=20 -v most=1 -v name="README.md step" -f tests/sentence_check.awk)
[ -z "$long" ] || problem "$long"

# The manual as people read it
man_text=$(mandoc -T ascii "$man" | col -bx | tr -s ' \t\n' '   ')
man_prose=$(sed '/^\.Bd -literal/,/^\.Ed/d' "$man" |
    mandoc -T ascii | col -bx | awk -f tests/man_prose.awk)
[ "$(printf '%s\n' "$man_prose" | grep -c .)" -ge 20 ] ||
    problem "too little prose read from $man"
long=$(printf '%s\n' "$man_prose" |
    awk -v limit=25 -v name="$man" -f tests/sentence_check.awk)
[ -z "$long" ] || problem "$long"
words=$(printf '%s\n' "$man_prose" | wc -w | tr -d ' ')
[ "$words" -le "$man_words" ] ||
    problem "$man has $words words of prose, more than $man_words"
grep -qF "at most $man_words words of prose" docs/writing.md ||
    problem "writing.md does not give the manual's limit of $man_words words"

# Every option is in the README's table
options=$(sed -n 's/^[[:space:]]*while getopts \([^ ]*\) opt; do$/\1/p' vmtool |
    tr -d ':' | fold -w 1)
[ "$(printf '%s\n' "$options" | grep -c .)" -ge 5 ] ||
    problem "options not read from vmtool: $options"
for o in $options; do
	grep -qE "^\|.*\`-$o[ \`].*\|" README.md ||
	    problem "-$o is not in the README's table of options"
done

# Every command is in the README's table, the help and the manual
commands=$(sed -n 's/^\([a-z][a-z]*\))	.*/\1/p' vmtool)
[ "$(printf '%s\n' "$commands" | grep -c .)" -ge 2 ] ||
    problem "commands not read from vmtool: $commands"
help=$(ksh ./vmtool -h)
for c in $commands; do
	grep -qE "^\| \`vmtool $c[ \`]" README.md ||
	    problem "vmtool $c is not in the README's table of commands"
	printf '%s\n' "$help" | grep -qE "^  vmtool $c " ||
	    problem "vmtool $c is not in the help"
	printf '%s\n' "$man_text" | grep -qF "vmtool $c" ||
	    problem "vmtool $c is not in the manual"
done

# Named files exist, and links resolve
for name in $(grep -ohE '`[A-Za-z0-9_./-]+\.(sh|awk|md|fish)`' $docs |
    tr -d '`' | sort -u); do
	[ -e "$name" ] || [ -e "tests/$name" ] || [ -e "docs/$name" ] ||
	    problem "$name is named but does not exist"
done
for file in $docs; do
	for link in $(grep -oE '\]\([^)#]+' "$file" | sed 's/^](//' |
	    grep -v '^https\{0,1\}:' || true); do
		[ -e "$(dirname "$file")/$link" ] ||
		    problem "$file links to $link"
	done
done

# What the script can say: its text without comment lines
script=$(sed '/^[[:space:]]*#/d' vmtool)

# UK spelling
american='rganiz|ecogniz|ynchroniz|ehavior|olor|nalyzer|nitializ|ormaliz'
if { cat README.md vmtool.fish vmtool.conf
    printf '%s\n' "$script" "$man_text"; } |
    grep -oE "[^ ]*($american)[^ ]*" >&2; then
	problem "an American spelling"
fi

# Retired words
retired=$(awk '/^## Retired words/ { on = 1; next } /^## / { on = 0 }
    on && /^\| `/ { sub(/^\| `/, ""); sub(/`.*/, ""); print }' docs/writing.md)
[ "$(printf '%s\n' "$retired" | grep -c .)" -ge 2 ] ||
    problem "retired words not read from writing.md: $retired"
printf '%s\n' "$retired" >"${tmp:=$(mktemp /tmp/vmtool-docs.XXXXXXXXXX)}"
trap 'rm -f "$tmp"' EXIT
found=$({ cat README.md vmtool.conf
    grep -oE -e "-d '[^']*'" vmtool.fish
    printf '%s\n' "$script" "$man_text"; } | grep -oiF -f "$tmp" || true)
[ -z "$found" ] || problem "retired words (docs/writing.md): $found"

# One version and one date
version=$(sed -n 's/^VERSION=//p' vmtool)
latest=$(sed -n 's/^## //p' CHANGELOG.md | head -n 1)
case $latest in
"$version ("????-??-??")") ;;
*) problem "vmtool is $version, but the CHANGELOG starts with $latest" ;;
esac

[ "$fail" = 0 ] || exit 1
echo "documentation checks passed: version $version, the manual's $words words, options, commands, files, links, spelling, retired words"
