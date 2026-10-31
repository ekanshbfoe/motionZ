# Dependency register

Every direct dependency, with its licence and why it was chosen (ADR-0013). Transitive Rust licences are enforced by `cargo deny check` (`engine/deny.toml`).

## Rust (engine)

| Crate | Version | Licence | Used by | Why |
|---|---|---|---|---|
| flutter_rust_bridge | =2.13.0 | MIT | mz-ffi | Generated Dart↔Rust bindings, streams and async (ADR-0002) |
| png | 0.17 | MIT/Apache-2.0 | mz-testkit (tests only) | Reads and writes golden images |
| serde | 1 | MIT/Apache-2.0 | mz-time and model crates | Serialisation derive for the document format |
| uuid | 1 (v4, serde) | MIT/Apache-2.0 | mz-model | Stable random ids for projects, elements and media (ADR-0008) |
| serde_json | 1 | MIT/Apache-2.0 | mz-format, mz-effects (effect presets); dev-dependency elsewhere | JSON document codec |
| serde_path_to_error | 0.1 | MIT/Apache-2.0 | mz-format | Reports the JSON path of a decoding error |
| sha2 | 0.10 | MIT/Apache-2.0 | mz-format | Content hashes for media (ADR-0010) |
| zip | 2 (deflate only) | MIT | mz-format | `.mzp` packages |
| glow | 0.16 | MIT/Apache-2.0/Zlib | mz-gpu | Thin OpenGL ES 3 bindings (ADR-0003) |
| khronos-egl | 6 (dynamic) | MIT/Apache-2.0 | mz-gpu | EGL contexts on Android and on the host (Mesa) |
| libloading | 0.8 | ISC | mz-gpu | Loads libEGL at runtime |
| ndk | 0.9 (media, api-level-26) | MIT/Apache-2.0 | mz-media, mz-export (Android) | Safe wrappers for ImageReader, hardware buffers, media formats, native windows |
| ndk-sys | 0.6 | MIT/Apache-2.0 | mz-ffi, mz-media (Android) | Raw NDK bindings: MediaExtractor, MediaCodec, MediaMuxer, ANativeWindow |
| jni | 0.21 | MIT/Apache-2.0 | mz-ffi (Android) | JNI entry points for the preview surface |
| anyhow | 1 | MIT/Apache-2.0 | mz-ffi | Errors surfaced to Dart as exceptions |
| image | 0.25 (png, jpeg, webp, gif) | MIT/Apache-2.0 | mz-media | Decodes imported still images |
| rtrb | 0.3 | MIT/Apache-2.0 | mz-player | Lock-free ring buffer between the mixer thread and the audio callback |
| lyon | 1.0 | MIT/Apache-2.0 | mz-vector | Path building and fill/stroke tessellation (ADR-0007) |
| file_picker (Dart) | 13 | MIT | app | System picker for importing photos and videos |
| rustybuzz | 0.20 | MIT | mz-text | Text shaping (kerning, ligatures, complex scripts) |
| ttf-parser | 0.25 | MIT/Apache-2.0 | mz-text | Glyph outlines and variable-font axes |
| Inter font | 4.x | SIL OFL 1.1 | engine/assets/fonts | Bundled UI and default text font (licence alongside) |
| toml | 0.8 | MIT/Apache-2.0 | mz-effects | Effect manifests |
| roxmltree | 0.20 | MIT/Apache-2.0 | mz-effects | Reads Gold effect XMLs (ADR-0024) |
| miniz_oxide | 0.8 | MIT/Apache-2.0/Zlib | mz-effects | Packs the embedded Gold effect XMLs |
| unicode-bidi | 0.3 | MIT/Apache-2.0 | mz-text | Bidirectional text levels and reordering (UAX #9) |
| unicode-linebreak | 0.1 | Apache-2.0 | mz-text | Line break opportunities (UAX #14) |
| unicode-segmentation | 1 | MIT/Apache-2.0 | mz-text | Grapheme clusters for font fallback (UAX #29) |
| Noto Color Emoji (COLRv1) | 2.x | SIL OFL 1.1 | engine/assets/fonts | Bundled vector colour emoji, identical on every device (licence alongside) |
| Material Symbols (svg-400, rounded, filled) | 0.48.0 | Apache-2.0 | mz-vector `shapes/icons.rs` | 92 picture shapes, converted to path data by `tools/shapes/icons.py`; licence in `app/assets/licenses` and the app's licence page |
| proptest | 1 | MIT/Apache-2.0 | dev-dependency | Property tests for time maths, easing and format round-trips |

## Dart / Flutter (app)

| Package | Version | Licence | Why |
|---|---|---|---|
| flutter_rust_bridge | 2.13.0 | MIT | Runtime half of the generated bindings |
| path_provider | ^2.1 | BSD-3-Clause | Resolves app files and cache directories for the per-user storage layout |
| integration_test (SDK) | — | BSD-3-Clause | On-device tests driven by Test Lab |
| flutter_lints (dev) | ^6.0.0 | BSD-3-Clause | Static analysis rules |
| Archivo font | variable (wdth, wght) | SIL OFL 1.1 | Display and UI type of the redesign (ADR-0021); bundled in `app/assets/fonts` with its licence |
| url_launcher | ^6.3 | BSD-3-Clause | Opens the feedback email and Follow-us links (P15 Settings); no network access of its own |

## Build tools (not shipped)

| Tool | Licence | Why |
|---|---|---|
| cargo-ndk 4.1 | MIT/Apache-2.0 | Builds the engine for Android ABIs |
| flutter_rust_bridge_codegen 2.13 | MIT | Generates bindings |
| cargo-deny 0.20 | MIT/Apache-2.0 | Licence and advisory gate |
