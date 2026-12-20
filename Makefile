# Cabweb: a web browser in Cabby.
CABBY ?= cabby
PREFIX ?= /usr/local
# its windows: gtk's (pages drawn by WebKitGTK), or gui's (pages drawn by
# WPE WebKit 2.52 or later, and shown by Cabby's own gui: Arch has it,
# Debian 13 not yet). `make WINDOWS=gui`
WINDOWS ?= gtk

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
	sed 's/^use gtk$$/use gui/; s/gtk\./gui./g' $< > $@

cabweb-sync: src/sync_server.cby $(shell command -v $(CABBY))
	$(CABBY) -c src/sync_server.cby -o cabweb-sync

check: $(SOURCES)
	$(CABBY) --check $(SRC)/cabweb.cby
	$(CABBY) --style $(SRC)/cabweb.cby
	$(CABBY) --check src/sync_server.cby
	$(CABBY) --style src/sync_server.cby

test: cabweb cabweb-sync
	CABWEB_WINDOWS=$(WINDOWS) tests/run.sh ./cabweb ./cabweb-sync

install: cabweb cabweb-sync
	install -Dm755 cabweb $(DESTDIR)$(PREFIX)/bin/cabweb
	install -Dm755 cabweb-sync $(DESTDIR)$(PREFIX)/bin/cabweb-sync
	install -Dm644 data/cabweb.desktop $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop
	install -Dm644 data/cabweb.settings $(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings
	sed 's|/usr/local/bin|$(PREFIX)/bin|' data/cabweb-sync.service > cabweb-sync.service.made
	install -Dm644 cabweb-sync.service.made $(DESTDIR)$(PREFIX)/lib/systemd/user/cabweb-sync.service
	rm -f cabweb-sync.service.made

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/cabweb $(DESTDIR)$(PREFIX)/bin/cabweb-sync $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop \
		$(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings $(DESTDIR)$(PREFIX)/lib/systemd/user/cabweb-sync.service

clean:
	rm -rf cabweb cabweb-sync build

.PHONY: all check test install uninstall clean
