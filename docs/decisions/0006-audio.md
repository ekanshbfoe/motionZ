# ADR-0006: Audio stack

Status: accepted (2026-10-23)

## Decision
- Output through AAudio (API 26+, `ndk` crate) on a real-time thread.
- f32 mixing in Rust.
- Resampling with `rubato`.
- Time-stretch with the Sonic algorithm.
- The audio output's timestamped position is the master clock for preview.
