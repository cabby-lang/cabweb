#!/usr/bin/env bash
# cabweb-sync's public sign-up (public.json): the page's Turnstile check
# verified (a pretend Turnstile here), a code emailed (the mail command
# writes it to a file), typed back, and the account made; its quota; an
# address's second account refused; the page's site let in (CORS); the
# account deleted. No keyring or window needed.
#
# Usage: tests/run_public.sh ./cabweb-sync
set -u
SYNCER=$(realpath "${1:-./cabweb-sync}")
TMP=$(mktemp -d)
pass=0; fail=0
check() {
	if [[ "$3" == "$2" ]]; then
		pass=$((pass+1))
	else
		fail=$((fail+1)); echo "FAIL public sign-up: $1: wanted '$2', got '$3'"
	fi
}
PORT=$((20000 + RANDOM % 20000))
TPORT=$((PORT + 1))
# (a pretend Turnstile: a token "pass" passes)
cat > "$TMP/turnstile.py" <<'PY'
import http.server, json, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get('Content-Length', 0))
        sent = json.loads(self.rfile.read(n) or b'{}')
        ok = sent.get('response') == 'pass' and sent.get('secret') == 'test-secret'
        body = json.dumps({'success': ok}).encode()
        self.send_response(200); self.send_header('Content-Type', 'application/json'); self.end_headers(); self.wfile.write(body)
    def log_message(self, *a): pass
http.server.HTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
PY
python3 "$TMP/turnstile.py" "$TPORT" &
TS=$!
for i in $(seq 50); do python3 -c "import socket; socket.create_connection(('127.0.0.1', $TPORT))" 2>/dev/null && break; sleep 0.1; done
mkdir -p "$TMP/server"
cat > "$TMP/server/public.json" <<JSON
{"turnstile_secret": "test-secret", "mail_command": "cat >> $TMP/mail", "from": "sync@example.org",
 "allow_origin": "https://cabby-lang.github.io", "quota_mb": 1, "accounts": 10, "signups_an_hour": 10}
JSON
CABWEB_SYNC_TURNSTILE="http://127.0.0.1:$TPORT/" "$SYNCER" serve --here --port "$PORT" --folder "$TMP/server" > "$TMP/server.out" 2>&1 &
SRV=$!
trap 'kill $SRV $TS 2>/dev/null; rm -rf "$TMP"' EXIT
for i in $(seq 50); do curl -s -o /dev/null "http://127.0.0.1:$PORT/v1/" && break; sleep 0.1; done
U=http://127.0.0.1:$PORT
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }
post() { curl -s -X POST -H 'Content-Type: application/json' -d "$2" "$U$1"; }

check "said it's public" "1" "$(grep -c 'anyone may sign up' "$TMP/server.out")"
check "the page's site let in (CORS)" "204 https://cabby-lang.github.io" \
	"$(curl -s -o /dev/null -D - -X OPTIONS -H 'Origin: https://cabby-lang.github.io' "$U/v1/public/signup" | tr -d '\r' | awk '/^HTTP/{s=$2} /^Access-Control-Allow-Origin:/{o=$2} END{print s, o}')"
check "not an email" "400" "$(code -X POST -d '{"email":"nope","turnstile":"pass"}' "$U/v1/public/signup")"
check "a bot (Turnstile fails)" "403" "$(code -X POST -d '{"email":"ada@example.org","turnstile":"fail"}' "$U/v1/public/signup")"
check "a code asked for" '{"ok":true}' "$(post /v1/public/signup '{"email":"Ada@Example.org","turnstile":"pass"}' | tr -d ' ')"
CODE=$(sed -n 's/^Subject: Your Cabweb sync code: \([A-Z0-9]*\)$/\1/p' "$TMP/mail" | tail -1)
check "the code emailed" "8" "${#CODE}"
check "another code, at once: not" "429" "$(code -X POST -d '{"email":"ada@example.org","turnstile":"pass"}' "$U/v1/public/signup")"
check "the wrong code" "403" "$(code -X POST -d '{"email":"ada@example.org","code":"AAAAAAAA"}' "$U/v1/public/confirm")"
TOKEN=$(post /v1/public/confirm "{\"email\":\"ada@example.org\",\"code\":\"$CODE\"}" | sed 's/.*"token": *"\([^"]*\)".*/\1/')
check "the account made" "43" "${#TOKEN}"
check "the token's an account's" "200" "$(code -H "Authorization: Bearer $TOKEN" "$U/v1/")"
check "something kept" '{"version":1}' "$(curl -s -X PUT -H "Authorization: Bearer $TOKEN" -d '{"version":0,"data":"sealed"}' "$U/v1/c/bookmarks" | tr -d ' ')"
BIG=$(head -c 1100000 /dev/zero | tr '\0' 'x')
printf '{"version":0,"data":"%s"}' "$BIG" > "$TMP/big.json"
check "more than its quota" "413" "$(code -X PUT -H "Authorization: Bearer $TOKEN" --data-binary @"$TMP/big.json" "$U/v1/c/history")"
check "the address kept nowhere" "0" "$(grep -rl -i 'ada@example.org' "$TMP/server" | wc -l | tr -d ' ')"
: > "$TMP/mail"
check "the same address again: as if a code were sent" '{"ok":true}' "$(post /v1/public/signup '{"email":"ada@example.org","turnstile":"pass"}' | tr -d ' ')"
check "and the email says there's one already" "1" "$(grep -c 'account for this email already' "$TMP/mail")"
check "the account deleted" '{"ok":true}' "$(curl -s -X DELETE -H "Authorization: Bearer $TOKEN" "$U/v1/account" | tr -d ' ')"
check "its token's no account's now" "401" "$(code -H "Authorization: Bearer $TOKEN" "$U/v1/")"
check "and its address free again" "0" "$(ls "$TMP/server/emails" | wc -l | tr -d ' ')"
echo "public sign-up: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
