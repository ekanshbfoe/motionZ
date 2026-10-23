#!/usr/bin/env bash
# Builds the app and instrumentation APKs that tools/ftl/ftl.py uploads.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
source "$root/scripts/build-env.sh"
cd "$root/app"
flutter pub get >/dev/null
cd android
./gradlew -q app:assembleAndroidTest app:assembleDebug -Ptarget="$root/app/integration_test/app_test.dart" \
  -Ptarget-platform=android-arm,android-arm64
ls -la "$root/app/build/app/outputs/apk/debug/app-debug.apk" "$root/app/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
"$root/tools/check-android-symbols.sh"
