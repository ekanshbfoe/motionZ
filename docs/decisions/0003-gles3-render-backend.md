# ADR-0003: OpenGL ES 3.0 baseline behind a GpuBackend trait

Status: accepted (2026-10-23)

## Decision
- Render with GLES 3.0 through `glow` + EGL (`khronos-egl`), behind a `GpuBackend` trait in `mz-gpu`.
- Use half-float (RGBA16F) render targets where `EXT_color_buffer_half_float` exists; otherwise RGBA8 with dithering.
- A Vulkan backend is optional and later, only if profiling justifies it.

## Why
- GLES 3.0 runs on every Android 8+ device.
- Zero-copy import of hardware-decoded frames (AImageReader → EGLImage → OES texture) is mature on GLES.
- The same code runs on the host through Mesa llvmpipe for golden tests, which this KVM-less build box needs.
