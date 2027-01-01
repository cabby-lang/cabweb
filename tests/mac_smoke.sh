#!/usr/bin/env bash
# Cabweb on a Mac (gui's windows, its pages the Mac's own WebKit): a page
# opened and bookmarked, a new tab and the page again by its suggestion,
# a download. What it keeps (places.db, in Application Support as a Mac
# keeps an app's things) read afterwards.
#
# Usage: tests/mac_smoke.sh ./cabweb
set -u
CABWEB=$(cd "$(dirname "${1:-./cabweb}")" && pwd)/$(basename "${1:-./cabweb}")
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
HOMEDIR=$TMP/home
mkdir -p "$HOMEDIR"
pass=0; fail=0

run() {
	local name=$1 script=$2
	shift 2
	# (each run starts with no tabs from the last)
	find "$HOMEDIR" -path '*cabweb*' -name tabs -type f -delete 2>/dev/null
	HOME="$HOMEDIR" XDG_DATA_HOME="$HOMEDIR/.local/share" XDG_CONFIG_HOME="$HOMEDIR/.config" \
		XDG_CACHE_HOME="$HOMEDIR/.cache" CABBY_GUI_SCRIPT="$script; close" "$CABWEB" "$@" > "$TMP/$name.out" 2>&1
	echo "$name: exit $?"
}

sql() {
	python3 -c "import sqlite3, sys; db = sqlite3.connect(sys.argv[1]); print('|'.join(str(v) for r in db.execute(sys.argv[2]) for v in r))" \
		"$HOMEDIR/Library/Application Support/cabweb/places.db" "$1"
}

check() {
	if [[ "$3" == "$2" ]]; then
		pass=$((pass+1))
	else
		fail=$((fail+1))
		echo "FAIL $1: wanted '$2', got '$3'"
		tail -n 5 "$TMP"/*.out | sed 's/^/  | /'
	fi
}

run first "wait 4000; shortcut ctrl+d; wait 300" "$SITE/demo.html"
check "history" "$SITE/demo.html|Ownership and borrowing · Cabby|1" "$(sql 'SELECT address, title, visits FROM history')"
check "bookmark" "Ownership and borrowing · Cabby|$SITE/demo.html" "$(sql 'SELECT title, address FROM bookmarks')"

run suggestion "wait 2000; shortcut ctrl+t; wait 500; key d; key e; key m; key o; wait 300; key down; key enter; wait 3000"
check "visited again" "2" "$(sql "SELECT visits FROM history WHERE address = '$SITE/demo.html'")"

rm -rf "$HOMEDIR/Downloads"
run download "wait 4000" "$SITE/song.bin"
# (its size by wc: a Mac's stat and GNU's, first in PATH with coreutils, differ)
check "downloaded" "300000" "$(wc -c <"$HOMEDIR/Downloads/song.bin" 2>/dev/null | tr -d ' ')"
check "nothing panics" "0" "$(cat "$TMP"/*.out | grep -c -i 'panic')"

echo "mac: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
