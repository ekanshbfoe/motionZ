# Progress log

Updated at the end of every work session (PLAN.md §0).

## Phase status

| Phase | Host gate | Device gate | Notes |
|---|---|---|---|
| P1 Toolchain and scaffolding | ✓ 2026-10-23 | n/a | Debug APK with 3 ABIs; FRB `ping`/`engine_version`; ADR-0001…0014; service seams |
| P2 Testing pipeline | ✓ 2026-10-23 | ✓ smoke (2 virtual) | Test Lab runner, ledger and queue; integration harness; mz-testkit goldens; phone scripts. Mesa headless EGL context moves to P4 with `mz-gpu` |
| P3 Engine foundations | in progress | n/a | |

## Device findings
None yet.

## Test Lab quota
| Date (Pacific) | Virtual | Physical | Notes |
|---|---|---|---|
| 2026-10-22 | 2 | 0 | smoke: boot + ping passed on API 26 and 35 |

## Session log
### 2026-10-23
- Phase 0 verified: gcloud signed in, project `motionz-01`, Testing and Tool Results APIs enabled. Test Lab virtual devices are ARM images.
- Toolchain: Flutter 3.47.7, Android SDK 36, NDK 28.2, Rust 1.99 with Android targets, cargo-ndk, FRB 2.13, cargo-deny, Mesa EGL/GLES.
- First Test Lab smoke run passed (`test-reports/20261023-060816-smoke.md`); boot 0.6–1.2 s on virtual devices.
- Verified raw TCP through a Cloudflare quick tunnel with no account; phone scripts use it.
- Replaced FRB's cargokit with a cargo-ndk Gradle task (ADR-0002) after cargokit's armv7 C-compiler setup failed.
