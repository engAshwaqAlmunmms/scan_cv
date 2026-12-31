#!/bin/bash
# Takes screenshots of the real app in the simulator, using the fictional test CVs.
# Usage: screenshots.sh <app> <output folder>
set -euo pipefail
APP=$1; OUT=$2; BUNDLE=com.ashwaq.scancv; CVS="$PWD/ScanCVTests/Fixtures"
mkdir -p "$OUT"

pick() {
  xcrun simctl list devices available -j | python3 -c "
import json, sys
devices = json.load(sys.stdin)['devices']
runtimes = sorted((k for k in devices if 'iOS' in k), key=lambda k: [int(n) for n in k.split('iOS-')[1].split('-')], reverse=True)
print(next(d['udid'] for r in runtimes for d in devices[r] if d['name'].startswith('$1')))"
}

shoot() { # device, name, screen, language, appearance, cv
  xcrun simctl ui "$1" appearance "$5"
  xcrun simctl terminate "$1" "$BUNDLE" 2>/dev/null || true
  SIMCTL_CHILD_DEMO_SCREEN=$3 SIMCTL_CHILD_DEMO_CV="$CVS/$6" xcrun simctl launch "$1" "$BUNDLE" -appLanguage "$4" >/dev/null
  sleep 9
  xcrun simctl io "$1" screenshot "$OUT/$2.png" >/dev/null 2>&1
  sips -Z 1400 "$OUT/$2.png" >/dev/null
}

prepare() {
  xcrun simctl boot "$1" || true
  xcrun simctl bootstatus "$1" -b >/dev/null
  xcrun simctl status_bar "$1" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 || true
  xcrun simctl install "$1" "$APP"
  SIMCTL_CHILD_DEMO_SCREEN=home SIMCTL_CHILD_DEMO_CV="$CVS/arabic.pdf" xcrun simctl launch "$1" "$BUNDLE" >/dev/null
  sleep 25
}

PHONE=$(pick "iPhone 17 Pro"); prepare "$PHONE"
shoot "$PHONE" ar-home home ar light arabic.pdf
shoot "$PHONE" ar-review review ar light arabic.pdf
shoot "$PHONE" ar-profile profile ar light arabic.pdf
shoot "$PHONE" ar-job-forms jobForms ar light arabic.pdf
shoot "$PHONE" ar-export export ar light arabic.pdf
shoot "$PHONE" ar-home-dark home ar dark arabic.pdf
shoot "$PHONE" en-home home en light english.pdf
shoot "$PHONE" en-review review en dark english.pdf
shoot "$PHONE" en-job-forms jobForms en light english.pdf
xcrun simctl shutdown "$PHONE"

TABLET=$(pick "iPad"); prepare "$TABLET"
shoot "$TABLET" ipad-ar-review review ar light arabic.pdf
shoot "$TABLET" ipad-en-review review en light english.pdf
