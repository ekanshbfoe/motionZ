# Roadblocks

This is the single, consolidated log of areas a static audit could not fully recover, or could recover only after extra work (smali re-reads, Ghidra, sample files). Each row gives what was missing, why, what is known anyway, and how a rebuild can work around it. Rows were merged from the original R1–R3 table, the per-wave tables, the two smali resolution passes and the verification pass; duplicates logged by more than one wave are merged into one row. Status was re-checked against the owning doc sections on 2026-10-23.

IDs are stable: R1–R3 keep their original meaning; R4 onward follow the order in which the waves first logged them. Other docs cite these IDs ([24 §5](24-protection-and-mod.md#5-roadblock-index-by-cause), [26 §6](26-rebuild-blueprint.md#6-open-unknowns-from-99-roadblocks-with-resolutions)).

No row gives, or needs, a method for getting past protection or licensing, or for decrypting mod content. The rebuild drops those layers ([24 Scope & sources](24-protection-and-mod.md#scope--sources)).

## Legend

**Cause**

| Cause | Meaning |
|---|---|
| PairIP | Method bodies are `native` stubs executed by the PairIP VM in `libpairipcore.so` (including native-bound mod code with no `.so` of its own) |
| JADX failure | JADX could not decompile the method, or produced wrong control flow; the bytecode is readable in `apktool/smali*/` |
| Mod encryption | The mod hides string or integer literals, encrypts content, or renames resources |
| Mod rewrite | The mod changed readable stock logic |
| Stripped native | Native library with no local symbols |
| Not shipped | Content or components absent from the APK |
| No readable caller | The code is readable but nothing readable calls it (callers are PairIP stubs, or none exist) |
| Server data | Lives on the backend, not in the APK |
| Other | Dead code, by-design behaviour, R8 removal, or simply not traced; not protection-related |

**Status**

| Status | Meaning |
|---|---|
| Resolved-smali | Recovered by reading smali; the owning doc marks it **Confirmed (smali)** |
| Resolved-other | Recovered by other static means (plaintext shaders or samples, XOR-decoded constants, Ghidra, readable code) |
| Partial | Main behaviour known or inferred; specific details still open |
| Unrecoverable-static | Cannot be recovered from this APK; the rebuild uses its own design |
| Needs-runtime-check | Statically decoded or inferred; confirmation needs observing the stock app's outputs on a device |

## Master table

| ID | Area | Cause | Status | What is known | Rebuild workaround | Doc § |
|---|---|---|---|---|---|---|
| R1 | PairIP stub bodies (umbrella): `EditActivity` (619), `persist/C7987j` Persist accessors (326), `MainActivity` (326), `SceneKt` (99), `TimelineLayoutManager` (93), `SceneExporterKt` (16), preview/import Compose screens. Specific functional gaps are split out as their own rows below | PairIP | Unrecoverable-static | Signatures, fields, readable callers and callees, strings. `SceneKt`: format versions 106/107/108, standard frame-rate list. Persist: delegates, defaults, types, key scheme | Rebuild behaviour from surrounding readable code and the data model; reimplement Persist as plain delegates and `SceneKt` helpers from their contracts | [24 §2.3](24-protection-and-mod.md), [05 §2.1](05-scene-model.md), [08 §4.3](08-storage-packages-backup.md) |
| R2 | 510 of 811 effect XMLs are encrypted (magic `DC C5 A1 01`), including their thumbnails under `thumb/<Category>/` and any scripts inside them (merged: "mod effect thumbnails and content", "scripts inside encrypted effects") | Mod encryption | Unrecoverable-static | File names and thumbnails; 510 names grouped by folder. The mod decrypts them at runtime in native-bound code (`s.C18708`). Any scripts could use only the fixed `env`/`el`/`AM` surface | Out of scope: mod content, not stock Alight Motion. Use the 301 plaintext effects as the schema reference | [09 Open questions](09-effects-xml-format.md), [24 §3.5](24-protection-and-mod.md), [15 Open questions](15-scripting-v8.md) |
| R3 | All native libraries are stripped (umbrella; specific libraries in R34, R43, R44, R51) | Stripped native | Partial | Dynamic JNI exports for nanovg, giflib and javet; giflib and NanoVG flows recovered with Ghidra and compared with upstream | Upstream NanoVG and giflib are open source; disassemble with Ghidra only where it matters | [17](17-native-nanovg.md), [18](18-native-other-libs.md) |
| R4 | `TimeKt` (21 time and frame conversion functions) | PairIP | Partial | Timeline in ms; fphs = fps × 100; call sites use `n·100000/fphs` and `t·fphs/100000`. Exact rounding of `frameNumberFromTime`, `roundToFrame*` and PTS variants is Inferred | Reimplement with integer maths and documented rounding | [06 §2.1](06-keyframes-easing-animators.md) |
| R5 | `TimeMappingKt.interpolatedKeyframes` | JADX failure (`JadxOverflowException`) | Resolved-smali | Sorted keys. For non-linear spans, n = min(ceil(span / 50 ms), 250) samples via `valueAtTime`. First key coerced to ≥ 0.001; following original keys uncoerced | Sample eased segments at ≤ 50 ms, at most 250 intervals | [06 §8.3](06-keyframes-easing-animators.md) |
| R6 | `BlendingMode.EXCLUDE` id, `StrokeEnd.FilledSquare` id, `<media>` `infoUpdated` attribute | Mod encryption | Needs-runtime-check | Likely `exclude`, `square-filled`, `infoUpdated` | Confirm from stock-saved project XMLs; otherwise accept both likely spellings | [05 §6.4](05-scene-model.md), [07 §2.7](07-project-xml-format.md) |
| R7 | `KeyableKt.smoothedVector2DAtTime` | JADX failure (garbled branches) | Resolved-smali | `Auto` keys are quadTo control points with midpoint end points; arc-length time map. No caller in readable Java or smali (dead unless a PairIP stub calls it) | Optional; implement spatial Bézier motion paths as a rebuild feature | [06 §3.5](06-keyframes-easing-animators.md) |
| R8 | `com.pairip.application.Application.attachBaseContext` / `getPackageName` | PairIP | Unrecoverable-static | They run before the providers | Integrity and licensing layer; leave it out of the rebuild | [03 §1](03-startup-and-di.md), [24 §2.1](24-protection-and-mod.md) |
| R9 | Mod providers `s.ۖۗ`/`s.ۗۛ`/`s.ۗ۟`/`s.ۖۨ` and mod activity `s.ۖۘ` | PairIP (native-bound mod code; no mod `.so`) | Unrecoverable-static | Authorities, initOrder; they run before `Application.onCreate` | Mod-only; ignore | [02 §3](02-manifest-and-components.md), [24 §3.4](24-protection-and-mod.md) |
| R10 | `td9/C17189vd` MonorepoInitializer | PairIP (`n()`) | Unrecoverable-static | Fields, Pico user-property lambdas, Oracle response handler signature | Reimplement as remote-config and analytics-identity setup | [03 §6.1](03-startup-and-di.md) |
| R11 | `C7838ci` MainViewModel and MainActivity intent helpers | PairIP | Unrecoverable-static | State and effect types, fragment-result keys | Rebuild routing from the effect list | [03 §6.2](03-startup-and-di.md), [04 §3.1](04-onboarding-home-projects.md) |
| R12 | Ad manifest components missing | Not shipped (probably stripped by the mod) | Unrecoverable-static | SDK code is present; only the Fyber activities remain. Needs a stock manifest to compare | Rebuild without ads, or declare the components | [02 §2.3](02-manifest-and-components.md), [24 §3.7](24-protection-and-mod.md) |
| R13 | Effect browser category membership | PairIP (predicates in `p482yc/AbstractC17893DT`) | Partial | Category ids and labels; XML `category` values; mapping is Inferred | Map XML `category` to a category id | [09 §3.3](09-effects-xml-format.md) |
| R14 | Effect signature check | PairIP (comparison probably in MainActivity) | Partial | SHA-256("AMVESIG" + every effect XML in sorted order) is readable; the comparison site is not | Use a signed manifest checked at load | [09 §2](09-effects-xml-format.md) |
| R15 | `srcType="user"` texture | No readable caller (`C18072Y5` throws NotImplemented) | Partial | UI support exists; unknown whether another path substitutes the texture before rendering | Implement as a media-picker texture | [09 §4.2](09-effects-xml-format.md) |
| R16 | Raw videos and sample media (22 tutorial/onboarding videos, `samplemedia/`) | Not shipped | Unrecoverable-static | Names and ids | Substitute own media | [10 §6](10-other-assets.md) |
| R17 | Resource names renamed (`APKTOOL_RENAMED_*`), including layout and menu resources (merged from waves 09–10 and 12–13) | Mod encryption (resource renaming) | Resolved-other | Ids and contents intact; view ids intact; layouts mapped by id | Rebuild string keys and resources from content | [24 §3.6](24-protection-and-mod.md), [13 §3.1](13-property-panels-and-tools.md), [12 §2.1](12-timeline-and-playback.md) |
| R18 | `SceneKt.hasUniqueIds` / `uniquifyIds` / `externalMediaSequence` / `copyUpdatingElement` | PairIP (part of R1) | Unrecoverable-static | Called around every load and save; the serializer throws on duplicate ids. Which URIs count as external is Unknown | Unique long ids across nested scenes with remapped `parent`; explicit media inventory function | [05 §2.1](05-scene-model.md), [07 §1](07-project-xml-format.md) |
| R19 | Effect attribute literals in `VisualEffectKt`; `infoUpdated`/`src` writer constants | Mod encryption | Partial | Effect attribute names confirmed by 275 sample occurrences; `infoUpdated` spelling shares R6's open point | Use the sample-derived names | [07 §4.6](07-project-xml-format.md) |
| R20 | `SceneUpgraderKt` step to ffver 106 | JADX failure (decompiled code discards the `copyUpdatingElement` result) | Partial | Effectively a version bump; whether the original Kotlin also discards the result is open | Treat as a no-op | [07 §5.2](07-project-xml-format.md) |
| R21 | Encrypted pref defaults and editor Intent keys (`newProjectAspect`, `drawingTool`, `thumbBounds`, `p113LM/Wre` extras, …) | Mod encryption | Needs-runtime-check | Only lengths known | Choose new names and defaults | [08 §4.3](08-storage-packages-backup.md) |
| R22 | `am-internal:///SHA1.ext` URIs in bundled presets | No readable caller (no handler or bundled target) | Unrecoverable-static | `sig` = SHA-1; 38 occurrences | Map to bundled assets by SHA-1, or treat as missing | [08 §5.4](08-storage-packages-backup.md), [07 §3.3](07-project-xml-format.md) |
| R23 | `p113LM/Dsr.m7052nr` MissingMediaResolver | JADX failure (region overflow) | Resolved-smali | Needs the ReadVisualMedia permission. Walks elements depth-first; `NotExist` media is relinked through a MediaStore `_display_name = label` query. Quirk: two repairs in one group overwrite each other | Own relink dialog | [08 §5.5](08-storage-packages-backup.md) |
| R24 | `backup/.../fuX.m52104J2` interrupted-upload registry (`CloudUploadInterruptions`) | JADX failure (region overflow) | Resolved-smali | Two cleanup passes 1 s apart on an active network. Removal rules by DeleteFromCloud result and a 60 s age | Own upload cleanup | [08 §8.2](08-storage-packages-backup.md) |
| R25 | `p113LM/psW` unique-name generator | JADX failure (region overflow) | Resolved-smali | `stem.ext`, then `stem_i.ext`; first unused name wins; the MIME → extension table is confirmed | Own unique-name generator | [08 §5.2](08-storage-packages-backup.md) |
| R26 | XOR-hidden constants (autosave debounce 400 ms, scene bounds 16..4096, fphs 1200..192000; also preview matte `#FF101013` and lasso `#FF00FFA8` colours) | Mod encryption (integer obfuscation) | Needs-runtime-check | Decoded from initial field values | Verify at runtime, or choose own limits starting from these values | [08 §2.1](08-storage-packages-backup.md), [04 §7.3](04-onboarding-home-projects.md), [16 Open questions](16-rendering-pipeline.md) |
| R27 | `SceneElementRenderingKt.renderGeneralElementSelectionAndEditMode` | JADX failure (type inference) | Resolved-smali | Gradient endpoints / motion path and pivot / parent-connection arrow plus motion-path hint; the return value gates type-specific selection. Still open: label of the sixth `SelectionPoint` flag | Design own gizmos | [14 §11](14-element-types-deep-dive.md), [16 §7](16-rendering-pipeline.md) |
| R28 | `TextElementTypeImpl.render` branches | JADX failure (block duplication) | Resolved-smali | Exact vector-versus-bitmap triggers; smooth (Gaussian) and triangle texttransform formulas; the +1° rotation is real bytecode | Own raster/outline rule | [14 §2.2, §2.4](14-element-types-deep-dive.md) |
| R29 | MASK/EXCLUDE on opaque targets | Other (program shaders not inspected at first) | Resolved-other | Plaintext shaders `tex2d_checker_{in,out}.frag`; exact mix formulas against background plus 25 px checker | Own matte pipeline | [14 §10.2](14-element-types-deep-dive.md), [16 §5](16-rendering-pipeline.md) |
| R30 | Free-path knot editing gestures (add, delete, convert knots, drag handles) | PairIP (probably in `EditActivity` or `f0P`/`p482yc` controllers) | Unrecoverable-static | Only drawing code is readable | Rebuild from `SceneSelection`; design own path editor | [14 Open questions](14-element-types-deep-dive.md) |
| R31 | `ScriptExecutorKt.runScriptsInternal` control flow | JADX failure | Resolved-smali | Every skip is a `continue`; only BeforeRepeat-after-repeat returns; built-ins receive the original element | Own script pass semantics | [15 §4.2](15-scripting-v8.md) |
| R32 | JS failure behaviour | Other (by design: no try/catch on the JS thread) | Resolved-smali | No catch handlers on the JS thread. A throw skips the latch, so the caller spins after one timeout report (Crashlytics after 15–30 s). Open: whether a custom uncaught-exception handler keeps the process alive | Add timeouts, catch and cancellation | [15 §7.4](15-scripting-v8.md) |
| R33 | Javet/V8 build flags | Stripped native (part of R3) | Partial | Javet 4.1.4, V8 12.1.285.26; build flags and `Intl` presence unknown | Not needed (own JS engine choice) | [15 §10](15-scripting-v8.md), [18 §1.2](18-native-other-libs.md) |
| R34 | `TimelineLayoutManager` layout, draw, scroll and pinch (93 stubs) | PairIP (part of R1) | Unrecoverable-static | Fields, dimens, LayoutParams, overlays, readable adapters | Rebuild from the documented geometry | [12 §2–§4](12-timeline-and-playback.md) |
| R35 | `EditActivity` timeline and player glue | PairIP (part of R1) | Unrecoverable-static | Field names; readable callbacks | Rebuild from the callbacks in doc 12 | [12 §4](12-timeline-and-playback.md), [11 §2.5](11-editor-architecture.md) |
| R36 | Audio clock anchoring | Other (not fully traced) | Partial | Audio is the master clock; `CompositionTimestamp` is system-time based; anchoring to `AudioTrack` head and latency not traced | Use the audio position as the clock | [12 §7.3](12-timeline-and-playback.md), [19 §6.7](19-media-decode-and-audio.md) |
| R37 | `AudioThumbnailView` constants | Mod encryption (integer XOR) | Resolved-other | Decoded statically: 5,000 ms chunks, 960 peak bytes per second | Use as starting values | [19 §6.8](19-media-decode-and-audio.md) |
| R38 | `ElementEditFragment` (97), `EffectsFragment` (110), `ProjectSettingsFragment` (108) | PairIP | Unrecoverable-static | Layouts, ids, signatures, lambdas | Rebuild from layouts and the data model | [13 §1.1, §3.1](13-property-panels-and-tools.md) |
| R39 | Effect browser, template-import and preset-preview hosts | PairIP | Unrecoverable-static | Compose/MVI state names | Rebuild as MVI screens | [13 §5.2, §6.1](13-property-panels-and-tools.md) |
| R40 | Backing-store trigger loop in `renderWithGpu` (`SceneRenderingKt.java:376-418`) | JADX failure (garbled control flow) | Resolved-smali | Overdraw margin, or any top-level element with a backing-store blend or a COMPOSITION texture parameter, regardless of liveness | Allocate a backdrop when any visible layer reads it | [16 §4.2](16-rendering-pipeline.md) |
| R41 | Legacy video texture cache `p484z/C18102tI` and legacy texture/PTS caches (merged from waves 16–17 and 18–19) | Other (dead code) | Resolved-smali | Entry type never instantiated; both lookups always return null; live video comes via `overrideVideoTextures` from Fellini. Device confirmation optional | Implement only the override path; drop the caches | [19 §3.6](19-media-decode-and-audio.md), [16 §8.4](16-rendering-pipeline.md) |
| R42 | NanoVG tessellator internals | Stripped native (part of R3) | Partial | API, shaders, blend tables and stencil patch compared with upstream; tessellation not compared instruction by instruction | Upstream NanoVG plus the documented stencil patch | [17 §4](17-native-nanovg.md) |
| R43 | 23 exported JNI functions with no Java declarations | Other (older wrapper or R8 removal) | Unrecoverable-static | Exports and target nvg calls known; reason unknown | Ignore; unreachable | [17 §2.3](17-native-nanovg.md) |
| R44 | `EditActivity` wiring (onCreate, click handlers, action dispatch, popup menus, clipboard) | PairIP (part of R1) | Unrecoverable-static | Fields, inner classes, view ids, action-id vocabulary, readable helpers | Rebuild from the state model | [11 §2.5, §8](11-editor-architecture.md) |
| R45 | `MainActivity` tab factories, project open/rename/duplicate/delete, intent dispatch | PairIP (part of R1) | Unrecoverable-static | Signatures, callbacks, intent extras | Reimplement own home and routing | [04 §3, §5, §7](04-onboarding-home-projects.md) |
| R46 | CreateProject size maths, premium limits, default names | PairIP (65 natives) plus mod encryption | Partial | Option lists and defaults | Short side × aspect; validate against device caps | [04 §7.2–§7.3](04-onboarding-home-projects.md) |
| R47 | Paste-style application (`p098Je/C1581Ml`) | PairIP | Partial | 8 categories, entry signature; retiming formula unknown | Copy category fields; retime keyframes proportionally | [11 §5.3](11-editor-architecture.md) |
| R48 | `C18716.m88076` strings | Mod encryption (native-bound string helper) | Unrecoverable-static | Call sites and string lengths | Leave as Unknown; choose own strings | [24 §3.3](24-protection-and-mod.md) |
| R49 | Prefs and theme with no readers: `grayTheme` / `AppThemeSubtle`, `watermark`, `testEEA`, `iapPrompt*`, `useTestAds` (merged with the verification-pass grayTheme row) | No readable caller | Unrecoverable-static | Keys, defaults, titles; full grey token set in `styles.xml` | Treat as optional (optional theme switch) | [04 §8.1.2](04-onboarding-home-projects.md), [10 §8.1](10-other-assets.md) |
| R50 | giflib encoder internals; GIF palette, transparency and disposal (merged from waves 18–19 and 20–21) | Stripped native (part of R3) | Resolved-other | Ghidra: first frame's palette is the global table, NETSCAPE2.0 loop extension, GCE disposal 1 with transparent index 255; MedianCut default, loop 0 | giflib 5.2 plus a median-cut quantizer, or own encoder | [18 §2.4–§2.5](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md) |
| R51 | Encrypted strings in media probe `p449tu/AbstractC17290r` | Mod encryption | Needs-runtime-check | Ints decoded; codec MIMEs found by hashCode; container labels unknown | Choose own labels | [19 §2.1](19-media-decode-and-audio.md) |
| R52 | VolumeShaper `p108Kp/C1936C` | PairIP | Partial | Evaluated at 50 ms segment edges; Inferred body `gain.valueAtTime(...)`; whether parent gain/opacity scale audio is open | Evaluate `gain` at element time | [19 §6.2](19-media-decode-and-audio.md) |
| R53 | `AudioListFragment` / `AudioBucketFragment` `activities/audiobrowser/C7662j` (38 stubs; same class logged by waves 12–13 and 18–19) | PairIP | Unrecoverable-static | Modes, MediaStore queries, sort keys | Rebuild with MediaStore and a player preview | [19 §6.9](19-media-decode-and-audio.md), [13 §5.4](13-property-panels-and-tools.md) |
| R54 | Audio `loop` in the Fellini path | Other (not visible in Java) | Partial | Smali: the item builder does not read `loop` and the audible item has no loop flag, so it cannot repeat. Output after the portion ends still needs a device check | Implement loop explicitly | [19 §6.2](19-media-decode-and-audio.md) |
| R55 | Speed-changed audio is silent | Other (by design, `p108Kp/I28:197-204`) | Resolved-other | Items with speed ≠ 1 are dropped | Add resampling or time-stretch | [19 §6.2](19-media-decode-and-audio.md) |
| R56 | Attribution of 4,581 `native` stubs (stock PairIP vs mod) | PairIP | Unrecoverable-static | No `Java_*` exports; only `JNI_OnLoad` can register them | Irrelevant for the rebuild; treat all as unreadable | [24 §2.2–§2.3](24-protection-and-mod.md) |
| R57 | 20 `VMRunner.invoke` sites in library code | PairIP | Resolved-other | `invoke` returns null in this build (inert); sites in AndroidX, ExoPlayer, Facebook, Fyber, GMS Ads | Use upstream libraries | [24 §2.1](24-protection-and-mod.md) |
| R58 | Mod dialogs in `p438s` | PairIP (native-bound mod code; no callers) | Unrecoverable-static | Build Dialog/LinearLayout | Mod-only; ignore | [24 §3.3](24-protection-and-mod.md) |
| R59 | `s.lame` / `s.qr` / `s.UmvMp4` | JADX failure (relocated; imports unresolved) | Partial | MP3 decode, QR decode, MP4 helper | Not needed: platform MP3 decode, ZXing, platform muxer | [24 §3.3](24-protection-and-mod.md) |
| R60 | `C7428n` licence pipeline (`uG` / `UF` / `EN`; originally logged as `m49855uG` computeActiveLicenses) | JADX failure (region overflow) | Resolved-smali | Names corrected. Active account licences plus active local licences, deduplicated by orderNumber; benefits are a union | Server computes entitlements | [22 §3.4](22-account-iap-monetization.md) |
| R61 | RewardedAdUnlockUseCase `p154Q/C2653eO` | PairIP (8 stubs) | Partial | Durations 168 h / 24 h / 7 days; meaning of `Uo(projectId)` open | Plain `(projectId, featureId, expiresAt)` table | [22 §8.3](22-account-iap-monetization.md) |
| R62 | CrisperManager trigger/init (`xAo/I28`) | PairIP | Partial | await-IAP → evaluate → act → `block_flow` contract | Reimplement the contract | [22 §5.1](22-account-iap-monetization.md) |
| R63 | UI benefit checks discarded at 15 sites | Mod rewrite | Resolved-other | Stock conditions are visible | Implement real gates | [22 §12](22-account-iap-monetization.md) |
| R64 | SKU catalogue and benefits per SKU | Server data | Unrecoverable-static | `getIAPSkus` DTO shape | Define own catalogue | [22 §2.4](22-account-iap-monetization.md) |
| R65 | Shared-project download callable name, alternative bucket | Mod encryption | Unrecoverable-static | DTOs; Inferred `requestProjectDownload`, staging bucket | Choose own names | [23 §4.1](23-backend-network-analytics.md) |
| R66 | Readers of Remote Config `large_bg_watermark` / `extra_feed_content` | PairIP or mod encryption | Unrecoverable-static | Defaults | One settings source | [23 §6.3](23-backend-network-analytics.md) |
| R67 | 10 `QmE` event classes without `toString` | Other (R8) | Partial | Constructor params; inferred names in the catalogue | Own event catalogue | [23 §7.2](23-backend-network-analytics.md) |
| R68 | `SceneExporterKt` defaults (16 stubs: sample rate, channels, audio bitrate, `idrInterval`, odd-size rounding, `opaque`) | PairIP (part of R1) | Needs-runtime-check | Signatures, lock call sites; defaults reconstructed. `ExportParams.toString()` is written into the export cache `meta.json` | Own defaults | [20 §3.4](20-export-pipeline.md) |
| R69 | `p119Lv/AbstractC2089n.fuX` (MP4 coroutine) | PairIP | Partial | Captured fields and every callee; rotation and silent-scene handling open | Pseudocode in doc 20 | [20 §5.3](20-export-pipeline.md) |
| R70 | `SceneKt.checkCanExport` | PairIP | Partial | The 5 `ExportProblem` values and messages; thresholds unknown | Thresholds from capability prefs | [20 §3.3](20-export-pipeline.md), [05 §2.1](05-scene-model.md) |
| R71 | ExportListFragment and EditActivity export dispatch | PairIP | Partial | Bindings, helper maths; menu id → params mapping Unknown | Own export sheet | [20 §2.1](20-export-pipeline.md) |
| R72 | `aUP/CN3` inner lambdas and audio feeder | JADX failure ("Method not decompiled") | Resolved-smali | Video codec fallback only until a codec starts; audio has no fallback; PTS from cumulative bytes queued; EOS is an empty buffer with flag 4 | Own encoder loop | [20 §5.3–§5.4](20-export-pipeline.md) |
| R73 | `ChooserResultReceiver.onReceive` callback | JADX failure (missing invoke) | Resolved-smali | The callback is invoked with Success(pkg, label, component, mime) or Error | Own share callback | [21 §2.2](21-share-and-links.md) |
| R74 | `redeemTokens` optional request field | JADX failure (emptied `if` body) | Resolved-smali | `region` = an Amazon marketplace domain | Own redeem API | [22 §10](22-account-iap-monetization.md) |
| R75 | `Asx/C0055w6.n()` SetupAppUseCase runner | JADX failure | Resolved-smali | Initializers awaited sequentially; only a CRITICAL error fails setup | Own setup initializer | [03 §6.1](03-startup-and-di.md) |
| R76 | Template media-replace trigger (`AbstractC8337aC.qie` via accessor `aC.O`) | No readable caller (only PairIP preview code) | Partial | `qie` and its helpers are fully readable | Treat the trigger as "user swaps placeholder media in template preview" (Inferred) | [07 §5.3](07-project-xml-format.md) |
| R77 | Trackball / orientation canvas gesture | No readable caller | Needs-runtime-check | Algorithm readable (`TrackballKt.java:12-41`) | Standard virtual trackball | [14 §8.5](14-element-types-deep-dive.md) |
| R78 | `EXPORT_LOCK` user | No readable caller (PairIP only) | Unrecoverable-static | Declaration only | Mutex around the export job | [16 §3.4](16-rendering-pipeline.md) |
| R79 | Compose palette values (`p246aD/AbstractC3848w6`) | Mod encryption plus PairIP getters | Needs-runtime-check | Alpha ramps, 8 literal colours, gradient stops | Use the XML AppTheme palette | [10 §8.2](10-other-assets.md) |
| R80 | AlightButton style values (`Dj7/fuX`) | PairIP | Unrecoverable-static | Enum values and colour-schema shape | Derive from screenshots | [10 §8.5](10-other-assets.md) |
| R81 | Tutorial locale fallback key | Mod encryption | Partial | Fallback order | Assume `en` | [04 §6.3](04-onboarding-home-projects.md), [23 §3.1](23-backend-network-analytics.md) |
| R82 | Remote UI settings consumers (landingTab, export menu items) | No readable caller | Partial | Parsing, defaults, enums | Rebuild from documented defaults | [22 §11](22-account-iap-monetization.md) |
| R83 | Paywall unlock parser `p336f/AbstractC13812Ew$j.invokeSuspend` (listed in doc 22's gap table, not previously in this log) | JADX failure (region overflow) | Partial | Feature ids and durations read from surrounding readable code; this coroutine not yet re-read from smali | Own unlock grant table (see R61) | [22 §13](22-account-iap-monetization.md), [22 §8.3](22-account-iap-monetization.md) |

## Merge notes

- R1 absorbs the 05–06 row "`SceneKt` (99 stubs)" and the 07–08 row "Persist (`persist/C7987j`) accessors (326 stubs)", which named the same classes as R1.
- R2 absorbs "Mod effect thumbnails and content" (09–10) and "Scripts inside encrypted effects" (14–15).
- R17 merges the two renamed-resource rows (09–10, 12–13). R41 merges the two legacy-cache rows (16–17, 18–19). R49 merges "Prefs with no readers" (04 and 11) with "AppThemeSubtle / grayTheme consumer" (verification pass). R50 merges "giflib encoder internals" (18–19) with "GIF palette and disposal" (20–21). R53 merges "AudioBucketFragment" (12–13) with "AudioListFragment" (18–19): both are `audiobrowser/C7662j`.
- The smali resolution passes (parts 1 and 2) are folded into the original rows: R5, R7, R23–R25, R27, R28, R29, R31, R32, R40, R41, R54, R60, R72, R73. Two rows existed only in the resolution passes: R74 (`redeemTokens`) and R75 (`Asx/C0055w6.n()`).

## Summary by cause × status

| Cause | Resolved-smali | Resolved-other | Partial | Unrecoverable-static | Needs-runtime-check | Total |
|---|---|---|---|---|---|---|
| PairIP | 0 | 1 | 11 | 18 | 1 | 31 |
| JADX failure | 14 | 0 | 3 | 0 | 0 | 17 |
| Mod encryption | 0 | 2 | 2 | 3 | 5 | 12 |
| Mod rewrite | 0 | 1 | 0 | 0 | 0 | 1 |
| Stripped native | 0 | 1 | 3 | 0 | 0 | 4 |
| Not shipped | 0 | 0 | 0 | 2 | 0 | 2 |
| No readable caller | 0 | 0 | 3 | 3 | 1 | 7 |
| Server data | 0 | 0 | 0 | 1 | 0 | 1 |
| Other | 2 | 2 | 3 | 1 | 0 | 8 |
| **Total** | **16** | **7** | **25** | **28** | **7** | **83** |

Counting rule: each row is counted once, under the first cause listed in its Cause cell.
