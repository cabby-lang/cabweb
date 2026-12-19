#!/usr/bin/env bash
# Cabweb's tests: Cabweb in a virtual display, its pages served by a small
# web server on this computer, driven by a script (CABBY_GUI_SCRIPT: keys,
# shortcuts, presses on the bar), and what it keeps (its places.db) read
# afterwards.
#
# Usage: tests/run.sh ./cabweb
set -u
CABWEB=$(realpath "${1:-./cabweb}")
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

# a keyring of its own for each run (gnome-keyring, unlocked, in a D-Bus
# session of its own, kept in the tests' home so each run finds the last
# one's): where Cabweb keeps its vault's key
keyring=()
if command -v gnome-keyring-daemon > /dev/null && command -v dbus-run-session > /dev/null; then
	# (only if it starts here: in some containers, Arch's for one, it can't
	# drop the capabilities it means to, and stops)
	if echo -n test | HOME="$TMP" dbus-run-session -- gnome-keyring-daemon --unlock --components=secrets > /dev/null 2>&1; then
		keyring=(env HOME="$HOMEDIR" dbus-run-session -- sh -c 'echo -n test | gnome-keyring-daemon --unlock --components=secrets > /dev/null; exec "$@"' sh)
	fi
fi

# cabweb run with a script: run NAME SCRIPT [ARGUMENTS...]; with CLICK
# set ("X Y"), a real click there in the window after two seconds
# (xdotool: a person's click, which WebKit lets open a pop-up, as a
# script's can't)
CLICK=""
run() {
	local name=$1 script=$2
	shift 2
	local clicker=()
	if [[ -n "$CLICK" ]]; then
		clicker=(sh -c '"$@" & sleep 3; xdotool mousemove $CLICK click 1; wait' sh)
	fi
	timeout 120 "${keyring[@]}" xvfb-run -a -s "-screen 0 1400x900x24" "${clicker[@]}" env CLICK="$CLICK" HOME="$HOMEDIR" XDG_DATA_HOME="$HOMEDIR/.local/share" \
		XDG_CONFIG_HOME="$HOMEDIR/.config" XDG_CACHE_HOME="$HOMEDIR/.cache" GSK_RENDERER=cairo GDK_DISABLE=gl \
		GDK_DEBUG=gl-disable GTK_A11Y=none NO_AT_BRIDGE=1 WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 \
		CABBY_GUI_SCRIPT="$script; close" "$CABWEB" "$@" \
		> "$TMP/$name.out" 2>&1
}

# what's in places.db: sql "SELECT ..."
sql() {
	python3 -c "import sqlite3, sys; db = sqlite3.connect(sys.argv[1]); print('|'.join(str(v) for r in db.execute(sys.argv[2]) for v in r))" \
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

# typed words are a search; an address without https:// is one
run typed "wait 1500; key t; key w; key o; key .; key h; key t; key m; key l; key enter; wait 1500" "$SITE/demo.html"
check "typed not an address" "0" "$(sql "SELECT count(*) FROM history WHERE address LIKE '%two.html%'")"

# a private window keeps no history
run private "wait 3000" --private "$SITE/two.html"
check "private: nothing kept" "0" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/two.html'")"

# a page asking where you are: Cabweb asks you; "Don't allow" (the first
# chip in the bar's third card), and the page hears no
run asking "wait 3000; press 1 30 140; wait 1500" "$SITE/where.html"
check "refused" "refused" "$(sql "SELECT title FROM history WHERE address = '$SITE/where.html'")"

# signing in: Cabweb asks whether to save the password ("Save" is the
# first chip in the third card); then, on the form again, "Sign in as
# alice" fills it in, and the page says so in its title
if [[ ${#keyring[@]} -gt 0 ]]; then
	run signin "wait 5000; press 1 30 140; wait 500" "$SITE/signin.html?auto"
	check "vault kept" "yes" "$([[ -s $HOMEDIR/.local/share/cabweb/vault ]] && echo yes || echo no)"
	check "vault locked" "no" "$(grep -c 's3cret' "$HOMEDIR/.local/share/cabweb/vault" > /dev/null && echo yes || echo no)"
	run fill "wait 3000; press 1 30 140; wait 1000" "$SITE/signin.html"
	check "filled" "filled alice s3cret!" "$(sql "SELECT title FROM history WHERE address = '$SITE/signin.html'")"
else
	echo "(signing in skipped: no gnome-keyring that starts here, to test with)"
fi

# a sign-in's pop-up (as "Continue with Google" opens): a tab of its own,
# still linked to the page that opened it, which it answers before closing
# itself; the page hears it
if command -v xdotool > /dev/null; then
	CLICK="400 500" run popup "wait 6000" "$SITE/opener.html"
	check "pop-up answered" "answered: signed in" "$(sql "SELECT title FROM history WHERE address = '$SITE/opener.html'")"
	check "pop-up's tab" "1" "$(sql "SELECT count(*) FROM history WHERE address = '$SITE/popup.html'")"
else
	echo "(the pop-up skipped: no xdotool to click with)"
fi

# Bookmark removed again (Ctrl+D on a bookmarked page)
run unbookmark "wait 3000; shortcut ctrl+d; wait 300" "$SITE/demo.html"
check "unbookmarked" "0" "$(sql 'SELECT count(*) FROM bookmarks')"

echo "cabweb: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
