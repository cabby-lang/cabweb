#!/usr/bin/env bash
# Cabweb's tests: Cabweb in a virtual display, its pages served by a small
# web server on this computer, driven by a script (CABBY_GUI_SCRIPT: keys,
# shortcuts, presses on the bar), and what it keeps (its places.db) read
# afterwards.
#
# Usage: tests/run.sh ./cabweb [./cabweb-sync]
set -u
# (what the tests need, said once at the start, not as each test fails
# without it: a small Debian, made with debootstrap, has none of these)
missing=""
command -v xvfb-run > /dev/null || missing="$missing xvfb-run (xvfb on Debian, xorg-server-xvfb on Arch)"
command -v xauth > /dev/null || missing="$missing, xauth (xauth on Debian, xorg-xauth on Arch)"
command -v python3 > /dev/null || missing="$missing, python3"
if [ -n "$missing" ]; then
	echo "tests: needs${missing#,}"
	exit 1
fi
CABWEB=$(realpath "${1:-./cabweb}")
SYNCER=$(realpath "${2:-./cabweb-sync}" 2>/dev/null || true)
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
PORT=$((20000 + RANDOM % 20000))
python3 -m http.server "$PORT" --bind 127.0.0.1 -d "$HERE/site" > /dev/null 2>&1 &
SERVER=$!
trap 'kill $SERVER 2>/dev/null; rm -rf "$TMP"' EXIT
for i in $(seq 50); do
	python3 -c "import socket; socket.create_connection(('127.0.0.1', $PORT))" 2> /dev/null && break
	sleep 0.1
done
SITE=http://localhost:$PORT
# (WebKit's sandbox for each page, bubblewrap, can't be made inside a
# container, as CI's are: the tests' pages are their own, so it's off)
HOMEDIR=$TMP/home
mkdir -p "$HOMEDIR"
pass=0; fail=0
# (gtk windows, or gui's with `make WINDOWS=gui test`: drawn off screen
# under a script, so xdotool can't click in them, and what needs it is
# skipped)
WINDOWS=${CABWEB_WINDOWS:-gtk}
CLICKS=0
if command -v xdotool > /dev/null && [[ $WINDOWS == gtk ]]; then
	CLICKS=1
fi
# (WPE's pages drawn by the processor: there's no graphics card)
gui_env=()
if [[ $WINDOWS == gui ]]; then
	gui_env=(LIBGL_ALWAYS_SOFTWARE=1 WEBKIT_SKIA_ENABLE_CPU_RENDERING=1)
fi

# a keyring of its own for each run (gnome-keyring, unlocked, in a D-Bus
# session of its own, kept in the tests' home so each run finds the last
# one's): where Cabweb keeps its vault's key
HAVE_KEYRING=0
if command -v gnome-keyring-daemon > /dev/null && command -v dbus-run-session > /dev/null; then
	# (only if it starts here: in some containers, Arch's for one, it can't
	# drop the capabilities it means to, and stops)
	if echo -n test | HOME="$TMP" dbus-run-session -- gnome-keyring-daemon --unlock --components=secrets > /dev/null 2>&1; then
		HAVE_KEYRING=1
	fi
fi

# DejaVu alone, as CI has: the pages laid out the same on any computer
# (with more fonts, the Sync page's words wrapped differently, and the
# clicks at its places missed: Thomas's Debian)
cat > "$TMP/fonts.conf" <<FONTS
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
	<dir>/usr/share/fonts/truetype/dejavu</dir>
	<dir>/usr/share/fonts/TTF</dir>
	<dir>/usr/share/fonts/dejavu</dir>
	<cachedir>$TMP/fontcache</cachedir>
	<alias><family>sans-serif</family><prefer><family>DejaVu Sans</family></prefer></alias>
	<alias><family>serif</family><prefer><family>DejaVu Serif</family></prefer></alias>
	<alias><family>monospace</family><prefer><family>DejaVu Sans Mono</family></prefer></alias>
</fontconfig>
FONTS

# a command run in the keyring of the home the tests are using now
# (HOMEDIR: each home its own computer, as far as Cabweb knows)
in_keyring() {
	if [[ $HAVE_KEYRING == 1 ]]; then
		env HOME="$HOMEDIR" dbus-run-session -- sh -c 'echo -n test | gnome-keyring-daemon --unlock --components=secrets > /dev/null; exec "$@"' sh "$@"
	else
		"$@"
	fi
}

# cabweb run with a script: run NAME SCRIPT [ARGUMENTS...]. With XDO set,
# its xdotool commands run after XDO_WAIT seconds (3): a person's clicks
# and typing ("xdotool mousemove 400 442 click 1; xdotool type hello"),
# which a page takes as theirs, as it doesn't a script's (WebKit lets a
# click open a pop-up)
XDO=""
XDO_WAIT=3
run() {
	local name=$1 script=$2
	shift 2
	# (each run starts with no tabs from the last, unless KEEP_TABS=1)
	[[ -n "${KEEP_TABS:-}" ]] || find "$HOMEDIR" -path '*cabweb*' -name tabs -type f -delete 2>/dev/null
	local clicker=()
	if [[ -n "$XDO" ]]; then
		clicker=(sh -c 'w=$1; x=$2; shift 2; "$@" & sleep "$w"; eval "$x"; wait' sh "$XDO_WAIT" "$XDO")
	fi
	# (on the virtual display alone: run from a desktop, WAYLAND_DISPLAY
	# would put the window on the real screen, where the clicks aren't)
	in_keyring timeout 120 xvfb-run -a -s "-screen 0 1400x900x24" "${clicker[@]}" env -u WAYLAND_DISPLAY GDK_BACKEND=x11 FONTCONFIG_FILE="$TMP/fonts.conf" \
		HOME="$HOMEDIR" XDG_DATA_HOME="$HOMEDIR/.local/share" \
		XDG_CONFIG_HOME="$HOMEDIR/.config" XDG_CACHE_HOME="$HOMEDIR/.cache" GSK_RENDERER=cairo GDK_DISABLE=gl \
		GDK_DEBUG=gl-disable GTK_A11Y=none NO_AT_BRIDGE=1 WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 \
		"${gui_env[@]}" CABBY_GUI_SCRIPT="$script; close" "$CABWEB" "$@" \
		> "$TMP/$name.out" 2>&1
}

# what's in places.db: sql "SELECT ..."
sql() {
	python3 -c "import sqlite3, sys; db = sqlite3.connect(sys.argv[1]); print('|'.join(str(v) for r in db.execute(sys.argv[2]) for v in r)); db.commit()" \
		"$HOMEDIR/.local/share/cabweb/places.db" "$1"
}

check() {
	local name=$1 want=$2 got=$3
	if [[ "$got" == "$want" ]]; then
		pass=$((pass+1))
	else
		fail=$((fail+1))
		echo "FAIL $name: wanted '$want', got '$got'"
		grep -vE 'libEGL|DRI3|session bus|a11y|dbus|gl-disable|GDK_DEBUG|^\*\* |^$' "$TMP"/*.out 2>/dev/null | head -5 | sed 's/^/  | /'
	fi
}

# a page, bookmarked (Ctrl+D): it's in the history with its title, and a bookmark
run first "wait 3000; shortcut ctrl+d; wait 300" "$SITE/demo.html"
check "history" "$SITE/demo.html|Ownership and borrowing · Cabby|1" "$(sql 'SELECT address, title, visits FROM history')"
check "bookmark" "Ownership and borrowing · Cabby|$SITE/demo.html" "$(sql 'SELECT title, address FROM bookmarks')"

# a new tab (Ctrl+T), part of the address typed, the suggestion chosen
# (Down, Enter): the page again; then a link that wants its own tab
run suggestion "wait 2000; shortcut ctrl+t; wait 500; key d; key e; key m; key o; wait 300; key down; key enter; wait 2500"
check "visited again" "2" "$(sql "SELECT visits FROM history WHERE address = '$SITE/demo.html'")"

# the tabs, kept for next time: two open (the second shown), Cabweb
# closed; started again with no address, both back, the second shown and
# loaded, the first not loaded till it's looked at
run tabs-kept "wait 2000; shortcut ctrl+t; wait 500; key d; key e; key m; key o; wait 300; key down; key enter; wait 3500" "$SITE/welcome.html"
TABS=$(find "$HOMEDIR" -path '*cabweb*' -name tabs -type f | head -1)
check "tabs kept" "shown 1|$SITE/welcome.html|$SITE/demo.html" "$( [[ -n "$TABS" ]] && awk -F'\t' 'NR==1{print $1" "$2; next}{print $1}' "$TABS" | paste -sd'|')"
WELCOME_BEFORE=$(sql "SELECT visits FROM history WHERE address = '$SITE/welcome.html'")
DEMO_BEFORE=$(sql "SELECT visits FROM history WHERE address = '$SITE/demo.html'")
KEEP_TABS=1 run tabs-back "wait 3000"
check "tabs back: the shown one loaded" "$((DEMO_BEFORE + 1))" "$(sql "SELECT visits FROM history WHERE address = '$SITE/demo.html'")"
check "tabs back: the other not loaded yet" "$WELCOME_BEFORE" "$(sql "SELECT visits FROM history WHERE address = '$SITE/welcome.html'")"

# a second window, while the first is open: a new tab (the address it's
# opened with), not last time's tabs again; and its tabs not written over
# the first's (else the next start has the second's)
KEEP_TABS=1 run tabs-first "wait 9000" &
FIRST=$!
sleep 4
KEEP_TABS=1 run tabs-second "wait 2500" "$SITE/welcome.html"
wait "$FIRST"
check "a second window: the first's tabs still kept" "shown 1|$SITE/welcome.html|$SITE/demo.html" "$( [[ -n "$TABS" ]] && awk -F'\t' 'NR==1{print $1" "$2; next}{print $1}' "$TABS" | paste -sd'|')"

# typed words are a search; an address without https:// is one
run typed "wait 1500; key t; key w; key o; key .; key h; key t; key m; key l; key enter; wait 1500" "$SITE/demo.html"
check "typed not an address" "0" "$(sql "SELECT count(*) FROM history WHERE address LIKE '%two.html%'")"

# the tabs, with no strip of them: Ctrl+Tab opens the switcher, the tab
# before chosen; typing finds one; Enter goes to it (and nothing panics)
run switcher "wait 2000; shortcut ctrl+t; wait 500; key escape; wait 200; shortcut ctrl+tab; wait 300; key d; key e; key m; wait 200; key enter; wait 500; shortcut ctrl+shift+a; wait 200; key escape; wait 300" "$SITE/demo.html"
check "switcher" "0" "$(grep -c -i 'panic' "$TMP/switcher.out")"
# the switcher opened on a second tab: that tab's card chosen, not the first's
CABWEB_TELL=1 run switcher-here "wait 2000; shortcut ctrl+t; wait 500; key escape; wait 200; shortcut ctrl+shift+a; wait 300; key escape; wait 200" "$SITE/demo.html"
check "switcher: the tab you're on chosen" "1" "$(grep -c '^switcher: card 2 of 2 chosen$' "$TMP/switcher-here.out")"
# the tabs opened a while after the page's picture was taken (and never
# shown): the card shows it, as a new one's drawn (it stopped Cabweb)
run switcher-later "wait 7000; shortcut ctrl+shift+a; wait 1500; key escape; wait 200" "$SITE/demo.html"
check "switcher later" "0" "$(grep -c -i 'panic' "$TMP/switcher-later.out")"
# a site's icon kept that isn't a picture (WebKit's save of it cut
# short): not drawn as the tabs open (it stopped Cabweb), and let go of
ICONS="$HOMEDIR/.local/share/cabweb/icons"
mkdir -p "$ICONS"
printf 'not a picture' > "$ICONS/localhost_$PORT.png"
run bad-icon "wait 2500; shortcut ctrl+shift+a; wait 1500; key escape; wait 200" "$SITE/demo.html"
check "a broken icon: nothing panics" "0" "$(grep -c -i 'panic' "$TMP/bad-icon.out")"

# bookmarks in the order you put them: dragged before another, to the end,
# up and down; and synced so
BO=$(mktemp -d)
check "bookmarks moved" "$(sed -n 's|^//> ||p' "$HERE/bookmark_order.cby" | tr '\n' '|')" "$(cabby "$HERE/bookmark_order.cby" "$BO" 2>&1 | tr '\n' '|')"
rm -rf "$BO"

# a download: saved once in Downloads, the strip under the bar shows it
# (and the same address again while it's coming isn't fetched twice)
rm -rf "$HOMEDIR/Downloads"
run download "wait 2500; shot ${SHOTS:-$TMP}/shelf.png; wait 200" "$SITE/song.bin"
check "downloaded" "300000" "$(stat -c %s "$HOMEDIR/Downloads/song.bin" 2>/dev/null)"
check "downloaded once" "1" "$(ls "$HOMEDIR/Downloads" 2>/dev/null | wc -l | tr -d ' ')"
check "download: nothing panics" "0" "$(grep -c -i 'panic' "$TMP/download.out")"

# the menu: a card floating under its button, a row each (its ninth, on
# a web page: "Add to home screen"), which puts the page in the
# launcher, a .desktop file running Cabweb with its address
run home "wait 2500; press 1 1236 25; wait 400; shot ${SHOTS:-$TMP}/menu.png; press 2 60 346; wait 800" "$SITE/demo.html"
check "added to home" "1" "$(grep -l "Exec=.*\"$SITE/demo.html\"" "$HOMEDIR"/.local/share/applications/cabweb-*.desktop 2>/dev/null | wc -l | tr -d ' ')"
check "home: nothing panics" "0" "$(grep -c -i 'panic' "$TMP/home.out")"
check "added to home: kept as an app" "1" "$(grep -c "^apps .*$SITE/demo.html" "$HOMEDIR/.config/cabweb/settings" 2>/dev/null)"
# opened from there: as an app (one card: back, forward, reload, Home, its
# title; no address, bookmarks or menu), Home its own address
run app "wait 2500; shot ${SHOTS:-$TMP}/app.png; wait 100" "$SITE/demo.html"
check "an app: nothing panics" "0" "$(grep -c -i 'panic' "$TMP/app.out")"
# (the rest as usual tabs again)
sed -i '/^apps /d' "$HOMEDIR/.config/cabweb/settings"

# a private window keeps no history (and shows its glasses)
run private "wait 3000; shot ${SHOTS:-$TMP}/private.png" --private "$SITE/two.html"
check "private: nothing kept" "0" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/two.html'")"

# a page asking where you are: Cabweb asks you; "Don't allow" (the first
# chip in the bar's third card), and the page hears no
run asking "wait 3000; press 1 30 82; wait 1500" "$SITE/where.html"
check "refused" "refused" "$(sql "SELECT title FROM history WHERE address = '$SITE/where.html'")"

# signing in: Cabweb asks whether to save the password ("Save" is the
# first chip in the third card); then, on the form again, "Sign in as
# alice" fills it in, and the page says so in its title
if [[ $HAVE_KEYRING == 1 ]]; then
	run signin "wait 5000; press 1 30 82; wait 500" "$SITE/signin.html?auto"
	check "vault kept" "yes" "$([[ -s $HOMEDIR/.local/share/cabweb/vault ]] && echo yes || echo no)"
	check "vault locked" "no" "$(grep -c 's3cret' "$HOMEDIR/.local/share/cabweb/vault" > /dev/null && echo yes || echo no)"
	run fill "wait 3000; press 1 30 82; wait 1000" "$SITE/signin.html"
	check "filled" "filled alice s3cret!" "$(sql "SELECT title FROM history WHERE address = '$SITE/signin.html'")"
	# a delivery form sent: Cabweb asks whether to keep the details ("Keep
	# them", the first chip); then, on the form again, "Fill in: Thomas
	# Whalan · 12 Smith Street" fills each box, the state chosen from its
	# list, and the page says so in its title
	run details "wait 5000; press 1 30 82; wait 500" "$SITE/details.html?auto"
	check "details locked" "no" "$(grep -c 'Smith' "$HOMEDIR/.local/share/cabweb/vault" > /dev/null && echo yes || echo no)"
	run fill-details "wait 3000; press 1 30 82; wait 1000" "$SITE/details.html"
	check "details filled" "filled Thomas Whalan|tom@example.com|12 Smith Street|Newtown|New South Wales|2042" "$(sql "SELECT title FROM history WHERE address = '$SITE/details.html'")"
else
	echo "(signing in skipped: no gnome-keyring that starts here, to test with)"
fi

# a sign-in's pop-up (as "Continue with Google" opens): a tab of its own,
# still linked to the page that opened it, which it answers before closing
# itself; the page hears it
if [[ $CLICKS == 1 ]]; then
	XDO="xdotool mousemove 400 442 click 1" run popup "wait 6000" "$SITE/opener.html"
	check "pop-up answered" "answered: signed in" "$(sql "SELECT title FROM history WHERE address = '$SITE/opener.html'")"
	check "pop-up's tab" "1" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/popup.html'")"
else
	echo "(the pop-up skipped: no xdotool to click with, or gui windows)"
fi

# the menu put away by a click on the page (as anywhere else)
if [[ $CLICKS == 1 ]]; then
	XDO="xdotool mousemove 500 600 click 1" XDO_WAIT=7 CABWEB_TELL=1 run menu-away "wait 3500; press 1 1236 25; wait 6000" "$SITE/two.html"
	check "menu: a click on the page puts it away" "1" "$(grep -c 'menu put away' "$TMP/menu-away.out")"
fi
# (gui's windows, as on a Mac, where the page under the card is a picture
# while it shows: the menu, then a click on the page; the bookmarks' card,
# then a click on the bar's empty middle)
if [[ $WINDOWS == gui ]]; then
	CABWEB_TELL=1 run menu-away-gui "wait 3500; press 1 1236 25; wait 300; mouse 500 600; wait 300; mouse 600 25; wait 300" "$SITE/two.html"
	check "menu: put away by a click on the page (gui)" "1" "$(grep -c 'menu put away: a click outside it' "$TMP/menu-away-gui.out")"
fi

# Bookmark removed again (Ctrl+D on a bookmarked page)
run unbookmark "wait 3000; shortcut ctrl+d; wait 300" "$SITE/demo.html"
check "unbookmarked" "0" "$(sql 'SELECT count(*) FROM bookmarks WHERE deleted = 0')"

# bookmarks from another browser: Firefox's exported HTML (its folders,
# a place: and a javascript: left out), then Chrome's own Bookmarks file,
# a bookmark that's here already left as it is
if [[ $CLICKS == 1 ]]; then
	XDO="xdotool mousemove 180 285 click 1" XDO_WAIT=5 \
		run import-html "wait 2500; press 1 1236 20; wait 300; press 2 60 146; wait 4500; pick $HERE/site/bookmarks.html; wait 1500; shot ${SHOTS:-$TMP}/bookmarks.png" "about:blank"
	check "imported: Firefox's" "Perseus Digital Library|https://www.perseus.tufts.edu/hopper/|Wiktionary & friends|https://en.wiktionary.org/wiki/Wiktionary:Main_Page?a=1&b=2|Ultimate Guitar 'tabs'|https://www.ultimate-guitar.com/" \
		"$(sql 'SELECT title, address FROM bookmarks WHERE deleted = 0 ORDER BY id')"
	XDO="xdotool mousemove 180 285 click 1" XDO_WAIT=5 \
		run import-json "wait 2500; press 1 1236 20; wait 300; press 2 60 146; wait 4500; pick $HERE/site/Bookmarks.json; wait 1500" "about:blank"
	check "imported: Chrome's" "Perseus Digital Library|Wiktionary & friends|Ultimate Guitar 'tabs'|Cabby|Old English" \
		"$(sql 'SELECT title FROM bookmarks WHERE deleted = 0 ORDER BY id')"
	sql "DELETE FROM bookmarks" > /dev/null
fi

# syncing: one server, two computers (two homes, each with a keyring of its
# own). The first bookmarks a page and saves a password; the second, set up
# with the same sync code, has them, and fills the sign-in form with the
# first's password; the second removes the bookmark, and then the first
# hasn't it either. The server keeps only what it can't read.
if [[ $HAVE_KEYRING == 1 && -x "$SYNCER" ]] && command -v cabby > /dev/null; then
	SYNC_DIR=$TMP/server
	TOKEN=$("$SYNCER" new-account --folder "$SYNC_DIR" | sed -n 3p | tr -d ' ')
	SYNC_PORT=$((PORT + 1))
	"$SYNCER" serve --here --port "$SYNC_PORT" --folder "$SYNC_DIR" > "$TMP/server.out" 2>&1 &
	SYNC_SERVER=$!
	trap 'kill $SERVER $SYNC_SERVER 2>/dev/null; rm -rf "$TMP"' EXIT
	sleep 0.5
	printf 'use secrets\n\nint main {\n\tprintln secrets.make_key\n}\n' > "$TMP/key.cby"
	KEY=$(cabby "$TMP/key.cby")
	FIRST=$TMP/first
	SECOND=$TMP/second
	mkdir -p "$FIRST" "$SECOND"
	for H in "$FIRST" "$SECOND"; do
		HOMEDIR=$H in_keyring env XDG_CONFIG_HOME="$H/.config" cabby "$HERE/seed_sync.cby" "http://localhost:$SYNC_PORT" "$TOKEN" "$KEY" 2> /dev/null
	done
	HOMEDIR=$FIRST
	run sync1 "wait 3000; shortcut ctrl+d; wait 6000" "$SITE/demo.html"
	run sync2 "wait 5000; press 1 30 82; wait 4000" "$SITE/signin.html?auto"
	HOMEDIR=$SECOND
	run sync3 "wait 4000" "$SITE/two.html"
	check "synced: bookmark" "$SITE/demo.html" "$(sql 'SELECT address FROM bookmarks WHERE deleted = 0')"
	check "synced: history" "1" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/demo.html'")"
	run sync4 "wait 3000; press 1 30 82; wait 1500" "$SITE/signin.html"
	check "synced: password" "filled alice s3cret!" "$(sql "SELECT title FROM history WHERE address = '$SITE/signin.html'")"
	run sync5 "wait 3000; shortcut ctrl+d; wait 6000" "$SITE/demo.html"
	HOMEDIR=$FIRST
	run sync6 "wait 4000" "$SITE/two.html"
	check "synced: removed" "0" "$(sql 'SELECT count(*) FROM bookmarks WHERE deleted = 0')"
	check "server: sealed" "0" "$(cat "$SYNC_DIR"/accounts/*/*.json | grep -c -e demo.html -e s3cret -e alice)"

	# a household (CabLife's family calendar): made by one account, an
	# invitation put; another joins with it (once), and both read and change
	# what it keeps; the one who joined leaves, and can't any more
	if command -v curl > /dev/null; then
		OTHER=$("$SYNCER" new-account --folder "$SYNC_DIR" | sed -n 3p | tr -d ' ')
		U=http://localhost:$SYNC_PORT
		HID=$(curl -s -X POST -H "Authorization: Bearer $TOKEN" "$U/v1/households" | sed 's/.*"id":"\([^"]*\)".*/\1/')
		curl -s -X PUT -H "Authorization: Bearer $TOKEN" -d '{"wrapped":"sealed-key"}' "$U/v1/households/$HID/invites/lookup-for-the-test" > /dev/null
		check "household: not a member yet" "404" "$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $OTHER" "$U/v1/h/$HID/cablife")"
		check "household: joined" "sealed-key" "$(curl -s -X POST -H "Authorization: Bearer $OTHER" "$U/v1/join/lookup-for-the-test" | sed 's/.*"wrapped":"\([^"]*\)".*/\1/')"
		check "household: an invitation's once" "404" "$(curl -s -o /dev/null -w '%{http_code}' -X POST -H "Authorization: Bearer $OTHER" "$U/v1/join/lookup-for-the-test")"
		curl -s -X PUT -H "Authorization: Bearer $OTHER" -d '{"version":0,"data":"ours"}' "$U/v1/h/$HID/cablife" > /dev/null
		check "household: shared" '{"version":1,"data":"ours"}' "$(curl -s -H "Authorization: Bearer $TOKEN" "$U/v1/h/$HID/cablife")"
		curl -s -X DELETE -H "Authorization: Bearer $OTHER" "$U/v1/households/$HID/me" > /dev/null
		check "household: left" "404" "$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $OTHER" "$U/v1/h/$HID/cablife")"
	fi

	# a third computer, joined as a person does: the menu's Sync page, the
	# first's sync code pasted in (typed, here), Join; it has the history
	if [[ $CLICKS == 1 ]] && command -v xclip > /dev/null; then
		CODE="cabweb-sync:$(printf '{"s":"http://localhost:%s","t":"%s","k":"%s"}' "$SYNC_PORT" "$TOKEN" "$KEY" | base64 -w0)"
		HOMEDIR=$TMP/third
		mkdir -p "$HOMEDIR"
		# (pasted, as a person would: xdotool's typing drops letters)
		XDO="printf %s '$CODE' | xclip -selection clipboard; xdotool mousemove 300 622 click 1; sleep 0.3; xdotool key ctrl+v; sleep 0.3; xdotool mousemove 116 682 click 1" XDO_WAIT=5 \
			run sync7 "wait 2500; press 1 1236 20; wait 300; press 2 60 226; wait 9000" "about:blank"
		check "joined: settings" "http://localhost:$SYNC_PORT" "$(sed -n 's/^sync_server *= *//p; s/^sync_server *//p' "$HOMEDIR/.config/cabweb/settings" 2>/dev/null | head -1)"
		check "joined: history" "1" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/demo.html'")"
		# a fourth: the sync code's QR code held up to the camera (a picture
		# of it, here), Scan its QR code beside Join
		cabby "$HERE/qr.cby" "$CODE" "$TMP/code.png" 2> /dev/null
		HOMEDIR=$TMP/fourth
		mkdir -p "$HOMEDIR"
		CABWEB_TEST_SCAN="$TMP/code.png" XDO="xdotool mousemove 236 682 click 1" XDO_WAIT=5 \
			run sync8 "wait 2500; press 1 1236 20; wait 300; press 2 60 226; wait 9000" "about:blank"
		check "scanned: settings" "http://localhost:$SYNC_PORT" "$(sed -n 's/^sync_server *= *//p; s/^sync_server *//p' "$HOMEDIR/.config/cabweb/settings" 2>/dev/null | head -1)"
		# its Sync page: Show the sync code, and it's there as a QR code too,
		# which a phone held up to the screen reads
		XDO="xdotool mousemove 288 330 click 1" XDO_WAIT=5 \
			run sync9 "wait 2500; press 1 1236 20; wait 300; press 2 60 226; wait 4000; shot ${SHOTS:-$TMP}/sync-code.png" "about:blank"
		# (where the window can be shot: Debian's WebKitGTK gives none on the
		# virtual display)
		if [[ -s "${SHOTS:-$TMP}/sync-code.png" ]]; then
			check "the sync code's QR code" "$CODE" "$(cabby "$HERE/read_qr.cby" "${SHOTS:-$TMP}/sync-code.png" 2> /dev/null | head -1)"
		else
			echo "(the sync code's QR code: not checked, the window couldn't be shot here)"
		fi
	fi
	HOMEDIR=$TMP/home
else
	echo "(syncing skipped: it needs a keyring, cabweb-sync and cabby)"
fi

# public sign-up (public.json): no keyring or window needed
if [[ -x "$SYNCER" ]] && command -v curl > /dev/null; then
	if "$HERE/run_public.sh" "$SYNCER"; then
		pass=$((pass+1))
	else
		fail=$((fail+1)); echo "FAIL public sign-up (above)"
	fi
fi

echo "cabweb ($WINDOWS windows): $pass passed, $fail failed"
[[ $fail -eq 0 ]]
