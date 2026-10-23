# motionZ master build plan (Phase 2)

This is the plan for building motionZ from scratch. motionZ is a mobile motion-graphics and video editor with a **Flutter UI** and a **Rust engine**. The behaviour spec is `engine_blueprint/` (Phase 1). This file describes how it gets built.

## 0. Ground rules

| Rule | How it is applied |
|---|---|
| Clean room | The blueprint docs describe *behaviour* only. No decompiled code, Alight Motion assets, effect XML, shaders, the device CSV or strings are copied. Effects, shapes, icons and fixtures are all original. |
| Budget $0 | Only open-source libraries under permissive licences (MIT, Apache-2.0, BSD, Zlib or OFL fonts; no GPL/AGPL in the shipped app), on-device processing, Firebase Spark (Test Lab only) and the Cloudflare free tier. There is no backend, no paid API and no Play Store fee: builds are distributed as GitHub releases and APKs. |
| Zero bloat | Every new dependency needs a written reason in `docs/deps.md`, giving its licence and its size cost. There are budgets for APK size, cold start and RAM (§11). |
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
| Video decode | NDK `AMediaExtractor` + `AMediaCodec` (via the `ndk` crate) decoding into `AImageReader` buffers → EGLImage. No FFmpeg. | Hardware decode and zero added size. FFmpeg would add 5–15 MB plus licence issues. |
| Encode | `AMediaCodec` encoder (H.264 baseline/high; HEVC when supported) with an input Surface; `AMediaMuxer` for MP4; AAC audio via MediaCodec. | Hardware encode and zero added size. |
| Audio | AAudio output (API 26+) through the `ndk` crate on a dedicated real-time thread. Mixing in Rust (f32). Resampling with `rubato` (MIT). Time-stretch with the Sonic algorithm (Apache-2.0 C, about 1 kLOC, vendored) or a Rust port. The audio clock is the master clock. | Lowest latency, small, no Oboe C++ dependency. |
| Vector | `lyon` (tessellation, MIT/Apache) + GPU triangles + MSAA (4× on capable tiers, analytic coverage fallback). | Replaces NanoVG with pure Rust. |
| Text | `rustybuzz` (shaping), `ttf-parser` (outlines) → glyph paths through the vector pipeline; glyph atlas cache for small static text. Fonts: bundled OFL set + on-demand Google Fonts download (free, OFL). | Deterministic output on every device, and complex scripts work. |
| GIF / images | `gif` + `color_quant` (NeuQuant, MIT) + `png` + `image` (only the jpeg/png features). | Permissive and small. |
| Scripting | Deferred (P14, optional). If built, `rquickjs` (QuickJS, MIT), feature-gated. | V8 would add about 20 MB, which breaks the bloat rule. |
| Project format | Original versioned JSON document (`serde`), canonical output, migrations. `.mzp` package = zip + manifest + media. **No AM XML writer.** An AM importer is an owner and legal decision (stop-and-ask). | Matches blueprint doc 26 §3.4. |
| Undo | Persistent document (structural sharing via `Arc` + `im` collections) → snapshot undo with a byte budget set by the device tier. | Cheap snapshots, matching original semantics (05 §1, 11 §4). |
| Flutter state | Plain `ChangeNotifier`/`ValueListenable` + a small store over the FRB streams. No large state framework. The timeline and canvas overlays are custom `RenderObject`s/`CustomPainter`s. | Zero bloat, 60/120 fps scrolling. |
| Android | minSdk **26** (Android 8), targetSdk latest. ABIs: `arm64-v8a`, `armeabi-v7a` (old low-end phones), `x86_64` (Test Lab virtual devices). Split APKs per ABI. R8 on. | Covers about 97% of active devices. |
| Accounts, billing, analytics, cloud | **None in v1** ($0, no backend). Crash reports are written locally to a log file with a "share log" button. Remote features stay behind interfaces (blueprint 26 §2.20–2.23) for later. | Budget and privacy. |
| Templates / feed | Not in v1 (needs a backend). Local "starter projects" are bundled instead. | Budget. |

### Repository layout

```
motionZ/
  app/                      Flutter app (Dart UI) + android/ host + Kotlin plugin
    lib/ (core/, design/, features/{home,editor,timeline,panels,export,settings}/)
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
- Size report (`tools/size-report`) and `cargo deny` (licence and advisory gate: no GPL/AGPL).

### 3.2 Firebase Test Lab (autonomous, quota-guarded)
- **Free quota:** 10 virtual and 5 physical device runs per day (Spark plan). `tools/ftl/ledger` counts runs per UTC-Pacific day and refuses to go over a budget of **8 virtual / 4 physical**, keeping a reserve for re-runs.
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
- **Cadence:** about one smoke run per working day; low-end and high-end physical runs at the end of each phase; gpu-spread at P10, P13 and P16.

### 3.3 Manual phone path (you, at the end): Cloudflare + wireless ADB
These scripts live in `scripts/phone/` and are written and dry-run during P2. You run them at the final milestone.
- **Phone side:** Termux runs `cloudflared` and publishes the phone's wireless-debugging port. The pairing step (`adb pair`) is done once.
- **Server side:** `cloudflared access tcp` creates a local listener → `adb connect 127.0.0.1:<port>` → `tools/deploy-phone.sh` installs the APK, launches it and collects logcat, perf JSON and exports.
- **Open question:** Cloudflare officially documents raw TCP (`access tcp`) for *named* tunnels; quick tunnels (`trycloudflare`) are documented as HTTP-only. P2 tests the quick-tunnel TCP path first because it needs no account.
- **Fallbacks, in order (all $0):**
  1. A named tunnel through Cloudflare Zero Trust private routing with the free WARP client (no domain needed).
  2. Tailscale (free personal plan), documented as an alternative.
- **Simplest fallback:** download the APK from a GitHub release and install it on the phone.

## 4. Phases

Each phase ends with a **gate**: its exit criteria pass on the host, the stated Test Lab matrix passes, `PROGRESS.md` is updated and everything is pushed. Phases are ordered by hard dependencies; P9–P12 can partly interleave.

### P1: Toolchain and scaffolding
1. **Install:** Flutter stable; Android cmdline-tools, platform, build-tools and NDK (LTS r27); Rust targets `aarch64/armv7/x86_64-linux-android`; `cargo-ndk`; `flutter_rust_bridge_codegen`; Mesa EGL/GLES (host goldens); `cargo-deny`; gcloud (if not done in Phase 0); `cloudflared`.
2. **Disk:** keep SDKs, caches and builds on `/data` (about 9 GB of 17 GB free). Clean JADX and Ghidra intermediates if space is short; this is reversible from `scripts/decompile.sh`.
3. Create the monorepo layout (§1), with the Cargo workspace's release profile set to `lto="fat"`, `codegen-units=1`, `panic="abort"`, `strip=true` and `opt-level=3` (`"s"` for cold crates).
4. **Flutter app shell:** package `app.motionz`, Material 3 base theme, splash → empty home.
5. **FRB wiring:** a `ping()` and `engine_version()` round trip; Gradle runs `cargo ndk` for 3 ABIs and packages the `.so` files.
6. Write ADR-0001…0012 for §1, `docs/deps.md` and the `cargo deny` config.
7. **Optional CI:** GitHub Actions (free minutes on a private repo) running `cargo test`, `flutter analyze` and `flutter test` for a host-only check.
8. **Gate:** a debug APK builds for 3 ABIs; `ping` works in a host test.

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
5. **Tests:** proptest round-trip, locale-stable encoding, migration fixtures, fuzz target, kill-during-save simulation.
6. **Gate:** the suites pass; coverage is at least 85% on these crates.

### P4: GPU core and the preview surface
1. `mz-gpu`: `GpuBackend` trait, GLES3 implementation, EGL context on Android and the host, texture pool, FBO chain, program cache with binary cache, GL error and debug hooks.
2. Kotlin `SurfaceProducer` plugin → JNI → Rust render thread → Flutter `Texture`. Handles resize, background and foreground, and context loss.
3. `mz-render` v0: solid layers, image layers (decode with `image`), transform and opacity, premultiplied compositing, normal blend.
4. **Gate:** host goldens for transform and opacity; on Test Lab `smoke`, an animated square renders inside the Flutter UI with frame-time logs.

### P5: Media and MVP export (blueprint M1)
1. `mz-media`: probe (duration, rotation, fps, codec, HDR flag), decoder pool, `AImageReader` → EGLImage import, frame-accurate seek (sync frame → decode forward), thumbnail extractor.
2. `mz-export` v0: Surface encoder + muxer, exact PTS from `mz-time`, rotation metadata, bitrate and profile clamps per codec caps.
3. **Gate:** export a one-layer video project to MP4. Frame count and PTS are exact, and goldens at 3 timestamps match on host and on Test Lab `smoke` + `lowend`.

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
4. **Original effect library v1 (40–60 effects):**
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
   - **Formats:** MP4 H.264/HEVC, GIF, PNG/JPEG still, PNG sequence (zip) and transparent PNG.
   - **Settings:** resolution, fps, bitrate presets; an estimated size and time from the benchmark.
2. Save to MediaStore (no storage permission), the system share sheet, a re-export cache, and a notification with progress and cancel.
3. GIF pipeline: palette per frame or global, dithering option, exact delays and loop extension (fixes the blueprint 26 §5.2 quirks).
4. **Gate:** the export matrix (format × resolution × device) passes on Test Lab physical low-end and high-end; resume-after-kill works.

### P13: Platform features (blueprint M10, $0 subset)
1. `.mzp` package export and import (share a project with its media), open-with intent filters, starter projects.
2. **Settings:** quality preferences (auto, or a manual tier override), cache management (proxies, thumbnails), language and theme.
3. Localisation framework (ARB), English first, then the top locales.
4. Local crash and diagnostics log, with an opt-in "share diagnostics".
5. **Stop-and-ask items, not built without your decision:** an AM project importer (legal), accounts, cloud backup, monetisation, templates and feed.

### P14: Scripting (optional, blueprint M8)
- `rquickjs` behind a feature flag, with budgets (time and memory), an expression and script-effect API, and native built-ins for path-follow, morph and shake.
- Built only if the size budget allows it: about 1 MB per ABI.

### P15: Hardening and release candidate (blueprint M11)
1. Performance budgets enforced via the Test Lab perf scenario (§11): cold start, preview fps, export speed and memory peaks per tier.
2. Robustness: kill during save or export, low storage, missing media, GL context loss, OOM, and interrupted audio focus (calls, Bluetooth switches).
3. Size: R8, resource shrinking, per-ABI splits, Rust `.so` size audit, removal of unused fonts and effects.
4. Accessibility pass, then a final `gpu-spread` matrix and a 3-hour Robo crawl spread over days.
5. Release build signed with a keystore you create and own (stop-and-ask), published as a GitHub release with the APKs.
6. **Gate:** release-candidate criteria (§11) are met.

### P16: Manual phone milestone (you)
- Run `scripts/phone/README.md` (Cloudflare tunnel + wireless ADB). I then push builds directly to your phone, collect logs and perf data, and fix what we find.

## 5. Dependency graph

```
P1 → P2 → P3 → P4 → P5 → P6 → P7 ─┐
                       └→ P8 ─────┼→ P9 → P10 → P11 → P12 → P13 → (P14) → P15 → P16
                                  └───────────────────────────────┘
```

## 6. Risks and mitigations

| Risk | Mitigation |
|---|---|
| No KVM on this server, so no local emulator | Host goldens via Mesa, plus Test Lab for every device behaviour. Instrumentation tests are kept small so the free quota covers them. |
| Test Lab quota (15 runs per day) | Quota ledger, local-first testing, batching several tests into one instrumentation run, physical runs only at gates. |
| SurfaceProducer / EGL lifecycle bugs across vendors | Early P4 gate on Test Lab virtual and physical devices; handle context loss and recreation explicitly. |
| MediaCodec vendor quirks (seek accuracy, color formats, encoder limits) | Capability probes, conservative configs, software codec fallback, a vendor quirk table built from Test Lab results. |
| 8 GB RAM / 4 vCPU build box | `CARGO_BUILD_JOBS=3`, Gradle heap of 2 GB, no parallel Gradle and cargo builds, sccache on `/data`. |
| Disk (17 GB free on `/data`) | SDKs and caches on `/data`, periodic cache pruning, JADX/Ghidra outputs removable. |
| Text and AA determinism across GPUs | Host-generated goldens per backend, tolerances per GPU family, `highp` everywhere in export. |
| Scope creep vs effect content | Effects library v1 capped at 60; content after release. |
| Licence contamination | `cargo deny` and a Flutter licence check in CI; no blueprint code or assets copied. |

## 7–10. (reserved for ADR index, glossary links, test matrix and release checklist, filled in during P1–P2)

## 11. Budgets (initial; refined by P6 data)

| Metric | Target |
|---|---|
| APK size per ABI (release) | ≤ 20 MB (engine `.so` ≤ 6 MB) |
| Cold start to home | ≤ 1.0 s high-end, ≤ 2.5 s low-end |
| Preview, reference project (3 video + 5 shapes + 5 effects, 1080p) | ≥ 30 fps on low-end (with adaptive scale), 60 fps on high-end at scale 1.0 |
| Export, 1080p30 reference | ≥ 1× real time on high-end; completes reliably on low-end (any speed) |
| Peak RAM in editor | ≤ 40% of the device's memory class |
| Crash-free sessions in Test Lab Robo + scenario runs | 100% |
| Identical-output gate | Pre-encoder frame hashes are equal across forced tiers |
