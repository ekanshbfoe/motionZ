# Glossary: obfuscated names and their roles

Paths are relative to `analysis/ultra-motion-6.6.6/jadx/sources/`. The audit docs refine this table as they go. **Confidence:** C = Confirmed, I = Inferred.

## Obfuscated packages with app logic

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `SJ0/` | ViewBinding classes | C | Generated from `res/layout` |
| `p103KC/` | Fragments on the main screen (project list) | I | 115 files |
| `f0P/` | Editor property panels and fragments | I | 187 files, about 40K lines |
| `p484z/` | GL shaders, textures and effect renderer | I | 68 files |
| `WzY/` | Layer and path drawing | I | 13 files |
| `p482yc/` | Timeline and layer list UI (RecyclerView adapters) | I | 64 files |
| `p226Y/` | Effect browser | I | 57 files |
| `Dj7/` | Compose UI components and design system | I | About 34.6K lines |
| `D3C/` | Compose home screen | I | `AbstractC0399Pl` |
| `KA9/`, `p491zT/` | Compose project and template lists | I | |
| `p036E/` | Compose UI for the template-import preview | I | |
| `Vil/` | Compose UI for the preset preview | I | |
| `p120M/` | Home feed, tutorials, project open, Crisper manager | I | `C2184qf` = crisperManager |
| `UO6/` | Export settings UI | I | |
| `p160Qk/` | Export flow and analytics; local `meta.json` | I | `AbstractC2763j` |
| `gIX/` | Cloud and shared project-package backend (Firebase callables) | I | `AbstractC14533QJ` |
| `HI0/` | File and directory utilities (projects, userfonts, videothumbs) | I | `afx` |
| `QmE/` | Analytics event definitions | I | `InterfaceC2793j`, 6.4K lines |
| `p113LM/` | `.amproj` package writer (`iwV`) and reader (`qYU`) | I | |
| `p177Si/` | ScenePlayer (playback controller) | I | |
| `p010B7/` | Fellini player core (Bending Spoons media framework) | I | |
| `Bn1/` | Fellini audio track output (AudioTrack plus Choreographer) | I | |
| `LdY/` | UndoManager (`AbstractC2065Ml`, `C2066j`) | I | |
| `IvA/` | Application and DI wiring (`AbstractApplicationC1491Xo`) | I | |
| `p449tu/` | Media probe (MediaStore, MediaExtractor, `MediaUriInfo`) | I | |
| `p249aO/` | Video frame decode to SurfaceTexture, thumbnails | I | |
| `p029Di/` | Audio decode and waveform | I | |
| `p119Lv/` | Export orchestration (felliniExport, watermark, render thread) | I | |
| `aUP/` | Export encoder and muxer (MediaCodec, MediaMuxer) | I | |
| `bEC/` | Export provider wiring | I | |
| `p017C6/`, `p358j/` | Device codec capability tests; `device_capabilities.csv` | I | |
| `p087IB/`, `z/` | Shader source loader (`AbstractC1389w6`, `C18091n`) | I | |
| `Mgn/` | Loads the libsamplerate coefficient tables | I | |
| `p337f2/`, `p054Fb/` | Room DAO for `unlock_feature`, migration 1→2 | C | |
| `kgE/` | IAP manager (`fuX`) passed to the effect parser for gating | I | |
| `td9/` | Effect initialization call site (`fuX:59`) | I | |
| `Igx/InterfaceC1475j`, `nLb/InterfaceC16067n` | Retrofit APIs: SpiderSense, Pico | C | Corrected in doc 23 |
| `p369k/` | Mod: Application subclass with a signature killer (`ApplicationC15285`) | C | |
| `p438s/` (package `s.*`) | Mod: string encryption, asset hook `C18708`, injected components | C | Class names use unprintable characters |
| `GJW/` | kotlinx.coroutines | I | Third-party |
| `p489zL/` | Bending Spoons `picox_events` Room database | I | Third-party |

## Readable `com.alightcreative` anchors

| Path | Role |
|---|---|
| `com/alightcreative/app/motion/scene/Scene.java` | Document root |
| `com/alightcreative/app/motion/scene/SceneElement.java` | Layer or element |
| `com/alightcreative/app/motion/scene/serializer/SceneSerializerKt.java` | Project XML reader and writer |
| `com/alightcreative/app/motion/scene/visualeffect/VisualEffectParserKt.java` | Effect XML parser |
| `com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.java` | `renderWithGpu` |
| `com/alightcreative/app/motion/scene/SceneHolderImpl.java` | Editor state holder |
| `com/alightcreative/app/motion/activities/EditActivity.java` | Main editor (mostly PairIP stubs) |
| `com/alightcreative/nanovg/NanoVGWrapper.java` | JNI to `libalight-nanovg.so` |
| `com/alightcreative/giflib/GIFLibWrapper.java` | JNI to `libalight-giflib.so` |

## Additions from docs 05–06 (scene model, keyframes)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `d2n/C13582Ml` | Time value class, a `long` in nanoseconds | C | Fellini time |
| `d2n/C13584j` | Duration value class, a `long` in nanoseconds | C | |
| `H7v/` | Fellini fmfoundation speed library | C | `com.bendingspoons.fellini.fmfoundation.domain.speed` |
| `H7v/C1248j` | FMSpeedFunction: sorted time → speed points plus interpolation type | C | |
| `H7v/C1247Ml` | Read-only sorted map from Time to value | C | |
| `H7v/AbstractC1249n` | sourceTimeAt / itemTimeAt (integrates speed and inverts it) | C | |
| `H7v/EnumC1250w6` | Speed interpolation: NONE, LINEAR | C | |
| `H7v/Wre` | TimedValue (time, value) | I | |
| `p271bK/AbstractC7174n` | Speed time helpers for trimming and nested timing | C | |
| `HI0/AbstractC1297vd` | Math: `mix`, `smoothstep` | C | |
| `p480yU/AbstractC17842O` | Next power of two | C | Nested-scene fps boost |
| `nCS/C16050j` | Global counter for engine track ids | C | |
| `XoT/AbstractC3559C` | Lazy debug logger | C | |
| `XoT/AbstractC3562Xo` | Float sanitize (NaN or infinity → default) | C | |
| `p482yc/C17917M` | Pair of `ElementTag` colours | C | |
| `p482yc/nKE` | UserPreviewMode (scale, pan, grid, camera preview, hideEffects, selected-layer mode) | C | Confirmed in doc 12 |
| `p484z/AbstractC18069V` | GL transform matrix builder | C | |
| `p401oA/InterfaceC16141j`, `p401oA/C16142n` | Property lens types (`com.alightcreative.lens`) | C | |
| `p320d/AbstractC13580j` | Path helpers (moveTo, lineTo, quadTo) | I | |

## Additions from docs 01–03 (overview, manifest, startup)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `td9/lej` | AppInitializer interface `suspend n(): Either<AppError,Unit>` | C | |
| `td9/C17168Pl` | FirebaseAppCheckInitializer | C | Phase 1, #1 |
| `td9/C17191z` | FirebaseCrashlyticsInitializer | C | |
| `td9/psW` | SplitInstallInitializer (loads alight-nanovg, alight-giflib) | C | |
| `td9/C17190w6` | AppVersionInitializer | C | |
| `td9/l3D` | FirebaseEmulatorInitializer plus "alt" staging FirebaseApp | C | |
| `td9/fuX` | EngineDataInitializer (fonts, initVisualEffects, initLiveShapes) | C | |
| `td9/C17174aC` | FacebookSdkInitializer | C | |
| `td9/SPz` | FirebaseFunctionsInitializer | C | |
| `td9/C17158Ew` | FirebaseInstanceIdInitializer | C | |
| `td9/C17188u` | FirebaseRemoteConfigInitializer | C | |
| `td9/C17163Ln` | FrescoInitializer | C | |
| `td9/C17173Zs` | UsageCountInitializer | C | |
| `td9/C17183o` | FetchRewardPricesInitializer | C | |
| `td9/C17167Ml` | CleanupInitializer (export and share cache, orphan media) | C | Phase 2, #1 |
| `td9/C17189vd` | MonorepoInitializer | C | PairIP stubs |
| `td9/C17165M` | MonetizationInitializer | C | |
| `td9/I28` | CrisperInitializer (`crisper/mnt.js`) | C | |
| `td9/C17164Lu` | PrivacyLibraryInitializer | C | |
| `gpz/AbstractC14625j` | Hilt module with the phase-1 (13) and phase-2 (5) initializer lists | C | |
| `Asx/C0055w6`, `Asx/EnumC0053j` | SetupAppUseCase and its state enum | C | |
| `p357i6/C14822Ml`, `p357i6/Wre` | AppSetupFragment and AppSetupViewModel | C | |
| `activities/main/C7838ci` | MainViewModel | C | 16 natives |
| `p103KC/s6u` | MainActivity fragment-routing helpers | C | |
| `IvA/AbstractC1497qz` | Hilt SingletonC component | C | |
| `IvA/AbstractC1495n` | Global APP static accessor | C | |
| `IvA/AbstractC1488C` | AlightMotionApplication MembersInjector | C | |
| `sMY/C17031j` | ApplicationContextModule | C | |
| `BGJ/C0148Ml` | Hilt ApplicationComponentManager | I | |
| `D23/C0392j`, `D23/AbstractC0394w6` | Dagger DoubleCheck and Preconditions | I | |
| `zIC/AbstractC18140qz` | MonorepoHiltModule (Bending Spoons SDKs) | C | |
| `ga6/C14600j` | AppError | C | |
| `x0X/AbstractC17678n`, `x0X/AbstractC17679w6` | Either type and runCatching helpers | C | |
| `p121M3/AbstractC2205j` | AppError → EventLogger | C | |
| `QmE/InterfaceC2792iF` | EventLogger interface | C | |
| `ao/C7088j` | Composite EventLogger | C | |
| `lfy/AbstractC15901j` | Native library loader | C | |
| `Hwc/AbstractC1362w6`, `y5Y/C17808w6` | Fresco init and native loader | C | |
| `kuA/C15851Ml` | Crisper implementation (Javet V8) | C | |
| `p085I/Dsr` | JSWrapper: a thread plus a lazy V8Runtime for scene scripting (Crisper builds its own runtime) | C | Corrected in doc 15 |
| `xAo/C17694Ml` | Crisper action JSON parser | C | |
| `CHm/AbstractC0306j`, `CHm/AbstractC0307n` | Runtime permission sets | C | |
| `XoT/fuX` | Context utils | C | |
| `p056Fg/afx` | Share-link importer and Firebase callable wrapper | I | |
| `p358j/C15137Ml` | CapabilityChecker | C | |
| `p358j/C15140aC` | Capability benchmark runner | C | |
| `p358j/C15145qz` | DeviceCapabilities value | C | |
| `p358j/C15141eO` | Mock capability checker | C | |
| `p017C6/l3D`, `p017C6/C0284s4` | CodecTest runner and config | C | |
| `nYs/I28` | GetAlightSettingsUseCase | C | |
| `cg/C7363qz` | RewardPricesRepository | C | |
| `aui/fuX`, `p404oP/fuX` | AdOrable factory (AdMob, AppLovin MAX) | C | |
| `ScC/`, `NuI/` | Interstitial and rewarded ad launchers and selectors | C | |
| `p433rB`, `p030Dk`, `Fyf`, `p427qu`, `CZF`, `nKt`, `p101K0`, `cKn`, `p230YV`, `p270bH`, `p372kP`, `p044Eu`, `Dm5` | BS SDK facades: SpiderSense, Concierge, InstallManager, Oracle, Pico, PicoX, Legal, Theirs, Monopoly, SecretMenu, Injet, Ads, ForceUpdater | C/I | |
| `p438s/C16755`, `C16775`, `C16777`, `C16767`, `ActivityC16756` | Mod providers and mod activity | C (declared) | Bodies native |

## Additions from docs 09–10 (effects, assets)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `p438s/C18709`…`C18715` | Mod string decryptors (XOR over short arrays) | C | |
| `p438s/C18708` | Mod asset-open hook; decrypts `DC C5 A1 01` effect XMLs | C (call) / I (decrypt) | |
| `p438s/C16826` | Effect fragment-shader preamble holder | C | `ac*` uniforms, `texture2DCv`, mod `acUltra*` |
| `p438s/C16854` | Mod hook setting `acUltra*` uniforms | C | Called from `p484z/C18072Y5:361` |
| `p484z/AbstractC18069V` | Effect shader source assembler; GL transform matrix builder | C | |
| `p484z/C18072Y5` | EffectShaderProgram (binds param and built-in uniforms) | C | Maximum 8 texture params |
| `p484z/l3D` | ShaderProgram base | C | |
| `p484z/C18091n` | AssetShaderSourceLoader | C | |
| `p087IB/AbstractC1389w6` | EGL context factory | I | |
| `p087IB/C1390z` | GLResources and program cache | I | |
| `WzY/C3473P` | Layer canvas and compositor (effect chain, passes, buffers, iterations) | C | |
| `p482yc/EnumC17942V` | Effect tag enum (66 tags) | C | |
| `p482yc/AbstractC17893DT` | Effect browser category list | C (list) / I (rules) | |
| `p482yc/C17935S` | Effect category record | C | |
| `kgE/AbstractC15412Md` | List of 81 premium ("member") effect ids | C | |
| `kgE/fuX` | IAP manager; `mo49881rl` = isStaffUser | C | |
| `kgE/EnumC15408K` | Entitlement feature bits (RemoveWatermark=1 … CloudStorageHigh=1024) | C | |
| `p466wQ/AbstractC17607j` | Staff email-domain check | C | |
| `p092Iy/C1500n` | Effect localized string table | C | |
| `p092Iy/AbstractC1501w6` | `<strings>` reader and `@string/` resolver | C | |
| `HI0/C1272Q` | Asset and content resolver | I | |
| `HI0/YzO` | XmlPull helpers | C | |
| `HI0/gnv` | Hash and hex utils | I | |
| `Mgn/I28`, `Mgn/AbstractC2245qz` | Sinc table loader; libsamplerate port | I | |
| `fonts/CN3` | FontManager | I | |
| `p347gP/*` | Font model (AMFontInfo, FontVariant, FontCategory) | I | |

## Additions from docs 07–08 (project XML, storage)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `HI0/YzO` | XML helpers (skipTag, readText, write attributes) | C | Used by every serializer |
| `HI0/DAz` | Float formatters (`Locale.ROOT`) | C | |
| `HI0/AbstractC1296u` | Any value to XML string | C | |
| `HI0/AbstractC1292qf` | Color int to and from `#aarrggbb` | C | |
| `HI0/gnv` | Hash and hex utils (SHA-1) | C | |
| `HI0/AbstractC1295s4` | Deflate and inflate helpers (undo snapshots) | C | |
| `HI0/afx` | FileUtils: projects/, media/, userfonts/, dlfonts/, temp/, videothumbs/; .xml/.xmlbak/.xmltmp | C | |
| `HI0/C1272Q` | ContentResolver wrapper (`am:` URIs, android_asset) | C | |
| `HI0/AbstractC1262Lu` | App Moshi instance | C | |
| `project/AbstractC7992j` | ProjectListRefresher (pcache.json) | C | |
| `project/ProjectInfo$n` / `$j` | ProjectInfo.Local / ProjectInfo.Cloud | C | |
| `persist/C7985Ml`, `CN3`, `I28`, `Wre`, `C7989w6`, `AbstractC7988n` | Pref delegates (plain, signed, map), SharedPrefsMap, MRU list, helpers | C | |
| `p113LM/Wre` | ProjectDocument: crash-safe autosave and restore | C | |
| `p113LM/psW` | Package utils (SHA-1 copy, cleanUnusedInternalMedia) | C | |
| `p113LM/Dsr` | MissingMediaResolver | I | |
| `p113LM/C1994Md`, `C2021n`, `C2018j`, `C2009aC` | ProjectToPackage, ProjectDependency, ManifestEntry, ProjectImportResult | C | |
| `GWY/AbstractC1193j` | Project duplicate and delete | C | |
| `Ko8/UGc`, `C1922QJ`, `I28`, `EnumC1924Xo` | Project write/import repo, read repo, delete use case, ImportType | C | |
| `r53/C16663Xo`, `CN3`, `C16659C`, `C16669w6` | Server XML validator, XML sanitizer, zip XML import, post-import copy | C | |
| `p215X/C3507j` | ISceneSerializer implementation | C | |
| `p384lK/AbstractC15891n` | Share project as plain XML | C | |
| `gIX/AbstractC14541h` | Share thumbnail composer (1200/512/256/128) | C | |
| `gIX/Dsr` | Share-package UI launcher | I | |
| `p466wQ/AbstractC17606eO` | Firebase Storage path helpers | C | |
| `six/AbstractC17059w6` | Project thumbnail disk cache | C | |
| `backup/.../C8217Ml`, `C8223eO`, `C8212C`, `UGc`, `fuX`, `l3D` | Cloud upload, download, delete, link, interrupted-upload registry, Firestore listener | C | |
| `okd/EnumC16242n` | CloudSyncStatus | C | |
| `p160Qk/Dsr`, `p160Qk/AbstractC2767r` | Export meta.json, export cache cleaner | C | |
| `fgG/C14451j` | Room DB builder (`alight_motion_database.db`) | C | |
| `p094JK/C1520Ml`, `AbstractC1523w6`, `C1522n` | UnlockFeature entity, feature types, repository | C | |

## Additions from docs 14–15 (element types, scripting)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `WzY/InterfaceC3496s4` | LayerCanvas interface (save/restore, drawPath, stencil clip, fill with bitmap or texture, begin/end layer) | C | |
| `WzY/C3473P` | GLLayerCanvas implementation (point-sprite stroke rasteriser, blend modes) | C | |
| `WzY/C3501z` | PolyPath (flattened path, bounds, contour split, transform) | C | |
| `WzY/C3500yg` | Paint | C | |
| `WzY/l4Z` | Path utils (flatten, trim by arc length) | C/I | |
| `WzY/SPz` | Canvas helpers (transformPath, selection outline) | C | |
| `WzY/EnumC3482c` | SelectionStyle (13 values) | C | |
| `p482yc/C17909Ji` | LiveShapeHandleController | C | |
| `f0P/J2L` | DrawingFragment | C | |
| `p484z/UGc` | Textured-quad builders for crop modes | C | |
| `p484z/C18057N` | Mesh / quad | C | |
| `p484z/C18058O` | Round point-sprite program | I | |
| `p484z/C18041B` | Colour-tint-by-coverage program | I | |
| `p484z/RzR`, `C18095pq`, `xuv` | Linear, radial and sweep gradient texture programs | I | |
| `p484z/C18065R6`, `C18046Fl` | MASK and EXCLUDE compositing programs | I | |
| `fonts/C7984w6` | AMTypeface (googlefonts / imported / systemfonts URIs) | C | |
| `fonts/CN3` | FontManager (`m51626S` getTypeface with timeout) | C | |
| `HI0/iwV` | Group-adjacent helpers | C | |
| `p085I/C1366n` | V8Scope | C | |
| `p085I/AbstractC1364aC` | V8Convert (Vector/SolidColor ↔ V8) | C | |
| `HI0/rv6` | List rotate | C | |
| `XoT/AbstractC3559C.m13266nr` | Crashlytics breadcrumb log | C | |

## Additions from docs 12–13 (timeline, playback, panels)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `activities/edit/widgets/AbstractC7756n` | Timeline overlay mode (playhead, frame-change marker, keyframe marker) | C | |
| `TimelineLayoutManager$j` (`C7752j`) | Timeline LayoutParams (start, end, row, placement) | C | |
| `p480yU/InterfaceC17870vd`, `InterfaceC17869u` | Timeline time/zoom and playing-state listeners | C | |
| `p482yc/C17986mz` | Whole-scene timeline adapter | C | |
| `p482yc/C17955cF` | Selected-element timeline adapter (trim, move, retime, keyframe drag) | C | |
| `p482yc/InterfaceC17908J`, `AbstractC17958d`, `C17899Fo`, `C17890Ch`, `Z5b`, `ZX7` | Timeline adapter contract and ViewHolders | C | |
| `p482yc/fhj` | Layer-reorder drag helper | C | |
| `p482yc/AbstractC17993oJ` | Clip colours per element type | C | |
| `p482yc/Kk1` | Preview pan/pinch handler | C | |
| `p482yc/EnumC17994op` | Selected-layer mode NORMAL/SOLO/REDUCED_OPACITY | C | |
| `p482yc/C17947Y5` | Add-element popup controller | C | |
| `p076HW/InterfaceC1310o` | Drag time HUD | C | |
| `p076HW/AbstractC1305C`, `p076HW/I28` | Editor extensions, EditorHost | I | |
| `b1P/*` | Snap guides (types, axis, edges, builder) | C | |
| `p177Si/fuX`, `InterfaceC3029Xo`, `C3042qz`, `C3027Pl`, `AbstractC3028QJ`, `l3D` | ScenePlayer impl, API, flow wrapper, composition instruction, registry, factory | C | |
| `Sbr/InterfaceC3020j`, `Sbr/AbstractC3021n` | Fellini previewer API and factory (256 MB, 3 decoders, 48 kHz stereo) | C | |
| `p010B7/C0113z` | Fellini Previewer core | C | |
| `p010B7/C0095Xo`, `AbstractC0101eO`, `InterfaceC0093Q` | CompositionTimestamp, frame ticker | C | |
| `Bn1/Dsr`, `C0236n` | Choreographer ticker | C | |
| `Bn1/C0237w6` | Fellini audio player (master clock) | C | |
| `Bn1/I28`, `C0235j` | AudioTrack wrapper (PCM16, buffer 5× min) | C | |
| `p391mF/C15984j`, `C15983Ml` | FMCompositionRequest, FMRenderRequest | C | |
| `p340fX/` | GL thread executor for the player | I | |
| `p108Kp/I28`, `Dsr`, `C1947w6` | Scene-to-Fellini asset mapping, surface-texture provider, logger | I | |
| `Fw3/Dsr` | Fellini resource budget | C | |
| `mediacore/naxyasync/AbstractC8273o` | Single-thread worker base | C | |
| `f0P/*` panels | C13939M5 BlendingOpacity, C14233oC MoveTransform, C14128cF ColorAndFill, C14014V BorderAndShadow, C13901I CameraOptions, C14104ZJ Effects, C14237oU LiveShape, C14200kI ElementProperties, YSR SpeedKeyframe, mnr VolumeEdit, C13965P AnimationCurve, Wqz EditPoints, mAi TextEdit, C14185iP ProjectSettings, C14280tC ElementEdit | C/I | Full table in doc 13 |
| `activities/C7627VS` | EditAddDelegate | I | |
| `p428r/UGc` | NumericKeypadFragment | I | |

## Additions from docs 16–17 (rendering, NanoVG)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `WzY/C3476QJ` | NanoVG facade (native handle, loads `alight-nanovg`) | C | One per GL context |
| `WzY/AbstractC3472OU` | Path draw helper and command float-count table | C | |
| `WzY/Sis` | Drawable-path interface | C | |
| `WzY/EnumC3487j` | drawWithCache mode Normal/Erase | C | |
| `p087IB/C1385n` | GLContext (EGL wrapper, surface switching, swap) | C | |
| `p087IB/C1377Ml` | Render-texture pool (RAM-scaled budget) | C | |
| `p087IB/C1388s4` | Keyed LRU resource cache | C | |
| `p087IB/C1384j` | GLSimpleTexture2D (texture plus stencil/depth) | C | |
| `p484z/InterfaceC18049KH` | GL render-context interface (FBO stack, pool, programs) | C | Impl `p087IB/C1390z` |
| `p484z/InterfaceC18090mz` | GLContext interface | C | |
| `p484z/AbstractC18081fg`, `l4Z`, `C18059OU`, `xZD` | Render targets (dummy pbuffer, sized pbuffer, window surface) | C | |
| `p484z/Pmq` | TextureSpec | C | |
| `p484z/EnumC18044DC` | Texture format enum (10 values) | C | |
| `p484z/g9s`, `InterfaceC18073Z`, `Dsr` | Render texture, sampled texture, bitmap texture | C | |
| `p484z/C18102tI`, `psW`, `Ogx` | Video texture cache (dead in this build), base, registry | C | |
| `p484z/rv6` | GL resource tracer | C | |
| `p484z/AbstractC18092o`, `AbstractC18071Xo` | GL error check, GL OOM handler | C | |
| `p484z/AbstractC18045Ew` | GL object helpers | C | |
| `p484z/YzO` | Legacy SurfaceTexture thread | I | |
| `o7R/C16137j` | RenderThread factory | C | |
| `p485z8/Wre` | Device info (total RAM) | C | |
| `p482yc/iwV` | Out-of-frame display mode | C | |
| `cBL/C7276j` | Watermark/overlay options | I | |

## Additions from docs 04 and 11 (home screens, editor core)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `p103KC/C1726Q` | CreateProjectFragment | C | 65 natives; binding `SJ0/C2968mz` |
| `p103KC/z3w`, `AbstractC1699DT`, `AbstractC1700Dt` | MainActivityContent, MainTabsRow, BottomSelectionNavbar | C | |
| `p103KC/AbstractC1772r` | Resolution list builder (`kPg/EnumC15340aC` RES_2160…RES_180) | C | |
| `p103KC/nKK`, `ys8`, `AbstractC1764nr` | Tutorial cards, next-step cards, rating dialog | C | |
| `D3C/C0398Ml`, `C0401QJ`, `AbstractC0399Pl`, `InterfaceC0407n` | HomeFragment, HomeViewModel, HomeScreenContent, home effects | C | |
| `p120M/Sis`, `kO4`, `qYU` | Project list fragment, view model, state | C/I | |
| `p120M/C2128S`, `C2184qf`, `xTb`, `Ogx` | Your-Templates, home feed, tutorials, ranking tabs | C | |
| `p120M/CN3` | Main tab enum (Home/Tutorial/Ranking/Projects/Templates) | C | |
| `six/CN3`, `six/fuX`, `KA9/EnumC1689u` | Project-list filter, delete type, sort | C | |
| `f52/*`, `p012BQ/*`, `p146PB/*`, `Pjo/*`, `p066GW/*`, `nz/*` | Templates tab, filters, tag carousel, Stories/Reels previews, preview chrome | C | |
| `main/C7859r`, `main/SPz`, `main/InterfaceC7837c` | MainBottomSheet VM, states, actions | C | |
| `main/AbstractC7822Ml`, `main/C7861w6` | Element-library recommendations loader and model | C | |
| `activities/kO4` | Dropdown base (fps, resolution, colour) | C | |
| `activities/C7977zP` | FontBrowser grid adapter | C | |
| `activities/nSC` | EditActionDelegate | C/I | 36 natives |
| `p089IG/C1408Ml`, `Wre`, `InterfaceC1411n`, `EnumC1410j` | EditViewModel, state, effects, bottom-sheet collection | C | |
| `p098Je/C1581Ml`, `widget/EnumC8407U4` | Paste style to layers, its 8 categories | C | Body is PairIP |
| `SJ0/CN3`, `Dsr`, `C2972o`, `C2947aC`, `fuX`, `Wre`, `C2895C`, `C2900Dt` | Editor view bindings (root, nav, select bar, play bar, info bar, add popup, multi bar, zoom) | C | |
| `qHw/C16506Md`, `qHw/C16526vd` | SettingsFragment, DevSettingsFragment | C | |
| `SJ0/MKd` | MainActivity drawer settings panel | C | |
| `p466wQ/AbstractC17611w6` | Dynamic-link resolver | C | |
| `p270bH/CN3`, `p270bH/C7158aC` | Bending Spoons secret menu API and implementation | C | |

## Additions from docs 18–19 (native libs, media and audio)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `p223XK/C3553j` | GifEncoderHandle | C | |
| `p223XK/EnumC3554n` | GifQuantizer: FixedPalette, Octree, MedianCut | C | App uses MedianCut |
| `p160Qk/g9s` | GifExportContext (PBuffer target, centisecond delays) | C | |
| `p160Qk/AbstractC2752Ew` | External export context factory by ExportFormat | C | |
| `p484z/C18059OU` | PBufferRenderTarget | C | |
| `p449tu/AbstractC17290r` | MediaProbe (Fellini probe, MediaExtractor fallback) | C | |
| `p449tu/C17281aC`, `C17292u`, `C17275Ml`, `Dsr`, `DAz`, `C17273C` | MediaInfo, VideoInfo, AudioInfo, ImageInfo, SubtitleInfo, ProbeFailure | C | |
| `p449tu/CN3`, `fuX`, `nKK`, `EnumC17286j`, `EnumC17287n` | File magic table, matcher, OMX colour formats, AVC level and profile | C | |
| `p449tu/AbstractC17283ci`, `C17280Z`, `afx`, `g9s`, `EnumC17274Ew` | MediaStore queries and media types | C | |
| `p082Hr/AbstractC1351aC`, `p082Hr/Wre` | MediaFormat accessors, MediaExtractor wrapper | C/I | |
| `p128N1/Wre`, `p128N1/AbstractC2355j`, `p383lD/*` | Fellini media resource info and probes | C | |
| `MoG/*` | Fellini assets and composition (video, audio, GIF, image, items, tracks) | C | |
| `uPp/*` | Asset stream info, track validation, decoder errors | C | |
| `p108Kp/I28` | Scene → FMComposition builder | C | Refines earlier row |
| `p108Kp/Dsr` | SurfaceTexture provider (OES → RGB texture) | C | Refines earlier row |
| `p108Kp/C1936C` | Element gain shaper | I | PairIP |
| `Ouh/C2522n` | Fellini VideoDecoder (ExoPlayer2 renderer) | C | |
| `VoG/C3384Ml`, `VoG/C3386n` | VideoTrackReader (seek strategy), output-frame handover | C/I | |
| `Fw3/C1041j`, `Fw3/Wre`, `Fw3/CN3` | Fellini ResourceManager, image loader, factory | C | |
| `p235Z4/I28` | Resource-manager factory (MEMORY_SAVING/HIGH_PERFORMANCE) | C | |
| `mg/C16034j`, `mg/C16036w6`, `f6d/*` | GIF asset reader, frame provider, GIF decoder | C/I | |
| `p464w9/AbstractC17573n` | Bitmap decode with sampling and EXIF | C | |
| `ICC/AbstractC1393aC` | Per-URI PTS floor table | C | |
| `p249aO/C3858Pl`, `AbstractC3870z`, `C3869w6`, `I28`, `C3865n` | Video thumbnail maker, extraction, cached thumb, gate, disk writer | C/I | |
| `qcD/CN3` | Live video-codec registry | C | |
| `p029Di/CN3`, `C0530vd`, `C0531w6`, `AbstractC0510Lu` | Legacy AudioGraph (waveforms only) | C | |
| `Mgn/C2247s4`, `EnumC2242j`, `EnumC2244o`, `EnumC2240c`, `UGc`, `AbstractC2231C`, `AbstractC2238Xo` | libsamplerate port (PCM converter, SRC types and modes, sinc, linear, ZOH) | C | |
| `YHx/*`, `p184Tc/C3166n` | Fellini linear SRC, speed resampler | C | |
| `p322dC/C13610w6`, `C13609n`, `C13608j` | Audible-item processor, saturating mixer, channel converter | C | |
| `p040Ea/AbstractC0776j`, `p461v9/I28` | Gain ramp, int16 saturate | C | |
| `NtE/CN3`, `fuX`, `C2417j`, `C2419w6` | Sound blocks converter, 50 ms instructions, audio pipeline, data retriever | C | |
| `p156Q6/*`, `xkG/C17777j`, `as/C7099j` | Sound instructions, amplification ramp, audio constants | C | |
| `sz/C17098j`, `sz/InterfaceC17099n` | FMAudibleOptions, VolumeShaper | C | |
| `p335ey/C13808w6`, `p335ey/CN3` | Fellini AudioDecoder (media3), range decoder | C | |
| `p063GP/*`, `widget/psW` | Waveform helpers, cache and executor | C | |
| `D5a/Dsr` | Audio-browser bucket mode | C | |
| `p424qO/AbstractC16533n` | MediaFormat builder helpers | C | |

## Additions from doc 24 (protection and mod)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `p438s/C18716` | Mod number and string obfuscation (`m88076` String, `m88077` long, `m88078` int) | C | Used in 42 non-mod files |
| `p438s/C16854` | Mod "Ultra" render hooks | C/I | Called from `p484z/C18072Y5`, `WzY/C3473P` |
| `p438s/C16889`, `C16843`, `C16819`, `C16799`, `C16763` | Mod dialogs | I | All native |
| `p438s/Wre` | Relocated stock Compose component | I | Used by `Vil/`, `p036E/` |
| `p438s/C16766` | EditActivity back-press callback (relocated) | C | |
| `p246aD/AbstractC3848w6` | Compose colour and design tokens (128 getters) | I | Stubs |
| `p002AB/AbstractC0013eO` | Dialog and Task helper (`u_check_result`) | I | 31 stubs |
| `p450u` | Compose UI helper lambdas | I | 36 stubs |
| `com/googleac/zxing` | Relocated ZXing exceptions | I | |

## Additions from docs 22–23 (account, monetization, backend)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `account/C7428n` | IAPManager (implements `kgE.fuX`): merges licences, emits PurchaseState | C | |
| `account/C7429o` | PurchaseState snapshot | C | |
| `account/AbstractC7415C` | Licence helpers (benefit mask, cloud tier, period parser) | C | |
| `account/AbstractC7430qz` | VerifyPurchaseResult | C | |
| `kgE/Sis`, `EnumC15421Zs`, `Wre`, `C15429j`, `psW`, `CN3`, `l4Z` | PurchaseState observers, query state, account-info source, available/past purchase, error, observer | C | |
| `p230YV/Wre` | Monopoly facade (BS billing) | C | |
| `cd/g9s` | PurchaseBillingManager | C | |
| `cd/C7347u`, `cd/DAz` | Timed-discount card ViewModel and state | C | |
| `Zzk/InterfaceC3815j` | IsEligibleForFreeTrialUseCase | I | |
| `xAo/I28` | CrisperManager (hooks, actions, ad preload) | C | 4 PairIP natives |
| `xAo/Wre` | Benefit → Crisper name mapper | C | |
| `xAo/C17709qf` | Export pro-feature ads flow | C | |
| `xAo/*` (hook objects) | One object per Crisper hook string | C | Table in doc 22 §5.2 |
| `p336f/*` | Crisper action models and executors (paywall, ad, survey, popup, navigate, unlock) | C | |
| `p336f/AbstractC13816Pl`, `AbstractC13812Ew`, `EnumC13826eO` | Paywall launcher, unlock parser, PaywallType | C | |
| `monetization/p289ui/I28` | Paywall ViewModel | C | |
| `p154Q/C2653eO`, `C2650Pl`, `C2659w6`, `EnumC2655j` | Rewarded-ad unlock use case, pro-feature gateway, popup, AdType | C/I | |
| `p044Eu/I28`, `p044Eu/C0794Ml` | Injet trigger enum; AlightMonetizationModule | C | |
| `xhQ/I28` | ExportProFeatureChecker | C | |
| `fVJ/C14440Ml` | GetWatermarkOptionsUseCase | C | |
| `nYs/C16091j`, `nYs/AbstractC16092n` | AlightSettings and its mapper | C | |
| `NuI/C2429n`, `Wre`, `fuX`, `C2420Ml` | Ad launcher selectors; GetAdUnitId | C | |
| `activities/VCI` | My Account licence-card adapter | C | |
| `PJ9/DAz` | FirebaseUI sign-in and re-auth helpers | C | |
| `rN0/C16699j`, `HPn/C1301Ml` | gzip interceptor, request signer | C | |
| `p422qE/*`, `KPz/C1796j` | Oracle client | C | |
| `Dm5/InterfaceC0618n` | ForceUpdater | C | |
| `v5Z/C17507j` | Templates API | C | |
| `Jfs/C1597n`, `Jfs/CN3` | Get/set creator ranking | C | |
| `cg/EnumC7361n` | Campaign ids | C | |
| `p366jg/*` | Pico analytics sink | C | |
| Other doc-23 rows | `GjB`, `PMG`, `Yd3`, `p468wV`, `p187U2`, `p441sP`, `p000/VersioningFile`, `p176Sa` (Volley), `p435rO`, `p466wQ/C17603QJ`, `mCM`, `p467wR`, `Cs3`, `jXF`, `rWZ`, `Zo7` (legal), `p057Fl`, `k9D` | C/I | Details in doc 23 |

## Additions from docs 20–21 (export, share)

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `UO6/C3238qf` | ExportListFragment (export settings sheet) | C | Body mostly PairIP |
| `UO6/C3218Md`, `C3243vd`, `C3244w6` | ExportModeAdapter, ExportModeItem, ExportInfo (persisted per-mode settings) | C | |
| `UO6/C3234j`, `AbstractC3236n` | BitrateTable, BitrateCalculator | C | |
| `UO6/AbstractC3232iF` | FrameRateReducer | C | |
| `UO6/AbstractC3235m` | FileSizeEstimator | C | |
| `UO6/AbstractC3219Ml`, `iwV` | ExportInfo parse, resolution options | C | |
| `UO6/AbstractC3220P` | Share info dialog | C | |
| `kPg/EnumC15340aC` | ExportResolution enum (2160…180) | C | |
| `p358j/C15138Pl` | SupportedExportResolutions | C | |
| `p160Qk/AbstractC2763j` | ExportFlow (checks, cache, run, analytics) | C | |
| `p160Qk/AbstractC2767r` | ExportLauncher and cache cleaner | C | |
| `p160Qk/C2765o`, `fuX`, `DialogC2751C`, `EnumC2769u` | ExportResult, ExportFlowResult, progress dialog, watermark placement | C | |
| `p160Qk/SPz`, `DAz`, `C2758Z` | External export context, image-sequence ZIP context, single-image context | C | |
| `p119Lv/Wre`, `CN3`, `AbstractC2089n` | SceneExporter impl, export composition instruction, Fellini export pipeline | C | Inner MP4 coroutine is PairIP |
| `k9w/C15302n`, `AbstractC15301j`, `AbstractC15300Ml`, `I28`, `InterfaceC15303w6` | FMExportSettings, Fellini video exporter, codec param mapper, progress, settings adjuster | C | |
| `H64/C1246j` | Default export settings adjuster | C | |
| `p190UP/AbstractC3253w6`, `AbstractC3251j` | Video/audio support-checker factories | C | |
| `bEC/C7146n`, `bEC/C7145j` | Video/Audio params support checkers | C | |
| `p402oC/Wre`, `C16149n`, `I28`, `EnumC16148j`, `CN3`, `AbstractC16150w6` | VideoParams, AudioParams, video/audio MIME, MediaFormat mappers | C | |
| `aUP/C3894Xo`, `C3904j`, `Wre` | Video/audio encoder providers, candidate score | C | |
| `aUP/fuX` | MediaExporter (encoders plus muxer) | C | |
| `aUP/CN3`, `I28`, `C3906o`, `Dsr`, `C3892Ml`, `AbstractC3908w6` | Encoder runner with fallback, codec failure, muxer track coordinator, muxer factory, codec callback, audio capability helpers | C | |
| `Sr2/AbstractC3061w6` | Image-path frame driver | I | |
| `Y48/AbstractC3635eO` | ExportPreviewLauncher | C | |
| `rWZ/C16716n` | ExportSnapshot | C | |
| `xAo/rv6` | Crisper hook `on_export_completed` | C | |
| `QmE/C2772C`, `Dsr`, `C2787aC`, `fuX` | Export started/completed/failed/cancelled events | C | |
| `share/AbstractC8322j`, `share/AbstractC8323n` | ShareHelper, ShareResult | C | |
| `Ken/EnumC1869n` | ShareEventLogType | C | |
| `gIX/afx`, `nKK`, `rv6` | TemplateExportFlow, QR/link image composer, QR style | C | |
| `gIX/C14529M`, `C14524C`, `C14535Z` | Package share result adapter, upload result, save item | C | |
| `gIX/Dsr` | ProjectPackageShareLauncher (login gate) | C | Upgrades earlier I row |
| `p017C6/RzR` | CodecTest encoder (benchmark only) | C | |

## Additions from the verification pass

| Obfuscated path | Role | Conf. | Notes |
|---|---|---|---|
| `p210WS/C3436w6` | QR multi-format writer (QR_CODE only) | C | Used by `gIX/nKK` |
| `p218X5/C3523j` | QRCodeWriter | C | |
| `ILm/j` | MediaCodec input helpers (queue PCM with PTS; queue EOS) | C | `smali_classes9/ILm/j.smali` |
| `template/importpreview/p291ui/AbstractC8337aC` | Template-import media replacement helpers (find by URI, re-trim, crop mode, replace via MediaOrientationUpdaterKt) | C | |
| `template/importpreview/p291ui/C8338j` | Replacement target record (parent path ids, element id) | C | |
| `p493zd/AbstractC18209w6` | Media/scene helpers (media type from MIME, durations) | C | Partial role |
| `f6d/I28`, `f6d/C14381Ml`, `f6d/InterfaceC14382j` | GifDecoder, GifHeaderParser, decoder interface (Glide ports) | C | Refines the `f6d/*` row |
| `b1P/C7121n`, `b1P/I28`, `b1P/Wre`, `b1P/EnumC7122w6`, `b1P/EnumC7120j` | Snap candidate, snap-guide helper, guide type, axis, edge | C | Refines the `b1P/*` row |
| `p482yc/LIz` | Screen-delta-to-scene mapper (camera, parent, element rotation) | C | |
| `f0P/C14233oC.GRh` / `.m72642ex` / `.tdZ` | MoveTransform snap candidates XY / Z / snapHandler | C | |
| `widget/LEl` | Vibrator helper (snap haptic) | C | |
| `H9N/CN3`, `H9N/AbstractC1255w6`, `H9N/C1253j` | AlightTheme (Material2), AlightTheme3 (Material3), theme accessors | C | |
| `p246aD/C3846j`, `p246aD/AbstractC3847n` | AlightColors and its default instance | C | |
| `p058Fo/C1015j`, `AbstractC1016n`, `AbstractC1017w6`, `AbstractC1014Ml` | AlightTypography (45 styles), values, font families, Material2 typography | C | |
| `Dj7/CN3`, `Dj7/Dsr`, `Dj7/fuX`, `Dj7/o7q`, `Dj7/crp`, `Dj7/xZD`, `Dj7/FKk` | ButtonStyle, ButtonColorSchema, style resolvers (PairIP), tab state, popup arrow, shadow, tab option | C | |
| `zRY/*`, `p447tN/*` | Premade content screen, ViewModel, state and composables; premade content model | C | |
| `p397nN/*`, `p007Ax/*`, `SNU/*`, `p123MO/*`, `p045F/*` | Creator program, ranking, reward list, redeem and edit-profile screens | C | |
| `jEU/C15180n`, `jEU/Dsr` | Privacy banner and privacy settings fragments | C | |
| `FXi/fuX`, `FXi/l3D`, `SFf/AbstractC2884o` | BS Legal privacy banner base, style; privacy settings base | C/I | |
| `p057Fl/*` | PP/TOS fragment, ViewModel, state, composables | C | |
| `pFG/*`, `iyp/*` | Secret-menu experiments screen; timed-discount testing screen | C | |
| `p112LD/C1968w6`, `p213Wc/AbstractC3453j` | App and Oracle secret-menu items | C | |
| `p071Gu/*` | Tutorial adapters and holders | C/I | |
| `p165R5/*` | Paywall view-model state, view state, mapper, effects | C | |
| `p022D/*`, `mb8/*`, `pTd/*`, `pBD/*`, `Zd1/*`, `p344g8/*`, `p400o/*`, `p333eo/*`, `p465wJ/*` | Paywall composables | C | |
| `nYs/InterfaceC16090Ml`, `nYs/I28`, `nYs/AbstractC16093w6` | AlightSettings provider and helpers | C | |
| `p188UB/*`, `p450u/*` | Project/template list sheet content; picker rows and fields | C | |
| `six/Dsr`, `KA9/AbstractC1660Md`, `KA9/AbstractC1682o` | SceneType → ProjectType, type buttons row, project item list | C | |
| `Vil/FKk`, `Vil/AbstractC3333C`, `Vil/Dsr`, `yvM/C18033aC`, `p326e/C13675j` | Preset rename, delete, bottom sheet, preview state, preset data | C | |
| `D5a/C0443j`, `p388m/*`, `audiobrowser/C7664w6` | Audio list adapter, audio browser DI and categories | C | |
