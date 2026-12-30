# Cabweb: a web browser in Cabby.
CABBY ?= cabby
PREFIX ?= /usr/local
# its windows: gtk's (pages drawn by WebKitGTK), or gui's (pages drawn by
# WPE WebKit 2.52 or later, and shown by Cabby's own gui: Arch has it,
# Debian 13 not yet; a Mac's own WebKit). `make WINDOWS=gui`. `make apk`: an Android app, gui's
# windows with the phone's own WebView
# On a Mac it's gui's, its pages the Mac's own WebKit (Safari's engine).
ifeq ($(shell uname -s),Darwin)
WINDOWS ?= gui
else
WINDOWS ?= gtk
endif

ifeq ($(WINDOWS),gui)
# (the same sources, with use gui for use gtk)
SRC := build/gui
SOURCES := $(patsubst src/%,build/gui/%,$(wildcard src/*.cby))
else ifeq ($(WINDOWS),gtk)
SRC := src
SOURCES := $(wildcard src/*.cby)
else
$(error WINDOWS is gtk or gui, not $(WINDOWS))
endif

all: cabweb cabweb-sync

# (built again when the sources change, or Cabby does: its libraries are
# built into it; or when it's to be the other kind of window)
cabweb: $(SOURCES) build/windows-$(WINDOWS) $(shell command -v $(CABBY))
	$(CABBY) -c $(SRC)/cabweb.cby -o cabweb

build/windows-$(WINDOWS):
	mkdir -p build
	rm -f build/windows-*
	touch $@

build/gui/%.cby: src/%.cby
	mkdir -p build/gui
	sed 's/^use gtk$$/use gui/; s/^use gtklook$$/use look/; s/gtk\./gui./g' $< > $@

# Cabweb as an Android app (gui's windows, its pages the phone's own
# WebView): cabweb.apk (Cabby's android/README.md says what that needs)
GUI_SOURCES := $(patsubst src/%,build/gui/%,$(wildcard src/*.cby))
# (its icon on the phone: the picture beside the program, with its name)
build/gui/cabweb.png: data/cabweb-192.png
	mkdir -p build/gui
	cp $< $@

apk: $(GUI_SOURCES) build/gui/cabweb.png
	$(CABBY) -c build/gui/cabweb.cby --android --app-name Cabweb --app-id org.cabby.cabweb --app-browser -o cabweb.apk

cabweb-sync: src/sync_server.cby $(shell command -v $(CABBY))
	$(CABBY) -c src/sync_server.cby -o cabweb-sync

check: $(SOURCES)
	$(CABBY) --check $(SRC)/cabweb.cby
	$(CABBY) --style $(SRC)/cabweb.cby
	$(CABBY) --check src/sync_server.cby
	$(CABBY) --style src/sync_server.cby

# (on a Mac, its own smoke test: the rest drive a Linux virtual display,
# xvfb and xdotool, which a Mac hasn't)
test: cabweb cabweb-sync
ifeq ($(shell uname -s),Darwin)
	tests/mac_smoke.sh ./cabweb
else
	CABWEB_WINDOWS=$(WINDOWS) tests/run.sh ./cabweb ./cabweb-sync
endif

# Cabweb as a Mac app (Cabweb.app: its icon in Launchpad, the Dock and
# Spotlight), made from the program, data/Info.plist and data/cabweb.png
# (made into the Mac's .icns with sips and iconutil, which every Mac has).
# make install puts it in /Applications (APPLICATIONS=~/Applications for
# your own alone)
APPLICATIONS ?= /Applications
Cabweb.app: cabweb data/Info.plist data/cabweb.png
	rm -rf Cabweb.app build/cabweb.iconset
	mkdir -p Cabweb.app/Contents/MacOS Cabweb.app/Contents/Resources build/cabweb.iconset
	cp cabweb Cabweb.app/Contents/MacOS/cabweb
	cp data/Info.plist Cabweb.app/Contents/Info.plist
	for n in 16 32 128 256 512; do \
		sips -z $$n $$n data/cabweb.png --out build/cabweb.iconset/icon_$${n}x$${n}.png > /dev/null; \
		sips -z $$((n * 2)) $$((n * 2)) data/cabweb.png --out build/cabweb.iconset/icon_$${n}x$${n}@2x.png > /dev/null; \
	done
	iconutil -c icns build/cabweb.iconset -o Cabweb.app/Contents/Resources/cabweb.icns
	printf 'APPL????' > Cabweb.app/Contents/PkgInfo
	codesign --force --sign - Cabweb.app 2> /dev/null || true

# (a Mac's install has no -D: the folders made first; and no menu entry or
# systemd there, but the app)
install: cabweb cabweb-sync
	mkdir -p $(DESTDIR)$(PREFIX)/bin $(DESTDIR)$(PREFIX)/share/cabby/settings
	install -m755 cabweb $(DESTDIR)$(PREFIX)/bin/cabweb
	install -m755 cabweb-sync $(DESTDIR)$(PREFIX)/bin/cabweb-sync
	install -m644 data/cabweb.settings $(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings
ifeq ($(shell uname -s),Darwin)
	$(MAKE) Cabweb.app
	mkdir -p $(DESTDIR)$(APPLICATIONS)
	rm -rf $(DESTDIR)$(APPLICATIONS)/Cabweb.app
	cp -R Cabweb.app $(DESTDIR)$(APPLICATIONS)/Cabweb.app
	@echo "Cabweb is in $(APPLICATIONS): open it from Launchpad or Spotlight (and keep it in the Dock)"
else
	install -Dm644 data/cabweb.desktop $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop
	sed 's|/usr/local/bin|$(PREFIX)/bin|' data/cabweb-sync.service > cabweb-sync.service.made
	install -Dm644 cabweb-sync.service.made $(DESTDIR)$(PREFIX)/lib/systemd/user/cabweb-sync.service
	rm -f cabweb-sync.service.made
endif

# on a server: cabweb-sync as the system's own service, run as a user of
# its own (made now by systemd-sysusers), whoever's logged in
install-server: cabweb-sync
	install -Dm755 cabweb-sync $(DESTDIR)$(PREFIX)/bin/cabweb-sync
	sed 's|/usr/local/bin|$(PREFIX)/bin|' data/cabweb-sync-system.service > cabweb-sync-system.service.made
	install -Dm644 cabweb-sync-system.service.made $(DESTDIR)$(PREFIX)/lib/systemd/system/cabweb-sync.service
	rm -f cabweb-sync-system.service.made
	install -Dm644 data/cabweb-sync.sysusers $(DESTDIR)$(PREFIX)/lib/sysusers.d/cabweb-sync.conf
	@if [ -z "$(DESTDIR)" ]; then systemd-sysusers $(PREFIX)/lib/sysusers.d/cabweb-sync.conf && systemctl daemon-reload && \
		echo "Now: sudo systemctl enable --now cabweb-sync" && \
		echo "and: sudo -u cabweb-sync $(PREFIX)/bin/cabweb-sync new-account --folder /var/lib/cabweb-sync"; fi

uninstall:
	rm -rf $(DESTDIR)$(APPLICATIONS)/Cabweb.app
	rm -f $(DESTDIR)$(PREFIX)/bin/cabweb $(DESTDIR)$(PREFIX)/bin/cabweb-sync $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop \
		$(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings $(DESTDIR)$(PREFIX)/lib/systemd/user/cabweb-sync.service \
		$(DESTDIR)$(PREFIX)/lib/systemd/system/cabweb-sync.service $(DESTDIR)$(PREFIX)/lib/sysusers.d/cabweb-sync.conf

clean:
	rm -rf cabweb cabweb-sync build Cabweb.app

.PHONY: all apk check test install install-server uninstall clean

# A newer Cabby: the programs built again with it. Each carries Cabby's
# runtime inside it, so a fix in Cabby (a library's, the gui's) reaches a
# program only when it's built again, not when only Cabby is.
CABBY_BUILT := $(firstword $(shell command -v $(CABBY) 2>/dev/null))
cabweb apk cabweb-sync: $(CABBY_BUILT)
