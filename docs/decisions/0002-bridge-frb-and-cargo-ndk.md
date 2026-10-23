# ADR-0002: flutter_rust_bridge v2 and a cargo-ndk Gradle task

Status: accepted (2026-10-23)

## Decision
- Dart↔Rust calls, streams and types go through `flutter_rust_bridge` 2.13 (pinned with `=`), with codegen config in `app/flutter_rust_bridge.yaml`.
- The native library is built by the `app/engine_native` FFI plugin. Its Gradle file runs `cargo ndk --platform 26` for `arm64-v8a`, `armeabi-v7a` and `x86_64`, in debug or `--release`, and feeds the output into `jniLibs`.
- FRB's default cargokit builder was removed. Its armv7 C-compiler environment failed for `dart-sys` with NDK 28, while cargo-ndk built cleanly, and a 50-line task is easier to own than a vendored build tool.

## Consequences
- `cargo` and `cargo-ndk` must be on PATH (`scripts/build-env.sh`).
- Rust is rebuilt only when `engine/` inputs change (Gradle up-to-date checks).
