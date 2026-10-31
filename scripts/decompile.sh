#!/usr/bin/env bash
# Usage: scripts/decompile.sh apk/targets/<app>-<version>.apk
# Writes Java sources (jadx), decoded resources (apktool) and REA package facts to analysis/<app>/.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=env.sh
source "$root/scripts/env.sh"

apk="$(readlink -f "$1")"
name="$(basename "$apk" .apk)"
out="$root/analysis/$name"
mkdir -p "$out"

sha256sum "$apk" | tee "$out/apk.sha256"
jadx --deobf --show-bad-code -j "${JADX_THREADS:-2}" -d "$out/jadx" "$apk" || echo "jadx finished with errors (partial output kept)"
apktool d -f -o "$out/apktool" "$apk"
rea inspect-android-package "$apk" --format json > "$out/package.json"
rea identify-flutter-build "$apk" --format json > "$out/flutter.json" 2>/dev/null || rm -f "$out/flutter.json"
find "$out/apktool/lib" -name '*.so' 2>/dev/null | sed "s|$out/||" > "$out/native-libs.txt" || true
echo "Done: $out"
