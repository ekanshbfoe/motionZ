#!/usr/bin/env bash
# Host gate run before every commit: engine tests, licence gate, Dart analysis and tests (ADR-0012).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
source "$root/scripts/build-env.sh"

step() { printf '\n== %s\n' "$*"; }

step "cargo fmt --check"
(cd "$root/engine" && cargo fmt --all -- --check)
step "cargo clippy"
(cd "$root/engine" && cargo clippy --workspace --all-targets -q -- -D warnings)
step "cargo clippy (android-only code)"
# The Android paths (NDK media, AAudio, JNI) only compile for Android targets. mz-ffi is covered
# by the APK build instead: its flutter_rust_bridge build script needs the Dart SDK.
# `cargo ndk clippy` does not hand C build scripts (QuickJS) the NDK compiler; name it.
ndk_bin="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
(cd "$root/engine" && CC_aarch64_linux_android="$ndk_bin/aarch64-linux-android26-clang" \
  AR_aarch64_linux_android="$ndk_bin/llvm-ar" \
  cargo ndk -t arm64-v8a clippy -q -p mz-media -p mz-export -p mz-player -p mz-script -- -D warnings)
step "cargo test"
(cd "$root/engine" && cargo test --workspace -q)
step "cargo deny"
(cd "$root/engine" && cargo deny check licenses bans sources 2>&1 | tail -1)
step "tools tests"
python3 -m unittest discover -s "$root/tools/ftl" -q
step "flutter analyze"
(cd "$root/app" && flutter analyze --no-pub)
step "flutter test"
(cd "$root/app" && flutter test --no-pub -r compact)
printf '\nhost gate: OK\n'
