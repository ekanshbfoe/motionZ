# Gold Motion 7.0.2: features beyond effects

Target: `apk/targets/gold-motion-7.0.2.apk` (sha256 in `apk.sha256`), package `com.goldmotion.pnkj` 7.0.2. Effects are covered in [`effects.md`](effects.md).

Legend: **Obs** = observed in the shipped APK (class, method, string, resource or asset cited). **Inf** = inference. **Unk** = not established. Paths without a prefix are relative to `analysis/gold-motion-7.0.2/`: `jadx/sources/…` for Java and `apktool/…` for smali, resources and assets.

## 0. Architecture in one paragraph

- **Obs:** Gold Motion is a modded Alight Motion (AM) build: the AM editor (`com.alightcreative.*`, 78 activities in `AndroidManifest.xml`) plus about 140 mod classes in `com.goldmotion.*`.
- **Obs:** The mod code is mostly separate panels and activities. It hooks into the AM editor by reflection: for example `com/goldmotion/tracking/TrackingPanel` calls `getVisualEffects`, `getVisualEffectOrder` and `visualEffectById` through `Class.getMethod`. A few AM classes were patched directly (`VisualEffectKt.initVisualEffects`, `GmPar`, `Bf/bB`, `Bf/gmc*`).
- **Obs:** Rendering is AM's OpenGL ES engine. It uses NanoVG for vectors (`libalight-native-lib.so` exports `Java_com_alightcreative_nanovg_NanoVGWrapper_*`) and giflib for GIF export (`Java_com_alightcreative_giflib_GIFLibWrapper_*`).
- **Obs:** Native libraries:

  | Library | Role |
  |---|---|
  | `libffmpeg.so` | Gold tools, run as a command line (`tools/FilmEngine`, `SpeedRampEngine`, `DeadFrameRemoverPanel`, `AudioConverterPanel`: `-c:v libx264 -crf 17 -pix_fmt yuv420p`) |
  | `libj2v8.so` | V8 JavaScript |
  | `libtensorflowlite_jni.so` + `libtensorflowlite_gpu_jni.so` | AI tools |
  | `libyoyo.so`, `libX.so`, `libAi.so` | Mod and anti-tamper plumbing: signature spoofing (`libAi.so`: "libSignatureKiller", xhook) and patching of AM licence and signature checks (`libyoyo.so` references `MainActivity$verifyVisualEffectsSignature`, `setSignatureChange`; `libX.so` references `com/alightcreative/account/IAP*`). Nothing to rebuild. |

## 1. Editor, layers, timeline and keyframes

### Stock Alight Motion (shared with Ultra Motion; see `../ultra-motion-6.6.6/editor-ux-audit.md` for the UI)

- **Layer kinds (Obs):** shape, text, image/video, audio, freehand and vector drawing (`freehand_drawing`, `vector_drawing`), group, Masking Group (`mask_group`, `group_and_mask`, `group_and_exclude`), element (a reusable sub-project: `add_layer_menu_elementproject_icon`) and camera (`camera`, `camera_view`, `depth_of_field`; premium: `members_only_feature_msg_for_camera`). Layer parenting is premium (`members_only_feature_msg_for_layerparent`).
- **Blending (Obs):** 28 blend modes in categories Normal, Darken, Lighten, Contrast, Difference, Color, Mask and Advanced (`blend_*`, `blend_category_*`). They are implemented as internal effect XMLs (`com.alightcreative.blend.*`). Gold adds Hard Mix, Dissolve and Dancing Dissolve (`com.goldmotion.blend.*`, `blend_hard_mix`, `blend_dancing_dissolve`).
- **Border and shadow (Obs):** `border_param_inside/center/outside` and `shadow_x/y`, implemented by the internal `border*` and `shadow` XMLs.
- **Keyframes and easing (Obs):** every property is a `Keyable…` with `Keyframe`s. The easing set is listed in `effects.md` §3. Advanced easing is premium (`edit_easing_msg`). There are timeline bookmarks (`bookmark t=` in scene XML) and Echo Keyframes / automatic animators (`add_automatic_animator`). Alignment helpers: `action_align_hcenter/vcenter`, `action_distribute_time`, `action_distribute_vertical`. Copy and paste of single properties: `copy_layer_style`, `copy_pivot`, `copy_rotation`, `copy_scale`.
- **Parametric shapes (Obs):** 24 `assets/shapes/*.xml`, each with `<params>`, drag `<handle>`s and a JS `getPath(params)` / `getHandles(params)` run in J2V8 (`scene/liveshape/LiveShapeScriptKt.getShapeOutline`). Examples are `star.xml`, `arc.xml`, `calloutrr.xml` and `multifoil.xml`. Gold adds 4 over Ultra: `rect_1920x1080`, `roundrect_radius_16`, `samurai_sword`, `samurai_sword_vector`.

### Gold additions

| Feature | What it does (Obs) | Evidence |
|---|---|---|
| True 3D layer transform | Builds a 4×4 local matrix from location (x, y, z), pivot, rotation Z, **rotationX/rotationY**, scale, skew and orientation, cached in a `GmPoseMatrix`. Quads are tessellated for perspective (`GmQuadTess.build`). | `com/goldmotion/gm3d/Gm3d.buildLocalInto`, `GmMat4`, `GmPoseMatrix`, `GmQuadTess` |
| Keyframe boundary snap | Snaps the playhead to a layer's keyframes and edges | `editor/GmKeyframeBoundary.snap(SceneElement, float)` |
| Graph editor undo/redo | Adds Undo and Redo buttons to the value/speed graph panel | `grapheditor/GmGraphUi` (`gmUndoButton`, `gmRedoButton`), `p401ui/GraphPanelSpacing`, `CurvePlotBounds` |
| Zero-speed fix | Normalises keyframes where speed is 0 (a frozen segment) | `p401ui/GmZeroSpeed.normalize` ("Could not normalize stopped speed") |
| Show Off preview | Keeps playback running while you scroll or zoom the timeline | `p401ui/ShowOffPreview` (string `demo_mode` = "Show Off preview") |
| Preview render cache | Renders the scene offscreen into a disk/RAM frame cache (`gm_preview_v2/session-*`, JPEG) and plays cached frames back. Settings: Preview quality, RAM budget, disk limit, "Render after idle". | `previewcache/PreviewRenderCache`, `PreviewCacheOffscreen`, `CachedFramePresenter`, `PreviewRenderBar`; settings strings in `p401ui/StudioAppearance` |
| Expressions (baked) | Dialog with presets `wiggle(5,25)`, `wiggle(12,60)`, `bounce(50,4,3)`, `inertia(100,2)`, sine and pulse, applied to Position, Scale, Rotation or Opacity. The result is **baked into keyframes** at a chosen fps ("Expression baked into layer keyframes!"). The evaluator is plain Java, not JS. | `expression/ExpressionEngine.evaluate/wiggle/bounce/inertia/sine/pulse`, `ExpressionApplier`, `ExpressionDialog` |
| Auto Beat Mark | Decodes the audio layer to mono, FFT (N = 1024) spectral-flux onsets, tempo estimate and phase fit. Options: bass or full-mix detection, sensitivity (default 2.5), minimum gap 330 ms, at most 250 marks, grid subdivision 1/2/4, snap to tempo, BPM override, timing offset. Writes timeline **bookmarks**. | `beatmark/AudioBeatAnalyzer.analyze/detect/estimateTempo/bestPhase/fft`, `BeatMarkController`, `SceneBridge` |
| Light layer | Generates a transparent PNG "light" (Ambient / Parallel / …, intensity, fall-off) and imports it as a normal layer. "Physical 3D shadows are intentionally not injected into the native renderer." | `light/LightLayerManager.create` |
| Reverse layer in place | Reverses a video layer's source and imports it as a new layer | `tools/ReverseLayerBridge.importNewLayer`, `ReverseSourceExport` |

## 2. Shapes, text, 3D, camera, masks

- **Text (Obs):** stock AM text with Google Fonts by language (`fontlang_*`), imported `.ttf`/`.otf`, and text effects (`textspacing`, `texttransform`, premium). Gold adds:
  - the **GM Text Animator** effect: 13 curve presets per letter, word or line, evaluated in `com/goldmotion/textanim/GmCurve.shape(...)` from the params `gmPreset`, `gmFreq`, `gmDamping`, `gmOvershoot`, `gmDirection`, `gmPhase`, `gmHold`, `gmSecondary`; see `effects.md` §8;
  - a "Professional Text" tool page in Tool Studio (AE-style in/out/loop animators, preview per character), which "copies editable text and saves its animation preset" (`ToolStudioActivity` strings).
- **3D Labs, a separate 3D scene editor (Obs):** `com/goldmotion/labs/*` (12 classes). Opened as "3D Studio" / "3D Labs".
  - **Content:** primitives (cube, sphere, cylinder, cone, torus, plane, prism, pyramid) and 3D text with user fonts (`gm3d/fonts`).
  - **Materials:** base colour, roughness, metal, emission, shine, procedural textures (None, Checker, Brick, Gradient, Noise (fbm), Voronoi, waves, fractal), image texture with tiling and mirror, bump from fbm or an image. The 3D fragment shader is inlined in the class (uniforms `uRough`, `uMetal`, `uEmit`, `uBump`, `uProc`).
  - **Scene:** environment image, light level, grid.
  - **Animation:** a camera object ("the video renders from it (keyframe it!)"), a keyframe strip with AutoKey on/off, undo/redo (`GmLabsHistory`).
  - **Files:** import of **OBJ, GLB and glTF with embedded buffers** (`GmGltfImporter`; `KHR_texture_transform`, `pbrMetallicRoughness`), export to **OBJ** ("opens in Blender") and **glTF** (one merged object), autosave `.gmscene`.
  - **Output:** an MP4 up to 10 minutes long (`GmRecorder.record`, MediaCodec), which then goes into the main editor.
- **Camera (Obs):** stock AM camera layer with zoom and view angle (`camera_scale_guide`), depth of field, and a camera-mode button in the preview view-mode strip (`buttonCameraMode`).
- **Masks (Obs):** stock Masking Group, Group and Exclude, matte effects (Luma Key, Chroma Key, Matte Choker …). Gold adds GM Edge Matte Builder and GM Alpha Feather Pro (effects).

## 3. Tracking (Gold)

- **Obs:** `com/goldmotion/tracking/TrackingPanel` (2,100 lines), launched from the editor (`TrackingLauncher`). It works on video, text and group layers only. Four modes:

  | Mode | How it works (Obs) |
  |---|---|
  | GM Tracker / GM Cyber Beam / GM Tracery | Colour-blob tracking: target colour, colour tolerance, maximum nodes, smoothing, minimum blob area. Draws boxes, coordinates and connected nodes over the layer. |
  | Face Tracker | `android.media.FaceDetector` (up to 3 faces) finds the face, then a template patch (`TemplatePatch`, `trackTemplate`) is tracked through the clip. The result is written as animated face-frame data. |
  | Face Stabilizer | Stabilises translation and scale around the tracked face point. |
  | Point Stabilizer | The user sets an inner feature box and an outer search box. |

- **Obs:** Results are cached under `cacheDir/goldmotion-tracking/<layerId>/` (`tracking-data`, `face-data`, `stabilizer-data`). They are rendered by attaching effects with ids `com.goldmotion.tracking.face`, `.face_stabilizer`, `.gm`, `.gmcyberbeam` and `.gmtracery` through `VisualEffectKt.visualEffectById`.
- **Obs:** No effect XML with those ids ships in `assets/effects*`.
- **Inf:** attachment fails at run time. The panel has the message "Analysis finished, but the effect could not be attached"; the analysis side works.

## 4. AI and ML features

| Feature | Model file | Status in APK | What it does | Evidence |
|---|---|---|---|---|
| **FILM frame interpolation** ("Twixtor", slow motion, Cinematic retime) | `assets/film-v1/film_fp16.tflite` (69.6 MB) | Shipped | ffmpeg extracts frames to JPEG. For each pair the model gets inputs (frame0, frame1, t = i/N) and returns the in-between frame. If inference fails it falls back to a linear blend. ffmpeg re-encodes with `libx264 -crf 17`, keeps the audio (`1:a?`) and rescales with lanczos. The interpreter uses 2–6 CPU threads and resizes inputs to the working size. | `tools/FilmEngine.runFilm`, `interpreter()`, `runForMultipleInputsOutputs`, "inference failed on pair … using blend" |
| **AI Upscale ×4**: GM Anime | `assets/goldmotion/gm_anime_x4.tflite` (1.26 MB) | Shipped | Real-ESRGAN Anime x4 (4B32F) converted to built-in TFLite ops at a fixed 128 px tile. Tiled photo recovery; video through a MediaCodec H.264 pipeline. | `assets/goldmotion/AI_MODELS.txt`, `tools/AiUpscaleEngine` |
| **AI Upscale ×4**: GM Soul | `assets/goldmotion/gm_soul_x4.tflite` (2.46 MB) | Shipped | realesr-general-x4v3, for photographic content | as above |
| **BG Cut** (subject cut-out to transparent PNG, manual Recover/Erase refine) | `goldmotion/u2netp_lite.tflite` per `AI_MODELS.txt`; the code loads `goldmotion/modnet.tflite` | **Not shipped** (neither file is in the APK) | U2-Net Lite saliency segmentation, 320×320, photos only | `tools/BgCutEngine` strings, `ToolStudioActivity` "BG Cut supports photos only." |
| **Depth Map** (depth image and depth-blend export, photo or video) | `goldmotion/depth_anything_v2_small.tflite` | **Not shipped** | Depth Anything V2 Small, loaded by mmap or heap; reports "Depth model unavailable" when missing | `tools/DepthMapEngine`, `DepthMapPanel` |
| Quality Enhancer (Anime / Low light / Portrait, "Smooth") | – (GPU filters) | Code only | Detail and colour enhancement preview, MediaCodec render at a chosen resolution, fps and bitrate | `tools/VideoQualityEngine`, `ImageToolEngine`, `VideoFilterSettings` |
| **Gold AI** chat assistant | – (cloud) | Shipped | Floating draggable bubble in Home and the editor, opening a WebView (`assets/gold_ai/index.html`). It uses **puter.js** (`puter.ai.chat`, the free Puter LLM gateway) and passes a project summary (title, canvas, duration, fps, layers, layer types, applied effects via `window.goldAiSetContext`). "Gold AI cannot modify your project." | `p400ai/GoldAiManager`, `GoldAiActivity`, `GoldAiBubbleView` |
| **GOLD pet** | – (cloud chat) | Shipped | A sprite-animated mascot (`assets/gold_atlas.png` 3072×2048 with `gold_atlas.json`: 9 animation bands meta/walk/run/air/action/expr/emotes/ui/sleep, 13–20 frames each) that wanders the UI, can be dragged, and chats through `assets/gold_chat.html` (puter.js, persona prompt "You are GOLD, a tiny round golden pet…") | `gold/GmGoldPet`, `GmGoldView`, `GmGoldChat`, `GmGoldIntro` |

There is no ML in stock AM beyond this. TensorFlow Lite GPU is bundled (`libtensorflowlite_gpu_jni.so`). **Inf:** FilmEngine uses the CPU (`Interpreter.Options.setNumThreads`; no `GpuDelegate` reference).

## 5. Scripting: what J2V8 is used for

All of the following is **Obs**.

1. **Effect scripts:** `<script lang="js">function animate(env, el, p)</script>` in 103 effect XMLs, run per frame by `scene/scripting/ScriptExecutorKt.runScriptsInternal`. Scripts read the layer's `env.velocity`, `scaleVelocity` and `angularVelocity` and choose shader groups (for example `assets/effects/aemoblur.xml`).
2. **Live shapes:** `getPath(params)` / `getHandles(params)` in `assets/shapes/*.xml`, run by `scene/liveshape/LiveShapeScriptKt.makeScriptEnv/getShapeOutline/getShapeHandles`.
3. **Monetisation flows:** `assets/crisper/mnt.js` (script version 8.5.1), run by Bending Spoons "crisper" (`com/bendingspoons/crisper/internal/console/CrisperConsole`). It decides paywall, interstitial and rewarded ads, surveys and pro-feature unlocks (`premiumEffect/`, `advancedEasing`, `layerParenting`, `cameraObject`, `watermarkRemoval`).

Gold's "Expressions" do **not** use J2V8 (see §1).

## 6. Audio

- **Stock AM (Obs):** audio layers, a music browser (`AudioBrowserActivity`: songs, albums, artists, genres, playlists, folders, files), volume, and resampling Low / High / Ultra (`audio_resampling_option_*`). The resampler is a Kotlin port of libsamplerate (`com/alightcreative/libsamplerate_kotlin/SRCSinc*`). Its sinc filter tables are the APK-root files `high_qual_coeffs.txt` (9 MB), `mid_qual_coeffs.txt` and `low_qual_coeffs.txt` (one coefficient per line, for example `9.657284235393746030e-01`).
- **Gold (Obs):**
  - Auto Beat Mark (§1).
  - Audio Converter: ffmpeg converts between MP3, AAC, WAV, FLAC, M4A and OGG at a chosen bitrate (192 kbps recommended), with a "Repair Audio" mode (`-err_detect ignore_err`) (`tools/AudioConverterPanel`).

## 7. Export

- **Stock AM (Obs):** video (MP4), GIF, PNG sequence, JPEG sequence, current frame as PNG, XML embedded, project package (upload to Alight Cloud with a link and QR code), template link, and share with watermark (`export_*` strings, `ExportPreviewActivity`). Resolution and fps presets; premium resolutions are locked (`resolution_lock_alert_body`).
- **Gold (Obs):**

  | Feature | What it does | Evidence |
  |---|---|---|
  | Encoder ranking and fallback | Ranks hardware encoders first and demotes `c2.android`, `omx.google` and `ittiam`. If configuration fails it retries with the next encoder and shows clear advice ("choose lower resolution/frame rate or another codec"). | `export/GMExportCodec.rankEncoders`, `ExportReliability.configure` |
  | Codec probe at startup | Probes H.264 and HEVC hardware paths and how many video layers can decode at once; caches the result in `gm_codec_cache` | `startup/GoldStartupActivity` "Testing simultaneous video layers…" |
  | Glass-styled export sheet | Restyled export dialog | `export/GMExportDialogStyle` |
  | XML export, single or batch | "Save As" for the current project XML; zip export of several projects | `p401ui/EditorXmlExport`, `BatchXmlExport`, `XmlProjectArchive`, `share/XmlSaveActivity` |
  | Tool Studio outputs | Each tool writes to `Movies/GoldMotion` or a user-chosen path; source media is never modified | `ToolStudioActivity` "Your source clip is never modified." |
  | GM Package | A stub ("GM Package export coming soon!") | `p619package/GMExportManager` |

## 8. Templates, presets and project management

- **Stock AM (Obs):** effect presets (267 in 13 scenes), the "Templates & Presets" library (online), the template editor with media replacement (`template_import_editor_*`), and import of templates with an import preview (`TemplateImportPreviewActivity`, `ImportActivity`).
- **Gold (Obs):**

  | Feature | What it does | Evidence |
  |---|---|---|
  | Custom effects import | A "+" box in the effect browser's Custom category imports a user effect XML. It is validated, named, given a thumbnail (picked from the gallery), and stored in `custom_effects/` with a SHA-256-keyed `.meta.json`. Manage dialog: rename, change thumbnail, delete, replace or keep both. | `custom/GmCustomManager`, `GmCustomStore`, `GmPlusBox`, `GmPicker`, `GmCustomPredicate` |
  | Projects page | Grid or row view, search, sort by date, name or size, multi-select with select all, duplicate, delete, share, rename (the scene XML is patched), Projects / Elements tabs; Cloud is "coming soon" | `projects/GmProjectsPage` |
  | Templates page | "Your templates" with sort and selection actions; "Upload XML file" to import a project XML | `templates/GmTemplatesPage`, `GmXmlImport`, `GmTemplateActions` |
  | Multi-project XML import | Accepts `.xml`, `.amproj`, zip and 7z archives (Apache Commons Compress `SevenZFile`), including a `share/import/xml-batch-*` flow | `share/GMPackageImportActivity`, `ImportMimeCompat`, `XmlSaveCompat` |
  | Automatic backup and restore | Zips projects, the AM database (`alight_motion_database.db`) and shared prefs into `GoldMotionBackup.zip` (keeping `.prev.zip`) in public storage via MediaStore or all-files access. After a reinstall with no local projects it restores automatically. | `backup/GMBackup` ("auto restore: no local projects + bundle has projects -> restoring") |
  | Project Doctor | Health scan of the timeline, media links, zero-byte files, cache size and H.264/HEVC encoder availability; read-only | `ToolStudioActivity` "Scan timeline health, media links, storage and codec readiness before a project fails." |

## 9. Gold Motion Extra (Tool Studio)

- **Obs:** `com.goldmotion.tools.ToolStudioActivity` ("An isolated Gold Motion Extra workspace… experiments cannot damage your timeline"), reached from a floating tool hub (`ExtraToolsBubbleView`, `ExtraToolsManager` "GOLD MOTION EXTRA").
- **Obs, modules:**
  - AI Upscale (§4)
  - BG Cut (§4)
  - Depth Map (§4)
  - Quality Enhancer
  - **Speed Ramp**: curve shapes Velocity, Punch and others, strength, 24/30/60 fps output, Economy/Balanced/Cinematic/Maximum quality; ffmpeg `minterpolate=fps=60:mi_mode=blend` fallback (`SpeedRampEngine`, `SpeedCurveView`)
  - **Slow motion / Twixtor** with FILM (§4)
  - **Reverse**: frame-by-frame MediaCodec re-encode, silent (`ReverseVideoEngine`)
  - **Dead Frame Remover**: ffmpeg `freezedetect=n=0.001:d=0.05` ("Smart") or per-pixel diff ("Pixel Compare"), then removes duplicate frames (`DeadFrameRemoverPanel`)
  - **Video Compressor**: 1080p H.264 (`AITwixtorEngine` legacy stub)
  - Audio Converter
  - Expression builder
  - Professional Text
  - 3D Studio (§2)
  - Project Doctor
  - **YTVD**: opens `https://cobalt.tools/` in a browser to download YouTube video (`YtvdBridgeActivity`)
  - **Cloud** (§10)

## 10. Account, cloud and other services

- **Stock AM (Obs):** Firebase Auth UI (email, phone, Google, Facebook), My Account, Manage Account, Delete Account, membership/paywall (`PaywallActivity`, Google Play Billing), Creator Program (tokens, rewards, ranking, Q&As), Alight Cloud backup, AppLovin MAX / AdMob ads, Bending Spoons "concierge", "oracle" and "secretmenu" SDKs, Crashlytics.
- **Gold (Obs):**

  | Feature | What it does | Evidence |
  |---|---|---|
  | Guest session | Injects a fake Firebase identity: an unsigned JWT with `alg: none`, `sub: gold_motion_guest`, expiry in 2100. Users never sign in. | `guest/GuestSession` |
  | Package sharing through Supabase | Encrypts the project package with AES/GCM, uploads it to the Supabase Storage bucket `gold-motion-packages` with a hard-coded publishable key, and returns a code or link `goldmotion://…` / `intent://…#Intent;scheme=goldmotion`. Free limit 49 MB. | `share/SupabasePackageTransfer`, `RemoteImportActivity` |
  | "Cloud" through Telegram | Uploads packages in parts (`gm_part_*`, `gm_index.json`) as documents to a Telegram chat through the Bot API, then downloads them by code (`GM1:`). Described as "your own Telegram cloud", but the bot token and chat id are **hard-coded** in the APK. **Inf:** every user uploads to the mod author's chat. | `tools/GmCloud` |
  | Force update and welcome | Reads `app_update_config` from Supabase REST (minimum and latest version code, dialog text, download and Telegram URLs) | `update/ForceUpdateManager`, `WelcomeDialog` |
  | Onboarding | Name and age, one time, no sign-in; the name personalises Home ("Good morning, …") | `startup/GoldStartupActivity`, `OnboardingDoneActivity` |
  | Customisation | Home logo photo, branding text, home background, accent colour, editor theme background, editor icon colour, timeline background, floating tool hub toggle | `customize/CustomizationActivity`, `CustomizationManager`, `p401ui/StudioAppearance` |
  | Safe tutorial | Tutorial in a guarded activity | `tutorial/SafeTutorialActivity` |

**Security note (Obs):** a Telegram bot token, a Supabase publishable key and an unsigned guest JWT are hard-coded. This is a reason **not** to copy these patterns; it is not something to rebuild.

## 11. Extra or unique vs Ultra Motion and motionZ

Baseline:
- **Ultra Motion:** stock AM 6.6.6 plus an encrypted community effect pack.
- **motionZ:** read from `PLAN.md` and `PROGRESS.md`. Already has keyframes with easing and a graph editor, 3D layers through a camera with depth of field, nested scenes, parenting, nulls, every retime method (speed ramps, freeze, reverse, time remap), text animators with range selectors, QuickJS scripting with `wiggle`/`shake`/`loop`, 65 effects with multi-pass and 29 blend modes, .cube LUTs, GIF, WebP and WebM export with alpha, `.mzp` packages and templates, 45 parametric and 92 picture shapes, pen tool and drawing.

Ranked by value to us:

| # | Feature (Gold only) | Value for motionZ | Evidence |
|---|---|---|---|
| 1 | **On-device AI frame interpolation (FILM)** for slow motion and smooth speed ramps; blend fallback | Very high. Our retime has no optical-flow interpolation. A FILM TFLite model, run offline, plugs directly into our speed-ramp and time-remap code. | `tools/FilmEngine`, `assets/film-v1/film_fp16.tflite` |
| 2 | **Auto Beat Mark** (FFT onsets, tempo, grid snap, bass/full mix) writing timeline markers | Very high for edit culture, and cheap: pure DSP in our Rust audio stack, feeding the marker snapping we already have | `beatmark/AudioBeatAnalyzer` |
| 3 | **Large themed effect library** (1,455 visible; 700 "family" effects in 20 themed tabs) and the 15 effects in `effects.md` §8 | Very high: content breadth is AM's moat, and our 65 is thin. The themed families show cheap scale: one template, 35 named variants. | `assets/effects_gm1..3` |
| 4 | **User-imported custom effects** (XML + GLSL, thumbnail, manage) | High. Our TOML + GLSL manifests could accept user packs with validation (glslang) in a sandboxed category. | `custom/GmCustom*` |
| 5 | **AI upscale ×4** (Real-ESRGAN anime and general, tiled, photo and video) | High for low-resolution source media, and fully offline with small (1–2.5 MB) models | `tools/AiUpscaleEngine`, `assets/goldmotion/*.tflite` |
| 6 | **Tracking:** colour-blob tracker visuals, face tracker and face/point stabilizer | High (stabilisation and attaching to motion), though Gold's version is basic (`android.media.FaceDetector` + template match) and its render step is broken. We would do KLT or template tracking in Rust. | `tracking/TrackingPanel` |
| 7 | **Background removal and depth map** (U2-Net Lite, Depth Anything V2) | High value, but the models are missing from Gold's APK. Depth would also feed depth-aware effects (Depth Map Bokeh). | `tools/BgCutEngine`, `DepthMapEngine` |
| 8 | **Preview render cache** (offscreen pre-render to disk and RAM with budgets, render after idle) | Medium-high. It complements our governor and proxy policy for heavy stacks. | `previewcache/*` |
| 9 | **Media utility tools:** dead/duplicate-frame remover, reverse, compressor, audio converter and repair | Medium. Each is small; dead-frame removal matters for anime and screen-recording edits. | `tools/DeadFrameRemoverPanel`, `ReverseVideoEngine`, `AudioConverterPanel` |
| 10 | **3D Labs:** glTF/GLB/OBJ import and export, PBR-lite materials, 3D text, keyframed camera, render to MP4 | Medium. We have 3D layers but no meshes. glTF import into a 3D layer would be a differentiator; a separate editor is less useful than meshes on the timeline. | `labs/GmGltfImporter`, `GmScenePainter`, `GmRecorder` |
| 11 | **Automatic project backup and restore** across reinstalls | Medium. Protects users; maps onto our `.mzp` export plus a MediaStore bundle. | `backup/GMBackup` |
| 12 | **Project Doctor** (missing media, zero-byte files, cache and codec readiness) | Medium; it reuses our probe and relink code | `ToolStudioActivity` |
| 13 | **Export encoder ranking and fallback** with actionable errors | Medium. We already have CPU fallbacks; ranking out the Google and ittiam software encoders is a quick win. | `export/GMExportCodec`, `ExportReliability` |
| 14 | **Light layer** and **extra blend modes** (Hard Mix, Dissolve, Dancing Dissolve) | Low-medium; we already have 29 modes, so this is three more plus a generated light layer | `light/LightLayerManager`, `com.goldmotion.blend.*` |
| 15 | **In-app AI chat helper with project context** and the mascot | Low-medium. It needs a backend (puter.js is a third-party free gateway), which conflicts with our $0, no-backend constraint. A context-aware help page would be the offline version. | `p400ai/*`, `gold/*` |
| 16 | **Expression presets baked to keyframes** | Low; our QuickJS expressions are already live and more capable | `expression/*` |
| 17 | **Home and editor customisation** (accent, logo, backgrounds) | Low; a theming nicety | `customize/*` |

Not worth copying: the Telegram and Supabase "cloud" with hard-coded secrets, the guest JWT, the YTVD downloader (legal risk), and the signature-killer and anti-tamper libraries.

## 12. Not established

- Whether the tracking visuals render at all. The effect ids are not in the APK, and nothing ran on a device.
- Whether BG Cut and Depth Map download their models at run time. No download URL was found in `com.goldmotion.*`; the only URLs are Telegram, Supabase, cobalt.tools, puter.com and social links.
- The exact behaviour of AM's stock editor methods. Gold's `EditActivity` (`jadx/sources/com/alightcreative/app/motion/activities/EditActivity.java`) declares 247 `native` methods, and no `com.pairip` classes ship. **Inf:** the bodies were moved into the mod's native libraries (`libyoyo.so`/`libX.so`, both `JNI_OnLoad`-registered; the application class is `arm.EpicVm`), like Ultra's pairip virtualisation. They were not analysed.
- jadx finished with exit 137 (killed near the end, after about 23,600 of 23,898 classes), so a few classes may be missing from `jadx/`. Everything cited here was also checked in `apktool/smali*`.
- `unknown/gm3d_check.dex` and `gm3d_iso2.dex` at the APK root are small stray dex files with `LayerParenting.kt` debug info. **Inf:** build leftovers; nothing references them.
