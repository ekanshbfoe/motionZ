# motionZ master build plan (Phase 2)

This is the plan for building motionZ from scratch. motionZ is a mobile motion-graphics and video editor with a **Flutter UI** and a **Rust engine**. The behaviour spec is `engine_blueprint/` (Phase 1). This file describes how it gets built.

## 0. Ground rules

| Rule | How it is applied |
|---|---|
| Clean room | The blueprint docs describe *behaviour* only. No decompiled code, Alight Motion assets, effect XML, shaders, the device CSV or strings are copied. Effects, shapes, icons and fixtures are all original. |
| Budget $0 | Only open-source libraries, on-device processing, Firebase Spark (Test Lab only) and the Cloudflare free tier. There is no backend in v1, no paid API and no Play Store fee: builds are distributed as GitHub releases and APKs. **Licences:** permissive (MIT, Apache-2.0, BSD, Zlib, OFL fonts) by default; LGPL only as separately loaded `.so` files (e.g. FFmpeg); no GPL/AGPL in the shipped app. |
| Quality first, no size limit | Rendering quality and feature completeness come first. **There is no app-size limit**: heavy, high-quality libraries are allowed, and so is a large APK (1 GB+). "Fast and lean" still applies to **runtime** behaviour (frame times, memory, export speed, battery), not to download size. Every dependency is recorded in `docs/deps.md` with its licence and the reason it was chosen. |
| Future accounts | v1 is offline with no login, but the code must never assume that. Every cloud-shaped concern (identity, sync, storage, entitlements, remote config) sits behind an interface with a local implementation (§1.1). Adding a backend later means adding implementations, not rewriting. |
| Commits | One logical change per commit, with conventional messages. Author: Ekansh. **No Co-Authored-By, session links or AI attribution, ever.** Push after each green step. |
| Evidence | Each feature cites the blueprint section it implements (`spec: 16 §5.3`) in the PR or commit body or in code comments where useful. |
| Stop-and-ask | I stop and ask only for: anything that costs money, legal or licensing calls (e.g. an AM project importer), store or publishing actions, release signing keys, or deleting the user's data or repos. Everything else is decided autonomously and logged in `docs/decisions/` (ADRs). |
| Progress log | `PROGRESS.md` is updated at the end of every work session: what's done, what's next, any blockers, and Test Lab quota used. |

## 1. Architecture decisions (made now, recorded as ADRs in P1)

| Area | Decision | Why |
|---|---|---|
| Layering | Flutter = UI shell and gestures only. Rust = document model, undo, render, decode, audio, export and the performance governor. The document's source of truth lives in Rust; Dart gets immutable view snapshots and sends commands. | One engine, testable on the host. The UI can't desync from the engine. |
| Dart↔Rust bridge | `flutter_rust_bridge` v2 (MIT) for commands, queries and event streams. A thin Kotlin plugin handles Android-only APIs (Surface, MediaStore, SAF, thermal, foreground service). | Generated, type-safe bindings. Streams cover progress and timeline events. |
| Preview display | Kotlin creates a Flutter `SurfaceProducer` → its `Surface` is passed through JNI → Rust calls `ANativeWindow_fromSurface` → the Rust render thread owns the EGL context and swaps directly into Flutter's `Texture` widget. | Zero copies and no pixel transfer through Dart. Works with Impeller and Skia. |
| GPU API | **OpenGL ES 3.0 baseline** via `glow` + `khronos-egl`, behind a `GpuBackend` trait. A Vulkan backend stays optional and later, only if profiling justifies it. | GLES3 runs on every Android 8+ device, including old low-end ones. Zero-copy decoder import (`AHardwareBuffer`/`SurfaceTexture` → `EGLImage` → OES texture) is mature there and messy under wgpu. Binary size is small. The same code runs on the host with Mesa for golden tests. |
| Video decode | **Primary:** NDK `AMediaExtractor` + `AMediaCodec` (via the `ndk` crate) decoding into `AImageReader` buffers → EGLImage, for zero-copy hardware decoding. **Fallback and extra formats:** an LGPL FFmpeg build (`libavcodec`/`libavformat`/`libswscale`, shipped as separate `.so` files, with `dav1d` for AV1 and `libvpx` for VP8/VP9) for anything the device's hardware can't decode: ProRes, DNxHR, old or odd containers, 10-bit sources on old phones, and corrupt-index files. | The hardware path is fastest. The software path means any file the user imports works, on any phone. |
| Encode | `AMediaCodec` encoder (H.264 high, HEVC Main/Main10 when supported, AV1 when hardware supports it) with an input Surface; `AMediaMuxer` for MP4. Audio: AAC via MediaCodec, plus FLAC/PCM WAV for audio-only export. **Software fallback** when hardware rejects a configuration: `openh264` (BSD) for H.264, plus FFmpeg muxing (MOV/MKV/WebM with `libvpx`). | Hardware for speed; software so export never fails because of one phone's encoder limits. |
| Colour pipeline | Render and composite in **RGBA16F (half float)** wherever the GPU supports `EXT_color_buffer_half_float` (almost all GLES 3.1+ phones and most 3.0 ones), with correct sRGB↔linear handling where effects need it and dithering on the final 8-bit output. Phones without half-float use RGBA8 with dithering. 10-bit HDR (HLG/PQ) import, and HEVC Main10 export where the encoder supports it. | Removes banding in gradients, blurs and glows. Quality is the priority. |
| Scaling / resampling | High-quality GPU scaling (Lanczos-3 / bicubic shaders) for media layers and export downscaling; `rubato` sinc resampling for audio. | Sharper output than bilinear. |
| Audio | AAudio output (API 26+) through the `ndk` crate on a dedicated real-time thread. Mixing in Rust (f32). Resampling with `rubato` (MIT). Time-stretch with the Sonic algorithm (Apache-2.0 C, about 1 kLOC, vendored) or a Rust port. The audio clock is the master clock. | Lowest latency, small, no Oboe C++ dependency. |
| Vector | `lyon` (tessellation, MIT/Apache) + GPU triangles + MSAA (4× on capable tiers, analytic coverage fallback). | Replaces NanoVG with pure Rust. |
| Text | `rustybuzz` (shaping), `ttf-parser` (outlines) → glyph paths through the vector pipeline; glyph atlas cache for small static text. Fonts: bundled OFL set + on-demand Google Fonts download (free, OFL). | Deterministic output on every device, and complex scripts work. |
| GIF / images | `gif` + `color_quant` (NeuQuant, MIT) + `png` + `image` (only the jpeg/png features). | Permissive and small. |
| Scripting | Part of the full feature set (P14), no longer optional. `rquickjs` (QuickJS, MIT) by default for its fast startup and small per-script memory. V8 (via `rusty_v8`) is an allowed upgrade if expression-heavy projects need JIT speed; the choice is made by a benchmark in P14 and recorded as an ADR. | Size no longer rules V8 out; performance decides. |
| Project format | Original versioned JSON document (`serde`), canonical output, migrations. `.mzp` package = zip + manifest + media. **No AM XML writer.** An AM importer is an owner and legal decision (stop-and-ask). | Matches blueprint doc 26 §3.4. |
| Undo | Persistent document (structural sharing via `Arc` + `im` collections) → snapshot undo with a byte budget set by the device tier. | Cheap snapshots, matching original semantics (05 §1, 11 §4). |
| Flutter state | `ChangeNotifier`/`ValueListenable` + a small store over the FRB streams, with dependency injection at the app root (§1.1). The timeline and canvas overlays are custom `RenderObject`s/`CustomPainter`s. Routing via `go_router`, so auth callbacks and deep links can be added later. | 60/120 fps scrolling; services can be swapped. |
| Android | minSdk **26** (Android 8), targetSdk latest. ABIs: `arm64-v8a`, `armeabi-v7a` (old low-end phones), `x86_64` (Test Lab virtual devices). Split APKs per ABI. R8 on for speed and obfuscation-safe reflection rules, not to save size. | Covers about 97% of active devices. |
| Accounts, billing, analytics, cloud | **Not switched on in v1** ($0, no backend), but **built as seams** (§1.1). v1 uses a local "guest" identity and local implementations. Crash reports are written locally to a log file with a "share log" button. | Budget now, accounts later without a rewrite. |
| Templates / feed | Not in v1 (needs a backend). Local "starter projects" are bundled instead. The project gallery code takes a `TemplateSource` interface, so a cloud source can be added later. | Budget now, extensible later. |
| Content packs | Fonts, effects, LUTs, shapes and starter projects are versioned **content packs** (bundled in v1). They have the same format whether bundled or downloaded later. | Large high-quality content now; downloadable packs later without code changes. |

### 1.1 Future-proofing for accounts and cloud

The engine (Rust) never knows about users or networks. Everything account-shaped lives in the Dart `data/` layer behind interfaces, injected at the app root.

| Interface (Dart) | v1 implementation | Later (examples; free tiers exist) |
|---|---|---|
| `AuthService` (current user stream, sign-in/out, tokens) | `LocalGuestAuth`: one permanent local guest user | Firebase Auth, Supabase Auth, or own OIDC |
| `UserProfileRepository` | Local JSON | Firestore / Postgres |
| `ProjectRepository` (list, open, save, delete, observe) | `LocalProjectRepository` on disk | A `SyncingProjectRepository` wrapping the local one (offline-first) |
| `MediaStore` (content-addressed blobs) | Local blob store keyed by SHA-256 | Plus cloud object storage (upload, download by hash) |
| `SyncService` | `NoopSync` | Revision-based sync with conflict handling |
| `EntitlementService` (features a user may use) | `AllFeaturesUnlocked` | Server-verified entitlements or Play Billing |
| `RemoteConfig` / feature flags | Local defaults file | Firebase Remote Config or own endpoint |
| `Analytics` / `CrashReporter` | Local log only | Opt-in provider |
| `TemplateSource`, `ContentPackSource` | Bundled assets | CDN / storage bucket |

Data-model rules that keep sync and accounts possible later (applied from P3):
- Every project, element, media item and content pack has a **stable UUID**, not just a list position.
- Projects carry `createdAt`, `modifiedAt`, a monotonically increasing `revision`, `deviceId`, an optional `ownerId` and a format version.
- Media are referenced by **content hash** (SHA-256) plus a local URI, so they can be deduplicated and uploaded later.
- Storage is namespaced per user (`files/users/<userId>/projects/…`). v1 uses `userId = "local"`. A test proves the guest data can be moved to a signed-in user.
- No global singletons for services. Network access only goes through one `HttpClient` abstraction, added when the first network feature lands.
- Settings are split into device settings and user settings, so user settings can sync later.

### Repository layout

```
motionZ/
  app/                      Flutter app (Dart UI) + android/ host + Kotlin plugin
    lib/ (core/, design/, data/{auth,projects,media,sync,entitlements,config}/ ← service interfaces + local impls (§1.1),
          features/{home,editor,timeline,panels,export,settings}/)
    android/app/src/main/kotlin/…/engine/ (SurfaceProducer, MediaStore, SAF, thermal, FGS)
    integration_test/
  engine/                   Rust workspace
    crates/
      mz-time       integer-ms time, rational fps, frame maps, speed curves
      mz-model      document, elements, tracks, easing, modifiers
      mz-format     JSON codec, migrations, .mzp packages
      mz-edit       commands, selection, undo/redo, autosave
      mz-perf       device profile, benchmark, QualityPolicy, governor   ← dynamic scaling
      mz-gpu        GpuBackend trait, GLES3 impl, texture pool, program cache, EGL
      mz-vector     lyon paths, strokes, shapes, masks
      mz-text       shaping, layout, glyph cache, fonts
      mz-effects    effect format, registry, param eval, shader prelude
      mz-render     compositor, blend modes, recursion, effect passes
      mz-media      probe, decoder pool, thumbnails, proxies, image/GIF input
      mz-audio      graph, mixer, resampler, stretch, AAudio out, waveforms
      mz-player     preview clock, frame scheduling, vsync pacing
      mz-export     encoder/muxer, GIF, PNG/JPEG, export scheduler, checkpoints
      mz-ffi        flutter_rust_bridge API surface (the only public API)
      mz-testkit    fixtures, golden comparison (SSIM + max delta), synthetic media
    effects/        original effect sources (manifest + GLSL), compiled to a bundle at build time
  tools/            build, test lab, quota ledger, golden update, size report
  scripts/          env, toolchain, phone bridge (manual)
  docs/             ADRs, deps.md, test-matrix.md
  engine_blueprint/ Phase 1 spec (read-only reference)
```

## 2. Dynamic performance architecture (the core mandate)

The key idea: **preview adapts, export does not.** Every device produces the same pixels for the same project at the same export settings. Only *how fast* and *how* the work is scheduled changes.

### 2.1 Device profile (static, cached per build fingerprint)
`mz-perf::DeviceProfile` is built from:
- **Memory:** total RAM, `isLowRamDevice`, `memoryClass`, `largeMemoryClass`.
- **CPU:** core count and big/LITTLE clusters (from `cpufreq/cpuinfo_max_freq`) to pin threads to big cores.
- **GPU:** GL renderer/vendor, `MAX_TEXTURE_SIZE`, `MAX_RENDERBUFFER_SIZE`, MSAA samples, fragment `highp` support, `EXT_color_buffer_half_float`, framebuffer fetch / blend-equation-advanced.
- **Codecs:** `MediaCodecList` → hardware vs software decoders and encoders per mime, supported sizes and frame rates, `getMaxSupportedInstances`, and `PerformancePoint`s (API 29+).
- **Platform hints:** `MediaPerformanceClass` (API 31+), display refresh rate.

### 2.2 Micro-benchmark (lazy, ≤ 3 s, once, cancellable)
This runs on first project open, not at first launch:
- GPU fill/blur passes at 1080p.
- Decode throughput at 720p, 1080p and 4K with the device's own codecs (synthetic clips are generated on-device by the encoder, so there are no bundled assets).
- How many parallel decoders it can sustain.

The results produce a **continuous capability score** per resource (GPU, decode, CPU, memory). It is not a single 3-tier label.

### 2.3 QualityPolicy (pure function: profile + score + live state → knobs)
| Knob | Low end | High end |
|---|---|---|
| Preview render scale | 0.33–0.5 | 1.0 (native, up to display size) |
| Preview fps cap | 24–30 | project fps, up to 60 |
| Live video decoders | 1–2, plus proxies | up to the codec instance limit |
| Proxy generation | Automatic for > 720p, HEVC or high-bitrate sources | Only when the source exceeds decode capacity |
| Texture pool / undo budget | 64 MB / 16 MB | 512 MB / 128 MB |
| Effect preview LOD | Reduced blur taps and iterations in **preview only** | Full |
| MSAA | Off (analytic AA) | 4× |
| Worker threads | Big cores only, 2 | Big cores, up to 6 |
| Timeline thumbnail density/res | Sparse, 96 px | Dense, 192 px |

Every knob can be overridden from a hidden debug panel. Golden tests force **one fixed policy** for determinism.

### 2.4 Runtime governor (closed loop)
- **Inputs:** frame-time EWMA, missed vsync count, decoder underruns, audio xruns, `PowerManager` thermal status and `getThermalHeadroom` (API 30+), and `onTrimMemory`.
- **Outputs:** steps the preview scale through 1.0 → 0.75 → 0.5 → 0.33 with hysteresis (fast down, slow up), lowers the fps cap, sheds caches, pauses background proxy jobs.
- **Refine on idle:** when playback pauses, the current frame is re-rendered at full quality, so scrubbing stays smooth and still frames stay sharp.

### 2.5 Export scheduler (identical output, adaptive execution)
- Renders at the exact target resolution with the full-quality policy (`highp`, full effect LOD, originals rather than proxies).
- **Adapts only the execution:**
  - sequential vs parallel decoding (decoder budget);
  - **tiled rendering** when the output exceeds `MAX_TEXTURE_SIZE` or the memory budget;
  - backpressure between render and encoder;
  - thermal pauses;
  - software-encoder fallback when hardware rejects a configuration;
  - checkpoints: segmented MP4s are concatenated at the end, so a long export killed by the OS resumes from the last finished segment;
  - runs as a foreground service with a progress notification.
- **Proof test:** the same fixture is exported with a forced low profile and a forced high profile. The pre-encoder frame hashes must be **identical** (a CI gate on host and Test Lab).

### 2.6 Rendering cost controls
- Dirty-region and per-layer render caching: unchanged static layers are cached as textures, invalidated by a document revision hash.
- An effect-chain analysis merges compatible passes.
- One shared texture pool with size buckets.
- Shader programs are compiled lazily and warmed for the project's effects at open; they use the GL program binary cache where available.

## 3. Testing pipeline

### 3.1 Local on this server (every commit; unlimited)
- `cargo test` for all pure crates, plus property tests (`proptest`) for time, easing, retime and format round-trips, and fuzzing (`cargo-fuzz`) of the format decoder.
- **Host golden frames:** the same `mz-gpu` GLES code path rendering headlessly through Mesa llvmpipe (EGL surfaceless). This needs no GPU or KVM.
- `flutter test` for widget and golden tests of the UI components.
- `cargo deny` and a Flutter licence check (licence and advisory gate: no GPL/AGPL; LGPL only as separate `.so` files). The APK size is reported for information only; there is no size gate.
- These host tests are the **primary** gate for every commit. Device tests confirm results, they don't block coding.

### 3.2 Firebase Test Lab (autonomous, multi-day pace)
- **Free quota:** 10 virtual and 5 physical device runs per day (Spark plan). `tools/ftl/ledger` counts runs per Pacific-time day and spends up to about **12 runs a day** (for example 8 virtual + 4 physical), keeping a small reserve.
- **When the daily quota runs out, nothing stops.** Remaining device tests go into a persistent queue (`tools/ftl/queue.jsonl`: build, matrix, test, reason, priority). Work continues on code and host tests, and the queue drains first thing on the next quota day, highest priority first (gate tests, then regressions, then perf sweeps).
- Device results that arrive late are applied when they land. A failure opens a fix task (`PROGRESS.md` → "Device findings") and is fixed in whatever phase is current. It doesn't force a rollback of later phases unless it shows an architectural problem.
- **Matrices (`tools/ftl/matrices.yaml`):**
  - `smoke`: 1 virtual (x86_64, API 26 low-RAM profile) + 1 virtual (latest API). Launch, render, a 3-second export, then crash-free.
  - `lowend`: 1 physical, the oldest/cheapest available model (Mali/PowerVR, ≤ 3 GB).
  - `highend`: 1 physical, a recent Pixel or Galaxy.
  - `gpu-spread`: Adreno + Mali + Xclipse/PowerVR, physical. Only at phase gates.
- **Test types:**
  1. Instrumentation: Flutter `integration_test` built as an androidTest APK. It drives the app, renders fixtures, exports, and writes JSON plus frames to `/sdcard/Android/data/<pkg>/files/ftl/`.
  2. Robo crawl for crash discovery on UI phases.
  3. Perf scenario: frame-time histograms, decode fps, export speed and governor decisions logged as JSON.
- **Results:** `--directories-to-pull` plus `gcloud storage cp` of the results bucket → `tools/ftl/report` turns the run into a Markdown summary (pass/fail, golden diffs per GPU family, perf numbers) committed under `test-reports/`.
- **Cadence:** smoke runs on any day with device-relevant changes; low-end and high-end physical runs at the end of each phase; gpu-spread at P10, P12 and P16. Anything that doesn't fit today is queued for tomorrow.

### 3.3 Manual phone path (you, at the end): Cloudflare + wireless ADB
These scripts live in `scripts/phone/` and are written and dry-run during P2. You run them at the final milestone.
- **Phone side:** Termux runs `cloudflared` and publishes the phone's wireless-debugging port. The pairing step (`adb pair`) is done once.
- **Server side:** `cloudflared access tcp` creates a local listener → `adb connect 127.0.0.1:<port>` → `tools/deploy-phone.sh` installs the APK, launches it and collects logcat, perf JSON and exports.
- **Verified 2026-10-23:** raw TCP through a quick tunnel (`cloudflared tunnel --url tcp://…` + `cloudflared access tcp`) works with no account, so the scripts use quick tunnels.
- **Fallbacks, in order (all $0):**
  1. A named tunnel through Cloudflare Zero Trust private routing with the free WARP client (no domain needed).
  2. Tailscale (free personal plan), documented as an alternative.
- **Simplest fallback:** download the APK from a GitHub release and install it on the phone.

## 4. Phases

Each phase ends with a **gate** in two parts:
- **Host gate (blocking):** the exit criteria pass on the host, `PROGRESS.md` is updated and everything is pushed. The next phase can start.
- **Device gate (queued):** the stated Test Lab matrix runs as soon as quota allows, possibly days later. The phase is marked *Host ✓ / Device pending* until it passes. All device gates must be green before P16 ends.

Phases are ordered by hard dependencies; P9–P12 can partly interleave.

### P1: Toolchain and scaffolding
1. **Install:** Flutter stable; Android cmdline-tools, platform, build-tools and NDK (LTS r27); Rust targets `aarch64/armv7/x86_64-linux-android`; `cargo-ndk`; `flutter_rust_bridge_codegen`; Mesa EGL/GLES (host goldens); `cargo-deny`; gcloud (if not done in Phase 0); `cloudflared`.
2. **Disk:** keep SDKs, caches and builds on `/data` (about 9 GB of 17 GB free). Clean JADX and Ghidra intermediates if space is short; this is reversible from `scripts/decompile.sh`.
3. Create the monorepo layout (§1), with the Cargo workspace's release profile set to `lto="fat"`, `codegen-units=1`, `panic="abort"`, `strip=true` and `opt-level=3` (`"s"` for cold crates).
4. **Flutter app shell:** package `app.motionz`, Material 3 base theme, splash → empty home.
5. **FRB wiring:** a `ping()` and `engine_version()` round trip; Gradle runs `cargo ndk` for 3 ABIs and packages the `.so` files.
6. Write ADR-0001…0014 for §1 and §1.1, `docs/deps.md` and the `cargo deny` config.
7. **Service seams:** define the §1.1 Dart interfaces with their local implementations (`LocalGuestAuth`, `LocalProjectRepository`, `NoopSync`, `AllFeaturesUnlocked`, local `RemoteConfig`) and wire them through root DI. The app reads the current user from `AuthService` from day one.
8. **Optional CI:** GitHub Actions (free minutes on a private repo) running `cargo test`, `flutter analyze` and `flutter test` for a host-only check.
9. **Gate:** a debug APK builds for 3 ABIs; `ping` works in a host test.

### P2: Testing pipeline
1. `tools/ftl/`: run wrapper, matrices, quota ledger, results fetcher and report generator.
2. `integration_test` harness with an androidTest runner and on-device result writer; first test: app launches and Rust `ping` succeeds.
3. **First Test Lab run** (`smoke`), which proves the auth, upload, run, fetch and report loop end to end.
4. **Host test kit:** Mesa headless EGL context, golden comparator (max channel delta + SSIM), synthetic media generator (flash/beep clips).
5. Write `scripts/phone/`: `termux-setup.sh`, `phone-tunnel.sh`, `server-adb-bridge.sh`, `deploy-phone.sh`, `README.md`. Dry-run them on the server against a mock TCP service.
6. **Gate:** a Test Lab smoke report is committed in `test-reports/`.

### P3: Engine foundations (pure Rust)
1. `mz-time`: integer ms, rational fps, frame↔time maps (shared by preview and export), speed curves, integration and inversion (spec 06 §2, §8).
2. `mz-model`: scene, elements (shape, text, media, audio, drawing, group/nested, camera, null), transforms, tracks, keyframes (lifespan-fraction time, easing on the destination key), easing families, modifiers and animators (05, 06).
3. `mz-format`: JSON codec, canonical bytes, version and migrations, typed errors, `.mzp` packages with zip-slip guards (07, 08 used as concepts only).
4. `mz-edit`: command set, selection, snapshot undo with byte budget, atomic autosave (write temp → fsync → rename) (11 §4, 08 §2.1).
5. **Sync-ready identity** (§1.1): UUIDs for projects, elements and media; `createdAt`, `modifiedAt`, `revision`, `deviceId` and optional `ownerId` in the document header; media referenced by SHA-256 content hash; per-user storage root (`users/local/`).
6. **Tests:** proptest round-trip, locale-stable encoding, migration fixtures, fuzz target, kill-during-save simulation, and revision increments on every committed edit.
7. **Gate:** the suites pass; coverage is at least 85% on these crates.

### P4: GPU core and the preview surface
1. `mz-gpu`: `GpuBackend` trait, GLES3 implementation, EGL context on Android and the host, texture pool, FBO chain, program cache with binary cache, GL error and debug hooks.
2. Kotlin `SurfaceProducer` plugin → JNI → Rust render thread → Flutter `Texture`. Handles resize, background and foreground, and context loss.
3. `mz-render` v0: solid layers, image layers (decode with `image`), transform and opacity, premultiplied compositing, normal blend.
4. **Gate:** host goldens for transform and opacity; on Test Lab `smoke`, an animated square renders inside the Flutter UI with frame-time logs.

### P5: Media and MVP export (blueprint M1)
1. `mz-media`: probe (duration, rotation, fps, codec, HDR flag, colour space), decoder pool, `AImageReader` → EGLImage import, frame-accurate seek (sync frame → decode forward), thumbnail extractor.
2. **Software decode path:** FFmpeg (LGPL, separate `.so` files) + dav1d + libvpx, cross-compiled by a reproducible script (`tools/build-ffmpeg.sh`), uploading frames to textures. The decoder pool automatically falls back per file when hardware fails or doesn't support the format.
3. `mz-export` v0: Surface encoder + muxer, exact PTS from `mz-time`, rotation metadata, bitrate and profile clamps per codec caps, and the software encoder fallback (`openh264`).
4. **Gate:** export a one-layer video project to MP4 through both the hardware and the software path. Frame count and PTS are exact, and goldens at 3 timestamps match on host and on Test Lab `smoke` + `lowend`.

### P6: Dynamic performance architecture (§2)
1. `mz-perf`: `DeviceProfile` probes (Kotlin + Rust), micro-benchmark, capability scores, `QualityPolicy`, runtime governor, `onTrimMemory`/thermal hooks.
2. Proxy pipeline: background transcode to all-intra-ish 540p/720p proxies (MediaCodec), a proxy cache with an LRU byte budget, and transparent proxy/original switching (preview = proxy, export = original).
3. Export scheduler: tiling, decoder budget, backpressure, segment checkpoints with resume, foreground service.
4. Debug overlay showing tier scores, current scale, fps, dropped frames, decoder count and thermal state.
5. **Gate:** the identical-output test (forced low vs high profile gives identical frame hashes) passes on host and on `lowend` + `highend` physical. Governor logs show scale adaptation under load on `lowend`.

### P7: Player and audio (blueprint M2 player + M3)
1. `mz-player`: vsync-paced frame scheduler, look-ahead decode, frame dropping, and scrub mode (exact-frame rendering).
2. `mz-audio`: decode, mixer (gain tracks, fades, limiter), `rubato` resampling, Sonic time-stretch, loop, waveform generation feeding the timeline, and an AAudio output whose timestamp-anchored clock is the master clock.
3. AAC encoding plus muxing in export, with encoder priming handled.
4. **Gate:** the synthetic A/V sync suite (blueprint 26 §8.4) passes: within ±half a frame in export and ±1 frame in preview, with no drift over 10 minutes. Verified on Test Lab physical.

### P8: Editor UI (blueprint M4)
1. **Design system:** tokens (colour, type, spacing, radius, motion), dark-first theme, icon set (original SVG → Flutter font or vector), haptics, and accessibility (labels, sizes, contrast).
2. **Home:** project grid with thumbnails, create-project sheet (aspect presets, resolution, fps, background), rename, duplicate, delete with undo, sort, and search.
3. **Editor shell:** preview viewport (Texture), transport bar, layer list, bottom tool rail, panel host with sheets and keyboards, numeric input.
4. **Timeline** (custom `RenderObject`): tracks, clips, trimming, moving, reordering, multi-select, keyframe diamonds and drag, playhead scrub with haptic snaps, pinch zoom, snapping (playhead, clip edges, keyframes, markers), thumbnails and waveforms streamed from Rust.
5. **Canvas gizmos:** move, scale, rotate and anchor handles; safe areas; guides.
6. **Panels framework v1:** transform, opacity, blending, colour picker (HSV wheel, eyedropper, swatches), and the easing and graph editor.
7. **Media import:** the system photo picker (no storage permission on 33+) and SAF; relink of missing media.
8. **Tests:** widget goldens per component and an integration flow (create → add media → keyframe → export). Robo crawl on Test Lab.
9. **Gate:** the end-to-end flow passes on `smoke` + `lowend`; no jank in timeline scrolling (frame-time stats) on `lowend`.

### P9: Vector, shapes, drawing and text (blueprint M5)
1. `mz-vector`: paths, fills, strokes (caps, joins, dashes), end decorations, parametric shapes (about 15 original ones), boolean-free masks via stencil, borders, shadow and glow.
2. Freehand drawing layers: brush and eraser, pressure, smoothing.
3. `mz-text`: font manager (bundled + downloaded Google Fonts + user-imported), shaping, line breaking, alignment including justify, spacing, per-character animation hooks, emoji fallback.
4. UI: shape picker, path editor, text editor panel, font browser.
5. **Gate:** goldens for every shape, stroke and text-alignment option; `lowend` perf stays within budget.

### P10: Effects system and library v1 (blueprint M6)
1. Effect format: a manifest (params, passes, buffers, iterations) plus GLSL ES 3.0 with an original prelude. It is compiled and validated at build time into a compact bundle, and every effect is checked against `glslangValidator` in CI.
2. `mz-effects` and the render integration: parameter evaluation over time, multi-pass graphs, ping-pong buffers, preview LOD hooks.
3. All 29 blend modes: fixed-function where possible, backdrop-read shaders otherwise. Clipping masks and track mattes.
4. **Original effect library: 60+ effects in P10, growing to 150+ across P11–P16 as content work.** Starting categories:
   - **Blur:** gaussian, directional, radial, zoom.
   - **Colour:** curves, levels, HSL, tint, LUT (.cube import).
   - **Distort:** wave, twirl, bulge, displacement.
   - **Stylise:** glow, edge, posterise, halftone, glitch, RGB split, noise/grain, vignette.
   - **Generate:** gradient, checker, fractal noise.
   - **Transitions:** wipes, dissolves, zoom.
   - **Time:** echo, posterise time.
5. Effects browser UI with live thumbnails rendered by the engine (cached), and a per-effect param panel generated from the manifest.
6. **Gate:** every effect has a golden plus a min/max parameter sweep, the GPU spread matrix passes on physical devices, and preview LOD vs export output differs only in preview.

### P11: Composition depth (blueprint M7)
1. Groups and nested scenes (precompose modes), recursive rendering with cache.
2. Parenting, null objects, camera (perspective, depth, fog, focus blur), 3D transforms.
3. Retime: speed ramps, freeze, reverse, time remap (spec 06 §8–9); repeat and time effects.
4. Text animators (range selectors).
5. **Gate:** nested-render goldens and retime tables pass; deep-nesting perf stays within budget on `lowend`.

### P12: Export suite and sharing (blueprint M9)
1. Export screen:
   - **Formats:** MP4 H.264/HEVC (8-bit and 10-bit HDR where supported), AV1 where hardware supports it, MOV/MKV/WebM (VP9) via FFmpeg, GIF, animated WebP, PNG/JPEG still, PNG sequence (zip), transparent PNG and transparent video (WebM VP9 with alpha), and audio-only (AAC, FLAC, WAV).
   - **Quality:** up to 4K60 where the device can encode it (slower software or tiled paths on weaker devices rather than a lower ceiling), high-bitrate "master" presets.
   - **Settings:** resolution, fps, bitrate presets; an estimated size and time from the benchmark.
2. Save to MediaStore (no storage permission), the system share sheet, a re-export cache, and a notification with progress and cancel.
3. GIF pipeline: palette per frame or global, dithering option, exact delays and loop extension (fixes the blueprint 26 §5.2 quirks).
4. **Gate:** the export matrix (format × resolution × device) passes on Test Lab physical low-end and high-end; resume-after-kill works.

### P13: Platform features (blueprint M10, $0 subset)
1. `.mzp` package export and import (share a project with its media), open-with intent filters, starter projects.
2. **Settings:** quality preferences (auto, or a manual tier override), cache management (proxies, thumbnails), language and theme.
3. Localisation framework (ARB), English first, then the top locales.
4. Local crash and diagnostics log, with an opt-in "share diagnostics".
5. **Account readiness check:** a test backend implementation (in-memory fake) of `AuthService`/`SyncService`/`MediaStore` proves that sign-in, guest → user data migration, and sync of a project and its media work through the seams without touching the engine or UI code.
6. **Stop-and-ask items, not switched on without your decision:** a real backend and logins, cloud backup, monetisation, templates and feed, and an AM project importer (legal).

### P14: Scripting (blueprint M8)
- A scripting runtime with budgets (time and memory), an expression and script-effect API, and native built-ins for path-follow, morph and shake.
- QuickJS vs V8 is chosen by a benchmark on low-end and high-end devices (startup, memory, per-frame cost) and recorded as an ADR.

### P15: UI redesign (usability pass)
Until this phase, each phase ships working but plain UI for its features; only real UI bugs are fixed along the way. Usability feedback from your phone tests is collected in `PROGRESS.md` (Usability notes) and acted on here, once the feature set is complete.
The approved design lives on the design canvas (https://claude.ai/artifact/KfL8Nj1F1gBcK8sJYPM7Rq, rows 7–13); the canvas is the reference for every screen below.
1. **Design system v2 (ADR-0021):** orange accent (`#FF7A1A`) on warm near-black, dark and light token sets as a theme extension, Archivo for display type, spring motion that honours Reduce motion; a component kit (segmented pills, tiles, slab buttons, chips, swatches, picker sheet, property row, number keypad, shared colour picker); the editor stays dark unless the user turns that off.
2. **App shell:** a floating four-tab nav (Home · Projects · Templates · Settings).
   - **Home:** quick-start squares (the starter projects), the New Project slab (long-press: new or import) and a Recent strip whose "View all" switches to Projects.
   - **Projects:** import, search with scopes and highlighted matches, a Projects · Groups · Elements filter, sort, a dated feed with thumbnails, and groups as folders that expand in place.
3. **Build Sheet:** Project or Element; frame tiles ("Story 9:16"…) with an inline custom size, resolution and frame-rate pills, background swatches (transparent included), and group chips with an inline new group. No length row.
4. **Editor:** one context dock (Add tiles · Edit tiles per layer kind · a panel per tool mode), selection chips and snap guides on the canvas, a centred playhead with orange selection and trim handles, and ghost rows on an empty timeline.
5. **Inspector:** property tiles open focused pages (Transform & 3D, Fill & Colour, Outline & Shadow, Blend & Clip, Motion, Text, Speed & Volume, Camera, Effects stack); drag up for every section; a keypad for any value.
6. **Pickers:** one sheet design for Media (system photo picker, files), Shapes, Text, Audio (your own files), Effects (categories, then a list with a live preview before adding), Fonts, Colour and My elements.
7. **Export ("Render Bay"):** format tiles, pills, Advanced with reasons for impossible combinations, estimate and presets; progress with the live frame, stages and the project's own timeline as the bar; hold to cancel; a finish moment; Done with looping playback; resume and failure-with-fixes screens.
8. **Settings and support:** studio card, appearance tiles, storage bar, feedback by email or GitHub, privacy and terms reader, follow-us links (hidden until links exist).
9. **Onboarding ("Zero-G Studio"):** physics tool pills and a tilted 3D card field together, gravity that follows the phone, a feature showcase and a morph into the New Project slab; at most 15 s, skippable, shown once.
10. **Engine additions (ADR-0020), additive and backward-compatible:** a project kind (project or element) in the header, a local library index with groups, `opened_at` and size in summaries, project thumbnails cached by revision, inserting an element as a nested scene, and export progress with stages, bytes, a low-resolution live frame and classified failures.
11. **Build order** (one atomic commit each, the app working after every one): decisions → engine library → export observability → design system → shell, Home, Projects, Templates → Build Sheet → editor → inspector → pickers → export → settings → onboarding → colour lint, accessibility, translations, integration test, device runs.
12. **Stop-and-ask:** the final privacy and terms wording, the feedback address and the social links; each is built behind config and hidden until you supply it.
13. **Gate:** widget tests and goldens for every redesigned screen at phone and tablet sizes (light as well where the light theme applies), the end-to-end integration test covering the new flows, and your sign-off on a phone build.

### P15.5: Effects library
Every visible Gold Motion 7.0.2 effect (1,455) with the same settings, a browser for beginners and pros, checked mostly on the host. Plan: `docs/plans/effects-library.md`; decision: ADR-0024. Branch `feat/effects`.
- **Gate:** every effect compiles and renders non-blank on the host sweep, the on-device compile run passes on the physical pair, goldens per category, and your sign-off on a phone build.

### P16: Hardening and release candidate (blueprint M11)
1. Performance budgets enforced via the Test Lab perf scenario (§11): cold start, preview fps, export speed and memory peaks per tier.
2. Robustness: kill during save or export, low storage, missing media, GL context loss, OOM, and interrupted audio focus (calls, Bluetooth switches).
3. Packaging: per-ABI splits and R8 (for speed, not size). If the APK becomes very large, content packs move to on-first-run downloads from GitHub releases (still $0); that's optional, since size is not a constraint.
4. Accessibility pass, then a final `gpu-spread` matrix and a 3-hour Robo crawl spread over days.
5. Release build signed with a keystore you create and own (stop-and-ask), published as a GitHub release with the APKs.
6. **Gate:** release-candidate criteria (§11) are met, and every queued device gate from P2–P15 is green.

### P17: Manual phone milestone (you)
- Run `scripts/phone/README.md` (Cloudflare tunnel + wireless ADB). I then push builds directly to your phone, collect logs and perf data, and fix what we find.

## 5. Dependency graph

```
P1 → P2 → P3 → P4 → P5 → P6 → P7 ─┐
                       └→ P8 ─────┼→ P9 → P10 → P11 → P12 → P13 → P14 → P15 → P16 → P17
                                  └───────────────────────────────┘
```

## 6. Risks and mitigations

| Risk | Mitigation |
|---|---|
| No KVM on this server, so no local emulator | Host goldens via Mesa, plus Test Lab for every device behaviour. Instrumentation tests are kept small so the free quota covers them. |
| Test Lab quota (15 runs per day) | Not a blocker: host tests gate every commit, device tests are queued across days (§3.2), and several tests are batched into one instrumentation run. |
| Large native dependencies (FFmpeg, V8) slow builds on an 8 GB box | Build them once with pinned versions and cache the prebuilt `.so` files on `/data`; rebuild only when the version changes. |
| Accounts added later turn into a rewrite | §1.1 seams from P1, sync-ready IDs from P3, and a fake-backend test in P13. |
| SurfaceProducer / EGL lifecycle bugs across vendors | Early P4 gate on Test Lab virtual and physical devices; handle context loss and recreation explicitly. |
| MediaCodec vendor quirks (seek accuracy, color formats, encoder limits) | Capability probes, conservative configs, software codec fallback, a vendor quirk table built from Test Lab results. |
| 8 GB RAM / 4 vCPU build box | `CARGO_BUILD_JOBS=3`, Gradle heap of 2 GB, no parallel Gradle and cargo builds, sccache on `/data`. |
| Disk (17 GB free on `/data`) | SDKs and caches on `/data`, periodic cache pruning, JADX/Ghidra outputs removable. |
| Text and AA determinism across GPUs | Host-generated goldens per backend, tolerances per GPU family, `highp` everywhere in export. |
| Effect content workload | 60+ in P10, then grown steadily as a parallel content track (150+ by release); each effect needs a golden and a parameter sweep. |
| Licence contamination | `cargo deny` and a Flutter licence check in CI; LGPL only as separate `.so` files with its notice and source offer in the app's licence screen; no blueprint code or assets copied. |

## 7–10. (reserved for ADR index, glossary links, test matrix and release checklist, filled in during P1–P2)

## 11. Budgets (initial; refined by P6 data)

| Metric | Target |
|---|---|
| APK size | **No limit** (reported for information only) |
| Cold start to home | ≤ 1.0 s high-end, ≤ 2.5 s low-end (heavy libraries load lazily, not at startup) |
| Preview, reference project (3 video + 5 shapes + 5 effects, 1080p) | ≥ 30 fps on low-end (with adaptive scale), 60 fps on high-end at scale 1.0 |
| Export, 1080p30 reference | ≥ 1× real time on high-end; completes reliably on low-end (any speed) |
| Peak RAM in editor | ≤ 40% of the device's memory class |
| Crash-free sessions in Test Lab Robo + scenario runs | 100% |
| Identical-output gate | Pre-encoder frame hashes are equal across forced tiers |
