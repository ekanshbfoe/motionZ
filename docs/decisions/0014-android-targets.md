# ADR-0014: Android targets

Status: accepted (2026-10-23)

## Decision
- Application ID `app.motionz` (owner choice).
- minSdk 26 (AAudio, half-float targets, about 97% of active devices); targetSdk is Flutter's current default.
- ABIs: `arm64-v8a`, `armeabi-v7a` (old low-end phones) and `x86_64`. Test Lab's virtual devices are ARM images, so x86_64 serves only x86 devices and Chromebooks.
- Per-ABI split APKs are used for distribution through GitHub releases.
