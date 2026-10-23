# ADR-0013: Dependency licence policy

Status: accepted (2026-10-23)

## Decision
- **Allowed:** MIT, Apache-2.0, BSD-2/3, ISC, Zlib, Unicode, MPL-2.0 (file-level), and OFL for fonts.
- **LGPL:** only as separately loaded shared libraries, with notice and a source offer.
- **Banned:** GPL and AGPL in the shipped app.
- **Enforcement:** `cargo deny` (`engine/deny.toml`) for Rust and a review for Dart packages. Each dependency is recorded in `docs/deps.md`.
- **Clean room:** no code, assets, shaders or data from the analysed APK enter the codebase; `engine_blueprint/` is used only as a behaviour spec.
