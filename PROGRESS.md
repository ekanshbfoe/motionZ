# Progress log

Updated at the end of every work session (PLAN.md §0).

## Phase status

| Phase | Host gate | Device gate | Notes |
|---|---|---|---|
| P1 Toolchain and scaffolding | ✓ 2026-10-23 | n/a | Debug APK with 3 ABIs; FRB `ping`/`engine_version`; ADR-0001…0014; service seams |
| P2 Testing pipeline | ✓ 2026-10-23 | ✓ smoke (2 virtual) | Test Lab runner, ledger and queue; integration harness; mz-testkit goldens; phone scripts. Mesa headless EGL context moves to P4 with `mz-gpu` |
| P3 Engine foundations | ✓ 2026-10-23 | n/a | mz-time, mz-model, mz-format, mz-edit: 94 tests, 86% line coverage |
| P4 GPU core and preview surface | ✓ 2026-10-23 | ✓ smoke (2 virtual) | mz-gpu (EGL + GLES3, Mesa host goldens), mz-render v0, mz-player v0, SurfaceProducer bridge; 165–196 frames in 3 s on SwiftShader |
| P5 Media and MVP export | ✓ code (FFmpeg path pending) | ◐ export ✓ on API 26 (90/90 frames, PTS within 1 µs); decode queued | mz-media (probe, frame-accurate decoder, YUV fallback), mz-export (plan, MediaCodec+muxer), API-26 symbol gate |
| P6 Dynamic performance | ◐ host ✓ (tiling, segment resume, foreground service moved to P12; resume and the service landed in P12) | pending (physical pair running) | mz-perf scores/policy/governor; Kotlin DeviceProbe + thermal/trim; scaled preview with refine-on-idle; GPU benchmark; proxy policy, LRU index and transcoding |
| P7 Player and audio | ◐ host ✓ | queued | mz-audio mixer (sinc, ramps, fades, limiter, block-size independent), PCM caches, Android audio decode, AAC export track, AAudio output as master clock, A/V sync fixture + analysis |
| P8 Editor UI | ◐ host ✓ (gizmos, colour wheel, easing editor, relink: next) | queued (e2e test) | mz-project store/session/view model; FFI projects + edit commands; home grid + create sheet; editor with custom timeline (select, scrub, move, trim, pinch zoom), inspector with keyframes and auto-key, autosave; 12 widget tests + timeline golden |
| P9 Vector, shapes, text | ✓ host 2026-10-24 | ◐ virtual ✓ (styles e2e on API 26/35); physical in gpu-spread | mz-vector (lyon, 16 parametric shapes, trim, dashes, line ends, pressure brushes), MSAA; gradient and media fills; shadows, glows, borders, aligned strokes via pooled layers; drawing layers; pen tool; mz-text v2 (font registry, Google Fonts on demand, imports, system fallbacks, COLRv1 colour emoji, bidi, UAX 14); style inspector, font browser, shape picker; goldens for every shape, cap/join and alignment |
| P10 Effects | ✓ host 2026-10-24 | queued (smoke, gpu-spread) | ADR-0015; mz-effects (TOML manifests, GLSL prelude, built-in blur and time passes); 65 effects (incl. .cube LUTs) with glslang, golden and min/max sweep tests; all 29 blend modes (shader path for the 20 that read the backdrop), clipping masks, adjustment layers, echo/posterize time; effect stacks with keyframeable parameters; effect browser with engine thumbnails |
| P11 Composition depth | ✓ host 2026-10-24 | queued (smoke; lowend perf) | ADR-0016; nested scenes in pass-through, isolated and fixed precompose (fixed images cached), every retime method; 3D layers through a camera (homography, depth sort, fog, depth of field), tilt and depth properties, null objects and parenting; freeze frames and keyframed time remap; text animators (range selectors over characters, words, lines); repeat effect; inspector sections, multi-select grouping; goldens for groups, camera and animators |
| P12 Export suite and sharing | ✓ host 2026-10-24 | queued (smoke; spread a10/RMX3231/SC-51E) | ADR-0017 (no FFmpeg at export); mz-encode: GIF (median-cut global/per-frame palettes, dithering, exact delays, loop), streaming animated WebP, PNG/JPEG, zipped PNG sequences, WAV, streaming FLAC, Matroska/WebM (VP9 alpha) and MOV/MP4 writers verified against FFmpeg; Android: MP4/MOV/MKV/WebM with H.264, HEVC (Main10), VP9, AV1, Opus in WebM, transparent WebM, AAC-only M4A; resumable export journal; background jobs with progress, cancel and estimates; export screen; foreground service with notification; gallery save; share sheet; re-export reuse |
| P13 Platform features | ✓ host 2026-10-24 | queued (smoke) | `.mzp` packages (store export/import, share from home, open-with from other apps); four starter templates; settings (preview preference over the device policy, language, cache sizes and clearing, shared diagnostics report, licences); evicted audio caches rebuilt on open; localisation framework (gen-l10n) with English, Spanish, Portuguese, French, German, Indonesian and Hindi for home, export and settings (editor strings follow in the P15 redesign, as does the light theme); account readiness: guest migration and store sync behind the seams, proven with in-memory fakes (ADR-0018) |
| P14 Scripting | ✓ host 2026-10-24 | queued (script-bench a10/SC-51E with V8 build; smoke) | ADR-0019 (QuickJS; host benchmark vs V8, device run queued); mz-script: QuickJS host with memory, stack and per-call time budgets, prelude of built-ins (`wiggle`, `shake`, `loop`, `valueAt`, `clamp`, `lerp`, easing, `random`), per-frame resolution into plain values (groups at nested time), in preview and every export; expressions on any property and effect parameter, editor sheet with presets and live checks; native built-ins: settling shake modifier, path-follow (orient along the path), shape morph (resample, align, blend) with keyframeable progress and a motion section in the inspector; goldens |

## Usability notes (for P15)
Collected from your phone tests; acted on in the P15 UI redesign, apart from real bugs, which are fixed straight away.
- 2026-10-24 (first sideloaded build, `ed45ed3`): the app installs and runs. The UI is hard for a non-expert user to use. There is no way to render an edited project to a video from the UI yet (the engine export exists; the export screen is P12).

## Device findings
- 2026-10-25 (Test Lab, every device): three tests failed. (1) A group or inserted element drew its content half a canvas off (black centre through the camera): the group set an anchor at its centre while the renderer already centres nested canvases; fixed in `mz-edit` and `mz-project`. Groups saved before the fix keep the old anchor. (2) MP4/MOV sample times were truncated to 90 kHz ticks (12 µs error, gate is 1 µs); now rounded. (3) The demo-export report was overwritten by the formats test's report (same file name); renamed. API 26 also resumed exports from frame 1: its software H.264 encoder does not flag key frames, so export now asks for a sync frame when none arrives in time (not yet verified on the device).
- 2026-10-24 (physical S24, A10): the launch deadlock is fixed; both run every test. Preview audio on the S24: A/V offset 0.96 ms mean, no underruns; preview 60 fps at full scale (16.6 ms).
- 2026-10-24: Exported audio was 2048 samples (42.7 ms) late on every device: AAC priming that MediaMuxer cannot mark with an edit list. Export now drops the priming access units and shifts the rest.
- 2026-10-24: API 26 aborted when an `AImageReader` was deleted with an image still open (field drop order). Fixed.
- 2026-10-24: The API 35 emulator's software H.264 decoder never outputs into `PRIVATE` image readers; the decoder now falls back to YUV buffers after 2 s without a first frame.
- 2026-10-24: The e2e probe saw a black centre because the preview was still playing from the previous test; opening a project now always starts paused at 0.
- 2026-10-23 (physical S24, A10): ANR / timeout at launch. `nativeAttach` held the preview lock and computed quality knobs, which re-locked it to read GPU facts: a main-thread deadlock. Fixed by pushing the policy after releasing the lock; `preview_state::with` now detects re-entry and fails loudly instead of hanging.
- 2026-10-23: `AMediaCodec_getName` is API 28+; a strong import made `libmz_ffi.so` fail to load on API 26. Now resolved at runtime, and `tools/check-android-symbols.sh` blocks such imports at build time.
- 2026-10-23: The API 26 emulator rejects `AImageReader_newWithUsage(PRIVATE, GPU_SAMPLED_IMAGE)`; the decoder now falls back to YUV_420_888 + CPU conversion.
- 2026-10-23: Export on the API 26 emulator: 3 s of 1280×720 at 30 fps in 0.97 s.
- 2026-10-23: Flutter's SurfaceProducer surface does not block on `eglSwapBuffers`; the preview ran at ~200 fps until paced to the scene rate (fixed in `mz-player`).
- 2026-10-23: Test Lab virtual devices render through ANGLE on SwiftShader (software Vulkan): ~18–25 ms per 1017×572 frame. Real-GPU numbers come from physical runs.

## Test Lab quota
| Date (Pacific) | Virtual | Physical | Notes |
|---|---|---|---|
| 2026-10-22 | 2 | 0 | smoke: boot + ping passed on API 26 and 35 |
| 2026-10-25 | 4 | 4 | Queue drained on the P15 build: smoke ×2, gpu-spread, script-bench (a10). Same 3 failures everywhere (fixed the same day, see Device findings); SC-51E script-bench, smoke and gpu-spread reruns queued |
| 2026-10-24 | 6 | 4 | Queue drained (physical pair: deadlock fixed, 3 test failures each; API 26 crash on reader close). Two smoke reruns after fixes; physical pair rerun on the fixed build |
| 2026-10-23 | 9 | 4 | P4 preview: timed out, failed (report JSON), then passed. P5: failed (API 28 symbol), export passed on API 26 / decode failed. Physical pair ×2: deadlock at launch (fixed). Quota reached; smoke, smoke-min and physical-pair queued; a daily session job drains the queue at ~07:43 UTC |

## Session log
### 2026-10-25
- P15 density pass: whole-app scale, compact 8-point components, canvas keeps 45% of the editor, Interface scale slider in Settings (APK sent for phone testing; P15 stays open).
- Your templates (ADR-0022): `.mzp` packages and saved projects in a library; strict package picker on Android plus a check of the picked file; "Upload XML file" placeholder.
- Test Lab: the day's queue ran on the P15 build; the three failures it found are fixed and queued for a rerun.
- Your phone test found playback and export stopping at 10 s: a project's length was fixed at creation. Fixed: the length follows the content with no minimum, inside the undo step, and older projects are fitted when opened (ADR-0023).
- Your templates finished: Save as template in the project menu, Templates tab with Starters and Your templates, goldens in dark and light, every language. APK `motionZ-P15-templates-length` sent for testing.
- Full audit by seven read-only auditors: the Master Bug Report lists 6 P0, 17 P1, 42 P2 and about 70 P3 issues, fixed in seven batches on the branch `fix/master-bug-sweep`.
- Sweep batch 1 (data safety, 12 commits): no panic on media without a length; out points after in points; a failed save keeps the project open; non-finite numbers refused and null numbers read back; documents repaired on open and import; effects only on layers that take them, and a failed preview never undoes an edit; image and audio exports written to `.part`; resume only in the export's own project; one editor at a time, closed by id. APK `motionZ-sweep-b1`.
- Sweep batch 2 (editor core, 14 commits): frame steps by frame index; timeline rows scroll past the third layer; refused edits show the engine's reason; the playhead stays inside a project that got shorter and lands on one frame when paused; narrow clips take taps; another selection closes the open page; one undo step per slider drag, pad nudge and keypad entry; Undo point reopens a closed path; text fields follow undo; draw mode ends with its layer; scrubbing pauses playback. APK `motionZ-sweep-b2`.
- Sweep batch 3 (playback and media, 22 commits): edits while playing keep the playhead; decoders kept across edits and media tables sent only on change; failed decodes back off and preview frames give up after 1.5 s; the player stops outside the preview lock; photos fit the device texture limit; a failing layer is skipped in preview (exports still stop); failed shaders are not recompiled; video rotation applied; grouped audio mixed; paused seeks hold the last frame; CPU decoding without external images; layer margins and fixed groups fit the texture limit; audio streams loop without reopening and reopen after a device change; imported audio decodes outside the engine lock. Rotation, CPU fallback and audio loops need a device check. APK `motionZ-sweep-b3`.
- Sweep batch 4 (audio and export, 19 commits): songs import at full length; missing decoded audio is rebuilt before exports and on play; exports survive a refused notification service; Cancel works in every stage; transparent WebM cannot hang; the export service stops itself when the app is gone; resume and presets keep every option; audio progress without frame counts; GIF capped at 50 fps; free space checked up front and journals kept on a full disk; stills send a preview; Save runs once; EGL images freed after failures; 60 fps only where the encoder supports it; audio failures suggest no video fixes; abandoned journals pruned. APK `motionZ-sweep-b4`.
- Disk: `/data` filled during the batch 4 APK build; removed the Rust debug target and unused Android ABI targets (rebuilt on demand).
### 2026-10-24
- First sideloaded build tested on your phone: installs and runs; usability notes recorded for P15.
- Added the P15 UI redesign phase (later phases renumbered); autonomous work runs through P14.
- P9: gradient and media fills (media elements now crop to their frame), trim paths, dashes (zero-length dashes draw dots), line-end decorations, shadows, glows, stacked borders, inside/outside strokes. A half-resolution render matches the full one (SSIM > 0.97), the preview-vs-export rule for decorations.
- `mz-gpu` gained a render-target pool, separable Gaussian blur with downsampling, and exact RGBA8-packed jump-flood distance fields (identical on every GPU).
- Host gate lints Android-only code (`cargo ndk clippy`).
- Device runs: S24 and A10 pass every test (A/V sync 0.02 ms after the AAC priming fix); API 26 passes after the image-reader fix; API 35 passes once the decoder falls back to Android's software decoders (its goldfish H.264 decoder stalls on 720p).
- Text: emoji are vectors from the bundled Noto Color Emoji (COLRv1) so they match on every device; scripts without a bundled font use the platform's Noto fonts, which can differ between devices (a downloadable script pack is a P13 option).
- Fonts: Google Fonts are fetched per weight through the public CSS API as static TrueType files (open-source families only); the catalog (1,950 families) is bundled and regenerated by `tools/fonts/build_catalog.py`.
- Disk: incremental Rust caches are off (`CARGO_INCREMENTAL=0`); `/data` had filled up twice.
- P10: effect sizes in px are scene pixels, so previews at any scale match export; `effectLod` from the device policy only lowers sample counts in preview. The policy's MSAA setting was never applied to the preview renderer; fixed.
- GLES 3 resolves multisampling only between identical rectangles: backdrop copies resolve in place into a pooled full-size target first. Fixed-function MIN/MAX also compare alpha, so darken and lighten use the shader path.
### 2026-10-23
- Phase 0 verified: gcloud signed in, project `motionz-01`, Testing and Tool Results APIs enabled. Test Lab virtual devices are ARM images.
- Toolchain: Flutter 3.47.7, Android SDK 36, NDK 28.2, Rust 1.99 with Android targets, cargo-ndk, FRB 2.13, cargo-deny, Mesa EGL/GLES.
- First Test Lab smoke run passed (`test-reports/20261023-060816-smoke.md`); boot 0.6–1.2 s on virtual devices.
- Verified raw TCP through a Cloudflare quick tunnel with no account; phone scripts use it.
- P3: own easing family and simplex noise; frame starts round up so every frame round-trips at 29.97 fps; canonical JSON with byte-stable re-encode; crash-safe saves with `.bak` fallback; `.mzp` packages with zip-slip and hash checks; snapshot undo with byte budget and drag coalescing.
- Disk: `/data` filled up (20 GB). Moved decompiler output to `/opt/motion-analysis` (symlinked) and cut dev debug info; 4.4 GB free now.
- P6/P7 design notes: export never sees device knobs (QualityPolicy::export); preview renders at the governor scale into an offscreen target and upscales, refining to full resolution when paused. Audio is decoded once into 16-bit PCM caches for sample-accurate random access; the mixer evaluates gains and positions on an absolute 10 ms grid so preview and export samples are identical.
- Replaced FRB's cargokit with a cargo-ndk Gradle task (ADR-0002) after cargokit's armv7 C-compiler setup failed.
