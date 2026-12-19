# Cabweb: a web browser in Cabby.
CABBY ?= cabby
PREFIX ?= /usr/local

# (built again when the sources change, or Cabby does: its libraries are
# built into it)
cabweb: src/*.cby $(shell command -v $(CABBY))
	$(CABBY) -c src/cabweb.cby -o cabweb

check:
	$(CABBY) --check src/cabweb.cby
	$(CABBY) --style src/cabweb.cby

test: cabweb
	tests/run.sh ./cabweb

install: cabweb
	install -Dm755 cabweb $(DESTDIR)$(PREFIX)/bin/cabweb
	install -Dm644 data/cabweb.desktop $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop
	install -Dm644 data/cabweb.settings $(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/cabweb $(DESTDIR)$(PREFIX)/share/applications/cabweb.desktop \
		$(DESTDIR)$(PREFIX)/share/cabby/settings/cabweb.settings

clean:
	rm -f cabweb

.PHONY: check test install uninstall clean
