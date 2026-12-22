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
adb install -r cabweb.apk || exit 1
sleep 15
for try in 1 2; do
	adb logcat -c
	adb shell am start -W -n org.cabby.cabweb/org.cabby.app.CabbyActivity
	sleep 15
	adb shell pidof org.cabby.cabweb >/dev/null && break
	echo "(not running: started again)"
	adb logcat -d | grep -iE "cabweb|cabby|SDL|libc|linker|DEBUG|crash|FATAL|UnsatisfiedLink|ActivityManager: (Process|Start)" \
		| grep -v "uiautomator\|glBind" | tail -60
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
# a site, typed into the address bar (Ctrl+L, as on a computer: the
# emulator's keyboard is a hardware one), then Enter
adb shell input keycombination KEYCODE_CTRL_LEFT KEYCODE_L 2>/dev/null || true
sleep 2
adb shell input text "example.com"
adb shell input keyevent KEYCODE_ENTER
sleep 12
adb exec-out screencap -p > shots/android-site.png
echo "--- example.com typed in"
python3 "$LOOK" shots/android-site.png || true
words | tee shots/android-words.txt
adb logcat -d > shots/android-logcat.txt
grep -iE " cabby|SDL|libc|linker|F DEBUG|crash|FATAL|chromium|cabweb" shots/android-logcat.txt | grep -v "glBind\|uiautomator\|content-desc" | tail -60
fail=0
adb shell pidof org.cabby.cabweb >/dev/null && echo "ok: Cabweb runs" || { echo "MISSING: Cabweb isn't running"; fail=1; }
grep -q "Example Domain" shots/android-words.txt && echo "ok: example.com shown" || { echo "MISSING: example.com's page, on the screen"; fail=1; }
exit $fail
