# 20. Export pipeline

How Ultra Motion 6.6.6 turns a `Scene` into a file: the export settings sheet, the parameter model (`ExportParams`, `ExportFormat`, `ExportProgress`), the export flow coroutine with its dialogs, analytics and cache, the "Fellini" export engine (GL render thread, frame clock, MediaCodec encoders, MediaMuxer), the GIF, still-image and image-sequence writers, the watermark, codec capability fallbacks, and where the result ends up (preview screen, share sheet, `MediaStore`).

Rendering of each frame is in [16-rendering-pipeline.md](16-rendering-pipeline.md); decoding of source media and the audio mix are in [19-media-decode-and-audio.md](19-media-decode-and-audio.md); the share sheet, links and template sharing are in [21-share-and-links.md](21-share-and-links.md). The export cache `meta.json` and its pruning are specified in [08-storage-packages-backup.md §9](08-storage-packages-backup.md). The device capability benchmark that sets `maxRes` and `maxLayers*` is in [03-startup-and-di.md §8](03-startup-and-di.md). The Fellini previewer, the rendering-thread executor (`p340fX`) and frame/time conversions are in [12-timeline-and-playback.md §7](12-timeline-and-playback.md).

## Scope & sources

Paths are relative to `analysis/ultra-motion-6.6.6/`.

| Area | Sources |
|---|---|
| Parameter model | `jadx/sources/com/alightcreative/app/motion/scene/{ExportParams,ExportFormat,ExportProgress,ExportOutcome,ExportProblem,VideoEncoding,SceneExporterKt,SceneExporterSuspendKt}.java` |
| Settings UI | `jadx/sources/UO6/*.java` (42 files; `C3238qf` = `ExportListFragment`, `C3218Md`, `C3243vd`, `C3244w6`, `C3234j`, `AbstractC3236n`, `AbstractC3232iF`, `AbstractC3235m`, `AbstractC3219Ml`, `iwV`, `AbstractC3220P`), `SJ0/C2935T.java` (binding), `com/alightcreative/monorepo/settings/{ExportUIMenuItem,ExportedVideoAttachment,AlightSettingsEntity}.java`, `kPg/EnumC15340aC.java`, `p358j/C15138Pl.java` |
| Export flow | `jadx/sources/p160Qk/*.java` (`AbstractC2763j` 2,946 lines, `AbstractC2767r`, `DialogC2751C`, `C2765o`, `fuX`, `Dsr`, `EnumC2769u`, `SPz`, `AbstractC2752Ew`, `g9s`, `DAz`, `C2758Z`), `Y48/AbstractC3635eO.java` |
| Export engine | `jadx/sources/p119Lv/*.java`, `k9w/*.java`, `Sr2/*.java`, `H64/C1246j.java`, `p190UP/*.java`, `bEC/*.java`, `p402oC/*.java`, `p424qO/AbstractC16533n.java`, `aUP/*.java`, `cBL/C7276j.java` |
| GIF | `jadx/sources/p223XK/{C3553j,EnumC3554n}.java`, `com/alightcreative/giflib/GIFLibWrapper.java`, `apktool/lib/arm64-v8a/libalight-giflib.so` |
| Watermark | `jadx/sources/com/alightcreative/app/motion/scene/{SceneOverlay,SceneOverlayKt,SceneOverlay_None,SceneOverlay_StandardWM}.java`, `scene/rendering/SceneRenderingKt.java:820-837` |
| Output | `jadx/sources/com/alightcreative/export/preview/*.java`, `com/alightcreative/app/motion/activities/SaveToStorageActivity.java`, `apktool/res/xml/file_paths.xml` |
| Capability | `jadx/sources/p358j/*.java`, `p017C6/*.java` (benchmark; see doc 03) |

Conventions: strings shown as decoded come from the mod's XOR string scheme (`p438s/C18709…C18715`, `char = arr[off+i] ^ key`; see [11](11-editor-architecture.md) and [09](09-effects-xml-format.md)). They were decoded with a read-only script and are tagged **Confirmed (decoded)**.

---

## 1. Architecture

```mermaid
flowchart TB
  subgraph UI["Settings UI (UO6)"]
    ELF["ExportListFragment (UO6/C3238qf)"] --> EI["ExportInfo (UO6/C3244w6)<br/>persisted per mode"]
  end
  ELF -->|"export(id, exportInfo, isTemplateToggledOn) — EditActivity.E2 (PairIP)"| EA[EditActivity]
  EA -->|"SceneExporterKt.exportParams* (PairIP)"| EP[ExportParams]
  EA --> L["ExportLauncher (p160Qk/AbstractC2767r.ViF)"]
  EA --> TE["TemplateExportFlow (gIX/afx) — doc 21"]
  L --> F["ExportFlow (p160Qk/AbstractC2763j.xMQ)"]
  TE --> F
  F -->|cache hit| R
  F --> CHK["SceneKt.checkCanExport → Set&lt;ExportProblem&gt;"]
  F --> RUN["runExport (AbstractC2763j.gh)<br/>lock + wakelock"]
  RUN --> SE["SceneExporter (p119Lv/Wre) 'felliniExport' GL thread"]
  SE --> PIPE["FelliniExportPipeline (p119Lv/AbstractC2089n.ty)"]
  PIPE -->|MP4| VID["Fellini video exporter (k9w) → aUP encoders + MediaMuxer"]
  PIPE -->|GIF / PNG / JPEG / WEBP| EXT["External export contexts (p160Qk/SPz)<br/>g9s GIF · DAz ZIP seq · C2758Z single"]
  VID --> R["ExportFlowResult (p160Qk/fuX)"]
  EXT --> R
  R --> CR["Crisper hook 'on_export_completed'"] --> PV["ExportPreviewActivity"]
  PV --> SH["ShareHelper (doc 21)"]
  PV --> SV["SaveToStorageActivity → MediaStore"]
```

Every stage after `EditActivity` is readable, except for four PairIP stubs: `SceneExporterKt` (16 methods), `SceneKt.checkCanExport`, the MP4 coroutine body `p119Lv/AbstractC2089n.fuX` and `ExportListFragment`. Those are reconstructed in §4.3, §6.2 and §2.

---

## 2. Export settings UI (`UO6/`)

### 2.1 Export menu items

`ExportListFragment (UO6/C3238qf)` (`SourceDebugExtension`: `com/alightcreative/export/exportlist/ExportListFragment.kt`) is a Hilt fragment with a `RecyclerView` of `ExportModeItem (UO6/C3243vd)`. Which rows appear, and in what order, comes from remote settings `AlightSettingsEntity.export_menu_items` / `export_menu_items_multishare` (`List<String>` of `ExportUIMenuItem` names) (`monorepo/settings/AlightSettingsEntity.java:68`). **Confirmed** (keys); the mapping code is PairIP. **Inferred**

| `ExportUIMenuItem` | `ExportModeItem.Type (UO6/C3243vd.n)` | Menu id (`res/values/public.xml`) | Output |
|---|---|---|---|
| `VIDEO` | `EXPORT_VIDEO` | `action_export_video` `0x7f0a007f` | MP4 (H.264 or HEVC + AAC) |
| `PNG` | `EXPORT_FRAME_PNG` | `action_export_current_frame_png` `0x7f0a007a` | single PNG of the current frame |
| `IMAGE_SEQUENCE` | `EXPORT_IMAGE_SEQUENCE` | `action_export_image_sequence` `0x7f0a007c` | ZIP of PNG or JPEG frames |
| `GIF` | `EXPORT_GIF` | `action_export_gif` `0x7f0a007b` | animated GIF |
| `XML` | `EXPORT_XML` | `action_export_xml` `0x7f0a0080` | project XML ("for workflow integrations") — [21](21-share-and-links.md) |
| `TEMPLATE` | `SHARE_TEMPLATE` | `action_share_template` | template link + video — [21](21-share-and-links.md) |
| `PROJECT_PACKAGE` | `SHARE_PROJECT` | `action_share_project` | alight.link package — [21](21-share-and-links.md), [08 §7](08-storage-packages-backup.md) |
| `CLOUD_BACKUP` | `CLOUD_BACKUP` | `action_upload_to_cloud` | cloud backup — [08 §8](08-storage-packages-backup.md) |
| `PRESET`, `UNDEFINED` | — | — | not mapped to a row |

Sources: `UO6/C3243vd.java` (enum `n`), `monorepo/settings/ExportUIMenuItem.java`. Other ids in `public.xml` (`action_export_png_seq` `0x7f0a007e`, `action_export_jpeg_seq` `0x7f0a007d`, `action_export_xml_embed` `0x7f0a0081`) are legacy menu entries with no row in 6.6.6. **Confirmed**

`ExportModeItem` fields (from `toString`): `type`, `name` (string res), `icon` (drawable res), `item: ExportUIMenuItem`, `rightIcon: {INFO, ARROW}`, `showNewBadge`, `showPremiumBadge`, `showResolutionDropdown`, `exportInfo: ExportInfo?`. **Confirmed**

Tapping the INFO icon on `SHARE_PROJECT` or `SHARE_TEMPLATE` shows an explanatory dialog whose text depends on `PROJECT_PACKAGE` vs `TEMPLATE` (`UO6/AbstractC3220P.java:30-50`). **Confirmed**

Fragment arguments (`C3238qf.Companion.n`): `ProjectID`, `ShowOverflow` (default true), `exportList` (int list), `ListHeight`, `xmlSize`, `multiSelectMediaSize`, `selectedProjectIds` (String[]), `isMultiProjectExport`. **Confirmed**

### 2.2 Per-mode settings: `ExportInfo (UO6/C3244w6)`

| Field (obf) | Meaning | Edited by | Conf. |
|---|---|---|---|
| `n` (int, final) | unknown leading int (format/version tag) | — | Unknown |
| `rl` (int) | export width | resolution dropdown | Confirmed (`AbstractC3235m`, `AbstractC3219Ml`) |
| `t` (int) | export height | resolution dropdown | Confirmed |
| `nr` `Persist.Pl` | codec: `H264AVC`, `H265HEVC`, `NONE` | `codecChoice1/2` buttons | Confirmed |
| `O` `Persist.fuX` | image format: `PNG`, `JPEG`, `NONE` | `formatChoice1/2` | Confirmed |
| `J2` `Persist.Ml` | frame rate option: `LOW`, `REDUCED`, `FULL` | `frChoice1..3` | Confirmed |
| `Uo` (int 0–100) | quality slider value | `qualitySlider` | Confirmed (`C3238qf.Ml.onProgressChanged`) |
| `KN` (bool, final) | parsed from field 8; meaning unknown | — | Unknown |
| `xMQ` (bool, default false) | runtime flag (never parsed); likely "template toggle on" | `templateExportToggle` | Inferred |

Serialization: `toString()` joins the nine fields with `","`. `AbstractC3219Ml.rl(String)` parses back the first eight (field 9 is reset to false). The strings are stored in the prefs `videoExportInfo`, `gifExportInfo` and `imgSeExportInfo` ([08](08-storage-packages-backup.md)). **Confirmed** (the delimiter constant is an obfuscated field, `qUrazMnwDskFs.AshI`; `","` is **Inferred** from `toString`).

### 2.3 Controls on the sheet

View ids in the binding `SJ0/C2935T` (**Confirmed**): `resolutionsDropdown` (`ResolutionDropdown`), `exResolutionHolder/Text`, `codecHolder`, `codecChoice1/2`, `formatHolder`, `formatChoice1/2`, `frameRateHolder`, `frChoice1/2/3`, `frameValueText`, `qualityHolder`, `qualitySlider` (`AlightSlider`), `qualityValueText`, `lowText`/`highText`, `estimateHolder`, `fileSizeTextView`, `availableSpaceTextView`, `mainVideoSize`/`mainAudioSize`/`mainImageSize`/`mainPackageSize`, `templateExportToggle`(`Container`), `toggleInfoIcon`, `exportButton`, `exportWatchAnAdText`, `loadingOverlay`.

| Option | Values | Notes |
|---|---|---|
| Resolution | `RES_2160 "4k"`, `RES_1440 "QHD"`, `RES_1080 "FHD"`, `RES_720 "HD"`, `RES_540 "SD"`, `RES_360`, `RES_270`, `RES_180` (`kPg/EnumC15340aC`) — the value is the **short side** | Options = `SupportedExportResolutions (p358j/C15138Pl)`: 2160/1440/1080/720 only when `maxLayers<res> > 0`, plus 540/360/270/180 always. Labels `"1080p (FHD)"`, or `"<n>p"`. If the project has no video, unsupported sizes are still listed as `"<n>p (No Video)"`; with video they are dropped (`UO6/iwV.java:20-43`). Sorted descending. GIF has its own list (`gifResolutions`). **Confirmed** |
| Codec (video) | H.264 / HEVC | `VideoEncoding.AVC="video/avc"`, `HEVC="video/hevc"`. HEVC halves the bitrate (§2.4). |
| Image format (sequence) | PNG / JPEG | WEBP formats exist in `ExportFormat` but have no UI. |
| Frame rate | `FULL`, `REDUCED`, `LOW` relative to project fps | `FrameRateReducer (UO6/AbstractC3232iF.n)`: if project `fphs ≤ 1500` (≤15 fps): LOW = fphs/3, REDUCED = fphs·2/3; else LOW = fphs/4, REDUCED = fphs/2; FULL = fphs. **Confirmed** |
| Quality | slider 0–100 | video: bitrate curve; image seq JPEG: quality; GIF: stored but not used by the encoder. |
| Template toggle | on/off | only when remote `template_export_toggle_enabled`; adds a QR intro/outro (§7.4, [21](21-share-and-links.md)). |
| Audio on/off | **none** | MP4 always carries audio when the scene has audio (§5.4). |
| Range | **none in the sheet** | `startFrame/endFrame` come from the caller (full scene). |
| Transparency | **none in the sheet** | `ExportParams.opaque` exists; alpha only survives in PNG outputs. |

Summary line per row (`UO6/C3218Md.HI`, strings decoded): video `"MP4 " + <res label> + " " + <fps> + "fps"`; GIF `<res label> + " " + <fps> + "fps"`; image sequence `<PNG|JPEG> + " " + <res label> + " " + <fps> + "fps"`; XML `"for workflow integrations"`. **Confirmed (decoded)**

Premium badges (`membersBadge`, `membersBadgeLock`) and the "watch an ad" text depend on `activeBenefits` / `currentLicenses` from `IapManager (kgE.fuX)`. Logic is PairIP. Described only; see [22](22-account-iap-monetization.md). **Inferred**

### 2.4 Bitrate model (`BitrateCalculator UO6/AbstractC3236n`)

`BitrateTable (UO6/C3234j)` rows `(resolution, min, low, recommended, high, max)` in Mbit/s (`AbstractC3236n.java:9`, **Confirmed**):

| Short side | min | low | recommended | high | max |
|---|---|---|---|---|---|
| 2160 | 8 | 32 | 40 | 64 | 80 |
| 1440 | 4 | 14 | 16 | 24 | 32 |
| 1080 | 1 | 6 | 8 | 12 | 25 |
| 720 | 0.75 | 4 | 5 | 8 | 16 |
| 540 | 0.5 | 3 | 3.5 | 5 | 8 |
| 480 | 0.4 | 2 | 2.5 | 3 | 4 |
| 360 | 0.3 | 0.75 | 1 | 1.25 | 2.5 |
| 270 | 0.2 | 0.6 | 0.75 | 1 | 2 |
| 180 / 0 | 0.1 | 0.4 | 0.5 | 0.6 | 1.5 |

Algorithm `n(pixelCount, fps, exportInfo)`:
1. Row = first row where `pixelCount ≥ res · (res·16/9) · 0.95`.
2. `q = quality/100`. Interpolate linearly: `[0,0.2)` min→low, `[0.2,0.5)` low→recommended, `[0.5,0.8)` recommended→high, `[0.8,1]` high→max.
3. Frame-rate factor: fps < 10 → ×0.5; 10–15 → ×0.75; 16–39 → ×1.0; ≥ 40 → ×1.5. (JADX shows duplicated blocks; this reading is **Inferred**.)
4. HEVC → ×0.5.
5. Result `round(Mbps × 1,048,576)` bit/s.

### 2.5 Size estimates (`FileSizeEstimator UO6/AbstractC3235m`, Confirmed)

- **Video:** `(videoBitrate(shortSide-scaled pixels, fps) + audioBitrate) × durationSec / 8`, with audio bitrate 196,608 if `w·h ≥ 840,000`, 131,072 if `≥ 144,000`, else 24,576. These are likely the real AAC bitrates (192/128/24 kbit/s, 1 kbit = 1024 bit). **Inferred**
- **GIF:** `w·h · (fps · durationSec) / 3` bytes.
- **Image sequence:** PNG `w·h·4 · fps · durationSec / 4`; JPEG `w·h·3 · fps · durationSec / (102 − quality) / 3`.

---

## 3. Parameter model

### 3.1 `ExportFormat` (`scene/ExportFormat.java:44-75`, Confirmed)

| Value | hasAudio | hasVideo | muxerOutputFormat | bitmapFormat | bitmapExt | Supported by engine (`AbstractC2089n.o`, `:771`) |
|---|---|---|---|---|---|---|
| `VIDEO_MPEG4` | ✓ | ✓ | 0 (`MUXER_OUTPUT_MPEG_4`) | — | "" | yes |
| `VIDEO_3GPP` | ✓ | ✓ | 2 (`3GPP`) | — | "" | **no** (throws "The requested format is not supported") |
| `VIDEO_WEBM` | ✓ | ✓ | 1 (`WEBM`) | — | "" | **no** |
| `GIF` | | ✓ | null | — | "" | yes |
| `PNG_ZIP` | | ✓ | null | PNG | `png` | yes |
| `JPEG_ZIP` | | ✓ | null | JPEG | `jpeg` | yes |
| `WEBP_ZIP` | | ✓ | null | WEBP | `webp` | yes (no UI) |
| `PNG_PLAIN` | | ✓ | null | PNG | `png` | yes |
| `JPEG_PLAIN` | | ✓ | null | JPEG | `jpeg` | yes (no UI) |
| `WEBP_PLAIN` | | ✓ | null | WEBP | `webp` | yes (no UI) |
| `M4A` | ✓ | | null | — | "" | **no** |

### 3.2 `ExportParams` (`scene/ExportParams.java:12-57`, Confirmed)

A Kotlin data class. Its `toString()` is part of the cache key (§4.5), so field order and names matter.

| # | Field | Type | Default | Meaning |
|---|---|---|---|---|
| 1 | `width` | int | | output width in px |
| 2 | `height` | int | | output height in px |
| 3 | `audioBitrate` | int | | AAC bit/s |
| 4 | `videoBitrate` | int | | bit/s |
| 5 | `idrInterval` | int | | requested key-frame interval (s). Not forwarded: the encoder always uses 1 s (§5.3). |
| 6 | `fphs` | int | | frames per hundred seconds (fps × 100) |
| 7 | `format` | `ExportFormat` | | |
| 8 | `audio` | bool | | include audio |
| 9 | `video` | bool | | include video |
| 10 | `startFrame` | int | | first frame (inclusive) |
| 11 | `endFrame` | int | | end frame (exclusive); flow requires `endFrame > startFrame` |
| 12 | `videoMime` | String | | `"video/avc"` or `"video/hevc"` |
| 13 | `audioMime` | String | | `"audio/mp4a-latm"` (anything else falls back to the default, also AAC) |
| 14 | `audioSampleRate` | int | | Hz |
| 15 | `audioChannelCount` | int | | |
| 16 | `startOfNoWatermarkPeriod` | int | 0 | ms; watermark suppressed in `[start, start+duration)` |
| 17 | `durationOfNoWatermarkPeriod` | int | 0 | ms |
| 18 | `imageQuality` | int | 100 | `Bitmap.compress` quality |
| 19 | `opaque` | bool | | render with opaque background (passed to `renderWithGpu`) |

### 3.3 Other types (Confirmed)

| Type | Fields | Notes |
|---|---|---|
| `ExportProgress` | `current`, `max` | `ZERO = (0, Int.MAX_VALUE)`. In the engine `current = round(p · durationMs)`, `max = durationMs` (`AbstractC2089n.Wre.j:278`). `getPercentage = current/max`; `getRemaining = max − current` (`SceneExporterSuspendKt`). |
| `ExportOutcome` | `peakMediaUsage: ICC.C1397qz?`, `error: Throwable?` | success when `error == null`. The engine always returns `peakMediaUsage = null` (`p119Lv/Wre.java`). |
| `ExportProblem` | `SceneResTooHigh`, `SceneResTooHighWithVideo`, `ContentResTooHigh`, `ContentTooHeavy`, `MissingOrErrorContent` | from `SceneKt.checkCanExport` |
| `ExportResult (p160Qk/C2765o)` | `outcome`, `completedProgress`, `elapsedTimeMillis` | |
| `ExportFlowResult (p160Qk/fuX)` | `data: File`, `saveToStorageTarget: File?`, `indexMedia: Boolean (true)`, `saveCompleteMsg: @StringRes`, `mimeType`, `chooseDialogTitle`, `projectType: SceneType`, `projectId`, `params`, `sceneTotalTimeSec`, `exportSnapshot: rWZ/C16716n?` | handed to the preview screen |
| `WatermarkOptions (cBL/C7276j)` | `shouldHide`, `newDesign` | `DEFAULT = (true, false)` (used by thumbnails) |
| `WatermarkPlacement (p160Qk/EnumC2769u)` | `ON_TOP`, `ON_SIDE`, `ON_BOTTOM`, `NONE` | cache-key variant only (§4.5) |

### 3.4 `SceneExporterKt` (16 PairIP stubs, reconstruction)

`jadx/sources/com/alightcreative/app/motion/scene/SceneExporterKt.java:39-71` (the 16 `native` declarations; the JADX file is 72 lines) and `apktool/smali_classes2/com/alightcreative/app/motion/scene/SceneExporterKt.smali:89-135`; source file `SceneExporter.kt`, 236 lines (SMAP `1#1,236:1`, `SceneExporterKt.smali:73`). The bodies run in the PairIP VM. The behavior below is reconstructed from signatures, the `WhenMappings` on `Bitmap.CompressFormat`, field names and readable callers. All **Inferred** unless noted.

| Stub | Signature | Reconstructed behavior |
|---|---|---|
| `exportParamsVideo` + `$default` | `(Scene, ExportInfo, startFrame=0, endFrame=?, audioSampleRate=?, audioChannelCount=?, videoBitrate, audioBitrate=?, fphs=?, videoEncoding=AVC)` | `ExportParams(width, height)` = scene scaled so the short side equals `exportInfo` short side (rounded to even). `fphs` = `FrameRateReducer(scene.fphs, exportInfo.frameRate)`. `videoMime = encoding.mime`, `audioMime = "audio/mp4a-latm"`, `format = VIDEO_MPEG4`, `audio = scene has audible content`, `video = true`, `idrInterval = 1`, `opaque = true`. Defaults: `endFrame = frame count of scene.totalTime`; sample rate 44,100 or 48,000 and 2 channels (exact values Unknown); `audioBitrate` likely 192/128/24 kbit/s as in §2.5. |
| `exportParamsGif` + `$default` | `(Scene, ExportInfo, startFrame, endFrame, fphs)` | `format = GIF`, `audio = false`, bitrates 0, mimes `""`. |
| `exportParamsImageSeqInZip` + `$default` | `(Scene, ExportInfo, startFrame, endFrame, fphs, CompressFormat, imageQuality)` | `format` = `PNG_ZIP`, `JPEG_ZIP` or `WEBP_ZIP` per the `WhenMappings` (JPEG→1, PNG→2, WEBP→3). `opaque = (format != PNG)`. |
| `exportParamsImage` + `$default` | `(Scene, exportFrame, fphs, CompressFormat, imageQuality)` | `format = *_PLAIN`; `startFrame = exportFrame`, `endFrame = exportFrame + 1`; scene native size. |
| `isEncoderSupported` | `(VideoEncoding, width, height): Boolean` | Query `MediaCodecList` for an encoder of `encoding.mime` whose `VideoCapabilities.isSizeSupported(w,h)` (used to grey out HEVC). |
| `lockForExport` / `unlockForExport` | `()` | Set or clear the `@Volatile lockedForExport` flag and log a message (`lockForExport$lambda$2` and `unlockForExport$lambda$4` return the log strings). Called around every export (`p160Qk/AbstractC2763j.java:2872,2903,2923`, **Confirmed**). Other subsystems (thumbnails, cache cleaners) presumably check the flag. |
| `withLockForExport(block)` | | `lock; try { block() } finally { unlock }`. |
| `n()`, `rl()` | `String` | log-message lambdas. |

---

## 4. Export flow (`ExportFlow p160Qk/AbstractC2763j`)

### 4.1 Entry points

| Entry | Caller | Notes |
|---|---|---|
| `ExportLauncher.ViF (p160Qk/AbstractC2767r.java:201)` | `EditActivity` (PairIP) for video, GIF, PNG, image sequence | launches in the activity's `lifecycleScope`, calls `ExportFlow.xMQ`, then on success runs Crisper hook `on_export_completed` (`xAo/rv6`) and opens `ExportPreviewActivity` (`AbstractC2767r.j.O:121`). **Confirmed** |
| `TemplateExportFlow (gIX/afx.t)` | template toggle / share template | prepends or appends the QR card, exports MP4, then opens the preview with link and QR images. See [21](21-share-and-links.md). **Confirmed** |

`ExportFlow.xMQ(activity, scene, renderStatsListener: p177Si/InterfaceC3029Xo?, projectId: UUID, params, extension, mimeType, progressMessage, shareMessage(chooseDialogTitle), originHash = SceneKt.getSha1(scene), eventLogger, watermarkOptions, exportSnapshot, qrCodeGenerationError)`. The last flag is only echoed into `ExportFlowCompleted` (`:1098,1331`); the template flow sets it when the link/QR images failed runs `AbstractC1267Ml.ck(activity, block)` (a helper that runs the block tied to the activity) (`:2943`). **Confirmed**

### 4.2 Sequence

```mermaid
sequenceDiagram
  autonumber
  participant ED as EditActivity (PairIP)
  participant FL as ExportFlow (p160Qk/AbstractC2763j)
  participant FS as cache/export/&lt;sha1&gt;
  participant CK as SceneKt.checkCanExport
  participant RX as runExport (gh)
  participant SE as SceneExporter (p119Lv/Wre)
  participant GL as "felliniExport" GL thread
  participant ENC as Encoders + MediaMuxer (aUP)
  participant AN as EventLogger
  participant PV as ExportPreviewActivity
  ED->>FL: xMQ(scene, params, ext, mime, …)
  FL->>FL: require ext non-empty, no leading "."
  alt endFrame <= startFrame
    FL-->>ED: alert (empty project / nothing to export), return null
  end
  opt GIF and (short side > 640 or fphs > 3100 or duration > 20 s)
    FL->>ED: "GIF Export Warning" → Cancel = null / Continue
  end
  FL->>FS: key = SHA1(scene.sha1 + params.toString() + placement)
  alt <title>.<ext> and meta.json exist
    FL->>FS: meta.shareDates += now
    FL->>AN: ExportFlowCompleted(snapshot with fileSize)
    FL-->>ED: ExportFlowResult(cached file)
  end
  FL->>CK: on Dispatchers.Default, show "prepare" dialog
  CK-->>FL: Set<ExportProblem>
  opt problems not empty
    FL->>ED: "This project cannot be exported" + bullets → Cancel / Export anyway
  end
  FL->>FS: mkdirs; delete old file and meta.json
  FL->>AN: export_begin {content_type,fphs,width,height,video_bitrate,audio_bitrate,force_export}
  FL->>AN: Started(menuId, [projectId])
  FL->>RX: async in coroutineScope; progress dialog Cancel → job.cancel()
  RX->>RX: lockForExport(); WakeLock "AlightMotion::Export"
  RX->>SE: exportScene(ctx, logger, scene, file, params, watermark, onProgress)
  SE->>GL: create executor "felliniExport"
  loop each output frame (PTS)
    GL->>GL: renderWithGpu(frame, EXPORT, watermark)
    GL->>ENC: eglSwapBuffers with PTS / glReadPixels
    SE-->>FL: ExportProgress → dialog % and "N minutes left"
  end
  ENC-->>SE: EOS, muxer.stop
  SE-->>RX: ExportOutcome(error?)
  RX->>RX: release wakelock, unlockForExport()
  alt success
    FL->>AN: export_uniqueproject_complete (first time per project)
    FL->>AN: Completed + export_complete {+elapsed_time_seconds,duration_seconds,export_rate,force_export}
    FL->>FS: write meta.json (ExportMetadata)
    FL-->>ED: ExportFlowResult
    ED->>PV: Crisper on_export_completed, then start preview
  else failure
    FL->>AN: Failed(exception) + export_fail; Crashlytics.recordException
    FL->>ED: "<EXT> Export Failed" dialog with diagnostics
  else user cancel
    FL->>AN: Canceled + export_user_cancel
  end
```

### 4.3 Step details (`invokeSuspend`, `AbstractC2763j.java:930-2740`, Confirmed unless noted)

The coroutine body is duplicated six times by the compiler (one copy per resume state). The logic is the same in each copy.

1. **Validate** extension (`:1018`). Extensions used: `mp4`, `gif`, `png`, `zip`, `jpg` (from callers). If `endFrame ≤ startFrame`, show one of two messages (string res `0x7f140756` when `totalTime ≤ 0` or the scene has no elements, else another) and return null (`:1443`).
2. **GIF warning** `m9917ty` (`:2936`): format GIF and (`min(w,h) > 640` or `fphs > 3100` or `scene duration > 20,000 ms`). The dialog reads: "The resolution, frame rate, or duration of this project are higher than recommended for sharing in GIF format…". "Force GIF export" continues (`:338`).
3. **Paths.** `title = scene.title` (blank → project UUID), trimmed, with `/` replaced by `-`. File `cache/export/<key>/<title>.<ext>`, metadata `cache/export/<key>/meta.json` (`:1036-1046`). The public save target is `<public dir>/Alight Motion/<title> [<key[0:7]>].<ext>`, where the public dir is `Pictures` for GIF/PNG/JPEG/WEBP plain, `Movies` for MP4/3GPP/WEBM, `Music` for M4A, and **none** for ZIP sequences, which can only be shared (`:1047-1080`). The decompiled null check is inverted; the intent is "no dir → no target". **Inferred**
4. **Cache hit** (`:1083-1110`): if both files exist and `meta.json` parses, append `now` to `shareDates`, rewrite it, log `ExportFlowCompleted` with `fileSize`, and return immediately.
5. **Pre-check** (`:1113-1235`): show the full-screen "prepare" dialog (`Theme_App_PrepareExportDialog_FullScreen`). `SceneKt.checkCanExport(scene, ContentResolver)` (PairIP) runs on a background dispatcher. Problems become the message `"This project cannot be exported\n\n"` plus bullets, followed by `"\nYou can try to export the project anyway, but the export process might not complete normally."`:

   | Problem | Message | Reconstructed check (Inferred) |
   |---|---|---|
   | `SceneResTooHigh` | "• The project resolution (WxH) is higher than the maximum export resolution (`maxRes`p) supported for this device." | `min(w,h) > Persist.maxRes` |
   | `SceneResTooHighWithVideo` | "… supported for this device when using video." | scene has video and `min(w,h) > maxResWithVideo` |
   | `ContentResTooHigh` | "• Video clips in this project have a higher resolution than this device supports." | a source video's short side > `maxResWithVideo` |
   | `ContentTooHeavy` | "• The number of video clips active at the same time is more than this device can support." | peak concurrent video layers > `maxLayers<res>` |
   | `MissingOrErrorContent` | "• Media required by this project is missing or not accessible." | unreadable media URI |

   The negative button cancels; the other button logs "Force export" and continues with `force_export = true`.
6. **Prepare dir** (`C18322n`): `mkdirs`, delete the old file and old `meta.json`.
7. **Progress dialog** `ExportProgressDialog (p160Qk/DialogC2751C)`, non-cancelable, with a progress bar (`max = progress.max`), a `"<n>%"` label, a message and a cancel button. `AbstractC3028QJ.t()` resets render statistics (doc 12). Analytics are logged (§8).
8. **Run** (`Wre`, `:495-685`): `async { runExport() }` while the cancel button calls `job.cancel("The user canceled the export")` and logs `Canceled` and `export_user_cancel` (`:626-630`). After join, a cancelled job yields `null` and the flow returns null.
9. **runExport** `gh` (`:2850-2925`): `lockForExport()`, acquire `PARTIAL_WAKE_LOCK "AlightMotion::Export"`, call `SceneExporterSuspendKt.exportScene`, measure elapsed time, release, `unlockForExport()`.
10. **ETA** (progress lambda `Ml`, `:150-198`): at most every 5 s and only when progress advanced, `remainMs = remaining · Δt / Δcurrent`. The text is shown only when it is within 40 s of the previous estimate: `"<1 minute left"`, `"1 minute left"` or `"N minutes left"`.
11. **Result.** The decompiled `if (error != null)` before the success branch is inverted (success = `error == null`). **Inferred**
    - Success: `projectsExported++`. If the project UUID is not yet in `exportedProjectIds`, add it and log `export_uniqueproject_complete`. Log `Completed` and `export_complete`, and `ExportFlowCompleted(snapshot.copy(fileSize))`. Write `ExportMetadata(projectID, projectHash=originHash, exportHash=key, params, exportDate=now, shareDates=[now], appBuild=1028425, exportElapsedMs, exportSize, watermark = !shouldHide)` as Moshi JSON (`:1336-1352`; write failures go to Crashlytics). Return `ExportFlowResult(file, saveTarget, indexMedia=true, saveCompleteMsg=0x7f140b7f, mimeType, shareMessage, scene.type, projectId, params, totalTime/1000, snapshot)`.
    - Failure: log `Failed(menuId, [id], Exception(error))` and `export_fail`, and record to Crashlytics. Message = `error.message ?: localizedMessage ?: class simpleName`. The failure frame is `duration · completedProgress.percentage` formatted `mm:ss:ff` (0 if progress is still `ZERO`). The dialog title is `"<EXT> Export Failed"`, with body `"Something went wrong while trying to render and encode your content for sharing.\n\n<message>\n\n5.0.273.1028425(1028425)/<W>x<H>/P<peak or ?>/HD<maxLayers720>/FHD<…1080>/QHD<…1440>/UHD<…2160>/@<frame>"` (`:1386-1425`).

### 4.4 Progress and cancellation semantics

- Progress originates as `FMProgressValue (k9w/I28)`, a float in `[0,1]` (values are validated, and `0.9999` is the cap before completion). It is converted to `ExportProgress(round(p·durationMs), durationMs)` (`p119Lv/AbstractC2089n.Wre.j.n`). **Confirmed**
- Cancellation is cooperative coroutine cancellation. `CancellationException` is rethrown through `SceneExporter` (never wrapped into `ExportOutcome`). The `finally` path closes the rendering executor (`AbstractC0361Ml.n(executor, cause)`), releases the external context (`SPz.release`, via `onCompletion`) and releases codecs and muxer (`aUP/fuX.java:455-537`). The partial file stays in the cache dir and is deleted by the next export with the same key, or by the cleaners. **Confirmed** / **Inferred** for cleanup order.

### 4.5 Export cache key

`exportHash = hex(SHA1(SceneKt.getSha1(scene) + params.toString() + placement.name))` (`qie`, `:2928-2932`). `placement = WatermarkPlacement.az(shouldHide, scene)`: `NONE` if hidden; `ON_SIDE` if portrait; otherwise `ON_TOP` or `ON_BOTTOM` from `Persist.wmPosition` (`:2835-2846`). Any change to scene content, parameters or watermark gives a new key. Cache lifetime and cleaning: [08 §9](08-storage-packages-backup.md); startup cleaner: [03](03-startup-and-di.md). **Confirmed**

---

## 5. Fellini export engine

### 5.1 `SceneExporter.exportScene` (`p119Lv/Wre.m7352n`, Confirmed)

1. `executor = RenderingThreadExecutor.create(ctx, "felliniExport", true)` (`p340fX/AbstractC14449w6`): a dedicated GL thread with an EGL context (doc 12/16).
2. Build `SceneExportCompositionInstruction (p119Lv/CN3)(scene, watermarkOptions, ContentResolver wrapper HI0/C1272Q, params, textureCache = p484z/CN3(executor.gctx, RGB_888))`.
3. `flow = FelliniExportPipeline.ty(ctx, logger, file, instruction, executor)`. `collect` forwards each `ExportProgress` to `onProgress`.
4. Any `Exception` other than cancellation → `ExportOutcome(null, e)`; success → `ExportOutcome(null, null)`. The executor is always closed.

### 5.2 Pipeline selection (`p119Lv/AbstractC2089n`)

| Function | Line | Role |
|---|---|---|
| `ty(ctx, logger, file, instr, executor)` | `:812` | Reject unsupported formats (§3.1). If `AbstractC2752Ew.rl(params)` (format uses an external context, i.e. not MP4) → `gh` (image path); else → `te` (video path). |
| `gh(instr, file, executor, ctx)` | `:706` | Image path: create the `SPz` context for the format (`AbstractC2752Ew.n`); build a composition with `p108Kp.I28.KN(scene)` (scene → Fellini composition, shared with the previewer) restricted to `TimeRange(timeFromFrame(start), timeFromFrame(end))`; single-image contexts use a one-frame range (`AbstractC2752Ew.t`). Drive frames with `Sr2/AbstractC3061w6.t(…, fps = fphs/100, …)`. `onStart → SPz.n()`, `onCompletion → SPz.release()`. |
| `te(instr, executor, file, ctx, logger)` | `:807` | Video path: `flow { AbstractC2089n.fuX(...) }`; the body is **PairIP** (§5.3). |
| `nY(params)` | `:765` | `ExportParams → FMExportSettings (k9w/C15302n)`: `Video(frameRate = fphs/100, resolution = (w,h), bitRate = videoBitrate, mime = AVC or H265)`, `Audio(stream16BitProperties = (channels, sampleRate), bitRate = audioBitrate, mime = AAC)`. |
| `r(params, settings)` | `:801` | Copy adjusted settings back: `width,height ← video.resolution`, `audioBitrate ← audio.bitRate`, `videoBitrate ← video.bitRate`, `fphs ← floor(frameRate·100)`, `audioSampleRate ← stream sample rate`. |
| `Ik(params)` | `:621` | Swap `width` and `height`. |
| `Z(scene)` | `:663` | `height > width` (portrait). |
| `S(exec, instr, frame, map, w, h)` | `:627` | Render one frame: `renderWithGpu(scene, frame, viewport w×h, RenderMode.EXPORT, empty selection, opaque = params.opaque, topLevel = true, cropRect = full scene, exportParams, watermarkOptions, userPreviewMode = nKE(...))`. See [16 §3](16-rendering-pipeline.md). |
| `HI(executor)` → `CN3` | `:57-125` | Video frame compositor. Frame number = `frameNumberFromPTSNanos(min(pts, totalTime·10⁶), fphs)`; video textures for the frame from `p108Kp.I28.xMQ`. With rotation `DEGREE_0` it renders straight into the encoder surface. Otherwise it renders into an offscreen `"unrotatedSceneContents"` RGB_888 texture of the unrotated size and draws it with a rotation quad (`aYN`: 90°, 180° or 270° UV meshes, `:668-690`). The encoder surface PTS is set through `eglPresentationTimeANDROID` (`Ij5/C1478n.java:100`). |
| `az(SPz, executor)` → `I28` | `:127-170` | Image frame compositor: `SPz.Z(exec, ptsNanos)` (bind framebuffer and timing), `S(...)`, then `SPz.T(exec)` (read back and encode). |

### 5.3 Video path (MP4)

The PairIP lambda `AbstractC2089n.fuX` (`invokeSuspend`, `O`, `xMQ(ExportParams)`, `n(ExportParams)`) is reconstructed from its captured fields (`instruction`, `eventLogger`, `executor`, `file`, `context`), the helper `p119Lv/I28` (`ExportParams → fuX.n(params)`), and the readable callees. **Inferred**

```text
settings  = nY(params)                                      # FMExportSettings
adjusted  = ExportSettingsAdjuster.default.adjust(settings)  # H64/C1246j → nearest supported video+audio params
if adjusted == null: throw (no encoder)                      # surfaces as export failure
params'   = r(params, adjusted)                              # sizes/bitrates the device can do
emitAll( FelliniVideoExporter.Uo(composition(scene, range), Uri.fromFile(file), adjusted,
         ctx, compositor = HI(executor), resourceProvider, allowRotation=true, logger)
         .map { FMProgressValue → ExportProgress } )
```

`FelliniVideoExporter (k9w/AbstractC15301j.Uo/KN)` creates a `MediaExporter (aUP/fuX)` session (`n(ctx, outputUri, videoPair, audioPair, allowFallback)`) and then:

- **Frame clock** (`k9w/AbstractC15301j.J2:1073`): PTS sequence `t_i = range.start + i / fps` seconds (`i = 0,1,2,…`), taken while `t_i < range.end`. **Confirmed**. Each `t_i` goes to the compositor, which renders frame `frameNumberFromPTSNanos(t_i)` (`TimeKt`, PairIP; [06](06-keyframes-easing-animators.md) / [12](12-timeline-and-playback.md)) and sets the surface timestamp to `t_i − range.start`. Frame-accurate output depends on `fps` being exactly `fphs/100`, so 29.97 is `fphs = 2997` → 29.97 fps.
- **Audio**: a PCM16 track from the Fellini audio graph (scene audio mix, doc 19) is fed to the AAC encoder through `aUP/CN3.nr`. JADX failed on the feeder; the smali gives the following. **Confirmed (smali)**

  ```text
  # aUP/CN3.J2(codec, inputFormat, callback, pcmFlow)   apktool/smali_classes5/aUP/CN3.smali:6-238
  props        = streamProperties(inputFormat)            # qO/w6.n: sampleRate, channelCount, encoding
  bytesQueued  = 0                                        # Ref.IntRef, a byte count (w9/w6)
  pcmFlow.collect { buf ->                                # aUP/CN3$I28.n  apktool/smali_classes8/aUP/CN3$I28.smali:52-274
    while buf.hasRemaining():
      ptsUs  = (0 + framesToDuration(bytesToFrames(bytesQueued, props), props.sampleRate)).inWholeMicroseconds
      index  = callback.inputIndices.receive()            # suspends until onInputBufferAvailable
      n      = copy min(dst.remaining, buf.remaining) bytes into codec.getInputBuffer(index); dst.flip()
      codec.queueInputBuffer(index, 0, dst.remaining, ptsUs, 0)     # ILm/j.n  apktool/smali_classes9/ILm/j.smali:6-61
      bytesQueued += n
  }                                                       # a CodecException → raise AudioEncoderFailure(stackTrace)  (aUP/I28)
  index = callback.inputIndices.receive()
  codec.queueInputBuffer(index, 0, 0, 0, BUFFER_FLAG_END_OF_STREAM=4)   # ILm/j.rl :63-85, EOS carries pts 0
  return Success(Unit)
  ```

  So the PTS is derived only from the cumulative bytes queued, not from any timestamp in the source. A source buffer larger than one codec input buffer is split over several input buffers. A null input buffer throws `"Unexpected null ByteBuffer returned by codec!"`. The audio session (`aUP/CN3$j$n`, `CN3$n`, `CN3$n$j`) runs `codecProvider(name)`, `setCallback(callback, handler)`, `configure` (`qO/n.n`), and a plain `start()`. It then launches the feeder on `Dispatchers.Default` with the PCM flow passed through `buffer(0)` (`apktool/smali/aUP/CN3$n$j.smali`), and emits the drain flow `aUP/CN3.O` (below). Afterwards it calls `stop()` and `release()`, with `release()` also on failure. Audio has **one** codec name and no fallback list: the name is the first match of the exact audio lookup `ase.j.rl` (`apktool/smali_classes2/aUP/fuX.smali:340-358`).

### 5.4 Encoders and muxer (`aUP/`)

**Codec selection.**

| Class | Role | Rules (Confirmed) |
|---|---|---|
| `VideoEncoderProvider (aUP/C3894Xo)` | `ase.I28` | Codec list: `MediaCodecList(REGULAR_CODECS).codecInfos`. **exact** (`n`): encoders whose type matches the mime, that support `COLOR_FormatSurface` (`2130708361`), whose bitrate range contains the bitrate, and that `areSizeAndRateSupported(w,h,fps)` → list of names, in codec-list order. **any** (`rl`): every encoder for the mime. **nearest** (`t`): over surface-capable encoders, align width and height to `widthAlignment`/`heightAlignment` (each off by ≤ 8 px), require `areSizeAndRateSupported(aligned, fps)`, and score with `EncoderCandidateScore (aUP/Wre)` = smallest alignment delta first, then highest clamped bitrate. Returns `VideoParams` with the aligned size and the bitrate clamped into the range. Errors: "No encoder found supporting exactly …", "No encoder found for … or similar. Available encoders for …". |
| `AudioEncoderProvider (aUP/C3904j)` | `ase.InterfaceC7106j` | Filters by mime, `isSampleRateSupported`, channel count (API 31+: `min ≤ n ≤ maxInputChannelCount`, else `n ≤ max`), and bitrate range (`AbstractC3908w6`). **nearest** picks the encoder with the highest clamped bitrate; **exact** picks the first. |
| `VideoParamsSupportChecker (bEC/C7146n)` / `AudioParamsSupportChecker (bEC/C7145j)` | `fOK.CN3` / `fOK.InterfaceC14437j` | thin wrappers that call the providers' *nearest* lookup; default instances come from `p190UP/AbstractC3253w6` and `AbstractC3251j`. |
| `DefaultExportSettingsAdjuster (H64/C1246j)` | `k9w.InterfaceC15303w6` | video nearest (without rotation) and then audio nearest. Either failing → `null`. |

**MediaFormat** (`p424qO/AbstractC16533n.nr`, `p402oC/CN3`, `p402oC/AbstractC16150w6`, Confirmed):

| Key | Video | Audio |
|---|---|---|
| `mime` | `video/avc` or `video/hevc` | `audio/mp4a-latm` |
| `bitrate` | `VideoParams.bitRate` | `AudioParams.bitRate` |
| `width` / `height` | rotated dimensions (`AbstractC2519n.rl(dims)`) | — |
| `i-frame-interval` | `VideoParams.iframeInterval`, default **1** (no caller overrides it) | — |
| `frame-rate` | float fps | — |
| `color-format` | `2130708361` (Surface) | — |
| `sample-rate` / `channel-count` | — | from stream properties |
| profile / level / bitrate-mode / AAC profile | **not set** (codec defaults: usually VBR, Baseline/High per vendor, AAC-LC) | |

**Rotation.** `AbstractC15300Ml.J2(settings, allowRotation)`: when allowed and `width/height < 1` (portrait), `VideoParams.dimensions` carries `DEGREE_90`. The encoder is configured with the swapped (landscape) size, `MediaMuxer.setOrientationHint(90)` is set (`aUP/fuX.java:1089`), and the compositor renders rotated (§5.2). This works around encoders that cap height below width. **Confirmed** mechanism; **Inferred** motive.

**Codec start with fallbacks** (`aUP/CN3.KN`, `:1323`; `aUP/I28`): for the ordered list of codec names, `MediaCodec.createByCodecName(name)` (`aUP/fuX.java:900`), `configure(format, surface=null, crypto=null, CONFIGURE_FLAG_ENCODE)`, then `start()`. A `CodecException` on either step becomes `CodecFailure(message = "Failed to configure codec '<name>' with\n  format: …\n  flags: …\nException: …" or "Failed to start codec …")`, and the next name is tried. When every name fails, the error is `"Codec failures encountered: \n\tFailure #1: …"`. If the *exact* lookup returned nothing and `allowFallback` is set, the list falls back to *all* encoders for the mime (`aUP/fuX.Uo:1056-1076`). The video encoder runs in async mode (`setCallback(C3892Ml, handler)` on an "Exporter handler" `HandlerThread`). Its input is a Surface (`fOK.Wre.n(surface)`), and `signalEndOfInputStream()` is sent after the last frame (`aUP/CN3.java:100-120`). **Confirmed**

**Fallback loop, exact order** (`aUP/CN3$Wre$n.invokeSuspend`, which JADX failed on; `apktool/smali_classes9/aUP/CN3$Wre$n.smali:118-943`). **Confirmed (smali)**

```text
failures = []; succeeded = false
for name in codecNames:                       # exact-lookup order; or all encoders for the mime when exact is empty and allowFallback (aUP/fuX.smali:250-301)
  keepTrying = true
  result = raiseScope {
    codec = codecProvider(name).bind()        # createByCodecName
    callback = aUP/Ml(); codec.setCallback(callback, handler)    # before configure (async mode)
    configure(codec, format, crypto=null).bind()                 # qO/n.n → configure(format, null, null, ENCODE); CodecException/CryptoException → CodecFailure
    surface = codec.createInputSurface()
    start(codec).bind()                                          # qO/n.Uo; CodecException → CodecFailure
    keepTrying = false                        # once started, no further fallback
    try { coroutineScope { session(codec, callback, surface) } }  # aUP/CN3$CN3
    finally { surface.release() }
    codec.stop(); succeeded = true
    finally codec.release()                   # release on every path after the codec was created
  }
  if result is Failure: failures += result.error
  if !keepTrying: break
if !succeeded: raise CodecFailure("Codec failures encountered: \n" + "\tFailure #i: <f>\n"…)   # aUP/CN3.Uo
```

So configure and start failures move on to the next name, but a failure *after* `start()` (during encoding) ends the loop and is reported in the aggregate "Codec failures encountered" message. The video session `aUP/CN3$CN3` launches `CN3$CN3$j` on `Dispatchers.Default`, which runs `surfaceConsumer.n(surface)` (the frame renderer) and then `codec.signalEndOfInputStream()` (`apktool/smali_classes7/aUP/CN3$CN3$j.smali`). Meanwhile it emits the drain flow.

**Callback and drain** (`aUP/Ml` = `C3892Ml`, `apktool/smali/aUP/Ml.smali:23-164`; drain `aUP/CN3$w6$n`, `apktool/smali_classes2/aUP/CN3$w6$n.smali:88-451`). **Confirmed (smali)**
- `aUP/Ml` holds two unlimited channels: `inputIndices` (`onInputBufferAvailable(i)` → `InputBuffer(i)`) and `outputs` (`onOutputFormatChanged(f)` → `FormatChanged(f)`, `onOutputBufferAvailable(i, info)` → `OutputBuffer(i, info)`). After an output buffer whose `info` has the EOS flag (`oVe/j.rl`), the `outputs` channel is closed. `onError(e)` closes both channels with `e`.
- The drain iterates `outputs` until it is closed. `FormatChanged` becomes `ase.n$n(format)`. `OutputBuffer` becomes `ase.n$j(codec.getOutputBuffer(i), info)`, is emitted (the muxer writes it), and then `releaseOutputBuffer(i, false)`. A null output buffer throws `"Unexpected null codec output buffer for index: <i>"`. A `CodecException` while draining is raised as `aUP/I28(stackTrace)`. The EOS-flagged buffer is itself emitted before the channel closes.

**Muxer** (`MediaMuxerFactory aUP/Dsr`, `MuxerTrackCoordinator aUP/C3906o`, `aUP/AbstractC3907qz`, Confirmed):
- The output Uri is opened as a file descriptor, and `new MediaMuxer(fd, 0 /* MPEG_4 */)` is created on the IO dispatcher.
- `C3906o(tracksNumber, muxer)`: an array of track indices initialised to −1. On `OutputFormatChanged(format)` for track *i*, `addTrack(format)`. When every track has a format, `muxer.start()` is called (`CompletableDeferred`). Samples (`EncodedData(buffer, info)`) are written with `writeSampleData(trackIndex, buffer, info)` once started. Buffers that arrive earlier wait on the deferred. Errors: "Output data produced before the format change: …", "The audio track … produced a new output format: …", and on stop "Cannot stop the muxer when some of the track haven't produced the output format: …".
- `presentationTimeUs` is taken from the encoder's `BufferInfo`; progress = `pts / range.duration` (`AbstractC3907qz.java:224`).

### 5.5 GIF (`GifExportContext p160Qk/g9s`, Confirmed)

- `n()` (start): `GifEncoder (p223XK/C3553j)(path, w, h, loop = 0, quantizer = MedianCut(3), dither = false)` → JNI `GIFLibWrapper.newInstance(path, width, height, loop, quantizer, dither)` in `libalight-giflib.so` (loaded by `C3553j.<clinit>` and at startup).
- `Z(exec, pts)`: bind the export framebuffer (`C18059OU(w,h)`). Frame delay in centiseconds: on the first frame `base = pts`; `delay = (pts − base) / 10,000,000 ns`; `base += delay · 10 ms`. So rounding error carries forward and total length stays exact.
- `T(exec)`: `GIFLibWrapper.writeGLFrame(handle, delay)`. The native side reads the bound GL framebuffer, quantises it to a 256-colour palette with median cut, and appends an image block. Palette scope (global or per-frame), transparency and disposal are native; see [18](18-native-other-libs.md). **Inferred**
- `release()`: `freeInstance` (the finalizer logs `"WARNING: Leaked GIFLib reference"`).
- Quantizer enum `EnumC3554n`: `FixedPalette(1)`, `Octree(2)`, `MedianCut(3)`. Only MedianCut is used.

Note the delay is written *for the frame before*, because `Z` computes the delay at the next PTS. The first frame has delay 0, and the GIF ends on the last delay computed. **Inferred** from call order.

### 5.6 Still image and image sequence

| Context | Format | Behavior (Confirmed) |
|---|---|---|
| `SingleImageExportContext (p160Qk/C2758Z)` | `*_PLAIN` | `Z`: bind framebuffer. `T` (first call only): `glReadPixels(0,0,w,h,GL_RGBA,GL_UNSIGNED_BYTE)`, flip rows vertically, convert each pixel with `HI0/AbstractC1292qf.n` (RGBA → ARGB), `Bitmap.setPixels`, then `compress(format, imageQuality)` to the file. |
| `ImageSeqZipExportContext (p160Qk/DAz)` | `*_ZIP` | `n()`: open `ZipOutputStream`. Each frame: the same readback, then a zip entry named `String.format("%04d", n) + "_" + delayCs + "." + ext` (n from 1; `delayCs` uses the same centisecond carry as GIF), then `Bitmap.compress` into the entry. `release()` closes the zip. |

Alpha: frames are read as RGBA. With `opaque = false` the scene background is not filled, so PNG keeps transparency and JPEG flattens it. **Inferred** (`opaque` semantics in [16](16-rendering-pipeline.md)).

---

## 6. Watermark and premium gating (described only)

### 6.1 Overlay

`renderWithGpu` draws the overlay at the end of the frame when `topLevel && !overlayPass` (`SceneRenderingKt.java:820-837`). During export, frames with `time ∈ [startOfNoWatermarkPeriod, start+duration)` use `SceneOverlay_None`. Otherwise it uses `SceneOverlayKt.getCurrentSceneOverlay(shouldHide)`: `SceneOverlay_None` when hidden, else `SceneOverlay_StandardWM`. **Confirmed**

`SceneOverlay_StandardWM.getOverlayVisualBounds(w, h, exportMode, newDesign)` (`:40-106`, Confirmed):

| Quantity | Old design | New design (`new_watermark_design`) |
|---|---|---|
| Artwork aspect (long × short), export | 806 × 138 | 672 × 216 |
| Artwork aspect, editor | 858 × 138 | 792 × 216 |
| `wmSize` divisor by scene aspect `r = w/h` | `0.95≤r≤1.05`: /12; `0.74≤r≤1.44`: /11; `0.54≤r≤1.88`: /11; `0.3≤r≤3.33`: /5; else /3 | /11, /10, /8, /5, /3 |
| inset | `wmSize/3` | `wmSize/6` |

`wmSize = min(w,h)/divisor`. Landscape or square (`w ≥ h`): the box is `wmSize` tall, centred horizontally, at the top or bottom (`Persist.wmPosition` `Top`/`Bottom`) with the inset. Portrait: `wmSize` wide, centred vertically, at the left edge with the inset. `renderOverlay` rasterises the drawable chosen by (design, export or editor, orientation, position) into a cached bitmap at canvas scale (clamped 1–2×) and draws it into the bounds. **Confirmed**

### 6.2 Who decides `shouldHide`

`WatermarkOptions` is built by `EditActivity` (PairIP) from the licence state (`IapManager` benefits), the per-project Room unlock `"Watermark removal"` ([08 §10](08-storage-packages-backup.md)), and remote flags `new_watermark_design` / `watermark_v2_enabled` (`AlightSettingsEntity`). Premium effects and features do not block export in the flow code. Gating happens before `export()` (paywall or rewarded ad, `share_eligibility_watch_ads_*` flags, `exportWatchAnAdText`). See [22](22-account-iap-monetization.md). **Inferred**

The template QR card (§7.4) sets the no-watermark window to the card's span, so the watermark never covers the QR code. **Confirmed** (`gIX/nKK.rl:579`)

---

## 7. Output: preview, save, share

### 7.1 `ExportPreviewLauncher (Y48/AbstractC3635eO.n)` → `ExportPreviewActivity`

Intent extras (**Confirmed**, plain strings): `DATA_FILE` (File), `SAVETOSTORAGETARGET` (File?), `SAVE_COMPLETE_MSG` (int), `INDEX_MEDIA` (bool), `MIMETYPE`, `CHOOSE_DLG_TITLE`, `EXPORT_WIDTH`, `EXPORT_HEIGHT`, `EXPORT_FORMAT` (enum), `SCENE_TOTAL_TIME`, `P_TYPE`, `P_ID`, `EXPORT_SNAPSHOT` and `TEMPLATE_TOGGLE_EXPORT_SNAPSHOT` (Bundle via `rWZ/AbstractC16719w6.n`), `TEMPLATE_LINK`, `TEMPLATE_TITLE`, `TEMPLATE_LINK_DATA` (File), `TEMPLATE_QR_DATA` (File).

`ExportPreviewActivity (com/alightcreative/export/preview)` (Hilt, portrait, theme `BarsExport`):
- Builds a `content://com.alightcreative.app.motion.fileprovider/...` Uri for `DATA_FILE` and, in template mode, also for the link and QR JPEGs (`image/jpeg`) (`:767-776`).
- Preview by MIME (`:846-904`, decoded): `video/mp4` → Media3 `ExoPlayer` in `exportPlayerView` with a seek bar updated every 100 ms; `image/gif` → animated Fresco `PipelineDraweeController` (auto-play); `image/png`, `image/jpeg`, `image/jpg` → image view; `application/zip` → a placeholder card. Template mode uses a carousel (`previewItemList`, or `previewItemListTablet` when `screenWidthDp ≥ 500`) with three pages: video, link image, QR image. **Confirmed (decoded)**
- **Save** (`Lp6`, `:603-621`): log `share_exportedmedia {format=mime, duration_seconds, width, height, target="save"}`, then start `SaveToStorageActivity` for a result with `internalPath`, `targetPath`, `mimeType`, `saveCompleteMessage`, `indexMedia`, `exportFormat`, `projectIds`.
- **Share**: through `ShareHelper` ([21](21-share-and-links.md)) with a "Save to storage" `LabeledIntent`. On a chooser result it increments `projectsShared` and logs `share_exportedmedia {…, target=<chosen app label>}` (`m52150y:1436-1460`).
- **Copy link**: clipboard label `"Alight Motion Project Link"` with `TEMPLATE_LINK`.

### 7.2 `SaveToStorageActivity` (`activities/SaveToStorageActivity.java`, Confirmed unless noted)

Extras: `internalPath`, `targetPath`, `mimeType`, `saveCompleteMessage`, `indexMedia`, `exportFormat` (int; 0 → null), `projectIds` (String[]).
- API ≥ 29 (`UF`, `:318-372`): collection = `MediaStore.Video.Media.EXTERNAL_CONTENT_URI` if `mime == "video/mp4"`, else `MediaStore.Images.Media.EXTERNAL_CONTENT_URI`. `ContentValues`: `_display_name = target file name`, `mime_type`, a pending flag `= 1` (key decodes to an obfuscated constant; `is_pending` is **Inferred**), `relative_path = "Movies/Alight Motion"` or `"Pictures/Alight Motion"`. `insert` (null → "Failed to create new MediaStore record."), `openOutputStream` (null → "Failed to get output stream."), copy with an 8 KiB buffer, then `update(pending = 0)`. Toast `saveCompleteMessage`, `setResult(OK)`.
- API < 29: needs `WRITE_EXTERNAL_STORAGE` (permission flow `CHm/AbstractC0306j`, analytics `SAVE_TO_STORAGE / WRITE_ONLY`). Copy to `targetPath` (`"does not exist: "` / `"already exists: "` guards). If `indexMedia`, call `MediaScannerConnection.scanFile` ("invoke mediascanner" → "media scan done").
- `IOException` containing `ENOSPC` → a dialog with the needed size (`HI0/gnv.nr(file.length)`). Other errors → a generic dialog.

### 7.3 File locations

| Location | Content | Source |
|---|---|---|
| `cacheDir/export/<sha1>/<title>.<ext>` + `meta.json` | export result and metadata | §4.3 |
| FileProvider `com.alightcreative.app.motion.fileprovider`, paths `share/`, `export/`, `debug/` (all `cache-path`) | share Uris | `apktool/res/xml/file_paths.xml` |
| `Movies/Alight Motion/`, `Pictures/Alight Motion/` | saved copies, `<title> [<hash7>].<ext>` | §7.2 |

### 7.4 Template toggle export (overview)

When the template toggle is on, `TemplateExportFlow (gIX/afx)` uploads the project package first (`AbstractC14533QJ.mUb`), then builds the link (`?source=link`), QR (`?source=qr`) and in-video QR (`?source=videoqr`) images. If remote `exported_video_attachment` is `QR_CODE_INTRO` or `QR_CODE_OUTRO`, `gIX/nKK.rl` inserts a 3,000 ms card: intro shifts all elements by 3 s; outro appends the card at `totalTime`. The card is a camera, a full-frame solid shape and a media-filled rectangle with the QR JPEG. The flow sets the no-watermark window to the card, sets `endFrame` to the new total, and exports MP4 through §4. Details in [21](21-share-and-links.md). **Confirmed**

---

## 8. Analytics

### 8.1 Firebase-style events (`InterfaceC2793j.fuX(name, bundle)`, Confirmed)

Base bundle `m9910Uo(params)` (`:2822`): `content_type = format.name()`, `fphs`, `width`, `height`, `video_bitrate`, `audio_bitrate`.

| Event | Extra params | When |
|---|---|---|
| `export_begin` | `force_export` | after checks, before running |
| `export_complete` | `elapsed_time_seconds`, `duration_seconds` (`totalTime/1000`), `export_rate` (`elapsedMs / totalTimeMs`), `force_export` | success |
| `export_uniqueproject_complete` | same as `export_complete` | first successful export of a project id |
| `export_fail` | — | `ExportOutcome.error != null` |
| `export_user_cancel` | — | cancel button |
| `share_exportedmedia` | `format` (mime), `duration_seconds`, `width`, `height`, `target` (`"save"` or app label) | preview screen |
| `device_caps_check_bypass` / `device_caps_check_result` | — | [03 §8](03-startup-and-di.md) |

### 8.2 Typed events (Bending Spoons pipeline, Confirmed)

| Class | `toString` | Fields |
|---|---|---|
| `QmE/C2772C` | `Started` | `exportFormat: Int?` (= menu action id, e.g. `0x7f0a0080` for XML), `projectIds` |
| `QmE/Dsr` | `Completed` | same |
| `QmE/C2787aC` | `Failed` | + `exception` |
| `QmE/fuX` | `Canceled` | same |
| `InterfaceC2793j.M5` | `ExportFlowCompleted(exportSnapshot, qrCodeGenerationError)` | snapshot with `fileSize` |
| `InterfaceC2793j.Fl` | `ExportSharedExternalApp(packageName, error)` | [21](21-share-and-links.md) |

`ExportSnapshot (rWZ/C16716n)` fields (from `toString`): availableStorage, estimatedFileSize, fileSize, exportFormat, exportWidth, exportHeight, exportCodec, exportImageFormat, exportFps, exportQuality, projectId, projectType, createdFromProjectPackage, createdFromXml, projectDuration, projectWidth, projectHeight, projectFps, projectBackground, hasWatermark, projectPackageId, projectPackageSharingFormat, layers, numLayers, numLiveShape, numVectorShape, numText, numDrawing, numAudio, numCamera, numNullObject, numGroup, numPhoto, numVideo, templatePPIdList, exportedWithTemplateToggleOn, hasSpeedKeyframes. Event transport: [23](23-backend-network-analytics.md).

---

## 9. Error handling summary

| Failure | Handling | Source |
|---|---|---|
| bad extension | `IllegalArgumentException` (programming error) | `:1018` |
| empty range or scene | alert, return null | `:1443` |
| GIF too heavy | warning, user may continue | `:1027` |
| capability problems | alert listing problems, "force export" | `:1150-1235` |
| unsupported format (3GPP, WEBM, M4A) | `IllegalArgumentException` → export failure dialog | `AbstractC2089n.ty` |
| no encoder for size/rate | adjuster picks nearest aligned size and clamped bitrate; if none → failure | `H64/C1246j`, `aUP/C3894Xo` |
| codec configure/start error | try the next codec name; aggregate message | `aUP/CN3.KN`, `aUP/I28` |
| muxer misuse | `IllegalStateException` with track diagnostics | `aUP/C3906o` |
| GL errors | `OpenGLException` from readback (`AbstractC18092o.rl`) → failure | `p160Qk/DAz`, `C2758Z` |
| meta.json write | logged and sent to Crashlytics; export still succeeds | `:1340-1352` |
| save to storage | ENOSPC dialog; generic error dialog | `SaveToStorageActivity` |

---

## Rebuild notes

- **Keep the parameter model**: a single immutable `ExportParams` (19 fields) and the 11-value `ExportFormat` table, even if only MP4/GIF/PNG/ZIP are implemented. Cache keys hash `params.toString()`; any rebuild should hash a stable serialization (for example canonical JSON) instead of relying on Kotlin's `toString`.
- **Settings maths to preserve**: the bitrate table and piecewise curve (§2.4), the frame-rate reduction rules (§2.3), the resolution list (short side) gated by `maxLayers*` from the capability DB, and the size estimates.
- **Frame clock**: generate PTS as `start + i/fps` (exact rational fps from `fphs/100`), map PTS → frame with the same `frameNumberFromPTSNanos` used by the previewer, and stamp the encoder surface with `eglPresentationTimeANDROID(pts − start)`. GIF and ZIP delays are centiseconds with carried rounding error.
- **Encoder strategy**: Surface-input `MediaCodec` (`COLOR_FormatSurface`), `i-frame-interval = 1`, `frame-rate` float, no explicit profile or bitrate mode. Choose the codec by exact capability match, then by nearest aligned size (≤ 8 px) with the bitrate clamped. Fall back across codec names on configure/start failure. Encode portrait video as rotated landscape plus a muxer orientation hint. On a modern stack, Media3 `Transformer` with a custom GL `VideoFrameProcessor`, or a hand-rolled `MediaCodec` + `MediaMuxer` pair as here, both work. Keep the async callback mode and the "start the muxer only after all tracks have formats" rule.
- **Cancellation**: structured concurrency. The cancel button cancels the export job; always release codecs, the muxer, the GL executor and the wakelock in `finally`; take a global "exporting" lock so background work (thumbnails, cache GC) stays away.
- **Watermark**: an overlay pass at the end of the frame, with the exact layout table (§6.1) and a time window that suppresses it. Make the decision (hide or show) a pure input to the renderer.
- **Output**: write into an app cache dir keyed by content hash, show a preview, and copy to `MediaStore` (`relative_path` + `IS_PENDING`) on save. Share through a FileProvider (`cache/share`, `cache/export`).
- **Analytics**: emit the five lifecycle events with the base bundle (§8.1) so dashboards remain comparable.

## Open questions

1. Exact defaults inside the PairIP `SceneExporterKt.exportParams*` (audio sample rate, channel count, audio bitrate, `idrInterval`, rounding of odd sizes, `opaque`). Recover at runtime by logging `ExportParams.toString()` (it is part of `meta.json` in `cache/export/*/`).
2. `SceneKt.checkCanExport` (PairIP): the precise thresholds for `ContentTooHeavy` and `ContentResTooHigh`.
3. The body of `p119Lv/AbstractC2089n.fuX` (PairIP): whether it logs adjusted settings, whether `allowRotation` is always true, and how audio-only or silent scenes are handled (no audio track vs a silent AAC track).
4. Meaning of `ExportInfo` fields `n` and `KN`.
5. ~~GIF native details (global vs local palette, transparency index, disposal method, loop extension).~~ **Resolved:** answered by the Ghidra pass in [18 §2.4](18-native-other-libs.md) (median-cut quantizer, no dither, infinite loop, index 255 transparent, delay shifted by one frame).
6. Which menu ids map to `ExportFlow` with `extension = "jpg"`/`"zip"` (the call sites are in PairIP `EditActivity.mo11925E2`).
