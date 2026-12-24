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
# vmtool: works with BSD make and GNU make. There is nothing to compile.

PREFIX?=	/usr/local
SBINDIR?=	$(PREFIX)/sbin
MANDIR?=	$(PREFIX)/man
FISHDIR?=	$(PREFIX)/share/fish/vendor_completions.d
EXAMPLEDIR?=	$(PREFIX)/share/examples/vmtool

all:
	@echo "Nothing to compile: make test, then doas make install"

test:
	ksh -n vmtool
	ksh tests/test_vmtool.sh
	ksh tests/test_fish.sh
	sh tests/test_docs.sh
	sh tests/test_style.sh
	sh tests/test_licence.sh .

lint-man:
	mandoc -Tlint -Wstyle vmtool.8

install:
	install -d $(DESTDIR)$(SBINDIR) $(DESTDIR)$(MANDIR)/man8 \
	    $(DESTDIR)$(FISHDIR) $(DESTDIR)$(EXAMPLEDIR)
	install -m 555 vmtool $(DESTDIR)$(SBINDIR)/vmtool
	install -m 444 vmtool.8 $(DESTDIR)$(MANDIR)/man8/vmtool.8
	install -m 444 vmtool.fish $(DESTDIR)$(FISHDIR)/vmtool.fish
	install -m 444 vmtool.conf $(DESTDIR)$(EXAMPLEDIR)/vmtool.conf
	# vmbuild was the name until 0.2.0: its files, and the link of 0.2.0
	rm -f $(DESTDIR)$(SBINDIR)/vmbuild $(DESTDIR)$(MANDIR)/man8/vmbuild.8 \
	    $(DESTDIR)$(FISHDIR)/vmbuild.fish \
	    $(DESTDIR)$(PREFIX)/share/examples/vmbuild/vmbuild.conf
	rmdir $(DESTDIR)$(PREFIX)/share/examples/vmbuild 2>/dev/null || true

.PHONY: all test lint-man install
