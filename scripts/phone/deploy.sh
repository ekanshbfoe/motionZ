#!/usr/bin/env bash
# Run on the build server after `server-adb-bridge.sh connect`. Installs a build on the phone,
# launches it, and collects logcat plus on-device test reports into test-reports/phone/<stamp>/.
#   deploy.sh [path/to/app.apk]      (default: the latest debug build)
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
source "$root/scripts/build-env.sh"
serial="${ANDROID_SERIAL:-127.0.0.1:15555}"
apk="${1:-$root/app/build/app/outputs/apk/debug/app-debug.apk}"
pkg=app.motionz
out="$root/test-reports/phone/$(date -u +%Y%m%d-%H%M%S)"
mkdir -p "$out"

adb -s "$serial" get-state >/dev/null
adb -s "$serial" shell getprop | grep -E 'ro.product.model|ro.build.version.release|ro.hardware.egl|ro.soc.model' >"$out/device.txt" || true
echo "Installing $(basename "$apk") ($(du -h "$apk" | cut -f1)) — large over a tunnel, be patient"
adb -s "$serial" install -r -t "$apk"
adb -s "$serial" logcat -c
adb -s "$serial" shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null
echo "Launched. Collecting logcat for ${SECONDS_TO_LOG:-30}s..."
timeout "${SECONDS_TO_LOG:-30}" adb -s "$serial" logcat -v threadtime >"$out/logcat.txt" || true
adb -s "$serial" pull "/sdcard/Android/data/$pkg/files/ftl" "$out/reports" >/dev/null 2>&1 || true
echo "Saved to ${out#$root/}"
