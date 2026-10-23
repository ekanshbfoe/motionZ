#!/usr/bin/env bash
# Fails if libmz_ffi.so imports a symbol that Android API $MIN_API's system libraries do not
# export (the library would fail to load on older phones, e.g. AMediaCodec_getName before 28).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/scripts/build-env.sh"
MIN_API="${MIN_API:-26}"
sysroot="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib"
nm="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm"
status=0
for abi_triple in "arm64-v8a aarch64-linux-android" "armeabi-v7a arm-linux-androideabi"; do
  set -- $abi_triple
  lib="$root/app/build/mz_ffi/rustJniLibs/${BUILD_PROFILE:-debug}/$1/libmz_ffi.so"
  [ -f "$lib" ] || continue
  available=$(mktemp)
  for so in "$sysroot/$2/$MIN_API"/*.so; do
    { "$nm" -D --defined-only "$so" 2>/dev/null || true; } | awk '{print $NF}'
  done | sed 's/@.*//' | sort -u >"$available"
  # Symbols resolved by the NDK's static runtime or the C++ library are not system imports.
  # Only strong imports ("U") break loading; weak ones ("w") resolve to null and are checked at runtime.
  missing=$("$nm" -D --undefined-only "$lib" | awk '$1 == "U" {print $2}' | sed 's/@.*//' | sort -u | comm -23 - "$available" \
    | grep -vE '^(__cxa_|__gxx_|_Unwind_|__emutls|__aeabi_|__gnu_|_ITM_|__register_frame|__deregister_frame)' || true)
  if [ -n "$missing" ]; then
    echo "libmz_ffi.so ($1) imports symbols missing from API $MIN_API:"
    echo "$missing" | sed 's/^/  /'
    status=1
  fi
  rm -f "$available"
done
[ $status -eq 0 ] && echo "android symbols: OK (API $MIN_API)"
exit $status
