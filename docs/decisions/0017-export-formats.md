# ADR-0017: Export formats without FFmpeg

Status: accepted (2026-10-24)

## Context
P12 asks for MP4 (H.264, HEVC, 10-bit), AV1 where the hardware has it, MOV/MKV/WebM (VP9),
GIF, animated WebP, PNG/JPEG stills, PNG sequences, transparent PNG and transparent video, and
audio-only AAC, FLAC and WAV. PLAN.md routed MOV/MKV/WebM through an LGPL FFmpeg build. The
build box has 20 GB of disk shared with the Android toolchains, and FFmpeg's value at export
is only its muxers (the codecs come from MediaCodec either way).

## Decision
- **Video encoding stays on MediaCodec**, chosen per device from the codec list the app
  reports (hardware first, then the platform's software encoders, which every Android 8+
  device ships for H.264 and VP9). HEVC Main10 is offered where an encoder lists it; the
  composite is still 8-bit, so 10-bit is a banding-free encode of SDR (BT.709), not HDR.
  HDR output needs a float pipeline and is deferred.
- **Containers are written in Rust** (crate `mz-encode`): MP4 keeps `AMediaMuxer`; MOV is
  an ISO-BMFF writer; MKV and WebM are one Matroska writer. Transparent WebM carries the
  alpha plane as a second VP9 stream in `BlockAdditions` (the layout browsers and FFmpeg
  read).
- **Images and audio are encoded in Rust**: GIF with a median-cut palette (global or per
  frame), optional Floyd–Steinberg dithering, delays that keep the exact running time in
  centiseconds, and loop count; animated WebP from lossless frames in a hand-written RIFF
  container; PNG/JPEG stills (PNG keeps alpha); PNG sequences zipped without recompression;
  WAV and FLAC for audio-only. AAC audio-only goes through MediaCodec into an `.m4a`.
- No FFmpeg in the export path; the software *decode* path (P5) is unaffected.

## Consequences
- Every container and image writer is host-testable with byte-level round trips.
- Codec availability differs per phone; the export screen lists only what the device reports.
