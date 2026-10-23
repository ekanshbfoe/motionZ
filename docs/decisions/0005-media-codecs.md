# ADR-0005: Hardware codecs first, FFmpeg as fallback

Status: accepted (2026-10-23)

## Decision
- **Decode:** NDK `AMediaExtractor`/`AMediaCodec` into `AImageReader` (zero copy). Fallback is FFmpeg (LGPL, shipped as separate `.so` files), with `dav1d` and `libvpx`, for formats or files the device's hardware cannot decode.
- **Encode:** `AMediaCodec` with an input Surface and `AMediaMuxer`. Software fallback is `openh264`, plus FFmpeg muxing for MOV/MKV/WebM.

## Why
- Speed comes from hardware.
- Completeness comes from the software path. The owner has lifted any app-size limit (PLAN.md §0).
- LGPL obligations are met by dynamic linking and a notice plus source offer in the app.
