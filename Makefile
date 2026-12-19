# Cabweb: a web browser in Cabby.
CABBY ?= cabby
PREFIX ?= /usr/local

all: cabweb cabweb-sync

# (built again when the sources change, or Cabby does: its libraries are
# built into it)
cabweb: src/*.cby $(shell command -v $(CABBY))
	$(CABBY) -c src/cabweb.cby -o cabweb

cabweb-sync: src/sync_server.cby $(shell command -v $(CABBY))
	$(CABBY) -c src/sync_server.cby -o cabweb-sync

check:
	$(CABBY) --check src/cabweb.cby
	$(CABBY) --style src/cabweb.cby
	$(CABBY) --check src/sync_server.cby
	$(CABBY) --style src/sync_server.cby

test: cabweb cabweb-sync
	tests/run.sh ./cabweb ./cabweb-sync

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
	rm -f cabweb cabweb-sync

.PHONY: all check test install uninstall clean
