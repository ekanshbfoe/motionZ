# ADR-0004: Preview through Flutter SurfaceProducer

Status: accepted (2026-10-23)

## Decision
The flow, in order:
1. A Kotlin plugin creates a `TextureRegistry.SurfaceProducer`.
2. It passes the producer's `Surface` to Rust over JNI.
3. Rust calls `ANativeWindow_fromSurface` and renders on its own thread with its own EGL context, swapping buffers straight into Flutter's `Texture` widget.

## Why
Pixels never pass through Dart, and the approach works with both Impeller and Skia.
