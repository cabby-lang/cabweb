#!/bin/bash
# Cabweb on Android, in the emulator (CI's android job): the app
# installed and started, a site typed into its address bar, and its screen
# shown in the log as text (Cabby's tests/android/look.py) and as the
# words Android's accessibility finds on it, the page's among them.
set -u
cd "$(dirname "$0")/.."
LOOK=${LOOK:-/opt/cabby/tests/android/look.py}
mkdir -p shots
adb wait-for-device
adb shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 1; done'
# (a busy emulator's "... isn't responding" dialogs, which take the taps:
# not shown)
adb shell settings put global hide_error_dialogs 1 2>/dev/null || true
adb install -r cabweb.apk || exit 1
sleep 15
for try in 1 2; do
	adb logcat -c
	adb logcat -b crash -c 2>/dev/null
	adb shell am start -W -n org.cabby.cabweb/org.cabby.app.CabbyActivity
	sleep 2
	pid=$(adb shell pidof org.cabby.cabweb | tr -d '\r')
	sleep 13
	adb shell pidof org.cabby.cabweb >/dev/null && break
	echo "(not running: started again; it was process ${pid:-none})"
	# (why: its own lines, Android's crash log, and what the system said of it)
	[ -n "$pid" ] && adb logcat -d --pid="$pid" | grep -v glBind | tail -60
	adb logcat -d -b crash | tail -40
	adb logcat -d | grep -E "org\.cabby\.cabweb" | grep -v "uiautomator" | tail -20
	adb shell am force-stop org.cabby.cabweb
done
words() {
	adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 && adb shell cat /sdcard/ui.xml 2>/dev/null \
		| grep -oE '(text|content-desc)="[^"]+"' | sort -u | head -40
}
adb exec-out screencap -p > shots/android-open.png
echo "--- Cabweb as it opens"
python3 "$LOOK" shots/android-open.png || true
words
# a site, typed into the address bar: touched (where it is on a Pixel 6,
# the middle of the bar), as a person would, which brings the keyboard;
# then Enter
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
sleep 1
adb shell input tap ${TAP_ADDRESS:-600 225}
sleep 3
echo "--- the address bar touched"
adb exec-out screencap -p > shots/android-typing.png
python3 "$LOOK" shots/android-typing.png | head -14 || true
adb shell input text "example.com"
sleep 1
adb shell input keyevent KEYCODE_ENTER
sleep 12
adb exec-out screencap -p > shots/android-site.png
echo "--- example.com typed in"
python3 "$LOOK" shots/android-site.png || true
words | tee shots/android-words.txt
# tabs: three more (Ctrl+T, a keyboard's), then five closed (Ctrl+W):
# the last closed is a new one in its place, and Cabweb still runs
adb logcat -b crash -c 2>/dev/null
for i in 1 2 3; do
	adb shell input keycombination 113 48   # (Ctrl+T)
	sleep 3
done
adb exec-out screencap -p > shots/android-tabs.png
echo "--- three more tabs"
python3 "$LOOK" shots/android-tabs.png | head -14 || true
for i in 1 2 3 4 5; do
	adb shell input keycombination 113 51   # (Ctrl+W)
	sleep 2
done
sleep 3
adb exec-out screencap -p > shots/android-closed.png
echo "--- every tab closed"
python3 "$LOOK" shots/android-closed.png | head -14 || true
adb logcat -d -b crash > shots/android-crash.txt 2>/dev/null
adb logcat -d > shots/android-logcat.txt
grep -E " cabby |org\.cabby\.cabweb| F DEBUG" shots/android-logcat.txt | grep -v "glBind\|uiautomator" | tail -60
fail=0
adb shell pidof org.cabby.cabweb >/dev/null && echo "ok: Cabweb runs" || { echo "MISSING: Cabweb isn't running"; fail=1; }
adb shell pidof org.cabby.cabweb >/dev/null && echo "ok: Cabweb runs after every tab's closed" || { echo "MISSING: Cabweb, after every tab's closed"; fail=1; }
if grep -q "org.cabby.cabweb" shots/android-crash.txt 2>/dev/null; then
	echo "MISSING: no crash closing tabs:"; tail -40 shots/android-crash.txt; fail=1
fi
grep -q "Example Domain" shots/android-words.txt && echo "ok: example.com shown" || { echo "MISSING: example.com's page, on the screen"; fail=1; }
exit $fail
