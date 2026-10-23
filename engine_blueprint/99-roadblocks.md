# Roadblocks

These are areas a static audit could not fully recover. Each entry gives what is missing, why, what is known anyway, and how a rebuild can work around it.

| # | Area | Cause | What is known | Workaround for rebuild | Doc |
|---|---|---|---|---|---|
| R1 | Method bodies in `EditActivity` (619), `persist/C7987j` (326), `MainActivity` (326), `SceneKt` (99), `TimelineLayoutManager` (93), `SceneExporterKt` (16) and the preview/import Compose screens | PairIP turns these methods into VM bytecode inside `libpairipcore.so`. JADX shows only `native` stubs. | Signatures, fields, readable callers and callees, and strings | Rebuild the behavior from surrounding readable code and the data model | [24](24-protection-and-mod.md) |
| R2 | 510 of 811 effect XMLs are encrypted (magic `DC C5 A1 01`) | The mod decrypts them at runtime through a native method (`s.C18708.m88047`) | File names and thumbnails | Use the 301 plaintext effects as the schema reference. These encrypted files are mod content, not part of stock Alight Motion. | [09](09-effects-xml-format.md) |
| R3 | All native libraries are stripped | No local symbols | Dynamic JNI exports for nanovg, giflib and javet | Disassemble with Ghidra where it matters; upstream NanoVG and giflib are open source | [17](17-native-nanovg.md), [18](18-native-other-libs.md) |

Wave docs append further entries below.

## From docs 05–06

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `TimeKt` (21 time and frame conversion functions) | All PairIP stubs | Timeline in ms; fphs = fps × 100; call sites use `n·100000/fphs` and `t·fphs/100000` | Reimplement with integer math (doc 06 §2.1) |
| `SceneKt` (99 stubs) | PairIP | Format versions 106/107/108, standard frame-rate list, signatures | Reconstruct from callers (doc 05 §2.1) |
| `TimeMappingKt.interpolatedKeyframes` | JADX failure (`JadxOverflowException`) | Samples Bézier speed segments every ≤50 ms, at most 250 intervals | Sample eased segments at 50 ms |
| `BlendingMode.EXCLUDE` id, `StrokeEnd.FilledSquare` id, `<media>` `infoUpdated` attribute | Mod string encryption | Likely `exclude`, `square-filled`, `infoUpdated` | Confirm from sample project XMLs |
| `KeyableKt.smoothedVector2DAtTime` | Garbled branches | quadTo motion path with arc-length mapping | Optional; verify on device |

## From docs 01–03

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `com.pairip.application.Application.attachBaseContext` / `getPackageName` | PairIP native | They run before the providers | Integrity and licensing layer; leave it out of the rebuild |
| Mod providers `s.ۖۗ`/`s.ۗۛ`/`s.ۗ۟`/`s.ۖۨ` and activity `s.ۖۘ` | Every method is `native`; no mod `.so` found | Authorities, initOrder; they run before `Application.onCreate` | Mod-only; ignore |
| `td9/C17189vd` MonorepoInitializer | PairIP native `n()` | Fields, Pico user-property lambdas, Oracle response handler signature | Reimplement as remote-config and analytics-identity setup |
| `C7838ci` MainViewModel and MainActivity intent helpers | PairIP native | State and effect types, fragment-result keys | Rebuild routing from the effect list |
| Ad manifest components missing | Probably stripped by the mod | SDK code is present; only the Fyber activities remain | Rebuild without ads, or declare the components |

## From docs 09–10

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| Effect browser category membership | Predicates in `p482yc/AbstractC17893DT` are PairIP stubs | Category ids and labels; XML `category` values | Map XML `category` to a category id (doc 09 §3.3) |
| Effect signature check | Comparison sits in PairIP-protected MainActivity | SHA-256("AMVESIG" + every effect XML in sorted order) | Use a signed manifest checked at load |
| Mod effect thumbnails and content | Mod naming; blobs decrypted natively | 510 names grouped by folder | Use the 301 plaintext effects only |
| `srcType="user"` texture | `C18072Y5` throws NotImplemented | UI support exists | Implement as a media-picker texture |
| Raw videos and sample media | Not shipped in the APK | Names and ids | Substitute media |
| Resource names renamed by the mod | Mod/apktool renaming | Ids and contents | Rebuild string keys from content |

## From docs 07–08

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `SceneKt.hasUniqueIds` / `uniquifyIds` / `externalMediaSequence` / `copyUpdatingElement` | PairIP stubs (R1) | Called around every load and save; the serializer throws on duplicate ids | Unique long ids across nested scenes with remapped `parent` |
| Effect attribute literals in `VisualEffectKt`, `infoUpdated`/`src` writer constants | Mod string encryption | Names confirmed by 275 sample occurrences | Use the sample-derived names |
| `SceneUpgraderKt` step to ffver 106 | Decompiled code discards the `copyUpdatingElement` result | Effectively a version bump | Treat as a no-op |
| Persist (`persist/C7987j`) accessors | 326 PairIP stubs | Delegates, defaults, types, key scheme | Reimplement as plain delegates |
| Encrypted pref defaults and editor Intent keys | Mod string encryption | Only lengths known | Choose new names |
| `am-internal:///SHA1.ext` URIs in bundled presets | No readable handler | `sig` = SHA-1; 38 occurrences | Map to bundled assets by SHA-1, or treat as missing |
| `p113LM/Dsr.m7052nr`, `backup/.../fuX.m52104J2`, `psW` name generator | JADX region overflow | Purpose clear from callers | smali or `rea inspect-android-method` |
| XOR-hidden constants (autosave debounce 400 ms, scene bounds 16..4096, fphs 1200..192000) | Mod-injected statics | Decoded from initial field values | Verify at runtime |

## From docs 14–15

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `SceneElementRenderingKt.renderGeneralElementSelectionAndEditMode` | JADX type-inference failure | Draws the motion path and transform overlays; helpers are readable | smali or `rea inspect-android-method` |
| `TextElementTypeImpl.render` | JADX block duplication | Vector-versus-bitmap triggers and texttransform formulas (partly inferred) | Compare against a device; smali |
| MASK/EXCLUDE on opaque targets | Program shaders not inspected | Scene background and a 25 px checker as inputs | See doc 16 |
| Free-path knot editing gestures | Probably in EditActivity (PairIP) | Only drawing code is readable | Rebuild from `SceneSelection` |
| `ScriptExecutorKt.runScriptsInternal` control flow | JADX artefact | Filter rules are clear | smali or rea |
| Scripts inside encrypted effects | R2 | Fixed env/el/AM surface | Out of scope |
| Javet/V8 build | Stripped lib (R3) | Javet 4.1.4, V8 12.1.285.26 | — |
| JS failure behaviour | No try/catch on the JS thread | The caller blocks; a Crashlytics timeout fires after 15–30 s | Add timeouts and cancellation in the rebuild |

## From docs 12–13

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| TimelineLayoutManager layout, draw, scroll and pinch (93 stubs) | PairIP | Fields, dimens, LayoutParams, overlays, readable adapters | Rebuild from doc 12 §2–4 |
| EditActivity timeline and player glue | PairIP | Field names | Rebuild from the callbacks in doc 12 |
| Audio clock anchoring | Not fully traced | CompositionTimestamp is system-time based | Use the audio position as the clock |
| AudioThumbnailView constants | Mod integer XOR | Keys in `p438s/C187xx` | Decode statically if needed |
| ElementEditFragment (97), EffectsFragment (110), ProjectSettingsFragment (108) | PairIP | Layouts, ids, signatures, lambdas | Rebuild from layouts and the data model |
| Renamed layout and menu resources | Mod renaming | View ids intact | Map in doc 13 §3.1 |
| Effect browser, template-import and preset-preview hosts, AudioBucketFragment | PairIP | Compose/MVI state names | Rebuild as MVI screens |

## From docs 16–17

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| Backing-store trigger loop in `renderWithGpu` (`SceneRenderingKt.java:376-418`) | Garbled control flow | Triggered by backdrop blends, COMPOSITION textures, overdraw margin | Treat as "any element needs a backdrop" |
| Legacy video texture cache `p484z/C18102tI` | Dead code (entry type never instantiated) | Live video comes via `overrideVideoTextures` from Fellini | Implement only the override path |
| NanoVG tessellator internals | Stripped native code | API, shaders, blend tables and stencil patch compared to upstream | Use upstream NanoVG plus the documented stencil patch |
| 23 exported JNI functions with no Java declarations | Older wrapper or R8 removal | Exports and target nvg calls known | Ignore; unreachable |

## From docs 04 and 11

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `EditActivity` wiring (onCreate, click handlers, action dispatch, popup menus, clipboard) | 619 PairIP natives | Fields, inner classes, view ids, action-id vocabulary, readable helpers | Rebuild from the state model (doc 11 §2.5, §8) |
| `MainActivity` tab factories, project open/rename/duplicate/delete, intent dispatch | 326 PairIP natives | Signatures, callbacks, intent extras | Reimplement from doc 04 §3, §5, §7 |
| CreateProject size math, premium limits, default names | 65 natives plus an encrypted string | Option lists and defaults | Short side × aspect; validate against device caps |
| Paste-style application (`p098Je/C1581Ml`) | PairIP | 8 categories, entry signature | Copy category fields; retime keyframes proportionally |
| `C18716.m88076` strings | Native mod string encryption | XOR pools are decodable statically | Leave as Unknown |
| Prefs with no readers (`grayTheme`, `watermark`, `testEEA`, `iapPrompt*`, `useTestAds`) | Native or dead code | Keys, defaults, titles | Treat as optional |

## From docs 18–19

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| giflib encoder internals | Stripped lib (R3) | JNI, writeGLFrame and quantizers decompiled | giflib 5.2 plus a median-cut quantizer |
| Encrypted strings in `p449tu/AbstractC17290r` | Mod string encryption | Ints decoded; codec MIMEs found by hashCode | Choose labels |
| VolumeShaper `p108Kp/C1936C` | PairIP stub | Evaluated at 50 ms segment edges | Evaluate `gain` at element time |
| AudioListFragment `audiobrowser/C7662j` | 38 PairIP stubs | Modes, MediaStore queries | Rebuild with MediaStore and an ExoPlayer preview |
| Audio `loop` in the Fellini path | Not visible | `loop` is ignored | Implement explicitly |
| Speed-changed audio is silent | By design (`p108Kp/I28:197-204`) | Items with speed ≠ 1 are dropped | Add resampling or time-stretch |
| Legacy texture and PTS caches | Stubbed bodies return null | Tier sizes and budgets | Drop them |

## From doc 24

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| Attribution of 4,581 `native` stubs (stock PairIP vs mod) | No `Java_*` exports; encoded strings in libpairipcore | Only `JNI_OnLoad` can register them | Irrelevant for the rebuild; treat all as unreadable |
| 20 `VMRunner.invoke` sites in library code | `invoke` returns null in this build | Sites in AndroidX, ExoPlayer, Facebook, Fyber, GMS Ads | Use upstream libraries |
| Mod dialogs in `p438s` | All native, no callers | Build Dialog/LinearLayout | Mod-only; ignore |
| `s.lame` / `s.qr` / `s.UmvMp4` | Relocated; JADX cannot resolve the imports | MP3 decode, QR decode, MP4 helper | Not needed for the rebuild |

## From docs 22–23

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `C7428n.m49855uG` (computeActiveLicenses) and two helpers | JADX region overflow | Pipeline from log strings | Rebuild from doc 22 §3.4 |
| RewardedAdUnlockUseCase `p154Q/C2653eO` | PairIP | Durations 168 h / 24 h / 7 days | Plain `(projectId, featureId, expiresAt)` table |
| CrisperManager trigger/init | PairIP | await-IAP → evaluate → act → `block_flow` contract | Reimplement the contract |
| UI benefit checks discarded at 15 sites | Mod rewrite | Stock conditions are visible | Implement real gates |
| SKU catalogue and benefits per SKU | Server data | `getIAPSkus` DTO shape | Define your own catalogue |
| Shared-project download callable name, alt bucket | Mod string encryption | DTOs | Choose your own names |
| Readers of Remote Config `large_bg_watermark` / `extra_feed_content` | PairIP or encrypted | Defaults | One settings source |
| 10 `QmE` event classes without `toString` | R8 | Constructor params | Inferred names in the catalog |

## From docs 20–21

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| `SceneExporterKt` (16 stubs) | PairIP | Signatures, lock call sites | Defaults reconstructed (doc 20) |
| `p119Lv/AbstractC2089n.fuX` (MP4 coroutine) | PairIP | Captured fields and every callee | Pseudocode in doc 20 §5.3 |
| `SceneKt.checkCanExport` | PairIP | The 5 `ExportProblem` values and messages | Thresholds from capability prefs |
| ExportListFragment and EditActivity export dispatch | PairIP | Bindings, helper maths | Menu id → params mapping Unknown |
| `aUP/CN3` inner lambdas, audio feeder | JADX "Method not decompiled" | Interfaces and MediaFormat | smali or rea |
| `ChooserResultReceiver.onReceive` callback | Missing invoke in decompile | Label resolution | Confirm via smali |
| GIF palette and disposal | Native lib | MedianCut, loop 0 | See doc 18 |

## Resolution pass (smali), part 1: rendering, text, time, scripting

The rows below were caused by JADX decompilation failures. They have been re-read from smali (`apktool/smali*/`) and are now **Confirmed (smali)** in the owning doc.

| Roadblock | Status | Result | Doc |
|---|---|---|---|
| `TimeMappingKt.interpolatedKeyframes` | Resolved | Sorted keys. For non-linear spans, n = min(ceil(span / 50 ms), 250) samples via `valueAtTime`. First key coerced to ≥ 0.001; following original keys uncoerced. | [06 §8.3](06-keyframes-easing-animators.md) |
| `KeyableKt.smoothedVector2DAtTime` | Resolved | `Auto` keys are quadTo control points with midpoint end points; arc-length time map. No caller found in readable code (dead unless a PairIP stub calls it). | [06 §3.5](06-keyframes-easing-animators.md) |
| `renderGeneralElementSelectionAndEditMode` | Resolved | Gradient endpoints / motion path and pivot / parent-connection arrow plus motion-path hint; the return value gates type-specific selection | [14 §11](14-element-types-deep-dive.md), [16 §7](16-rendering-pipeline.md) |
| `TextElementTypeImpl.render` branches | Resolved | Exact vector-versus-bitmap triggers; smooth (Gaussian) and triangle texttransform formulas; the +1° rotation is real bytecode | [14 §2.2, §2.4](14-element-types-deep-dive.md) |
| Backing-store trigger in `renderWithGpu` | Resolved | Overdraw margin, or any top-level element with a backing-store blend or a COMPOSITION texture parameter | [16 §4.2](16-rendering-pipeline.md) |
| `ScriptExecutorKt.runScriptsInternal` control flow | Resolved | Every skip is a `continue`; only BeforeRepeat-after-repeat returns | [15 §4.2](15-scripting-v8.md) |
| MASK/EXCLUDE on opaque targets | Resolved | Plaintext shaders `tex2d_checker_{in,out}.frag`. Exact mix formulas against background plus 25 px checker. | [14 §10.2](14-element-types-deep-dive.md), [16 §5](16-rendering-pipeline.md) |
| JS failure behaviour | Resolved | No catch handlers on the JS thread. A throw skips the latch, so the caller spins after one timeout report. | [15 §7.4](15-scripting-v8.md) |

## Resolution pass (smali), part 2: storage, export, share, audio, account

| Roadblock | Status | Result | Doc |
|---|---|---|---|
| `p113LM/Dsr.m7052nr` MissingMediaResolver | Resolved | Needs the ReadVisualMedia permission. Walks elements depth-first; `NotExist` media is relinked through a MediaStore `_display_name = label` query. Quirk: two repairs in one group overwrite each other. | [08 §5.5](08-storage-packages-backup.md) |
| `backup/.../fuX.m52104J2` interrupted-upload registry | Resolved | Two cleanup passes 1 s apart on an active network. Removal rules by DeleteFromCloud result and a 60 s age. | [08 §8.2](08-storage-packages-backup.md) |
| `p113LM/psW` name generator | Resolved | `stem.ext`, then `stem_i.ext`; first unused name wins; the MIME → extension table is confirmed | [08 §5.2](08-storage-packages-backup.md) |
| `aUP/CN3` lambdas and audio feeder | Resolved | Video codec fallback happens only until a codec starts. Audio has no fallback. PTS comes from cumulative bytes queued. EOS is an empty buffer with flag 4. | [20 §5.3–5.4](20-export-pipeline.md) |
| `ChooserResultReceiver.onReceive` | Resolved | The callback is invoked with Success(pkg, label, component, mime) or Error | [21 §2.2](21-share-and-links.md) |
| `C7428n` licence pipeline (`uG`/`UF`/`EN`) | Resolved (data flow) | Names corrected. Active account licences plus active local licences, deduplicated by orderNumber; benefits are a union. | [22 §3.4](22-account-iap-monetization.md) |
| `redeemTokens` optional field | Resolved | `region` = an Amazon marketplace domain | [22 §10](22-account-iap-monetization.md) |
| Audio `loop` in the Fellini path | Resolved statically | Not read by the item builder; the audible item has no loop flag. Output after the portion ends still needs a device check. | [19 §6.2](19-media-decode-and-audio.md) |
| `Asx/C0055w6.n()` | Verified | Sequential; only a CRITICAL error fails | [03 §6.1](03-startup-and-di.md) |
| Legacy texture and PTS caches | Resolved | Both always return null (dead code) | [19 §3.6](19-media-decode-and-audio.md) |

## From the verification pass

| Area | Cause | What is known | Workaround |
|---|---|---|---|
| Template media-replace trigger (`AbstractC8337aC.qie` via accessor `aC.O`) | Only called from PairIP-virtualized preview code | `qie` and its helpers are fully readable ([07 §5.3](07-project-xml-format.md)) | Treat the trigger as "user swaps placeholder media in template preview" (Inferred) |
| Trackball / orientation canvas gesture | Caller in PairIP | Algorithm readable (`TrackballKt.java:12-41`, [14 §8.5](14-element-types-deep-dive.md)) | Standard virtual trackball |
| `EXPORT_LOCK` user | Referenced only from PairIP code | Declaration only ([16 §3.4](16-rendering-pipeline.md)) | Mutex around the export job |
| Compose palette values (`p246aD/AbstractC3848w6`) | Mod constant encoder plus PairIP getters | Alpha ramps, 8 literal colours, gradient stops ([10 §8](10-other-assets.md)) | Use the XML AppTheme palette |
| AlightButton style values (`Dj7/fuX`) | PairIP | Enum values and colour-schema shape | Derive from screenshots |
| AppThemeSubtle / grayTheme consumer | No readable caller | Full grey token set in styles.xml | Optional theme switch |
| Tutorial locale fallback key | Mod-encrypted literal | Fallback order | Assume `en` |
| Remote UI settings consumers (landingTab, export menu items) | No readable callers | Parsing, defaults, enums ([22 §11](22-account-iap-monetization.md)) | Rebuild from documented defaults |
