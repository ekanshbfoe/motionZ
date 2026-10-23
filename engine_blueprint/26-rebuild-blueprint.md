# 26. Rebuild blueprint

This is the planning document for a **from-scratch rebuild** of a motion-graphics and video editor with the capabilities of Alight Motion 6.6.6 (as shipped inside the "Ultra Motion" mod). It turns the 24 audit documents and the roadblock log into a buildable plan:

1. an executive summary of the original architecture;
2. a subsystem inventory for the rebuild (responsibilities, interface sketches, data contracts, key algorithms, candidate technology options, complexity, risks);
3. the compatibility decision for the Alight Motion (AM) project and effect formats;
4. what to drop;
5. bugs and quirks of the original that should **not** be reproduced;
6. every open unknown from [99](99-roadblocks.md), with a recommended resolution;
7. a phased roadmap;
8. a testing and validation strategy.

The rebuild is **original code**. No Alight Motion code, shader, script, effect definition, asset, string table, thumbnail or database is reused. The audit docs are used only as a functional description of *what* the product does.

> **Status of technology choices: undecided.** The project owner will choose the frontend and backend technology stack. Every library, framework, language or engine named in this document (for example in the "Technology options" paragraphs, the module layout in §2.0 and the roadmap in §7) is a **candidate option** with its trade-offs, **not a decision**. The architecture-level content (responsibilities, data contracts, algorithms, quirks, unknowns) holds regardless of stack.

## Scope & sources

| Item | Detail |
|---|---|
| Inputs | Docs [01](01-overview.md) to [24](24-protection-and-mod.md) and [99-roadblocks](99-roadblocks.md). No new decompiled code was read for this document. |
| Citation style | `[NN §x](NN-file.md)` points at the audit section that holds the evidence. Those sections carry the underlying `jadx/sources/…:line` and `apktool/…` citations. |
| Confidence | Statements about the **original app** carry the tag of the cited doc: **Confirmed**, **Inferred** or **Unknown**. Statements about the **rebuild** are design suggestions and are tagged **Rec**. A **Rec** that names a specific technology is a candidate option only (see the status note above). |
| Obfuscated names | Written `RoleName (obf/Path)` as in [00-glossary](00-glossary.md). This doc introduces no new obfuscated names. |
| Legal caveat | §3 discusses intellectual-property trade-offs as engineering risk. It is not legal advice. Get counsel to review §3 before committing to any compatibility feature. |

---

## 1. Executive summary of the original architecture

### 1.1 What the app is, in one paragraph

Alight Motion is a single-process Kotlin Android app (min SDK 24, target 36) that edits a **layered, keyframed composition** and renders it with a custom **OpenGL ES 2 compositor** ([01 §2](01-overview.md)). The document is an **immutable tree** of `Scene` → `SceneElement` records. Each record is a wide union of fields whose meaning depends on one of 7 element types (Shape, Drawing, nested Scene, Text, Audio, Camera, NullObject) ([05 §4](05-scene-model.md)). Animatable values are `Keyable<T>` tracks with keyframes at normalised local time 0..1, 9 easing families and 7 procedural animators ([06 §3–5](06-keyframes-easing-animators.md)). Projects are XML files (`ffver` 106/107/108) saved atomically under `files/projects/` ([07](07-project-xml-format.md), [08 §2](08-storage-packages-backup.md)). Visual effects are **data**: 811 XML files, each declaring user parameters plus GLSL ES 1.00 shader groups, passes, buffers, iterations and optional JavaScript ([09](09-effects-xml-format.md)). The renderer composites premultiplied RGBA8 offscreen layers, runs effect chains, rasterises vector paths through a patched NanoVG, and recurses into nested scenes ([16](16-rendering-pipeline.md), [17](17-native-nanovg.md)). Media is decoded with MediaCodec into SurfaceTextures through Bending Spoons' "Fellini" framework; the **audio output is the master clock** for preview ([12 §7](12-timeline-and-playback.md), [19](19-media-decode-and-audio.md)). Export renders the same frames into a Surface-input MediaCodec encoder and a MediaMuxer, or into a native GIF encoder ([20](20-export-pipeline.md), [18 §2](18-native-other-libs.md)). Around this engine sit Firebase, a large Bending Spoons SDK stack for settings, analytics, billing, paywalls and ads, PairIP protection, and the third-party "Ultra Motion" mod ([03](03-startup-and-di.md), [22](22-account-iap-monetization.md), [23](23-backend-network-analytics.md), [24](24-protection-and-mod.md)). **Confirmed**

### 1.2 Architecture diagram

```mermaid
flowchart TB
  subgraph DROP["Protection and mod (drop entirely)"]
    PAI["PairIP: libpairipcore 63.9 MB,<br/>4,581 native stubs"]
    MOD["Ultra Motion mod: signature spoof,<br/>s.* string/number hooks, 4 providers,<br/>510 encrypted effects, acUltra uniforms"]
  end
  subgraph SHELL["App shell"]
    APP["AlightMotionApplication + Hilt<br/>13 blocking phase-1 initializers,<br/>5 phase-2 'AppSetup' initializers"]
    HOME["MainActivity + Compose home:<br/>projects, templates, feed, create"]
    EDIT["EditActivity (619 stubs):<br/>layout, gestures, action dispatch"]
    PANELS["f0P property panels,<br/>widget/* custom views"]
  end
  subgraph CORE["Document and editor core (readable)"]
    HOLDER["SceneHolder: rootScene + nested path,<br/>selection, editMode"]
    UNDO["UndoManager: whole-Scene snapshots,<br/>batches, deflated XML on disk"]
    MODEL["Scene → SceneElement x7 types<br/>Keyable + Easing + Animators"]
    REG["Registries: effects XML, 20 live shapes (JS),<br/>fonts, device caps CSV"]
  end
  subgraph ENGINE["Engine (readable)"]
    PLAYER["ScenePlayer → Fellini previewer<br/>Choreographer tick, audio-master clock"]
    RENDER["renderWithGpu → C3473P layer compositor<br/>GLES2, premultiplied RGBA8, stencil clips"]
    NVG["libalight-nanovg<br/>(stencil nibble patch)"]
    V8["Javet V8: effect animate(),<br/>live-shape getPath/getHandles"]
    DEC["Probe + MediaCodec decode<br/>→ SurfaceTexture → RGB texture"]
    AUD["Audio: decode → gain → mix<br/>→ AudioTrack 48 kHz stereo"]
    EXP["Export: Surface MediaCodec + MediaMuxer;<br/>GIF giflib4 + median cut; PNG/JPEG ZIP"]
  end
  subgraph DATA["Local data"]
    FILES[("files/projects/UUID.xml<br/>xmltmp → xml, xmlbak")]
    PKG[(".amproj zip + manifest.txt")]
    PREF[("Persist prefs, Room unlock_feature,<br/>caches: pcache, thumbs, export")]
  end
  subgraph SVC["Services"]
    FB["Firebase: Auth, Firestore, Storage,<br/>Functions, Remote Config, Crashlytics"]
    BS["Bending Spoons SDKs: Oracle, Pico,<br/>Monopoly billing, Crisper mnt.js, Injet, AdOrable"]
  end
  PAI -. "replaces method bodies" .-> SHELL
  MOD -. "hooks" .-> ENGINE
  APP --> HOME --> EDIT
  EDIT --> HOLDER
  PANELS --> HOLDER
  HOLDER --> UNDO
  HOLDER --> MODEL
  MODEL --> REG
  HOLDER --> PLAYER --> RENDER
  PLAYER --> DEC
  PLAYER --> AUD
  RENDER --> NVG
  RENDER --> V8
  REG --> V8
  EXP --> RENDER
  EXP --> DEC
  EXP --> AUD
  HOLDER --> FILES
  FILES --> PKG
  HOME --> FILES
  PKG --> FB
  APP --> BS
  APP --> FB
  HOME --> PREF
```

### 1.3 Key facts the rebuild inherits as requirements

| Fact about the original | Evidence | Conf. | Rebuild consequence (**Rec**) |
|---|---|---|---|
| Timeline time is integer milliseconds; frame rate is stored as fps × 100 ("fphs") with integer conversions `t·fphs/100000` and `n·100000/fphs` | [06 §2](06-keyframes-easing-animators.md) | Confirmed | Keep integer ms plus a rational frame rate; centralise all conversions in one tested module |
| Keyframe time is the fraction of the layer's lifespan (0..1), and easing belongs to the destination keyframe | [06 §3](06-keyframes-easing-animators.md) | Confirmed | Same semantics: trims must not move keyframes relative to the clip |
| The document is immutable; undo is whole-document snapshots | [05 §1](05-scene-model.md), [11 §4](11-editor-architecture.md) | Confirmed | Persistent data structures plus snapshot undo with a memory budget |
| Groups and precomps are elements holding a full child scene; render is recursive | [05 §1](05-scene-model.md), [14 §6](14-element-types-deep-dive.md) | Confirmed | Same composition tree; recursion through one render entry |
| Effects are declarative data (params, programs, passes, buffers, iterations) bound to GLSL | [09 §3–6](09-effects-xml-format.md) | Confirmed | Keep the *concept*; design an original format and an original effect library (§3) |
| Premultiplied 8-bit compositing; 29 blend modes, 4 by fixed-function GL and 24 by backdrop-reading shaders | [05 §6.3](05-scene-model.md), [16 §5.3](16-rendering-pipeline.md) | Confirmed | Same model; consider RGBA16F as an opt-in quality improvement |
| Preview uses audio as the master clock and drops video frames when slow | [12 §7.3](12-timeline-and-playback.md) | Confirmed / Inferred anchoring | Same design, with real `AudioTimestamp` anchoring |
| Export is frame-accurate: PTS `start + i/fps` mapped to frames with the preview's own mapping | [20 §5.3](20-export-pipeline.md) | Confirmed | Same frame clock, shared by preview and export |
| About 45 % of roadblocks are PairIP stubs, mostly in UI wiring; engine, model, serialisation and rendering are readable | [24 §2.3.4](24-protection-and-mod.md), [24 §5](24-protection-and-mod.md) | Confirmed | UI is redesigned anyway; the engine spec is solid |

---

## 2. Subsystem inventory for the rebuild

### 2.0 Module layout and overview

**Rec.** A Gradle multi-module project. Pure-Kotlin modules (no Android dependency) hold everything that can be unit-tested on the JVM, which keeps the hardest maths (time, easing, retiming, layout of keyframes, serialisation) fast to test and portable to Kotlin Multiplatform later.

| Module | Kind | Holds subsystems | Source docs (what the module re-specifies) |
|---|---|---|---|
| `:core:time` | pure Kotlin | Time/frame maths, rational fps, speed-curve integration | [06 §2](06-keyframes-easing-animators.md), [06 §8](06-keyframes-easing-animators.md); §2.3 |
| `:core:model` | pure Kotlin | Document model, animatable tracks, easing, modifiers, capability table | [05 §1–§6](05-scene-model.md), [06 §3–§5](06-keyframes-easing-animators.md), [05 §4.2](05-scene-model.md); §2.3 |
| `:core:format` | pure Kotlin | Native document codec, migrations, package manifest; optional `:core:format-amimport` | [07](07-project-xml-format.md), [08 §5](08-storage-packages-backup.md); §2.5, §3.5 |
| `:core:effects` | pure Kotlin | Effect definitions, parameter schema, parameter evaluation | [09 §3–§6](09-effects-xml-format.md), [09 §4.3](09-effects-xml-format.md); §2.6 |
| `:engine:gpu` | Android + NDK | GLES3 backend, texture pool, program cache, shader runtime | [16 §2](16-rendering-pipeline.md), [16 §8](16-rendering-pipeline.md), [09 §5](09-effects-xml-format.md), [10 §1](10-other-assets.md); §2.7 |
| `:engine:vector` | NDK | Vector rasteriser (NanoVG-class) | [17](17-native-nanovg.md), [16 §6](16-rendering-pipeline.md); §2.9 |
| `:engine:text` | Android | Text layout, glyph outlines, fonts | [14 §2](14-element-types-deep-dive.md), [10 §3](10-other-assets.md); §2.10 |
| `:engine:render` | Android | Frame renderer and layer compositor | [16 §3–§5](16-rendering-pipeline.md), [14](14-element-types-deep-dive.md); §2.8 |
| `:engine:script` | NDK | JS host (QuickJS) and script adapters | [15 §4–§8](15-scripting-v8.md); §2.11 |
| `:engine:media` | Android | Probe, decoder pool, thumbnails, image/GIF input | [19 §2–§5](19-media-decode-and-audio.md); §2.12 |
| `:engine:audio` | Android + NDK | Audio graph, resampler, time-stretch, output (Oboe) | [19 §6](19-media-decode-and-audio.md), [10 §5](10-other-assets.md); §2.13 |
| `:engine:player` | Android | Preview player and clock | [12 §7–§8](12-timeline-and-playback.md); §2.14 |
| `:engine:export` | Android | Encoders, muxer, GIF and image writers | [20 §3–§5](20-export-pipeline.md), [18 §2](18-native-other-libs.md); §2.17, §2.18 |
| `:feature:editor`, `:feature:timeline`, `:feature:panels`, `:feature:home`, `:feature:export`, `:feature:share`, `:feature:account`; optional `:feature:templates` | Android + Compose | UI features | [11](11-editor-architecture.md), [12 §2–§6](12-timeline-and-playback.md), [13](13-property-panels-and-tools.md), [04 §2–§7](04-onboarding-home-projects.md), [20 §2, §7](20-export-pipeline.md), [21 §2–§6](21-share-and-links.md), [22 §4, §6](22-account-iap-monetization.md); §2.15, §2.16, §2.19, §2.21, §2.25, §2.26 |
| `:data:projects`, `:data:settings`, `:data:cloud`, `:data:billing`, `:data:analytics` | Android | Repositories and service facades | [08 §2–§4, §8](08-storage-packages-backup.md), [22 §2–§3](22-account-iap-monetization.md), [23 §6–§7](23-backend-network-analytics.md); §2.2, §2.20–§2.23 |
| `:app` | Android | Application, DI graph, navigation | [03 §3–§7](03-startup-and-di.md), [02 §2, §5](02-manifest-and-components.md), [04 §1](04-onboarding-home-projects.md); §2.1 |

| # | Subsystem | Original components | Complexity | Phase (§7) |
|---|---|---|:-:|:-:|
| 2.1 | App shell and DI | `AlightMotionApplication`, Hilt `IvA/*`, initializers `td9/*` | M | M0 |
| 2.2 | Project storage | `ProjectDocument (p113LM/Wre)`, `ProjectListRefresher (project/AbstractC7992j)`, `FileUtils (HI0/afx)` | M | M2 |
| 2.3 | Document model | `scene/*` | L | M0–M7 |
| 2.4 | Editor core (state, selection, undo) | `SceneHolderImpl`, `UndoManager (LdY/*)` | L | M2–M4 |
| 2.5 | Project format (XML) | `SceneSerializerKt`, `SceneUpgraderKt`, `*Kt.serialize` | L | M2 (native), M10 (AM import) |
| 2.6 | Effect system | `VisualEffectKt`, `VisualEffectParserKt`, `userparam/*` | L | M6 |
| 2.7 | Shader runtime | `EffectShaderProgram (p484z/C18072Y5)`, `p484z/AbstractC18069V` | M | M6 |
| 2.8 | Compositor and renderer | `SceneRenderingKt`, `SceneElementRenderingKt`, `GLLayerCanvas (WzY/C3473P)`, `GLResources (p087IB/C1390z)` | XL | M1–M7 |
| 2.9 | Vector graphics | `libalight-nanovg`, `WzY/C3476QJ`, `WzY/C3501z` | L | M5 |
| 2.10 | Text engine | `TextElementTypeImpl`, `TextElementKt`, `FontManager (fonts/CN3)` | L | M5 |
| 2.11 | Scripting | `ScriptExecutorKt`, `JSWrapper (p085I/Dsr)`, `LiveShapeScriptKt` | M | M8 |
| 2.12 | Media decode | `MediaProbe (p449tu/AbstractC17290r)`, Fellini `Ouh/`, `VoG/`, `Fw3/`, thumbnails `p249aO/` | XL | M1–M3 |
| 2.13 | Audio engine | Fellini audio `NtE/`, `p322dC/`, `YHx/`, `Bn1/`; waveforms `p029Di/` | L | M3 |
| 2.14 | Playback clock and preview player | `ScenePlayer (p177Si/fuX)`, `Bn1/Dsr`, `Bn1/C0237w6` | M | M2–M3 |
| 2.15 | Timeline UI | `TimelineLayoutManager`, `p482yc/*`, `widget/KeyframeView` … | L | M4 |
| 2.16 | Property panels and tools | `f0P/*`, `widget/*`, browsers | XL | M4–M6 |
| 2.17 | Export and encode | `p160Qk/*`, `p119Lv/*`, `aUP/*`, `UO6/*` | L | M1, M9 |
| 2.18 | GIF | `GifExportContext (Qk/g9s)`, `libalight-giflib` | S | M9 |
| 2.19 | Share and import | `ShareHelper (share/AbstractC8322j)`, `.amproj` `p113LM/iwV`/`qYU`, `ImportActivity` | M | M10 |
| 2.20 | Cloud backup | `backup/domain/usecases/internal/*` | M | M10 |
| 2.21 | Account and billing (rebuild's own) | `IAPManager (account/C7428n)`, Monopoly, Crisper | L | M10 |
| 2.22 | Analytics | `QmE/*`, composite EventLogger | S | M10 |
| 2.23 | Settings | `Persist (persist/C7987j)`, `preferences.xml` | S | M2 |
| 2.24 | Device capabilities | `CapabilityChecker (p358j/C15137Ml)`, `p017C6/*` | M | M11 |
| 2.25 | Home, onboarding, project browser and create project | `MainActivity`, `HomeFragment (D3C/C0398Ml)`, `HomeViewModel (D3C/C0401QJ)`, `OnboardingActivity`, `MainTabProjectListFragment (p120M/Sis)`, `CreateProjectFragment (p103KC/C1726Q)` | M | M4 (list, create), M10 (onboarding polish) |
| 2.26 | Templates gallery and content feed (optional; owner decision) | `TemplatesFragment (f52/I28)`, `PublicTemplatesRepository (v5Z/C17507j)`, `TemplateExportFlow (gIX/afx)`, `MainTabHomeFeedFragment (p120M/C2184qf)`, tutorials `p120M/xTb` | M–L (with backend) | after M10, if kept |

Complexity scale (**Rec**): **S** ≤ 2 engineer-weeks, **M** 2–6, **L** 6–12, **XL** > 12. These are first-pass estimates for one experienced engineer, excluding content production (the effect library is a separate content workstream, §2.6).

---

### 2.1 App shell and DI

**Responsibilities.** Process start, dependency graph, two-phase initialisation, single-activity navigation, deep-link and file-intent routing, permissions, lifecycle-aware resource release.

**What the original does.** An `Application` chain (mod → Hilt base → app → PairIP) runs 13 phase-1 initializers **blocking on the main thread** through `runBlocking`, then 5 phase-2 "AppSetup" initializers behind a setup fragment that the UI can retry; only a `CRITICAL` error fails setup ([03 §3–6](03-startup-and-di.md)). Registries (effects, live shapes, fonts) load on background threads behind latches ([03 §4](03-startup-and-di.md) #6). Thirty activities, half Views and half Compose ([02 §2.1](02-manifest-and-components.md), [10 §7.5](10-other-assets.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
enum class InitSeverity { Info, Warning, Error, Critical }
interface AppInitializer {
    val id: String
    val phase: InitPhase            // Startup (non-blocking) or Setup (awaitable, retryable)
    val severity: InitSeverity
    suspend fun run(): Result<Unit>
}
sealed interface SetupState { data object Idle : SetupState; data object Running : SetupState
    data object Ready : SetupState; data class Failed(val cause: AppError, val retryable: Boolean) : SetupState }
interface StartupCoordinator {
    val setup: StateFlow<SetupState>
    fun launchStartup(scope: CoroutineScope)   // never blocks the main thread
    suspend fun runSetup(): SetupState
}
sealed interface AppRoute { data object Home : AppRoute; data class Editor(val projectId: ProjectId) : AppRoute
    data class Export(val projectId: ProjectId) : AppRoute; data class ImportFile(val uri: Uri) : AppRoute
    data class ImportLink(val uri: Uri) : AppRoute }
interface IntentRouter { fun route(intent: Intent): AppRoute? }   // content-sniffs files (zip vs xml)
```

**Contracts to honour.** Two-phase init with severity-based failure ([03 Rebuild notes](03-startup-and-di.md)); registries ready-gated with an awaitable signal; zip-path validation stays **on** (the original disables Android 14's guard, [03 §3](03-startup-and-di.md)); file imports are routed by **content sniffing**, not by MIME ([02 §5.2](02-manifest-and-components.md)).

**Key algorithms.** Initializer ordering and severity mapping ([03 §4, §6.1](03-startup-and-di.md)).

**Technology options (candidates; decision pending).** Kotlin 2.x, coroutines and Flow; **Jetpack Compose** for every screen in a **single activity** (the original's Views/Compose split is a migration artefact, [01 §2](01-overview.md)); **Hilt** (compile-time DI, Android-lifecycle scopes, same choice as the original) or Koin if build speed matters more than compile-time checks; Navigation Compose with typed routes; androidx Startup only for libraries that need it.

**Complexity.** M. **Risks.** Over-eager startup work blocking first frame; ContentProvider-based init by SDKs; deep-link domain verification (`autoVerify`) requires owning the domains, so no AM domains can be claimed ([02 §5.1](02-manifest-and-components.md), [21 §7.1](21-share-and-links.md)).

---

### 2.2 Project storage

**Responsibilities.** One document per project in app-private storage, crash-safe autosave, project index for the home screen, thumbnails, imported-media store, garbage collection, export cache.

**What the original does.** `files/projects/<UUID>.xml`; autosave debounced **400 ms** on a single-thread executor; write `.xmltmp`, `fsync`, read back and compare, rotate `.xml` → `.xmlbak`, rename `.xmltmp` → `.xml`; restore order `.xml` → `.xmlbak` → `.xmltmp` → `.xml.bak`; dirty test by object identity ([08 §2.1](08-storage-packages-backup.md), [11 §7.1](11-editor-architecture.md)). Project list is a cache (`pcache.json`) keyed by id + `lastModified`; unreadable projects show as "ERROR" ([08 §3](08-storage-packages-backup.md), [04 §5.1](04-onboarding-home-projects.md)). Imported package media live in `files/media/<hash>.<ext>` and are GC'd at startup when unreferenced ([08 §5.5](08-storage-packages-backup.md)). Export cache `cache/export/<sha1>/` with `meta.json` and a 5–14-day lifetime ([08 §9](08-storage-packages-backup.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
@JvmInline value class ProjectId(val uuid: String)
data class ProjectSummary(val id: ProjectId, val title: String, val kind: DocumentKind, val size: IntSize,
    val durationMs: Int, val frameRate: FrameRate, val modifiedAt: Instant, val bytes: Long, val formatVersion: Int,
    val provenance: Provenance?, val health: Health)        // Health.Ok | Health.Unreadable(reason)
interface ProjectRepository {
    fun index(): Flow<List<ProjectSummary>>                 // backed by Room, rebuilt from files on demand
    suspend fun open(id: ProjectId): OpenedProject           // applies the fallback chain, reports which file won
    suspend fun create(spec: NewProjectSpec): ProjectId
    suspend fun duplicate(id: ProjectId): ProjectId
    suspend fun rename(id: ProjectId, title: String)
    suspend fun delete(id: ProjectId)                       // all sibling files, thumbs, per-project grants
}
interface DocumentWriter { suspend fun commit(id: ProjectId, doc: Document, revision: Long): CommitResult }
class AutosaveController(private val writer: DocumentWriter, val debounce: Duration = 400.milliseconds)
interface LocalMediaStore { suspend fun put(stream: InputStream, ext: String): LocalMediaRef  // content-addressed
    suspend fun collectGarbage(referenced: Set<LocalMediaRef>) }
```

**Contracts to honour.** Atomic save (tmp + fsync + verify + rotate + rename); the fallback chain; delete removes every sibling file; media GC must not race an open editor or an import ([08 Rebuild notes](08-storage-packages-backup.md)). If the AM importer (§3) is built, it reads files only and never writes into AM's storage.

**Key algorithms.** Save algorithm and restore order ([08 §2.1](08-storage-packages-backup.md)); index invalidation by mtime ([08 §3.3](08-storage-packages-backup.md)); export-cache key `SHA1(sceneHash + params + watermarkPlacement)` ([20 §4.5](20-export-pipeline.md)).

**Technology options (candidates; decision pending).** Plain files for documents (source of truth) using `AtomicFile`-style replace plus an explicit `.bak`; **Room** for the project index and per-project feature grants (queryable, migratable) instead of a JSON cache; `kotlinx.serialization` for metadata; a content-hash media store (SHA-256). Use a monotonically increasing document `revision` as the dirty token instead of object identity, so the writer is independent of in-memory identity.

**Complexity.** M. **Risks.** Data loss on low-storage devices (check free space before writing; keep the previous file until the new one is verified); storage-access-framework URIs that lose permission (take persistable permissions, record health per media ref).

---

### 2.3 Document model

**Responsibilities.** Compositions, layers, animatable values, easing, procedural modifiers, element capabilities, time mapping (trim, loop, speed ramps), nested-scene retiming, layer parenting, camera projection, geometry queries (bounds, hit testing).

**What the original does.** `Scene` (20 fields) and `SceneElement` (39 fields) data classes with two default sets (constructor vs XML-load); 7 element types with an 18-flag capability matrix; transform matrix chain `T(loc)·T(pivot)·R·S·K·T(−pivot)·R(orientation)·S(size)`; camera as per-layer `zoom/dz` scale; parenting composes location, scale and rotation only ([05 §2, §4.2, §5, §6.1, §6.7, §7](05-scene-model.md)). `Keyable` evaluation, 9 easings with exact formulas, 7 animators, speed ramps keyed in source-time ns with speed linear in timeline time, nested retiming with 5 methods ([06 §3–9](06-keyframes-easing-animators.md)). **Confirmed**

**Interface sketch (Rec).** A sealed hierarchy instead of one wide record, with the capability table kept as data so serialisers and UI can ask "does this kind have X":

```kotlin
data class Composition(val id: CompId, val size: IntSize, val exportSize: IntSize, val frameRate: FrameRate,
    val background: Rgba, val layers: PersistentList<Layer>, val markers: PersistentMap<Int, Marker>,
    val retime: RetimeSpec, val precompose: Precompose, val kind: DocumentKind, val media: PersistentMap<MediaRef, MediaMeta>)
sealed interface Layer { val base: LayerBase }
data class LayerBase(val id: LayerId, val label: String, val span: TimeSpan, val transform: AnimTransform,
    val blend: BlendMode, val clipToBelow: Boolean, val hidden: Boolean, val parent: LayerId?,
    val effects: PersistentList<EffectInstance>, val tag: ColorTag)
data class ShapeLayer(override val base: LayerBase, val geometry: Geometry, val fill: Fill, val stroke: StrokeStyle?, val decorations: Decorations) : Layer
data class TextLayer(override val base: LayerBase, val text: TextSpec, val fill: Fill, val stroke: StrokeStyle?, val decorations: Decorations) : Layer
data class GroupLayer(override val base: LayerBase, val child: Composition, val link: ExternalLink?, val clip: MediaClip?, val params: Map<String, ParamValue>) : Layer
// DrawingLayer, AudioLayer, CameraLayer, NullLayer likewise
data class Track<T>(val static: T, val keys: PersistentList<Key<T>>, val modifiers: PersistentList<Modifier<T>>) // keys sorted by time
data class Key<T>(val t: Float, val value: T, val easing: Easing, val spatial: Spatial = Spatial.Linear)
sealed interface Easing { fun map(u: Float): Float }            // Linear, CubicBezier, Step, Bounce, Elastic, ElasticStep, Cyclic, Noise, Reversed
interface Interpolator<T> { fun lerp(a: T, b: T, u: Float): T }  // per value type; quaternion uses slerp
fun <T> Track<T>.valueAt(p: Float, env: ModifierEnv?, interp: Interpolator<T>): T
data class MediaClip(val sourceIn: Int, val sourceOut: Int, val loop: Boolean, val speed: SpeedCurve)
interface TimeMap { fun sourceAt(timelineOffsetNs: Long): Long; fun timelineAt(sourceOffsetNs: Long): Long } // monotone, invertible
```

**Contracts to honour (Rec, own design).** Keyframe time = fraction of the layer span; easing on the destination key; unclamped easing output (overshoot is a feature); straight-alpha sRGB colour lerp; frame-quantised key editing ([06 §3.4](06-keyframes-easing-animators.md)); constant-speed versus ramped speed semantics ([06 §8](06-keyframes-easing-animators.md)); retime methods STRETCH, FREEZE, LOOP, LOOP_STRETCH, BLANK, OFF ([06 §9](06-keyframes-easing-animators.md)). If AM import is built, the importer must also apply AM's **XML-load defaults** (white fill, STRETCH crop, inferred fill type) rather than constructor defaults ([05 §5](05-scene-model.md), [07 §4.2](07-project-xml-format.md)).

**Key algorithms (refs).** Keyframe lookup and evaluation ([06 §3.2–3.3](06-keyframes-easing-animators.md)); easing families ([06 §4.3](06-keyframes-easing-animators.md)) — these are standard curve families; implement from first principles and only match the documented shape and parameter meaning; speed-map integration ([06 §8.2–8.3](06-keyframes-easing-animators.md)); retiming ([06 §9](06-keyframes-easing-animators.md)); parenting and bend parenting ([05 §7](05-scene-model.md), [14 §12](14-element-types-deep-dive.md)); camera projection, fog and focus blur ([05 §6.7](05-scene-model.md)); trimming with keyframe remap ([14 §13](14-element-types-deep-dive.md)); bounds and hit testing ([14 §11](14-element-types-deep-dive.md)).

**Technology options (candidates; decision pending).** Pure Kotlin, `kotlinx.collections.immutable` for structural sharing, explicit `Lens` helpers (or a small optics library such as Arrow Optics) for deep updates, `Float`/`Double` value classes for vectors. Keep the module free of Android types (`Uri` → `MediaRef`) so it can run in JVM tests and later on iOS through KMP.

**Complexity.** L. **Risks.** Sealed types make AM import harder than a wide record (one adapter per type); hashing deep trees for caches (use per-node cached hashes or revision ids, not data-class deep `hashCode`); choosing one skew convention (the original is inconsistent, §5).

---

### 2.4 Editor core: state, selection, undo

**Responsibilities.** The single source of editor truth: document, nested-scene path, selection, edit mode, preview mode; edit dispatch; undo/redo with gesture batching; associated edits (clip-mask maintenance on reorder); duplicate naming; clipboard; add-layer defaults.

**What the original does.** `SceneHolderImpl` holds `rootScene` + `editingNestedSceneIds`, writes nested edits back into the root and dispatches one immutable snapshot to subscribers ([11 §3.2–3.3](11-editor-architecture.md)). Undo keeps unbounded `past/present/future` deques of whole scenes, coalesces by batch tokens and persists to deflated XML on `onSaveInstanceState` ([11 §4](11-editor-architecture.md)). Reordering adjusts neighbouring `clippingMask` flags ([11 §3.6](11-editor-architecture.md)). Duplicate labels: "X Copy", "X Copy 2", inserted above the original ([11 §3.2](11-editor-architecture.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class EditorState(val root: Composition, val path: List<LayerId>, val selection: Selection,
    val mode: EditMode, val preview: PreviewMode, val revision: Long)
sealed interface EditMode { data object Normal : EditMode; data object HiddenSelection : EditMode; data object Pivot : EditMode
    data object MotionPath : EditMode; data object OutlinePoints : EditMode; data class ShapeHandles(val dragging: Boolean) : EditMode
    data object TextEdit : EditMode; data object TextWrap : EditMode; data object GradientEnds : EditMode
    data class Eyedropper(val dragging: Boolean) : EditMode; data object EffectParam : EditMode; data object SpeedRamp : EditMode
    data object PickParent : EditMode; data object NoEffects : EditMode; data object Mixed : EditMode }
sealed interface EditorAction    // UpdateLayer, AddLayer, Remove, Duplicate, Reorder, EnterGroup, ExitGroup, Select, SetMode, …
interface EditorStore { val state: StateFlow<EditorState>; fun dispatch(action: EditorAction); fun beginBatch(label: String): BatchToken }
interface UndoHistory { val canUndo: StateFlow<Boolean>; val canRedo: StateFlow<Boolean>
    fun record(state: Composition, batch: BatchToken?); fun undo(): Composition?; fun redo(): Composition? }
```

**Contracts.** One undo step per gesture or tap; validate the nested path after undo/load (pop entries that no longer resolve); changing edit mode resets the eyedropper; "hidden selection" modes suppress overlays and allow cheap rendering ([11 Rebuild notes](11-editor-architecture.md)).

**Technology options (candidates; decision pending).** A Redux/MVI-style store in a ViewModel, `StateFlow` output, reducers as pure functions in `:core:model` (testable), snapshot undo with **structural sharing** and a byte budget (estimate size by layer count), spill to disk only on process death (Protobuf or the native format, compressed).

**Complexity.** L. **Risks.** Memory growth from snapshots of large projects (budget plus eviction of oldest steps); reducer bugs that break clip-mask groups (property tests).

---

### 2.5 Project format

**Responsibilities.** Serialise and deserialise documents, versioning and migrations, strict error model, deterministic output for diffing and tests, optional legacy import.

**What the original does.** A namespaced XML pull-parse/serialise with default elision, fixed child order, `%f` floats, `#aarrggbb` colours, keyables as `<tag value>` or `<kf t v e s>`, easing strings, animator tags, restricted SVG path syntax, `ffver` 106/107/108 forward markers and a 100→106 upgrader chain ([07 §2–5](07-project-xml-format.md)). Errors leak several unchecked exception types ([07 §1.2](07-project-xml-format.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
interface DocumentCodec {
    val formatId: String                         // e.g. "motiondoc"
    val currentVersion: Int
    fun decode(bytes: ByteArray): DecodeResult
    fun encode(doc: Composition, options: EncodeOptions = EncodeOptions()): ByteArray   // canonical, deterministic
}
sealed interface DecodeResult {
    data class Ok(val doc: Composition, val warnings: List<FormatWarning>) : DecodeResult
    data class Failed(val error: FormatError) : DecodeResult          // one error type with position + cause
}
interface Migration { val from: Int; val to: Int; fun migrate(tree: RawTree): RawTree }   // operates on an untyped tree
interface LegacyImporter { fun canRead(head: ByteArray): Boolean; fun import(bytes: ByteArray, ctx: ImportContext): ImportReport }
```

**Contracts (Rec).** Own format: versioned root, unknown-field tolerance with warnings, migrations on an untyped tree, a strict maximum version, canonical ordering for stable diffs, IDs unique across nested compositions (repair on load and remap `parent`, [07 Rebuild notes](07-project-xml-format.md)). For the AM importer (optional, §3): all reading rules of [07 §2–5](07-project-xml-format.md), including the legacy decimal-comma vector tolerance, `local` easing prefix, 107/108 → 106 mapping and the upgrader steps.

**Technology options (candidates; decision pending).** Two reasonable choices: (a) **JSON with `kotlinx.serialization`** (fast, schema evolves through default values, easy diff tooling), or (b) a new XML dialect with a hand-written streaming writer. JSON is recommended for the native format because the original's XML conventions (default elision, `%f`, attribute vs child choice) are a large compatibility surface that the rebuild does not need. Use a pure-Kotlin XML pull parser (kxml2, MIT/BSD-licensed, which Android itself ships) only inside the optional AM importer.

**Complexity.** M for the native format; L for the AM importer (§3). **Risks.** Silent data loss on unknown fields (keep them in an `extras` bag or refuse to save over newer versions); float formatting and locale (always `Locale.ROOT`).

---

### 2.6 Effect system

**Responsibilities.** Effect definitions (metadata, parameters, programs, passes, iterations, scripts, presets), registry with ready signal, browser categories and tags, parameter evaluation over time (including accumulating parameters), compatibility affinity, premium flags, integrity of the bundle.

**What the original does.** 811 XML definitions loaded on a background thread into a registry; per-type parameter schema (`slider`, `spinner`, `switch`, `selector`, `color`, `point`, `xyz`, `orient`, `hue-disc`, `hue-ring`, `float`, `texture`, `section`, `tip`); parameter ids double as GLSL uniform names and project property keys; `enableTargets` visibility; `hz`/`rpm` spinners integrate over time; passes with named buffers; iterations × render groups expansion; derived tags; affinity scoring; presets from inline blocks or from preset projects ([09 §2–9](09-effects-xml-format.md)). 46 effects have no shader and are interpreted natively by id (repeat, timequant, text spacing/transform, drawing progress/taper/colour, parenting helpers) ([09 §11](09-effects-xml-format.md)). Premium membership is a hard-coded list of 81 ids ([09 §3.4](09-effects-xml-format.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class EffectDef(val id: EffectId, val version: Int, val name: LocalizedText, val category: EffectCategory,
    val tags: Set<EffectTag>, val params: List<ParamDef>, val programs: List<ProgramGroup>,
    val passes: List<PassDef>, val iterations: IterationSpec?, val script: ScriptRef?,
    val native: NativeBehavior?, val flags: EffectFlags /* deprecated, internal, experimental, overdraw */, val presets: List<PresetDef>)
sealed interface ParamDef { val id: ParamId; val label: LocalizedText; val enabledByDefault: Boolean
    data class Scalar(…, val range: ClosedFloatingPointRange<Float>, val unit: ScalarUnit, val control: ScalarControl, val accumulate: Accumulation?) : ParamDef
    data class Toggle(…, val enables: Set<ParamId>) : ParamDef
    data class Choice(…, val options: List<ChoiceOption>) : ParamDef        // each option may enable params
    data class Color(…, val alpha: Boolean) : ParamDef
    data class Point2(…, val space: PointSpace) : ParamDef ; data class Vector3(…) : ParamDef ; data class Rotation3(…) : ParamDef
    data class Texture(…, val source: TextureSource /* Input, Buffer(name), Backdrop, Bundled(path), UserMedia */, val downsample: Int) : ParamDef
    data class Section(…) : ParamDef ; data class Tip(…) : ParamDef }
interface EffectRegistry { suspend fun awaitReady(); fun get(id: EffectId): EffectDef?; fun browse(q: EffectQuery): List<EffectDef> }
fun evaluate(instance: EffectInstance, def: EffectDef, p: Float, durationSec: Double): EvaluatedParams
```

**Contracts (Rec).** Parameter ids are stable forever once shipped (they live in user projects); never trust "premium" or "raster" tags from the file, derive them ([09 §2](09-effects-xml-format.md)); deprecated effects stay renderable but hidden; a signed bundle manifest verified at load, failing closed at load time rather than via a delayed crash ([09 Rebuild notes](09-effects-xml-format.md)).

**Key algorithms (refs).** Visibility via enable targets ([09 §4.1](09-effects-xml-format.md)); accumulation for frequency and rotation-rate parameters ([09 §4.3](09-effects-xml-format.md)); iteration × group expansion ([09 §6.3–6.4](09-effects-xml-format.md)); preset timing modes ([09 §9.4](09-effects-xml-format.md)); affinity score ([09 §3.2](09-effects-xml-format.md)).

**Technology options (candidates; decision pending).** Definitions authored as **JSON or TOML plus separate `.glsl` files** in the repository, compiled at build time by a Gradle task into a binary bundle (validated schema, pre-checked shader compile, generated thumbnails, signature). Localised strings live in Android resources or a strings JSON per locale, keyed by effect id.

**Content workstream.** The original ships about 255 shader effects ([09 §13](09-effects-xml-format.md)). The rebuild must author its own library from scratch (blur family, colour correction, distortions, glows, keys, transitions, procedurals). Plan a v1 of about 40–60 effects that cover the most common needs, written from published image-processing algorithms (separable Gaussian, box/Kawase blur, Sobel edges, HSL/curves, chroma key, displacement, etc.). Complexity of the system: **L**; content: **XL** and ongoing.

**Risks.** Accidental derivation from AM shaders (enforce a clean-room rule: authors never open AM assets or the decompiled tree); parameter-design churn after projects exist (version effects; never repurpose a param id).

---

### 2.7 Shader runtime

**Responsibilities.** Assemble programs from effect sources plus a prelude of built-ins, compile and cache programs, bind built-in uniforms and parameter uniforms, manage texture units, report compile errors, provide coordinate helpers so effects work on cropped or offset render textures.

**What the original does.** A GLSL ES 1.00 vertex and fragment prelude declares about 25 built-ins (project, screen and preview sizes, layer centre/size/scale/pivot, velocities, time, pass, iteration, layer↔screen matrices) and a sampling helper that maps through a view-to-render-texture matrix; parameter uniforms are generated from the schema; up to 8 texture parameters, each as a struct of sampler + size; a compile retry inserts integer `min/max/abs/clamp` and `saturate` helpers ([09 §5](09-effects-xml-format.md), [09 §4.2](09-effects-xml-format.md)). Matrices use row-vector multiplication with transposed uploads ([09 §5.2](09-effects-xml-format.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class FrameBuiltins(val projectSize: Vec2, val targetSize: Vec2, val previewSize: Vec2, val layer: LayerFrameInfo,
    val timeSec: Float, val layerStartSec: Float, val layerEndSec: Float, val pass: Int, val iteration: Int /* -1 if none */,
    val layerToTarget: Mat4, val targetToLayer: Mat4, val viewToTexture: Mat4, val showGuides: Boolean)
interface ProgramCache { fun program(effect: EffectId, group: Int): GpuProgram }       // compile on a worker, link on GL thread
interface ShaderAssembler { fun assemble(def: EffectDef, group: ProgramGroup, dialect: GlslDialect): ShaderSources }
interface UniformBinder { fun bind(p: GpuProgram, b: FrameBuiltins, v: EvaluatedParams, tex: TextureBindings) }
```

**Contracts (Rec).** Built-ins in a **uniform block** (GLES 3.0 UBO) with original names chosen by the rebuild; a sampling helper that every effect must use; prelude always contains the integer and `saturate` helpers (no retry dance); column-vector convention (standard GLSL) throughout — do not inherit the row-vector convention unless loading legacy effects.

**Technology options (candidates; decision pending).** **OpenGL ES 3.0** with GLSL ES 3.00 as the authoring dialect. Reasons: universal on Android 7+ hardware still in use, direct EGL interop with `MediaCodec` input surfaces and `SurfaceTexture` (both needed for decode and export), UBOs, MRT, `RGBA16F` render targets and `glBlitFramebuffer`. Keep the backend behind an interface so a **Vulkan** backend can be added later (shaders cross-compiled with glslang/SPIRV-Cross at build time). Filament is a 3D PBR engine and does not fit a 2D layer compositor; Skia's public Android API does not allow custom multi-pass GPU effects with this control, so neither is recommended as the core.

**Complexity.** M. **Risks.** Driver bugs on low-end GPUs (Mali/Adreno/PowerVR matrix; pre-compile on a device farm); precision issues with `mediump` (default to `highp` where supported).

---

### 2.8 Compositor and renderer

**Responsibilities.** Turn a document at a frame into pixels for preview, export and thumbnails: render environment, layer ordering, offscreen layer decisions, effect chains, blend modes, clipping masks, mattes, nested compositions, overdraw margin, backdrop copies, editor overlays, caches and memory budgets, error recovery.

**What the original does.** One global re-entrant render lock; per-frame: GL reset, environment, overdraw margin from effects with `maxOverdraw`, clear (matte, background, checkerboard), optional backing store, descending-Z stable sort with a top MASK/EXCLUDE layer pinned last, clipping-mask children drawn inside their base, element loop with time culling, watermark overlay, separate full-resolution selection pass, eyedropper readback ([16 §3–4](16-rendering-pipeline.md)). Layer decision: offscreen layer when blend ≠ normal, next layer is a clip child, or (effects/decorations and opacity < 1) ([16 §4.5](16-rendering-pipeline.md), [14 §1](14-element-types-deep-dive.md)). Fixed-function blends for SCREEN, CLIPPING_MASK (source-atop), MASK (destination-in), EXCLUDE (destination-out), with background-repainting variants for opaque targets; other modes as backdrop-reading shaders ([16 §5.3](16-rendering-pipeline.md), [14 §10](14-element-types-deep-dive.md)). Effect chains ping-pong pooled textures; last effect composites directly ([16 §5.5](16-rendering-pipeline.md)). Borders and shadows become internal effects ([16 §5.6](16-rendering-pipeline.md)). Editor render cache splits layers below and above a single selection ([16 §4.3](16-rendering-pipeline.md)). RAM-scaled texture pool budgets ([16 §8.1](16-rendering-pipeline.md)). **Confirmed** (some loop details Inferred).

**Interface sketch (Rec).**

```kotlin
enum class RenderMode { Preview, PreviewPlaying, Export, Thumbnail }
data class FrameRequest(val comp: Composition, val frame: Long, val frameRate: FrameRate, val target: RenderTarget,
    val viewport: RectF, val mode: RenderMode, val quality: Quality /* downscale divisor */,
    val videoFrames: Map<TrackKey, GpuTexture>, val overlays: OverlaySpec?, val watermark: WatermarkSpec?,
    val templateParams: Map<String, ParamValue> = emptyMap())
interface FrameRenderer { fun render(req: FrameRequest): FrameStats }        // GL thread only
interface LayerCompositor {
    fun beginLayer(spec: LayerSpec)               // bounds, transform, prevTransform, effects, blend, opacity, decorations
    fun endLayer()
    fun withClip(path: VPath, block: () -> Unit)  // stencil or coverage-mask clip; non-nesting
    fun backdrop(): GpuTexture                    // copy of what is below, for backdrop-reading blends/effects
}
interface TexturePool { fun acquire(spec: TexSpec, tag: String): PooledTexture; val budgetBytes: Long }
```

**Contracts (Rec).** Premultiplied alpha everywhere; one frame contract shared by preview and export; previous-frame transform available per layer (velocity uniforms, motion blur); nested-composition recursion through the same entry; a per-effect fallback on shader failure (draw input unchanged and flag the layer) instead of failing the frame.

**Key algorithms (refs).** Layer decision ([16 §4.5](16-rendering-pipeline.md)); blend table ([16 §5.3](16-rendering-pipeline.md)); clip-mask grouping ([14 §10.1](14-element-types-deep-dive.md)); Z sort ([14 §10.4](14-element-types-deep-dive.md)); overdraw margin ([16 §4.2](16-rendering-pipeline.md) step 5); editor caches ([16 §4.3](16-rendering-pipeline.md)); nested-scene render target sizing and caching ([14 §6.1](14-element-types-deep-dive.md)); repeat effects instancing ([09 §11](09-effects-xml-format.md)); media fill crop modes ([14 §5](14-element-types-deep-dive.md)).

**Technology options (candidates; decision pending).** Own renderer in Kotlin on GLES3 with a small **render graph** per frame (nodes = layer passes, edges = textures) so caching and backdrop copies are explicit. Optional `RGBA16F` intermediates as a "high quality" export setting. Linear-light blending is a product decision; matching AM look requires gamma-space blending ([16 §9](16-rendering-pipeline.md)).

**Complexity.** XL. **Risks.** The hardest subsystem for performance; mobile tile-based GPUs punish frequent FBO switches (batch, reuse, avoid needless clears); correctness of mattes on opaque targets; memory spikes with deep nesting.

---

### 2.9 Vector graphics (NanoVG-equivalent)

**Responsibilities.** Anti-aliased fills and strokes of compound Bézier paths with nonzero winding and explicit hole/solid overrides; caps and joins; stroke end decorations; clip masks from paths; batching with on-demand flush.

**What the original does.** Upstream NanoVG (GLES2 backend, text removed) with a patch that limits winding to the low stencil nibble and marks covered pixels 0x20 in the high nibble so the compositor can clip quads to a path ([17 §4.3](17-native-nanovg.md)). Java emits path commands, auto winding from signed area, circles as 4 cubics with κ = 0.55191505, round rects unsupported ([16 §6](16-rendering-pipeline.md)). Brush strokes are not NanoVG: they are point-sprite dab chains ([14 §4.2](14-element-types-deep-dive.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
class VPath(val verbs: ByteArray, val points: FloatArray, val fillRule: FillRule)   // move, line, quad, cubic, close(solid|hole|auto)
data class Paint(val color: Rgba /* straight alpha in, premultiplied out */, val composite: Composite = Composite.SourceOver)
data class StrokeStyle(val width: Float, val cap: Cap, val join: Join, val miterLimit: Float = 10f)
interface VectorRasterizer {
    fun begin(target: RenderTarget, transform: Mat3)
    fun fill(path: VPath, paint: Paint)
    fun stroke(path: VPath, paint: Paint, style: StrokeStyle)
    fun writeClipMask(path: VPath): ClipMask       // stencil bits or an R8 coverage texture
    fun flush()
}
interface StrokeDecorations { fun endCap(kind: EndDecoration, at: PointTangent, size: Float): VPath }
```

**Technology options (candidates; decision pending).** Two viable routes. (1) **Upstream NanoVG** (zlib licence, which permits modification and redistribution) compiled with the GLES3 backend and the rebuild team's **own** implementation of the stencil-nibble clip behaviour described in [17 §4.3](17-native-nanovg.md); fastest path to parity. (2) A custom **stencil-then-cover** or analytic-coverage rasteriser in C++/Kotlin that outputs either colour or an R8 coverage mask; more work but removes the 16-overlap winding limit and gives a clean clip API. Recommend (1) for M5 and keep the interface so (2) can replace it. Avoid Android `Canvas` rasterisation into bitmaps for the render path (CPU cost and upload per frame).

**Complexity.** L. **Risks.** AA quality differences across GPUs; tessellation cost for very large paths (glyph-heavy text) — cache tessellations per (path, transform scale bucket).

---

### 2.10 Text engine

**Responsibilities.** Font catalogue and loading (bundled, downloadable, user-imported), layout with wrap width, alignment (including justify), letter and line spacing, glyph outlines for vector rendering, cached raster for plain fills, per-component splitting for text animators, template text substitution, fallback fonts.

**What the original does.** Android `StaticLayout` at **font size × 3**, greedy wrap at `wrapWidth`, `includePad`; JUSTIFY crashes; spacing from a `textspacing` effect; vector path via `Paint.getTextPath` flattened at tolerance 0.1, or a cached bitmap when no stroke, media fill, partial progress, large scale or animator is involved ([14 §2.1–2.2](14-element-types-deep-dive.md)). Text animator splits contours into letter/word/line groups by bounding-box heuristics and applies strength windows ([14 §2.4](14-element-types-deep-dive.md)). Font strings `googlefonts?name=…&weight=…[&italic=1]`, `imported?name=…`; Google Fonts via the GMS provider or direct URLs; typeface fetch blocks up to 15 s ([10 §3](10-other-assets.md), [14 §2.1](14-element-types-deep-dive.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class FontRef(val source: FontSource /* Bundled, GoogleFonts, UserImported, System */, val family: String, val weight: Int, val italic: Boolean)
data class TextSpec(val text: String, val font: FontRef, val size: Float, val align: TextAlign, val wrapWidth: Float,
    val letterSpacingEm: Float, val lineSpacing: Float)
interface FontProvider { fun catalog(): Flow<List<FontFamilyInfo>>; suspend fun load(ref: FontRef): LoadedFont? }
interface TextEngine {
    fun layout(spec: TextSpec, font: LoadedFont): TextLayout          // lines, glyph runs, bounds
    fun outline(layout: TextLayout): VPath
    fun raster(layout: TextLayout, maxTexture: Int): Bitmap
    fun groups(layout: TextLayout, granularity: Granularity /* glyph, letter, word, line */): List<GlyphGroup>
}
```

**Technology options (candidates; decision pending).** Start with the platform (`StaticLayout`/`Layout` for line breaking and bidi, `Paint.getTextPath` for outlines) because it handles shaping, fallback and complex scripts. Use **glyph-cluster data from the layout** for letter/word/line grouping instead of contour-overlap heuristics. Plan an optional **HarfBuzz + FreeType** path for cross-device determinism (golden tests, export identical on all phones). Never block the GL thread on font downloads: resolve fonts before rendering and render a placeholder state with a warning.

**Complexity.** L. **Risks.** Platform text differs by Android version (minikin changes) → golden test drift; complex-script correctness in per-letter animation (group by grapheme cluster).

---

### 2.11 Scripting

**Responsibilities.** Run per-frame property scripts attached to effects (`animate`-style), parametric shape scripts (path and handle generation), built-in native "script" behaviours (move along path, morph, grow/shake parts), with isolation, time budgets, caching and failure fallback.

**What the original does.** Javet/V8; one dedicated thread and isolate per effect id or shape id, never shut down; `animate(env, el, p, pprev)` may change transform, opacity, fill colour, text and enabled shader groups; script groups `BeforeRepeat` / `ShaderCoop` / `AfterRepeat`; a 5000-entry clear-all memo; timeouts only log, exceptions kill the JS thread and hang the caller ([15 §3–7](15-scripting-v8.md)). Live shapes return paths as `[x,y]` / `{p,in,out}` / `{closed}` nodes ([15 §8](15-scripting-v8.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
interface ScriptHost {
    fun load(owner: ScriptOwner, sources: List<ScriptSource>): ScriptModule   // compiled once, bytecode cached by hash
    suspend fun call(module: ScriptModule, fn: String, args: JsArgs, budget: Duration = 50.milliseconds): ScriptOutcome
    fun unload(owner: ScriptOwner)
}
sealed interface ScriptOutcome { data class Value(val v: JsValue) : ScriptOutcome; data object TimedOut : ScriptOutcome
    data class Threw(val message: String) : ScriptOutcome }
interface LayerScriptAdapter { fun apply(layer: EvaluatedLayer, params: EvaluatedParams, prev: EvaluatedParams, env: ScriptEnv): LayerOverrides }
interface ParametricShape { val id: ShapeId; val params: List<ParamDef>; fun path(values: EvaluatedParams): CompoundPath
    fun handles(values: EvaluatedParams): List<PositionedHandle> }   // native Kotlin implementations
```

**Technology options (candidates; decision pending).** **QuickJS** (MIT) through a small JNI binding (or an existing maintained Android binding) rather than V8/Javet: about 1 MB instead of 35 MB ([15 §10](15-scripting-v8.md)), fast context creation, an interrupt handler for **real** timeouts, and bytecode serialisation. Run scripts on one worker thread (or a small pool) with a context per owner and an LRU of contexts. Implement **parametric shapes natively in Kotlin** (circle, rect, round rect, polygon, star, arc, pie, arrow, line, callout, etc.); expose JS only for user/third-party effects. Memoise script results by `(layerRevision, effectRevision, frame, mode)` in a bounded LRU.

**Complexity.** M. **Risks.** Script purity cannot be enforced (document the contract, include the frame in the cache key); JS on the render path adds latency (budget per frame, render unscripted on timeout and badge the layer).

---

### 2.12 Media decode

**Responsibilities.** Probe media once and persist metadata; decode video for preview and export at arbitrary times with GOP-aware seeking and a decoder budget; deliver frames as GL textures; still images with EXIF orientation and subsampling; animated GIF/WebP input; timeline thumbnails; missing-media detection and relinking.

**What the original does.** Fellini probe first, MediaExtractor/MediaMetadataRetriever fallback, results cached in `MediaUriInfo` in the project ([19 §2](19-media-decode-and-audio.md)). Decoders are ExoPlayer 2 `MediaCodecVideoRenderer`s driven by hand on a dedicated thread, output to a detached `SurfaceTexture`, then copied OES → RGB texture per frame; budget 3 decoders and 256 MB; watchdogs (64 queued, 32 dropped, 2 s no output); seek rule: decode forward unless the target is beyond `max(lastOutput, lastSeek + 0.5 s)` and a later keyframe exists ([19 §3](19-media-decode-and-audio.md)). Thumbnails one per GOP, WebP q70 on disk, 32 MiB memory LRU ([19 §4](19-media-decode-and-audio.md)). Device capability limits the number of simultaneous video layers ([03 §8](03-startup-and-di.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class MediaMeta(val ref: MediaRef, val mime: String?, val durationMs: Long, val size: IntSize?, val rotation: Int,
    val frameRate: FrameRate?, val hasAudio: Boolean, val hasVideo: Boolean, val bytes: Long, val contentHash: String?)
interface MediaProber { suspend fun probe(ref: MediaRef): ProbeResult }        // Ok(meta) | Failed(kind)
interface VideoTrackReader { suspend fun frameAt(sourceTimeUs: Long, tolerance: FrameTolerance): DecodedFrame?; fun close() }
interface DecoderPool {
    fun open(asset: MediaRef, key: TrackKey): VideoTrackReader                 // respects maxDecoders and memory budget
    fun release(key: TrackKey)
    val pressure: StateFlow<ResourcePressure>
}
interface FrameUploader { fun toTexture(frame: DecodedFrame, target: PooledTexture) }   // OES → RGBA, GL thread
interface ThumbnailService { suspend fun video(ref: MediaRef, tMs: Long, box: Int): ImageBitmap?; suspend fun image(ref: MediaRef, box: Int): ImageBitmap? }
```

**Technology options (candidates; decision pending).** Raw **`MediaCodec` in async mode** with **Media3 extractors** (`media3-extractor`, Apache 2.0) for container parsing robustness, or `MediaExtractor` for MVP. Output to `SurfaceTexture`/`HardwareBuffer` on a shared EGL context. Rationale: an NLE needs N independent readers seeking to arbitrary times in lock-step with a timeline; ExoPlayer instances per layer are heavy and not frame-exact. Media3's `CompositionPlayer` is worth evaluating for simple sequences, but the layered compositor needs its own frame scheduling. Use platform `ImageDecoder` (API 28+) for stills and animated GIF/WebP, `BitmapFactory` below that. Store probed metadata in the project and in a global Room cache keyed by content hash.

**Complexity.** XL. **Risks.** Vendor codec quirks (B-frames, odd strides, HDR/10-bit sources, VFR phone video); decoder count limits per device; HDR tone mapping (decide: SDR-only output with tone mapping, or HDR export later).

---

### 2.13 Audio engine

**Responsibilities.** Decode audio tracks and the audio of video layers; map timeline time to source time (trim, loop, speed curves); apply per-sample gain from keyframes; time-stretch or resample for speed changes; mix to the output bus with headroom and limiting; render for preview (real time) and export (offline); waveforms for the timeline.

**What the original does.** Fellini pipeline: 50 ms gain ramps, saturating int16 mix in track order, linear-only SRC, 48 kHz stereo output; any speed ≠ 1 makes the clip **silent**; `loop` ignored; preview buffers 2 s fragments up to 10 s ([19 §6.1–6.7](19-media-decode-and-audio.md)). Waveforms: legacy audio graph with a user-selectable libsamplerate port, 5 s chunks, positive peaks only, memory cache ([19 §6.8](19-media-decode-and-audio.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class AudioClip(val key: TrackKey, val source: MediaRef, val timeline: TimeSpan, val clip: MediaClip,
    val gain: Track<Float>, val pan: Track<Float>? = null, val pitchMode: PitchMode = PitchMode.Preserve)
data class AudioPlan(val clips: List<AudioClip>, val sampleRate: Int = 48_000, val channels: Int = 2)
interface AudioRenderer {
    fun prepare(plan: AudioPlan)
    fun render(out: FloatArray, frames: Int, timelineStartNs: Long)   // pull model, float32 interleaved
}
interface AudioOutput { fun start(source: AudioRenderer, fromNs: Long); fun stop(); val clock: AudioClock }
interface WaveformService { fun peaks(ref: MediaRef, range: LongRange, peaksPerSecond: Int = 960): Flow<PeakChunk> }
```

**Technology options (candidates; decision pending).** `MediaCodec` to PCM16/float; **float32 mixing** with a soft limiter; resampling with **libsamplerate** (BSD-2) or **soxr** (LGPL-2.1, dynamic linking) via JNI; speed changes with **Sonic** (Apache 2.0, already used inside Media3's `SonicAudioProcessor`) for pitch-preserving time-stretch, with a "tape" mode (pitch follows speed) as an option; output with **Oboe** (Apache 2.0) on AAudio/OpenSL for callback-driven, low-latency playback and `getTimestamp()` for clock anchoring. Export renders the same graph offline at full speed into the AAC encoder.

**Complexity.** L. **Risks.** Clock drift between audio and video (anchor to `AudioTimestamp`); performance of time-stretch on many clips (cap simultaneous stretched clips, pre-render cache); A/V offset from encoder priming samples (handle AAC encoder delay in the muxer).

---

### 2.14 Playback clock and preview player

**Responsibilities.** Play, pause, seek, loop; drive frame rendering at display rate from the audio clock; adapt preview resolution to keep up; coordinate decoders and audio prefetch; expose current frame and play state to the UI.

**What the original does.** A previewer actor with requests `SetTime`, `PlayUntil`, `UpdateComposition`, `UpdateFrameRate`; Choreographer vsync indications; the audio player's composition timestamp is the clock; video samples it once per vsync and drops frames; looping by seeking to 0 at the end; adaptive divisor 1..3 with 45 ms / 25 ms thresholds, only while playing or scrubbing; separate full-resolution overlay pass ([12 §7](12-timeline-and-playback.md), [16 §10](16-rendering-pipeline.md)). **Confirmed** (clock anchoring Inferred).

**Interface sketch (Rec).**

```kotlin
sealed interface PlayerCommand { data class Seek(val frame: Long) : PlayerCommand; data class Play(val loop: Boolean) : PlayerCommand
    data object Pause : PlayerCommand; data class SetComposition(val snapshot: RenderSnapshot) : PlayerCommand }
data class PlayerState(val frame: Long, val playing: Boolean, val droppedFrames: Int, val quality: Quality, val error: PlayerError?)
interface PreviewPlayer { val state: StateFlow<PlayerState>; fun send(cmd: PlayerCommand); fun attach(surface: Surface?); fun release() }
interface AudioClock { fun nowNs(): Long /* timeline position */; val running: Boolean }
```

**Contracts.** Audio is the master clock; never stretch audio to wait for video; scrubbing renders the exact frame; the same `frameAt(timeNs)` mapping as export ([20 §5.3](20-export-pipeline.md)).

**Technology options (candidates; decision pending).** A single coroutine actor (`Channel` of commands) owning the GL thread handoff; `Choreographer.postFrameCallback` for vsync; `AudioTrack.getTimestamp`/Oboe timestamps to map device frame position to wall clock, with a fallback to the system clock when muted or audio-less.

**Complexity.** M. **Risks.** Silent projects (no audio clock) must still play at the right speed; Bluetooth output latency (use reported latency in the timestamp mapping).

---

### 2.15 Timeline UI

**Responsibilities.** Multi-row layer timeline with clip bars, headers, grips, thumbnails, waveforms, keyframe markers, ruler, playhead, bookmarks; scrolling and pinch zoom; move, trim, keyframe drag, reorder, multi-select; HUD with time codes; auto-scroll at edges; snapping.

**What the original does.** Four adapter items per layer (background, bar, header, grip) in a custom layout manager (PairIP); top row = last element; long-press thresholds 95 % (lift), 25 % (trim), 90 % (keyframe drag); frame-quantised moves; group move = one undo step; edge auto-scroll; keyframe glyph styles; reorder state machine; canvas snapping with 25-unit sticky maps; no magnetic snapping to clips or playhead in readable code ([12 §2–6](12-timeline-and-playback.md)). **Confirmed** (layout maths Inferred).

**Interface sketch (Rec).**

```kotlin
data class TimelineState(val rows: List<TimelineRow>, val playheadFrame: Long, val pxPerSecond: Float, val scrollX: Float,
    val selection: Set<LayerId>, val focused: LayerId?, val markers: List<MarkerUi>, val frameRate: FrameRate, val snapping: SnapSettings)
sealed interface TimelineIntent {
    data class Scrub(val frame: Long) : TimelineIntent; data class Zoom(val factor: Float, val focusX: Float) : TimelineIntent
    data class Move(val ids: Set<LayerId>, val deltaMs: Int) : TimelineIntent
    data class TrimStart(val id: LayerId, val newStartMs: Int) : TimelineIntent; data class TrimEnd(val id: LayerId, val newEndMs: Int) : TimelineIntent
    data class DragKey(val id: LayerId, val fromT: Float, val toFrame: Long) : TimelineIntent
    data class Reorder(val from: Int, val to: Int) : TimelineIntent; data class ToggleHidden(val id: LayerId) : TimelineIntent
    data class AddMarker(val frame: Long) : TimelineIntent }
@Composable fun Timeline(state: TimelineState, onIntent: (TimelineIntent) -> Unit, modifier: Modifier = Modifier)
```

**Technology options (candidates; decision pending).** A single Compose `Canvas` per visible region (virtualised by rows and time), custom pointer-input handlers (`awaitPointerEventScope`), thumbnails and waveforms from async caches. Add **magnetic snapping** (clip edges, playhead, markers) as an improvement, with a toggle.

**Complexity.** L. **Risks.** Gesture conflicts (horizontal scroll vs drag vs pinch); performance with hundreds of layers and long projects (draw only visible rows and ticks).

---

### 2.16 Property panels and tools

**Responsibilities.** Per-layer tool bar; panels for move/transform, colour and fill, border and shadow, blending and opacity, effects (stack + parameter editor), live shapes, text, drawing, edit points, speed/time remap, volume, camera, element properties, project settings; keyframe toggle and easing editor per panel; animators; numeric keypad; colour picker; browsers for effects, media, audio and fonts; on-canvas handles per edit mode; paste style; add-layer popup.

**What the original does.** A generic panel base with tabs and keyable settings `(category, lens, tabs)` that gives a keyframe button, easing button and animator tab for free; edits go `lens.set(el, copyWithValueForTime(...))` then `update(el)`, batched for undo ([13 §1](13-property-panels-and-tools.md)). Data-driven parameter rows per `UserParameter` type ([13 §3.2](13-property-panels-and-tools.md)). ControlPad with speed-based acceleration and sticky snapping ([13 §4](13-property-panels-and-tools.md)). Live-shape handle dragging with half-extent sizing, opposite-edge anchoring, lock ratio and re-centring ([14 §3.2](14-element-types-deep-dive.md)). **Confirmed** (several fragment bodies PairIP, Inferred).

**Interface sketch (Rec).**

```kotlin
data class KeyableBinding<T>(val category: ModifierCategory, val lens: Lens<Layer, Track<T>>, val tabs: Set<PanelTab>)
data class PanelSpec(val id: PanelId, val tabs: List<PanelTab>, val bindings: List<KeyableBinding<*>>,
    val editModeFor: (PanelTab) -> EditMode, val canvasHandler: CanvasGestureHandler?)
interface PanelHost { val editor: EditorStore; val playheadFrame: StateFlow<Long>
    fun <T> setValue(layer: LayerId, binding: KeyableBinding<T>, value: T)    // static or keyframe-at-playhead
    fun toggleKeyframe(layer: LayerId, bindings: List<KeyableBinding<*>>) }
@Composable fun ParamRow(def: ParamDef, value: ParamValue, keyed: Boolean, onChange: (ParamValue) -> Unit, onToggleKey: () -> Unit)
```

**Technology options (candidates; decision pending).** Compose with a small design system; MVI per panel; parameter rows generated from `ParamDef`; keep the "keyframe at playhead" test frame-quantised ([13 Rebuild notes](13-property-panels-and-tools.md)); Compose screenshot tests (Paparazzi or Roborazzi).

**Complexity.** XL (many panels). **Risks.** Scope creep; inconsistent keyframe semantics across panels (enforce through `PanelHost` only).

---

### 2.17 Export and encode

**Responsibilities.** Export settings (resolution, codec, frame-rate reduction, quality → bitrate), pre-flight checks (device limits, missing media, premium blockers), frame-exact rendering into encoders, audio mixdown, muxing, rotation for portrait, codec fallback, progress and ETA, cancellation, export cache, preview and save to gallery.

**What the original does.** Settings by short side (2160…180) gated by `maxLayers*`; bitrate table with a piecewise quality curve, fps factor and HEVC × 0.5; frame-rate reduction rules; `ExportParams` (19 fields); pre-flight `ExportProblem`s with "export anyway"; PTS `start + i/fps`; Surface-input encoder with `i-frame-interval` 1 and no profile; exact-then-nearest encoder choice with ≤ 8 px alignment and bitrate clamping; portrait encoded as rotated landscape plus a muxer orientation hint; muxer starts only after every track has a format; MediaStore save with `IS_PENDING` ([20 §2–7](20-export-pipeline.md)). **Confirmed** (exporter body PairIP, Inferred).

**Interface sketch (Rec).**

```kotlin
data class ExportSpec(val format: ExportFormat, val size: IntSize, val frameRate: FrameRate, val range: FrameRange,
    val video: VideoEncodeSpec?, val audio: AudioEncodeSpec?, val image: ImageEncodeSpec?, val alpha: Boolean, val watermark: WatermarkSpec?)
data class VideoEncodeSpec(val mime: String /* video/avc, video/hevc */, val bitrate: Int, val keyframeIntervalSec: Float = 1f,
    val profile: CodecProfile? = null, val bitrateMode: BitrateMode = BitrateMode.Vbr)
sealed interface ExportEvent { data class Progress(val done: Long, val total: Long, val etaMs: Long?) : ExportEvent
    data class Completed(val file: File, val stats: ExportStats) : ExportEvent; data class Failed(val error: ExportError) : ExportEvent }
interface Exporter { fun export(doc: Composition, spec: ExportSpec, out: File): Flow<ExportEvent> }   // cancellable
interface EncoderSelector { fun select(spec: VideoEncodeSpec, size: IntSize, fps: Double): EncoderPlan }  // ordered candidates
interface PreflightChecker { fun check(doc: Composition, spec: ExportSpec, caps: DeviceCaps): List<ExportProblem> }
```

**Technology options (candidates; decision pending).** Hand-rolled **`MediaCodec` (async, Surface input) + `MediaMuxer`** or Media3's muxer module, driven by the shared renderer on an offscreen EGL context with `EGL_RECORDABLE_ANDROID` and `eglPresentationTimeANDROID`. Media3 **Transformer** is excellent for clip-based edits with GL effects, but this product renders an arbitrary layered composition per frame; using the custom renderer directly keeps preview and export pixel-identical. A foreground service (type `mediaProcessing` on Android 15+, `dataSync` before) keeps long exports alive; WorkManager is not needed for interactive exports.

**Complexity.** L. **Risks.** Encoder fragmentation (size alignment, max fps, HEVC availability); odd sizes (round to even); A/V start offset; long exports killed by the OS (foreground service + wake lock + partial resume).

---

### 2.18 GIF

**Responsibilities.** Encode an animated GIF from rendered frames: palette quantisation, optional dithering, correct per-frame delays, loop count, transparency handling, size-aware warnings.

**What the original does.** giflib 4.2 plus Leptonica median cut (exact palette when ≤ 256 colours), no dithering, infinite loop, full-frame images with a local palette each, transparency flag on index 255 always set, delays computed from the previous frame (first frame 0) ([18 §2](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md)). Warning above 640 px, 31 fps or 20 s ([20 §4.3](20-export-pipeline.md)). **Confirmed** (delay shift Inferred from arithmetic).

**Interface sketch (Rec).**

```kotlin
interface Quantizer { fun quantize(rgba: ByteBuffer, w: Int, h: Int, maxColors: Int = 255, dither: Dither = Dither.None): IndexedFrame }
class GifEncoder(out: OutputStream, val size: IntSize, val loop: Int = 0, val transparentIndex: Int? = null) : Closeable {
    fun addFrame(frame: IndexedFrame, delayCs: Int)     // delay is how long THIS frame stays visible
    override fun close()                               // writes trailer
}
```

**Technology options (candidates; decision pending).** A Kotlin (or small C) GIF89a writer with LZW, a median-cut or octree quantiser written in-house (avoid **libimagequant**, which is GPL-3.0 unless a commercial licence is bought); optional giflib 5.2 (MIT) if native is preferred; frame differencing with sub-rectangle frames to cut size; PBO-based async readback.

**Complexity.** S. **Risks.** Banding without dithering (offer ordered or Floyd–Steinberg); memory for long GIFs (stream frames).

---

### 2.19 Share and import

**Responsibilities.** Share exported files and links through the system sharesheet with chosen-app callbacks; FileProvider URIs; project packages (zip with media + documents + manifest); import of packages and documents from files, intents and links; link resolution; template import flow (replace media placeholders).

**What the original does.** `ACTION_SEND` with a chooser `IntentSender` callback, "Save to storage" initial intent, FileProvider paths `cache/share`, `cache/export`, `cache/debug` ([21 §2](21-share-and-links.md)). `.amproj` = zip of media (deduplicated names), pretty XML per project with `amproj:` URIs, `manifest.txt` of `SHA1:filename`; import extracts to `files/media/<hash>.<ext>`, rewrites to `am:`, checks video resolution, assigns new UUIDs ([08 §5](08-storage-packages-backup.md)). Links `alightcreative.com/am/share/u/<uid>/p/<id>` resolved through server callables with a metadata-first popup and compatibility check ([21 §7](21-share-and-links.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
interface ShareService { suspend fun shareFile(file: File, mime: String, title: String): ShareOutcome; suspend fun shareText(text: String): ShareOutcome }
data class PackageManifest(val formatVersion: Int, val documents: List<PackagedDoc>, val media: List<PackagedMedia /* sha256, name, bytes, mime */>,
    val requiredEffects: Set<EffectVersionRef>, val createdBy: AppVersion)
interface PackageCodec { suspend fun pack(ids: List<ProjectId>, out: File, mode: PackMode /* full, lite */): PackageManifest
    suspend fun unpack(file: File, policy: ImportPolicy): ImportReport }
interface ImportCoordinator { suspend fun import(source: ImportSource /* uri, file, link */): ImportReport }
interface LinkResolver { suspend fun resolve(uri: Uri): PackageLocator? }
```

**Contracts (Rec).** Own package format (zip with a JSON manifest, SHA-256 content addressing, relative media paths, required effect ids with versions); zip-slip protection and size limits; server-side validation of shared packages before others can download them (the original validates XML server-side, [08 §6.2](08-storage-packages-backup.md)); provenance stamped on imported projects.

**Technology options (candidates; decision pending).** Android Sharesheet with `Intent.createChooser(…, IntentSender)` for the chosen-component callback; App Links on the rebuild's **own** domain; a short-link service you control (Firebase Dynamic Links is shut down, [21 Rebuild notes](21-share-and-links.md)); `java.util.zip` with streaming and hash verification.

**Complexity.** M. **Risks.** Abuse of shared packages (malware-like payloads, oversized media): validate, cap, scan; link spoofing (signed package ids).

---

### 2.20 Cloud backup

**Responsibilities.** Upload a project package to per-user cloud storage, track sync state, download/restore with conflict handling, delete, quota by tier, interrupted-upload cleanup.

**What the original does.** Storage `cloud/u/<uid>/p/<id>/{projectfiles.zip, meta.json, thumb-med.jpg}`; Firestore index `account/<uid>/projects`; ID allocation by callable; local link map `cloudId → uid?localId` and sync by xml `lastModified`; overwrite or duplicate with " [1]"; quota by benefit tier ([08 §8](08-storage-packages-backup.md), [22 §2.1](22-account-iap-monetization.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
enum class SyncState { Synced, LocalChanges, NotUploaded, NotDownloaded, Conflict, Uploading, Failed }
interface CloudBackup {
    fun states(): Flow<Map<ProjectId, SyncState>>
    suspend fun upload(id: ProjectId): CloudResult
    suspend fun download(cloudId: CloudId, strategy: ConflictStrategy): CloudResult
    suspend fun delete(cloudId: CloudId): CloudResult
    fun quota(): Flow<Quota>
}
```

**Technology options (candidates; decision pending).** Backend choice is a product decision: **Firebase** (Auth, Storage, Firestore, Functions; fastest to build, same shape as the original) or **Supabase**/own S3-compatible storage. Uploads via **WorkManager** with resumable uploads (the original had no background workers and lost uploads on process death, [01 §5.4](01-overview.md), [08 §8.2](08-storage-packages-backup.md)). Use a document revision counter rather than file mtime for sync state.

**Complexity.** M. **Risks.** Large media uploads on mobile networks (resumable chunks, Wi-Fi-only option); quota enforcement must be server-side.

---

### 2.21 Account and billing (rebuild's own)

**Responsibilities.** Sign-in, entitlement state, purchases and restore, server-side verification, feature gates (try in editor, block at export/share), per-project temporary grants, paywall presentation, optional rewarded unlocks.

**What the original does.** Benefit bitset (watermark removal, member effects, package sharing, advanced easing, parenting, camera, cloud tiers); tiers derived as supersets; licences from a server document plus verified store purchases; active when valid, unexpired by server time and non-empty; per-project rewarded grants in Room; export blocker computation; Crisper rules script decides paywalls/ads per hook ([22 §2–9](22-account-iap-monetization.md)). **Confirmed** (licence merge body Inferred).

**Interface sketch (Rec).**

```kotlin
enum class Benefit(val bit: Long) { NoWatermark(1), PremiumEffects(2), PackageSharing(4), AdvancedEasing(8),
    Parenting(16), Camera(32), CloudLow(64), CloudHigh(128) /* rebuild's own catalogue */ }
data class Entitlements(val benefits: Set<Benefit>, val licences: List<Licence>, val source: Source, val queryState: QueryState, val serverTime: Instant?)
interface EntitlementService { val state: StateFlow<Entitlements>
    suspend fun purchase(activity: Activity, offer: OfferId): PurchaseOutcome
    suspend fun restore(): RestoreOutcome
    fun grant(projectId: ProjectId, feature: FeatureId, until: Instant)     // rewarded / promo
    fun isUnlocked(projectId: ProjectId, feature: FeatureId): Boolean }
interface FeatureGate { fun exportBlockers(doc: Composition, projectId: ProjectId): List<Blocker> }
interface PaywallPolicy { suspend fun onHook(hook: HookId, ctx: PolicyContext): PolicyAction /* None, Paywall, Popup, Ad, Block */ }
```

**Technology options (candidates; decision pending).** **Google Play Billing Library** (current major) directly; server verification through the Google Play Developer API and Real-Time Developer Notifications; entitlements computed **server-side** and pushed to the client; SKU → benefit mapping in server config ([22 Rebuild notes](22-account-iap-monetization.md)). A declarative paywall policy (remote JSON rules with typed actions) instead of a JS decision engine. Ads optional behind an `AdsProvider` interface.

**Complexity.** L (with backend). **Risks.** Client-trusted flags (staff, test modes) must not exist in requests ([23 Rebuild notes](23-backend-network-analytics.md)); clock tampering (use server time, as the original does, [22 §2.4](22-account-iap-monetization.md)); app-store policy compliance for paywalls and subscriptions.

---

### 2.22 Analytics

**Responsibilities.** Typed product events, technical telemetry, crash breadcrumbs, consent gating, user properties.

**What the original does.** One EventLogger fanning out to five sinks (Firebase Analytics via attribution SDK, Crashlytics, no-op, Pico, SpiderSense); 198 typed events; collection off until consent ([23 §7](23-backend-network-analytics.md), [23 §6.5](23-backend-network-analytics.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
sealed interface AnalyticsEvent { val name: String; val params: Map<String, Any?> }   // generated snake_case names
interface AnalyticsSink { fun track(e: AnalyticsEvent); fun setUserProperty(k: String, v: String?) }
class Analytics(private val sinks: Set<AnalyticsSink>, private val consent: ConsentState) { fun track(e: AnalyticsEvent) }
```

**Technology options (candidates; decision pending).** One facade; a single product-analytics vendor (Firebase Analytics, PostHog or Amplitude); **Crashlytics or Sentry** for crashes with NDK support (native renderer and codecs crash natively); event names generated from one Kotlin source of truth; consent-first defaults.

**Complexity.** S. **Risks.** PII in params (project titles, emails); event volume during playback (never log per frame).

---

### 2.23 Settings

**Responsibilities.** User preferences (preview quality, default layer duration, new-project defaults, sort orders, recent and favourite lists, export presets), remote feature flags, force update.

**What the original does.** 166 delegated preferences in one Persist object (PairIP-stubbed accessors), keys `com.alightcreative.motion.<name>`, map prefs in separate files, signed anti-tamper prefs; Remote Config defaults plus Oracle settings for most flags ([08 §4](08-storage-packages-backup.md), [04 §8.1](04-onboarding-home-projects.md), [23 §6.3](23-backend-network-analytics.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class AppSettings(val previewQuality: PreviewQuality, val defaultLayerDurationMs: Int = 2000,
    val newProject: NewProjectDefaults, val projectSort: ProjectSort, val loopPlayback: Boolean, val snapping: SnapSettings)
interface SettingsRepository { val settings: Flow<AppSettings>; suspend fun update(fn: (AppSettings) -> AppSettings) }
interface RemoteFlags { fun <T> value(flag: Flag<T>): T; val minSupportedBuild: Int; val suggestedBuild: Int }
```

**Technology options (candidates; decision pending).** **Proto DataStore** (typed, migratable) for settings; Room for lists that grow (recents, favourites); one remote-config system (Firebase Remote Config or own endpoint), not two ([23 Rebuild notes](23-backend-network-analytics.md)).

**Complexity.** S. **Risks.** Settings sprawl; dead keys (the original has many with no readers, [04 §8.1](04-onboarding-home-projects.md)).

---

### 2.24 Device capabilities (additional subsystem)

**Responsibilities.** Determine how many simultaneous video layers and which maximum resolutions the device can decode and encode, to gate project creation, media import and export.

**What the original does.** A 3,474-row CSV keyed by a hash of `PRODUCT:BOARD`, a MediaCodec benchmark fallback (encode one stream, decode N in parallel per resolution), a "Guess" default after 3 failures, versioned results ([03 §8](03-startup-and-di.md), [10 §4](10-other-assets.md)). **Confirmed**

**Interface sketch (Rec).**

```kotlin
data class DeviceCaps(val maxVideoLayers: Map<ShortSide, Int>, val maxResolution: ShortSide, val maxResolutionWithVideo: ShortSide,
    val encoders: List<EncoderCaps>, val source: CapsSource /* Benchmark, Remote, Guess */, val version: Int)
interface DeviceCapabilities { val caps: StateFlow<DeviceCaps?>; suspend fun benchmark(force: Boolean = false): DeviceCaps }
```

**Technology options (candidates; decision pending).** Own benchmark (MediaCodecList queries + short parallel decode test, run lazily on first video import rather than at first launch) plus optional anonymous telemetry to build the rebuild's **own** device table served by remote config. Do not ship AM's CSV (§3).

**Complexity.** M. **Risks.** Benchmarks that heat the device or take long (cap duration, run once, cache by build fingerprint).

---

### 2.25 Home, onboarding, project browser and create project (additional subsystem)

**Responsibilities.** First-run onboarding; the main shell with bottom tabs and a centre Create action; a Home screen that aggregates recent projects and entry points; a project browser (list, filter, sort, multi-select, rename, duplicate, delete, export, upload) over the project index from §2.2; the create-project form (type, title, aspect, resolution, frame rate, background) with persisted defaults and capability/entitlement limits; opening a project (local, template, cloud) into the editor; routing of in-app import actions.

**What the original does.**

| Area | Original behaviour | Ref | Conf. |
|---|---|---|---|
| Navigation | One `MainActivity` hosts tabs Home, Tutorials (or Creators ranking when a remote flag is on), Projects, Templates, plus a centre Create button. With projects selected, the bar becomes Export / Duplicate / Delete (Duplicate hidden on Templates). A bottom sheet handles ranking opt-in/out, premade content and upload picking. Tab fragment factories are PairIP stubs. | [04 §1](04-onboarding-home-projects.md), [04 §3.1–§3.4](04-onboarding-home-projects.md) | Confirmed (tab set, bars); Inferred (stub-driven parts) |
| Onboarding | `OnboardingActivity` (Compose): 5 pages of (looping raw video, title, subtitle); Next / Got it / Skip; Got it and Skip set `onboardingCompletedOrSkipped = true` and finish with `RESULT_OK`. Started from the main ViewModel's `LaunchOnboarding` effect; the trigger condition is in a stub. | [04 §2](04-onboarding-home-projects.md) | Confirmed (pages, actions); Inferred (trigger) |
| Home | `HomeFragment (D3C/C0398Ml)` + `HomeViewModel (D3C/C0401QJ)`: get-started cards (Projects, Templates, Tutorials), latest 5 non-template `SCENE` projects, a template tag carousel and preview grid, pull-to-refresh (reload after 50 ms with `forceRefresh`), Create entry. Unidirectional state + one-shot effects. | [04 §4](04-onboarding-home-projects.md) | Confirmed |
| Project list | `ProjectListRefresher (project/AbstractC7992j)` scans `files/projects/`, reuses `pcache.json` entries keyed by id + `lastModified`, falls back across `.xml` → `.xmlbak` → `.xmltmp` → `.xml.bak`, shows an "ERROR" placeholder when nothing parses, sorts NAME / MODIFIED_ASC / MODIFIED_DESC, and GCs stale thumbnails named `<id>_<lastModified>.jpg`. | [04 §5.1](04-onboarding-home-projects.md), [08 §3](08-storage-packages-backup.md) | Confirmed |
| Projects tab | Sub-tabs Projects / Elements / Your Templates / Cloud (filter values `SCENE`, `TEMPLATE`, `ELEMENT`, `CLOUD`; presets hidden); sort by date or name; per-item menu Select, Rename, Duplicate, Export, Upload, Download, Delete (device / cloud); empty states; XML import banner and picker; storage-usage meter for cloud. | [04 §5.2](04-onboarding-home-projects.md) | Confirmed (UI); Inferred (actions, [04 §5.3](04-onboarding-home-projects.md)) |
| Create project | `CreateProjectFragment (p103KC/C1726Q)`: type Project/Element, title (default numbered name, Inferred), aspect 16:9, 9:16, 4:5, 1:1, 4:3, Custom (linked W/H), short-side resolution 2160…180 filtered by device caps and badged when premium, frame rates from `STANDARD_FRAME_RATES` (default 30), background Black/White/Light grey/Green/Blue/Transparent (default light grey). An Injet hook runs before creation; the editor receives `(projectID, title, type, w, h, fphs, bgColor)` and clamps size to [16, 4096] and fphs to [1200, 192000]; the file appears on first autosave. | [04 §7.1–§7.3](04-onboarding-home-projects.md), [11 §7.1](11-editor-architecture.md) | Confirmed (UI, defaults, extras); Inferred (size maths, validation `Nxk`) |
| Open project | Local → editor; template with media → template editor to replace placeholders; cloud → download, then open; list refresh on return. | [04 §7.4](04-onboarding-home-projects.md) | Inferred |
| Import entry points | Feed `SaveElement`, tutorial samples, element download page, templates and the bottom sheet all funnel into `MainActivity.KN(uri)` / `Import(uri)`. | [04 §9](04-onboarding-home-projects.md), [21 §7](21-share-and-links.md) | Confirmed |

**Interface sketch (Rec; notation only).**

```kotlin
enum class MainTab { Home, Projects, Templates /* optional, §2.26 */, Learn /* optional */ }
data class MainUiState(val tab: MainTab, val selection: Set<ProjectId>, val sheet: MainSheet?)
sealed interface MainEffect { data class OpenEditor(val id: ProjectId) : MainEffect; data class OpenTemplateEditor(val id: ProjectId) : MainEffect
    data class StartImport(val source: ImportSource) : MainEffect; data object ShowOnboarding : MainEffect }
interface OnboardingGate { suspend fun shouldShow(): Boolean; suspend fun markCompleted(skipped: Boolean) }
data class ProjectBrowserQuery(val filter: ProjectFilter /* Projects, Elements, Templates, Cloud */, val sort: ProjectSort /* Name, ModifiedDesc, ModifiedAsc */)
interface ProjectBrowser { fun list(q: ProjectBrowserQuery): Flow<List<ProjectSummary>>       // §2.2 index
    suspend fun rename(id: ProjectId, title: String); suspend fun duplicate(ids: Set<ProjectId>); suspend fun delete(ids: Set<ProjectId>, scope: DeleteScope) }
data class NewProjectSpec(val kind: DocumentKind /* Composition, Element */, val title: String, val aspect: Aspect, val shortSide: Int,
    val customSize: IntSize?, val frameRate: FrameRate, val background: Rgba)
interface CreateProjectPolicy { fun options(caps: DeviceCaps?, ent: Entitlements): CreateOptions   // allowed sizes / fps, premium badges
    fun validate(spec: NewProjectSpec): List<CreateBlocker> }
```

**Data contracts.**

| Contract | Rule (**Rec** unless tagged) |
|---|---|
| Project index row | `ProjectSummary` from §2.2 (id, title, kind, size, duration, frame rate, modified, bytes, format version, provenance, health). The original's `ProjectInfo.Local` fields are the minimum ([04 §5.1](04-onboarding-home-projects.md)). |
| Health | An unreadable project stays visible with a typed reason (the original's "ERROR" placeholder, [04 §5.1](04-onboarding-home-projects.md)) and offers delete / export-for-support. |
| Thumbnails | Cache key includes the document revision (the original embeds `lastModified` in the file name for automatic GC, [04 §5.1](04-onboarding-home-projects.md) step 6). |
| New-project defaults | Persisted per user (§2.23): last aspect, `min(1080, caps.maxShortSide)` (540 if unknown), 30 fps, light grey, custom link on with 16:9 ([04 §7.2](04-onboarding-home-projects.md), Confirmed for the original). |
| Editor hand-off | `NewProjectSpec` only; the editor (§2.4) creates the document, clamps size and frame rate, and the file appears on first autosave (same contract as the original, [04 §7.3](04-onboarding-home-projects.md)). |
| Onboarding | A single persisted `onboardingCompleted` flag; skipping counts as completed (Confirmed for the original, [04 §2](04-onboarding-home-projects.md)). |

**Key algorithms.** Index scan with orphan `.bak`/`.tmp` recovery and mtime/revision cache reuse ([04 §5.1](04-onboarding-home-projects.md), [08 §3.3](08-storage-packages-backup.md)); locale-independent case-insensitive name sort; aspect → size computation (short side × aspect, rounded to even for encoders, orientation from the aspect) validated against device caps (§2.24) and entitlements (§2.21) ([04 §7.2](04-onboarding-home-projects.md) for the original's inputs; its exact maths is Unknown); linked custom W/H (`round(h·ratio)` / `round(w/ratio)`, [04 §7.2](04-onboarding-home-projects.md)).

**Technology options (candidates; decision pending).** A declarative UI toolkit with unidirectional state and one-shot effects (the original uses Jetpack Compose with `StateFlow` + `Channel`, [04 Rebuild notes](04-onboarding-home-projects.md)); single-host navigation with typed routes; the project index from §2.2 (a local database or a JSON cache over the files); a small shared component kit (button, card, tag, bottom sheet, popup, selector, tab row, progress), which is what the original's design system covers ([04 §4](04-onboarding-home-projects.md)). Onboarding media as short looping videos or vector animations; the choice depends on the UI stack.

**Complexity.** M (list, create, home, onboarding; templates and feed excluded, §2.26). **Risks.** Index drift from files (always rebuildable from disk; never the source of truth); slow first launch with many projects (incremental scan, cache by revision); create-form premium/capability rules duplicated in UI and editor (keep one `CreateProjectPolicy`); onboarding videos inflating the install size; copying AM's onboarding copy, videos or Lottie files (do not, §3.2).

---

### 2.26 Templates gallery and content feed (optional; owner decision)

Whether this subsystem exists at all is a **product decision** (see Open question 8 and §4). It needs a backend, moderation and a link service; none of it is required for the engine. This section specifies it so the decision can be made with the scope visible.

**Responsibilities.** Publish a project as a template (package upload + share link + optional QR/link image + optional QR intro/outro in the exported video); browse public templates (paged grid, tag carousel, filters, reel and story viewers with preview videos); save/import a template and open it in a media-replacement editor; track seen and saved templates; optionally a server-driven content feed (cards, notices, CTAs) and a tutorials/learn area.

**What the original does.**

| Area | Original behaviour | Ref | Conf. |
|---|---|---|---|
| Templates tab | `TemplatesFragment (f52/I28)`: staggered grid, header, filter row, tag circles, "Tap to load more"; states Loading / Content / Error; effects to a vertical reel pager, tag stories (tap halves) and "Your Templates"; preview screens with Use / Save / See all saved. Use → `MainActivity.KN(uri)` import. | [04 §6.1](04-onboarding-home-projects.md) | Confirmed |
| Template model | `Template` (Moshi, Parcelable): `firebase_user_id`, `template_id`, `created_at`, `original_template_id`, `video_url` (small variant by filename swap), `thumbnail_url`, `downloads_count`, tags (default "For You"); `downloadURI = alightcreative.com/am/share/u/<uid>/p/<templateId>`; built-in effect and style tags; ordering `UnseenFirst(seen, min)`. | [04 §6.1](04-onboarding-home-projects.md), [21 §6.2](21-share-and-links.md) | Confirmed |
| Templates backend | `PublicTemplatesRepository (v5Z/C17507j)`: GET `…/v1/templates/public-templates?limit=200&offset=<page·200>` with an in-memory page cache; POST `…/<templateId>/increment-downloads-count`; DataStore sets `seenTemplateIds`, `savedTemplateIds`, bool `hasEverSwipedReelsVertically`. | [21 §6.2](21-share-and-links.md), [23 §3.3](23-backend-network-analytics.md) | Confirmed |
| Template publish | `TemplateExportFlow (gIX/afx)`: build and upload a project package, obtain a link, compose a link image and QR bitmaps (`?source=` `link`, `qr` or `videoqr`), optionally prepend/append a 3,000 ms QR card to the exported MP4 (remote `exported_video_attachment`), then hand off to the normal export flow and preview screen. Image failures show "Template Export Failed" and export continues. | [21 §6.1](21-share-and-links.md), [20 §7.4](20-export-pipeline.md) | Confirmed |
| Template import | Import resolves the link through the package importer, then opens the template editor to replace media placeholders (`showTemplateEditor = media > 0`). | [21 §7.3](21-share-and-links.md), [04 §7.4](04-onboarding-home-projects.md), [13 §6.2](13-property-panels-and-tools.md) | Confirmed (import), Inferred (editor launch) |
| Home feed | `MainTabHomeFeedFragment (p120M/C2184qf)`: callable `getFeedContent` with device/app/usage fields and `cachedFeedHash` + `sig`; `Feed(cards, notices)`; 13 CTA action types (view, email, YouTube, Instagram, Twitter, save element, playlist/channel, survey, new-feature pager, in-app navigation, none). Whether any tab still hosts it is Unknown. | [04 §6.2](04-onboarding-home-projects.md), [23 §5.1](23-backend-network-analytics.md) | Confirmed (model); Unknown (reachability) |
| Tutorials / samples | Static JSON of tutorials, tips and sample projects; sample links import as packages. Element recommendations JSON drives a "new" badge and an embedded element-download page. | [04 §6.3–§6.4](04-onboarding-home-projects.md), [23 §3.1–§3.2](23-backend-network-analytics.md) | Confirmed |

**Interface sketch (Rec; notation only).**

```kotlin
data class TemplateCard(val id: TemplateId, val author: UserId, val createdAt: Instant, val previewVideo: Uri, val previewVideoSmall: Uri?,
    val thumbnail: Uri, val downloads: Int, val tags: List<TemplateTag>, val packageLocator: PackageLocator, val derivedFrom: TemplateId?)
interface TemplateCatalog { suspend fun page(index: Int, filter: TemplateFilter, force: Boolean = false): Page<TemplateCard>
    fun seen(): Flow<Set<TemplateId>>; suspend fun markSeen(id: TemplateId); suspend fun save(id: TemplateId, saved: Boolean)
    suspend fun recordUse(id: TemplateId) }                                    // server-side download counter
interface TemplatePublisher { suspend fun publish(id: ProjectId, options: PublishOptions /* qrIntro, qrOutro, linkImage */): PublishResult }
interface TemplateImporter { suspend fun use(card: TemplateCard): ImportReport }  // §2.19 package import, then media-replace editor
sealed interface FeedItem { data class Card(/* layout, title, body, media, ctas */) : FeedItem; data class Notice(/* icon, text, cta */) : FeedItem }
interface ContentFeed { suspend fun load(cachedHash: String?): FeedResult /* Unchanged | Updated(items, hash) */ }
```

**Data contracts.**

| Contract | Rule (**Rec**) |
|---|---|
| Template = package + metadata | A template is a §2.19 package plus server metadata (`TemplateCard`). The client never trusts metadata it can recompute (downloads, author). |
| Placeholders | The package marks replaceable media slots explicitly (the original infers them from media count, [04 §7.4](04-onboarding-home-projects.md)); the media-replace editor lists slots with duration and aspect. |
| Paging | Offset/limit pages (the original uses 200 per page, [21 §6.2](21-share-and-links.md)); server-side ordering, with "unseen first" applied client-side as a re-rank only. |
| Seen / saved | Local sets keyed by template id, optionally synced to the account. |
| Link tracking | Source attribution (`link`, `qr`, `videoqr` in the original, [21 §5.2](21-share-and-links.md)) carried as a query parameter on the rebuild's **own** domain. |
| Feed | Server-driven cards with a closed set of typed CTA actions validated on the client; content hash for caching; no client-sent signatures as a trust mechanism (the original's `sig`, dropped in §4). |
| QR in video | If kept: an inserted card is an ordinary composition layer added at export time, never saved into the user's document; it is excluded from watermark rules only by explicit policy. |

**Key algorithms.** QR intro/outro insertion (shift by the card length for an intro, add the card at the old end for an outro, extend the export range; [21 §6.1](21-share-and-links.md)); unseen-first re-ranking ([04 §6.1](04-onboarding-home-projects.md)); preview-video player pooling for the reel pager (acquire/release per visible item, [04 §6.1](04-onboarding-home-projects.md)).

**Technology options (candidates; decision pending).** Backend: a hosted BaaS (Firebase or Supabase) or own service plus object storage and a CDN for preview videos; a moderation pipeline (automated + manual review) before templates become public; a QR encoder library (the original bundles a ZXing-style encoder, [21 §5.3](21-share-and-links.md)); a short-link service on the rebuild's own domain (§2.19). Feed: a static JSON on a CDN with a content hash is enough for most needs; a callable is only needed for per-user targeting.

**Complexity.** M client-side; L with backend, moderation and abuse handling. **Risks.** User-generated content moderation and legal exposure (copyrighted media inside templates, takedown process); storage and CDN cost of preview videos; link and template spam; product scope creep. If the owner drops this subsystem, §2.25 still works: the Templates tab and the Home template carousel are simply absent, and package import (§2.19) still covers sharing.

---

## 3. Compatibility decisions

### 3.1 The question

Should the rebuild read and/or write AM project XML ([07](07-project-xml-format.md)) and AM effect XML ([09](09-effects-xml-format.md))?

### 3.2 What is at stake

| Artefact | Who authored it | Value of compatibility | IP exposure (engineering view, not legal advice) |
|---|---|---|---|
| **User projects** (`<id>.xml`, `.amproj`) | The **user** (content); the *schema* is AM's design | High for user migration: users can bring existing work | Lower: reading a file format for interoperability is the classic case for compatibility; still depends on how the spec was obtained (here: decompilation) |
| **AM effect definitions + GLSL** (`assets/effects/*.xml`) | Alight Creative / Bending Spoons | Only needed to render imported projects faithfully | **High**: shader source, parameter design, strings and thumbnails are copyrighted works; must not be copied, translated or shipped |
| **Live-shape scripts** (`assets/shapes/*.xml` JS) | Alight (one file embeds a CC-BY 3.0 third-party routine, [10 §2.3](10-other-assets.md)) | Needed to regenerate shape outlines on import | High for the scripts; low for the geometric idea (rectangles, stars, arcs are generic) |
| **Core shaders, NanoVG patch, GIF glue** | Alight (NanoVG and giflib upstream are permissively licensed) | Not needed | High for Alight-written code; upstream libs fine under their licences |
| **Device capability CSV** | Alight (measured data) | Convenience only | Medium (a compiled database); do not reuse ([03 §8.2](03-startup-and-di.md)) |
| **Crisper `mnt.js`, strings, translations, Lottie files, onboarding videos, fonts thumbnails, brand assets** | Alight / Bending Spoons | None | High; do not reuse |
| **Mod's 510 encrypted effects** | Third parties of unknown licence ([24 §3.5](24-protection-and-mod.md)) | None | High and unknown; never support or decrypt |
| **Link domains** (`alight.link`, `alightcreative.com/am/share/…`) | Alight | Would let shared links open in the rebuild | Not feasible: App Links require owning the domains; using the marks would be trademark misuse |

### 3.3 Options

| Option | Description | Pros | Cons |
|---|---|---|---|
| **A. Full read/write AM XML as the native format** | The rebuild saves AM-schema XML | Round-trip with AM; reuse the documented spec as is | Locks the rebuild into AM's quirks (two default sets, `%f` floats, effect ids, `ffver` gates, [07](07-project-xml-format.md)); effect ids in files point at Alight-owned effects the rebuild cannot ship; highest legal exposure; projects would not render in the rebuild without AM effects |
| **B. Own native format + import-only AM adapter (later, optional)** | Native format designed for the rebuild; an importer converts user AM files into it, mapping known effect and shape ids to the rebuild's **own** equivalents and reporting what could not be mapped | Users can migrate their own work; the rebuild's format stays clean; no Alight content shipped; importer can be dropped without touching the core | Imperfect fidelity (effects are approximations); extra adapter effort (L); still needs legal review because the spec came from decompilation |
| **C. No compatibility** | No AM import at all | Zero IP exposure from formats; least work | No migration path for AM users |

### 3.4 Recommendation (**Rec**)

1. **Native project format: Option B's core.** Design an original, versioned document format (JSON recommended, §2.5). Do not write AM XML.
2. **AM project import: optional, behind a feature flag, scheduled late (M10), and only after counsel signs off** on (a) building an importer from these audit docs and (b) the effect/shape id mapping table. If counsel prefers, the importer can be written by an engineer who has not read the decompiled code, working only from a format specification distilled from [05](05-scene-model.md)–[07](07-project-xml-format.md) (clean-room handoff).
3. **AM effects: never ship, translate or port them.** Author an original effect library (§2.6). For import, maintain a **mapping table** from a curated list of frequently used AM effect ids to the rebuild's own effects, with explicit parameter conversions written from the *documented parameter semantics* only. Unmapped effects import as disabled placeholders with a report.
4. **AM effect XML schema: do not support it as a loader.** The declarative idea (parameters, programs, passes, buffers) is a sound architecture and is reused conceptually, but the rebuild's format uses its own names (uniforms, attributes, prelude). A legacy-schema loader would mainly serve third-party effect packs of unclear provenance, including the mod's encrypted pack. Revisit only if a legitimate user-authored effect ecosystem appears.
5. **Live shapes:** implement parametric shapes natively in Kotlin from the parameter *meaning* (size, corner radius, point count, radii, angles). The importer maps AM shape ids to these.
6. **Fonts:** the importer maps `googlefonts?name=…&weight=…` and `imported?name=…` strings to the rebuild's own `FontRef` ([10 §3.2](10-other-assets.md)); Google Fonts themselves are under the OFL and can be used.
7. **No AM link compatibility.** Links and short links are the rebuild's own.

### 3.5 If the AM importer is built: minimum fidelity contract

| Area | Must handle | Ref |
|---|---|---|
| Versions | `ffver` 100–108 with the upgrader steps; reject > 108 | [07 §5](07-project-xml-format.md) |
| Defaults | XML-load defaults (white fill, STRETCH, inferred fill type) | [05 §5](05-scene-model.md), [07 §4.2](07-project-xml-format.md) |
| Values | colours, vectors (incl. decimal-comma), quaternions, keyables, easing strings, animators, SVG path subset | [07 §2](07-project-xml-format.md) |
| Elements | 7 tags, live-shape `s` attribute, nested `<scene>`, camera blocks, drawing points, text content | [07 §4.7](07-project-xml-format.md) |
| Time | Keyframe fractions, speed maps keyed in source ns, retime methods | [06 §8–9](06-keyframes-easing-animators.md) |
| Text | Font size × 3 scale factor so text keeps its size | [14 §2.1](14-element-types-deep-dive.md) |
| Media | `am:`, `amproj:`, `content:`, `file:` URIs → relink dialog | [08 §5.4](08-storage-packages-backup.md) |
| Packages | `.amproj` zip with `manifest.txt` (2- and 3-part lines) | [08 §5.1](08-storage-packages-backup.md) |
| Reporting | List unmapped effects, shapes, fonts and missing media | — |

---

## 4. What to drop

| Drop | Where in the original | Why | Replacement (**Rec**) |
|---|---|---|---|
| PairIP: `com.pairip.*`, `libpairipcore.so`, `StartupLauncher` string/method restore, `VMRunner` | [24 §2](24-protection-and-mod.md), [03 §1](03-startup-and-di.md) | Protection only; no product behaviour | Plain R8; Play Integrity verified server-side if needed |
| Mod Application `p369k/ApplicationC15285` (signature spoof) | [24 §3.2](24-protection-and-mod.md) | Mod only | Nothing |
| Mod `s.*` (`p438s`): string/number decoders, junk predicates, asset hook `C18708`, 4 providers, `s.ۖۘ` activity, mod dialogs | [24 §3.3–3.4](24-protection-and-mod.md) | Mod only | Plain literals and `AssetManager.open` |
| `acUltra*` uniforms, `texture2DCv` outside-quad modes | [09 §5.3](09-effects-xml-format.md), [24 §3.3](24-protection-and-mod.md) | Mod feature | Optional original "extend beyond layer bounds" option |
| 510 encrypted effects, `thumb/<Category>/` tree, textures only they use | [09 §15](09-effects-xml-format.md), [24 §3.5](24-protection-and-mod.md) | Third-party content, unknown licence | Own effect library |
| Renamed resources and junk `R` names | [24 §3.6](24-protection-and-mod.md) | Mod renaming | Fresh resources |
| Signature and integrity checks: effect digest `AMVESIG` + delayed random crash, "TAMPERING DETECTED" check, Crashlytics `sigs`, feed `sig` field | [09 §2](09-effects-xml-format.md), [04 §8.9](04-onboarding-home-projects.md), [03 §4](03-startup-and-di.md), [23 §5.1](23-backend-network-analytics.md) | Fragile anti-tamper, client-trusted values | Signed effect bundle verified at load; server-side integrity |
| Signed anti-tamper prefs (`AC…X`, `vdat`, `.ex`) | [08 §4.1](08-storage-packages-backup.md) | Do not survive reinstall; obscurity only | Server-side entitlements |
| Bending Spoons SDKs: Oracle, Pico, PicoX, SpiderSense, Concierge, SecretMenu, Legal, Theirs, Monopoly, AdOrable, Injet, Crisper (+ `mnt.js`), ForceUpdater, Install, Experiments, Fellini | [01 §5.1](01-overview.md), [03 §5.2](03-startup-and-di.md), [23 §2](23-backend-network-analytics.md) | Vendor-internal, not available, not needed | One remote-config source, one analytics facade, Play Billing, own media engine, own policy engine |
| Ads stack: AdMob, AppLovin MAX + adapters, Meta Audience Network, Fyber/DT, Vungle, IAB OM SDK, SafeDK instrumentation | [01 §5.3](01-overview.md), [22 §8](22-account-iap-monetization.md) | Not wanted unless the product chooses ads | `AdsProvider` interface; add one network only if the business model needs it |
| Facebook SDK app events (keep only if Facebook login is wanted) | [03 §4](03-startup-and-di.md) #7 | Tracking footprint | Credential Manager + Google sign-in, email link |
| Firebase Dynamic Links, `resolveDynamicLink` | [21 §7.2](21-share-and-links.md) | Service shut down | Own short-link service |
| Always-created staging `"alt"` FirebaseApp and emulator wiring in production | [03 §4](03-startup-and-di.md) #5, [23 §6.6](23-backend-network-analytics.md) | Startup cost, embedded credentials | Debug-build-only configuration |
| Legacy dead code: video texture cache, PTS cache, legacy MediaExtractor texture path, `grad_tex2d*` orphan shaders, `nanovg_base` asset copies, 23 undeclared JNI exports, unused programs | [16 §8.4](16-rendering-pipeline.md), [19 §3.6](19-media-decode-and-audio.md), [10 §1.3](10-other-assets.md), [17 §2.3](17-native-nanovg.md) | Dead or orphaned | Nothing |
| Second resampler stack (legacy audio graph used only for waveforms) | [19 §6.1](19-media-decode-and-audio.md) | Duplicate engine | One audio engine feeds waveforms too |
| Three image loaders (Fresco, Coil, Glide) and Volley | [01 §5.4](01-overview.md), [18 §1.2](18-native-other-libs.md) | Duplication, native libs | Coil (Compose) + OkHttp/Ktor |
| Test leftovers shipped in release (mockk, bytebuddy, jacoco) | [01 §5.4](01-overview.md) | Size | Nothing |
| Exported Compose `PreviewActivity`, placeholder `fb_your_app_id` scheme, generic `myapp://callback` | [02 §2.3](02-manifest-and-components.md), [02 Rebuild notes](02-manifest-and-components.md) | Release-build hygiene | Nothing |
| `ZipPathValidator.clearCallback()` | [03 §3](03-startup-and-di.md) | Disables zip-slip guard | Keep the guard and validate entries |
| Staff gates by email domain, `acctTestMode` and similar client-sent test flags | [22 §2.3](22-account-iap-monetization.md), [23 §4.1](23-backend-network-analytics.md) | Client-trusted privileges | Server-side roles |
| Creator program, ranking, token redemption, surveys | [04 §8.10](04-onboarding-home-projects.md), [04 §8.12](04-onboarding-home-projects.md), [22 §10](22-account-iap-monetization.md), [23 §5.2](23-backend-network-analytics.md) | Product features tied to AM's backend and community programme | Nothing by default; re-decide per product roadmap; not part of the engine rebuild |
| **Optional / owner decision (not a drop):** public templates gallery and template publishing, home content feed (`getFeedContent` callable), "what's new" pager, tutorials and element-recommendation feeds | [04 §6.1–§6.4](04-onboarding-home-projects.md), [04 §8.11](04-onboarding-home-projects.md), [21 §6](21-share-and-links.md), [23 §3](23-backend-network-analytics.md), [23 §5.1](23-backend-network-analytics.md), [23 §5.3](23-backend-network-analytics.md) | Need a backend, moderation and a link service; not needed by the engine | If kept, build the rebuild's own version as specified in §2.26; if not, §2.25 works without them. Either way, never reuse AM's endpoints, content or `sig` scheme |
| Dev preferences without readers (`grayTheme`, `useTestAds`, `testEEA`, `iapPrompt*` …) | [04 §8.1](04-onboarding-home-projects.md) | Dead | Nothing |
| The mod's neutralised gate checks (benefit tests discarded at 15 sites) | [22 §12](22-account-iap-monetization.md) | Mod behaviour | Real gates (§2.21) |

---

## 5. Known bugs and quirks not to reproduce

"Action" values (**Rec**): **Fix** (rebuild does it correctly); **Fix + emulate on import** (correct in the rebuild, but the optional AM importer may need to convert the legacy behaviour so imported projects look the same); **Drop** (feature or code path not carried over).

### 5.1 Audio and media

| # | Quirk in the original | Evidence | Conf. | Action |
|---|---|---|---|---|
| A1 | Clips with any speed ≠ 1 (constant or ramp) play **silent** in preview and export | [19 §6.2](19-media-decode-and-audio.md) | Confirmed | **Fix**: resample or time-stretch (Sonic), pitch mode per clip |
| A2 | Audio `loop` is ignored in the playback/export path | [19 §6.2](19-media-decode-and-audio.md) | Inferred | **Fix** |
| A3 | Mix is saturating int16 summation in track order: order-dependent clipping, no headroom or limiter | [19 §6.6](19-media-decode-and-audio.md) | Confirmed | **Fix**: float bus + limiter |
| A4 | Gain keyframes applied as 50 ms linear ramps regardless of easing | [19 §6.3](19-media-decode-and-audio.md) | Confirmed | **Fix**: per-sample (or 1 ms) gain from the eased track |
| A5 | Only linear sample-rate conversion in the main pipeline | [19 §6.5](19-media-decode-and-audio.md) | Confirmed | **Fix**: band-limited SRC |
| A6 | 24-bit PCM with channel remapping divides by 32767 | [19 §6.4](19-media-decode-and-audio.md) | Confirmed | **Fix** |
| A7 | Waveforms keep only the positive peak, ignore gain, memory-only cache | [19 §6.8](19-media-decode-and-audio.md) | Confirmed | **Fix**: absolute peak, optional gain view, disk cache |
| A8 | `MediaUriInfo` merge comparison looks inverted ("first write wins") | [19 §2.5](19-media-decode-and-audio.md) | Inferred | **Fix**: newest probe wins |
| A9 | `hasAnyAudio` ignores Text/Drawing with video fill while the audio path plays them | [14 §7](14-element-types-deep-dive.md), [19 §6.2](19-media-decode-and-audio.md) | Confirmed | **Fix**: one definition of "has audio" |
| A10 | `sceneTimeToMediaTimeMicros/Nanos` add `inTime` unscaled | [06 §6](06-keyframes-easing-animators.md) | Confirmed (bug status Unknown) | **Fix**: one typed time API |
| A11 | GL OOM always ends in an exception because the video-cache shrink is a no-op | [16 §8.4](16-rendering-pipeline.md), [16 §11](16-rendering-pipeline.md) | Confirmed | **Fix**: real eviction and quality fallback |
| A12 | No audio recording / voice-over | [19 §6.10](19-media-decode-and-audio.md) | Confirmed (absence) | Product decision (easy to add) |

### 5.2 GIF and export

| # | Quirk | Evidence | Conf. | Action |
|---|---|---|---|---|
| G1 | GIF delays shifted by one frame; first frame delay 0 (shown as ~100 ms by browsers) | [18 §2.3](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md) | Inferred | **Fix**: delay(k) = t(k+1) − t(k), last = frame duration |
| G2 | Transparency flag always set on palette index 255; a real colour can turn transparent | [18 §2.5](18-native-other-libs.md) | Inferred | **Fix**: ≤ 255 colours + reserved index, or no transparency |
| G3 | Native GIF errors never reach Java; file left truncated | [18 §2.4](18-native-other-libs.md) | Confirmed | **Fix**: surface errors, delete partial file |
| G4 | Full-canvas frames with a local palette every frame; no dithering option | [18 §2.4–2.5](18-native-other-libs.md) | Confirmed | **Fix**: frame differencing, palette reuse, optional dithering |
| G5 | `idrInterval` in `ExportParams` is not forwarded (always 1 s) | [20 §3.2](20-export-pipeline.md) | Confirmed | **Fix**: honour the setting |
| G6 | `VIDEO_3GPP`, `VIDEO_WEBM`, `M4A` declared but throw | [20 §3.1](20-export-pipeline.md) | Confirmed | **Drop** or implement deliberately (M4A audio-only export is cheap) |
| G7 | Cache key uses Kotlin `toString()` of params | [20 §4.5](20-export-pipeline.md) | Confirmed | **Fix**: canonical serialisation |
| G8 | Export-cache pruner's "keep" branch appears to fall through to delete | [08 §9](08-storage-packages-backup.md) | Inferred | **Fix** |
| G9 | No user-selectable range, audio on/off or transparency in the export sheet | [20 §2.3](20-export-pipeline.md) | Confirmed | Product decision (cheap to add: range, mute, alpha for PNG/ProRes-like) |

### 5.3 Scripting

| # | Quirk | Evidence | Conf. | Action |
|---|---|---|---|---|
| S1 | JS timeouts only log; the call keeps waiting forever; no `TerminateExecution` | [15 §7.1](15-scripting-v8.md) | Confirmed | **Fix**: interrupt handler, budget, fallback |
| S2 | A JS exception kills the JS thread; the caller hangs; no fallback rendering | [15 §7.4](15-scripting-v8.md) | Inferred | **Fix**: catch per call, render unscripted, badge layer |
| S3 | One permanent thread + isolate per effect id and shape id, never released | [15 §7.1](15-scripting-v8.md) | Confirmed | **Fix**: shared worker, context LRU |
| S4 | 5,000-entry memo cleared all at once, unsynchronised across threads, deep-hashes whole scenes | [15 §4.5](15-scripting-v8.md) | Confirmed / Inferred race | **Fix**: bounded LRU keyed by revisions |
| S5 | Default-outline and default-handle caches are read but never written | [15 §8.1](15-scripting-v8.md) | Confirmed | **Fix** (moot with native shapes) |
| S6 | Built-in scripts receive the original element, discarding earlier JS changes in the same pass | [15 §6](15-scripting-v8.md) | Confirmed in decompile, intent Unknown | **Fix**: always chain the working copy |
| S7 | `morphpath` samples both paths with the first path's length; swapped `atan2`; open result | [15 §6.6](15-scripting-v8.md) | Confirmed | **Fix**; **emulate on import** only if fidelity matters |
| S8 | `shakeparts` vertical shake scaled by nesting depth / 10 (zero at depth 0) | [15 §6.2](15-scripting-v8.md) | Confirmed | **Fix**; emulate on import if needed |
| S9 | `movealongpath` v1/v2 evaluate the path layer at the *child's* normalised time and use the previous layer by index | [15 §6.3–6.4](15-scripting-v8.md) | Confirmed | **Fix**: explicit path-source reference with proper time mapping (as v3 does) |
| S10 | `AM.triangle` leaves −1..1 for x < −0.75 (truncating modulo) | [15 §3](15-scripting-v8.md) | Confirmed | **Fix**: floored modulo |
| S11 | Multi-chunk script/text bodies joined with `" '"` | [15 §2.1](15-scripting-v8.md), [07 §4.7](07-project-xml-format.md) | Confirmed | **Fix** |

### 5.4 Text, shapes and rendering

| # | Quirk | Evidence | Conf. | Action |
|---|---|---|---|---|
| R1 | `JUSTIFY` alignment throws `NotImplementedError` in render paths | [14 §2.1](14-element-types-deep-dive.md) | Confirmed | **Fix**: implement justify |
| R2 | Extra `+1°` rotation in component-anchored text animator | [14 §2.4](14-element-types-deep-dive.md) | Unknown | **Fix**; emulate on import only if confirmed |
| R3 | Text laid out at font size × 3 (hidden scale) | [14 §2.1](14-element-types-deep-dive.md) | Confirmed | Use real units; **emulate on import** by converting size |
| R4 | Skew: GPU uses `tan(skew)`, CPU `Matrix.preSkew` uses the raw value | [05 §6.1](05-scene-model.md) | Confirmed | **Fix**: one convention (radians → tan) |
| R5 | `Transform.getInverse` is a component-wise approximation, not a matrix inverse | [05 §6.1](05-scene-model.md) | Confirmed | **Fix**: real inverse |
| R6 | Round rectangles throw in the vector path | [16 §6](16-rendering-pipeline.md) | Confirmed | **Fix** |
| R7 | 4-bit stencil winding wraps after 15 overlaps | [17 §4.3](17-native-nanovg.md) | Confirmed | **Fix**: full 8-bit winding or coverage masks |
| R8 | Per-draw debug logging and a depth clear on every NanoVG flush | [17 §4.5](17-native-nanovg.md) | Confirmed | **Drop** |
| R9 | Two sweep-gradient conventions 180° apart (fill vs texture fill) | [10 §1.3](10-other-assets.md) | Confirmed | **Fix**: one convention; emulate on import |
| R10 | Linear and radial gradients apply `smoothstep` (eased ramps) | [10 §1.3](10-other-assets.md) | Confirmed | Product choice: offer linear ramps by default; keep eased as an option for imported projects |
| R11 | `grad_tex2d_radial/sweep` shaders do not compile (orphans) | [10 §1.3](10-other-assets.md) | Confirmed | **Drop** |
| R12 | Effect `<pass blend>` parsed but ignored | [09 §6.1](09-effects-xml-format.md) | Confirmed | **Fix**: honour blend per pass in own format |
| R13 | `srcType="user"` textures throw | [09 §4.2](09-effects-xml-format.md) | Confirmed | **Fix**: user-media texture parameters |
| R14 | No per-effect fallback on shader compile failure | [16 §11](16-rendering-pipeline.md) | Confirmed | **Fix** |
| R15 | Nested scene with fill type NONE or MEDIA draws nothing | [14 §6.1](14-element-types-deep-dive.md) | Confirmed | **Fix**: disallow or define; migrate on import |
| R16 | `boundsOverLifetime` samples only transform keyframe times (misses scripts/animators/parents) | [14 §11](14-element-types-deep-dive.md) | Confirmed | **Fix**: per-frame sampling or analytic bounds |
| R17 | Hit test truncates coordinates; text and drawings hit by bounding box | [14 §11](14-element-types-deep-dive.md) | Confirmed | **Fix**: float coords, alpha/glyph hit test |
| R18 | Stroke width ignores element scale | [14 §3.4](14-element-types-deep-dive.md) | Inferred | Product choice: make "scale strokes" a stroke option |
| R19 | `<glow>`, inner shadow, centred shadow and non-centred path stroke parse into `NotImplementedError` | [07 §4.3, §4.5](07-project-xml-format.md), [05 §5](05-scene-model.md) | Confirmed | **Fix**: implement glow and inner shadow as decorations |
| R20 | Spinner `snap`/`logscale`/`valueOrigin` and xyz `step`/`ticks` ignored | [09 §4.1](09-effects-xml-format.md) | Confirmed | **Fix**: consistent control attributes |
| R21 | MASK/EXCLUDE on opaque targets repaint background via special programs (fragile) | [16 §5.3](16-rendering-pipeline.md), [14 §10.2](14-element-types-deep-dive.md) | Confirmed / Inferred | **Fix**: render mattes into an alpha-capable intermediate, then composite |

### 5.5 Document, format and storage

| # | Quirk | Evidence | Conf. | Action |
|---|---|---|---|---|
| D1 | Unchecked exceptions escape the parser (NumberFormat, IndexOutOfBounds, NoSuchElement, NotImplemented) | [07 §1.2](07-project-xml-format.md) | Confirmed | **Fix**: one error type with position |
| D2 | `#rrggbb` colours read with alpha 0 | [07 §2.2](07-project-xml-format.md) | Confirmed | **Fix**; importer treats 6 digits as opaque |
| D3 | Colour write truncates `(int)(c·255)` | [07 §2.2](07-project-xml-format.md) | Confirmed | **Fix**: round, or store floats |
| D4 | Two default sets (constructor vs XML load) | [05 §5](05-scene-model.md) | Confirmed | **Fix**: one default set; importer applies AM's |
| D5 | Upgrader step 106 discards its result | [07 §5.2](07-project-xml-format.md) | Inferred | Irrelevant to own format; importer treats as no-op |
| D6 | Legacy tag values without `+` load as NONE | [07 §2.7](07-project-xml-format.md) | Inferred | Importer maps both spellings |
| D7 | Null objects serialise the camera `type` attribute | [05 §4.4](05-scene-model.md) | Confirmed | **Drop** |
| D8 | Keyframes stored unsorted and found by linear scans | [06 §3.1](06-keyframes-easing-animators.md) | Confirmed | **Fix**: sorted, binary search |
| D9 | `ElasticEasing.attack` and `CyclicEasing.reserved` unused; `smoothedVector2DAtTime` unreachable; Vector2D "location" animators cannot apply to 3D location | [06 §3.5, §4.3, §5.2](06-keyframes-easing-animators.md) | Confirmed | **Fix**: design parameters that all do something; real spatial (motion-path) interpolation |
| D10 | `fpsStringFromFPHS` returns `""` for negative remainders | [06 §2](06-keyframes-easing-animators.md) | Confirmed | **Fix**: rational frame rates |
| D11 | Package media name quirk `name..jpg`; extraction condition likely inverted | [08 §5.2–5.3](08-storage-packages-backup.md) | Confirmed / Inferred | **Fix** |
| D12 | Undo history unbounded | [11 §4.1](11-editor-architecture.md) | Confirmed | **Fix**: byte budget |
| D13 | Import entry trusts MIME; `.amproj` VIEW and custom-scheme intents end in "Unsupported file type"; import never opens the editor | [02 §5.2](02-manifest-and-components.md), [04 §9](04-onboarding-home-projects.md) | Confirmed / Inferred | **Fix**: content sniffing, open imported project |
| D14 | Zip-slip guard disabled | [03 §3](03-startup-and-di.md) | Confirmed | **Fix** |
| D15 | `am-internal:///` URIs in bundled presets have no resolver | [08 §5.4](08-storage-packages-backup.md) | Unknown | **Drop** (own presets reference bundled assets explicitly) |

### 5.6 App, UI and services

| # | Quirk | Evidence | Conf. | Action |
|---|---|---|---|---|
| U1 | Phase-1 initializers block the main thread (`runBlocking`) | [03 §3](03-startup-and-di.md) | Confirmed | **Fix** |
| U2 | Device-caps DB ignored before 2022-03-18 (clock guard) | [03 §8.2](03-startup-and-di.md) | Confirmed | **Drop** |
| U3 | RTL play bar layout lacks views the binding requires (latent crash) | [11 §8.1](11-editor-architecture.md) | Inferred | **Fix**: Compose with RTL tests |
| U4 | Global mutable state shared across threads without synchronisation (timeline drag state, render stats, script caches) | [12 §8](12-timeline-and-playback.md), [15 §4.5](15-scripting-v8.md) | Confirmed / Inferred | **Fix**: state through the store/actor only |
| U5 | No magnetic timeline snapping in readable code | [12 §5.1](12-timeline-and-playback.md) | Unknown (PairIP) | **Fix**: add snapping with a toggle |
| U6 | Staff flag is `true` until auth initialises | [09 §3.4](09-effects-xml-format.md), [22 §2.3](22-account-iap-monetization.md) | Confirmed | **Drop** (server-side roles) |
| U7 | Client sends trust-relevant values (`acctTestMode`, `benefits`, `sig`) | [23 Rebuild notes](23-backend-network-analytics.md) | Confirmed | **Fix** |
| U8 | Chooser-result callback appears never invoked (decompile artefact?) | [21 §2.2](21-share-and-links.md) | Inferred | **Fix**: test the callback path |
| U9 | Typeface fetch can block a render for up to 15 s | [14 §2.1](14-element-types-deep-dive.md) | Confirmed | **Fix**: resolve fonts before rendering |
| U10 | Analytics/finalizer log tag copy-paste ("NanoVG" for GIF) | [18 §2.2](18-native-other-libs.md) | Confirmed | Trivial; **Fix** |

---

## 6. Open unknowns from [99-roadblocks](99-roadblocks.md), with resolutions

Resolution types (**Rec**): **D** = design decision (the rebuild defines its own behaviour, no need to know the original); **E** = runtime experiment (observe the stock app's *outputs* as an ordinary user, e.g. export a project and read the saved file; only worth doing when the AM importer needs parity); **I** = ignore (irrelevant to the rebuild).

Runtime experiments should be limited to observing files and pixels the stock app produces for the team's own test projects. No circumvention of protection is needed or recommended ([24 Scope & sources, "Boundary"](24-protection-and-mod.md#scope--sources)).

The ID column gives the stable row ID in the consolidated [99 master table](99-roadblocks.md#master-table); Status is the status recorded there. Rows marked **Resolved** no longer hide original behaviour: the owning doc § documents it, so the recommendation stands as a design choice and the documented behaviour is available as a reference for the AM importer. Some IDs appear twice where 99 merged rows logged by two waves. These 99 IDs are a separate series from the rendering-quirk numbers in §5.4 (cited there and below as "§5.4 R*n*").

### 6.1 Main table

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R1 | Bodies of EditActivity, Persist, MainActivity, SceneKt, TimelineLayoutManager, SceneExporterKt stubs | D | Unrecoverable-static | Redesign UI wiring from the documented models; reimplement small pure helpers (ids, traversal, time) from their contracts |
| R2 | 510 encrypted effects | I | Unrecoverable-static | Never use (§3, §4) |
| R3 | Stripped native libraries | D | Partial | Use upstream NanoVG/giflib or own code (§2.9, §2.18) |

### 6.2 From docs 05–06

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R4 | `TimeKt` (21 stubs) rounding | D (+E for importer) | Partial | Define own integer frame maths with rational fps and document rounding; for import, verify on 3–4 frame rates by exporting test projects |
| R1 | `SceneKt` (99 stubs) | D | Unrecoverable-static | Own traversal/update/id helpers |
| R5 | `TimeMappingKt.interpolatedKeyframes` sampling | D | Resolved-smali | Own speed-curve integration (analytic for linear, adaptive sampling for Bézier). **Resolved-smali**: the original behaviour is now documented ([06 §8.3](06-keyframes-easing-animators.md)), usable as a reference for importer parity |
| R6 | `EXCLUDE` / `FilledSquare` ids, `infoUpdated` attribute | E (importer only) | Needs-runtime-check | Save a test project in stock AM using these features and read the XML; otherwise accept both likely spellings |
| R7 | `smoothedVector2DAtTime` reachability | D | Resolved-smali | Implement real spatial Bézier motion paths as a rebuild feature. **Resolved-smali** for the body ([06 §3.5](06-keyframes-easing-animators.md)); reachability stays open (no readable caller) |

### 6.3 From docs 01–03

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R8 | PairIP `attachBaseContext`/`getPackageName` | I | Unrecoverable-static | Not part of the rebuild |
| R9 | Mod providers and activity | I | Unrecoverable-static | Mod only |
| R10 | `td9/C17189vd` MonorepoInitializer body | D | Unrecoverable-static | Own setup initializer (remote config, analytics identity, consent) |
| R11 | `C7838ci` MainViewModel and intent helpers | D | Unrecoverable-static | Own routing (§2.1) |
| R12 | Missing ad manifest components | I | Unrecoverable-static | No ads in v1 |

### 6.4 From docs 09–10

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R13 | Effect-browser category predicates | D | Partial | Category is an explicit field in own definitions |
| R14 | Effect signature comparison | D | Partial | Signed bundle verified at load (§2.6) |
| R2 | Mod effect thumbnails and content | I | Unrecoverable-static | Not used |
| R15 | `srcType="user"` textures | D | Partial | Implement user-media texture params (§5.4 R13) |
| R16 | Missing raw videos and sample media | D | Unrecoverable-static | Produce own onboarding and sample content |
| R17 | Renamed resource names | D | Resolved-other | Fresh resources. **Resolved-other**: the original behaviour is now documented ([24 §3.6](24-protection-and-mod.md), [13 §3.1](13-property-panels-and-tools.md), [12 §2.1](12-timeline-and-playback.md)), usable as a reference for importer parity |

### 6.5 From docs 07–08

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R18 | `hasUniqueIds`/`uniquifyIds`/`externalMediaSequence`/`copyUpdatingElement` | D | Unrecoverable-static | Own: max+1 id repair with `parent` remap; explicit media inventory function |
| R19 | Effect attribute literals / writer constants | E (importer only) | Partial | Read stock-saved XML samples; already cross-checked against 275 samples ([07 §4.6](07-project-xml-format.md)) |
| R20 | Upgrader step 106 | D | Partial | Importer treats it as a version bump |
| R1 | Persist accessors | D | Unrecoverable-static | Own settings schema (§2.23) |
| R21 | Encrypted pref defaults and Intent keys | D | Needs-runtime-check | Own names and defaults |
| R22 | `am-internal:///` URIs | I | Unrecoverable-static | Not used |
| R23, R24, R25 | JADX region-overflow methods (`MissingMediaResolver`, cloud cleanup, name generator) | D | Resolved-smali | Own relink dialog, own upload cleanup, own unique-name generator. **Resolved-smali**: the original behaviour is now documented ([08 §5.5](08-storage-packages-backup.md), [08 §8.2](08-storage-packages-backup.md), [08 §5.2](08-storage-packages-backup.md)), usable as a reference for importer parity |
| R26 | XOR-hidden constants (400 ms debounce, size 16..4096, fphs 1200..192000) | D | Needs-runtime-check | Choose own limits (keep similar values as starting points) |

### 6.6 From docs 14–15

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R27 | `renderGeneralElementSelectionAndEditMode` | D | Resolved-smali | Design own gizmos (transform box, pivot, motion path). **Resolved-smali**: the original behaviour is now documented ([14 §11](14-element-types-deep-dive.md), [16 §7](16-rendering-pipeline.md)), usable as a reference for importer parity |
| R28 | `TextElementTypeImpl.render` vector/bitmap trigger | D | Resolved-smali | Own rule: raster cache for plain fills at ≤ 2× scale, outlines otherwise. **Resolved-smali**: the original behaviour is now documented ([14 §2.2, §2.4](14-element-types-deep-dive.md)), usable as a reference for importer parity |
| R29 | MASK/EXCLUDE on opaque targets | D | Resolved-other | Own matte pipeline (§5.4 R21). **Resolved-other**: the original behaviour is now documented ([14 §10.2](14-element-types-deep-dive.md), [16 §5](16-rendering-pipeline.md)), usable as a reference for importer parity |
| R30 | Free-path knot gestures | D | Unrecoverable-static | Design own path editor (add/delete/convert/drag) |
| R31 | `runScriptsInternal` control flow | D | Resolved-smali | Own script pass semantics (§2.11). **Resolved-smali**: the original behaviour is now documented ([15 §4.2](15-scripting-v8.md)), usable as a reference for importer parity |
| R2 | Scripts in encrypted effects | I | Unrecoverable-static | Not used |
| R33 | Javet/V8 build | I | Partial | QuickJS (§2.11) |
| R32 | JS failure behaviour | D | Resolved-smali | Timeouts, catch, fallback (§5.3 S1–S2). **Resolved-smali**: the original behaviour is now documented ([15 §7.4](15-scripting-v8.md)), usable as a reference for importer parity |

### 6.7 From docs 12–13

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R34 | TimelineLayoutManager maths (zoom limits, ticks, snapping) | D | Unrecoverable-static | Own design: zoom 1 px/frame … whole project in view; adaptive tick levels; magnetic snapping |
| R35 | EditActivity timeline/player glue | D | Unrecoverable-static | Store + player actor (§2.4, §2.14) |
| R36 | Audio clock anchoring | D | Partial | `AudioTimestamp`/Oboe timestamp anchoring (§2.14) |
| R37 | AudioThumbnailView constants | D | Resolved-other | 5 s chunks, ~960 peaks/s as a starting point ([19 §6.8](19-media-decode-and-audio.md)). **Resolved-other**: the original behaviour is now documented ([19 §6.8](19-media-decode-and-audio.md)), usable as a reference for importer parity |
| R38 | ElementEdit / Effects / ProjectSettings fragments | D | Unrecoverable-static | Own panels from data model (§2.16) |
| R17 | Renamed layout/menu resources | I | Resolved-other | Fresh UI. **Resolved-other**: the original behaviour is now documented ([24 §3.6](24-protection-and-mod.md), [13 §3.1](13-property-panels-and-tools.md), [12 §2.1](12-timeline-and-playback.md)), usable as a reference for importer parity |
| R39, R53 | Effect browser, template-import, preset-preview hosts, audio bucket fragment | D | Unrecoverable-static | Own MVI screens |

### 6.8 From docs 16–17

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R40 | Backing-store trigger loop | D | Resolved-smali | Explicit render-graph rule: allocate a backdrop when any visible layer reads it. **Resolved-smali**: the original behaviour is now documented ([16 §4.2](16-rendering-pipeline.md)), usable as a reference for importer parity |
| R41 | Legacy video texture cache | I | Resolved-smali | Dead code. **Resolved-smali**: the original behaviour is now documented ([19 §3.6](19-media-decode-and-audio.md), [16 §8.4](16-rendering-pipeline.md)), usable as a reference for importer parity |
| R42 | NanoVG tessellator internals | D | Partial | Upstream NanoVG or own rasteriser |
| R43 | 23 undeclared JNI exports | I | Unrecoverable-static | Unreachable |

### 6.9 From docs 04 and 11

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R44 | EditActivity wiring (onCreate, handlers, popups, clipboard) | D | Unrecoverable-static | Own editor screen design |
| R45 | MainActivity tab factories, project actions, intent dispatch | D | Unrecoverable-static | Own home and routing |
| R46 | CreateProject size maths, premium limits, default names | D | Partial | Own: short side × aspect, rounded to even, clamped by device caps; names "Project N" |
| R47 | Paste-style application | D | Partial | Own: copy selected categories, retime keyframes proportionally to target span |
| R48 | `C18716.m88076` strings | I | Unrecoverable-static | Mod |
| R49 | Prefs with no readers | I | Unrecoverable-static | Dead |

### 6.10 From docs 18–19

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R50 | giflib encoder internals | I | Resolved-other | Own GIF encoder (§2.18). **Resolved-other**: the original behaviour is now documented ([18 §2.4–§2.5](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md)), usable as a reference for importer parity |
| R51 | Encrypted strings in the probe | I | Needs-runtime-check | Own probe |
| R52 | `VolumeShaper` body (does parent gain/opacity scale audio?) | D | Partial | Rec: group gain multiplies child gain; opacity never affects audio |
| R53 | AudioListFragment | D | Unrecoverable-static | Own audio picker with MediaStore and preview |
| R54 | Audio `loop` in the playback path | D | Partial | Implement loop |
| R55 | Speed-changed audio silent | D | Resolved-other | Implement time-stretch. **Resolved-other**: the original behaviour is now documented ([19 §6.2](19-media-decode-and-audio.md)), usable as a reference for importer parity |
| R41 | Legacy texture and PTS caches | I | Resolved-smali | Dead. **Resolved-smali**: the original behaviour is now documented ([19 §3.6](19-media-decode-and-audio.md), [16 §8.4](16-rendering-pipeline.md)), usable as a reference for importer parity |

### 6.11 From doc 24

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R56 | Attribution of native stubs (stock PairIP vs mod) | I | Unrecoverable-static | Irrelevant |
| R57 | 20 `VMRunner.invoke` sites | I | Resolved-other | Upstream libraries. **Resolved-other**: the original behaviour is now documented ([24 §2.1](24-protection-and-mod.md)), usable as a reference for importer parity |
| R58 | Mod dialogs | I | Unrecoverable-static | Mod |
| R59 | `s.lame` / `s.qr` / `s.UmvMp4` | D | Partial | Use platform MP3 decoding, ZXing (Apache 2.0) for QR, platform muxer |

### 6.12 From docs 22–23

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R60 | `computeActiveLicenses` merge rules | D | Resolved-smali | Server computes entitlements; client merges only pending-verification purchases. **Resolved-smali**: the original behaviour is now documented ([22 §3.4](22-account-iap-monetization.md)), usable as a reference for importer parity |
| R61 | RewardedAdUnlockUseCase bodies | D | Partial | Own grant table `(project, feature, expiresAt)` |
| R62 | CrisperManager trigger/init | D | Partial | Own declarative policy engine (§2.21) |
| R63 | UI benefit checks discarded by the mod | D | Resolved-other | Real gates. **Resolved-other**: the original behaviour is now documented ([22 §12](22-account-iap-monetization.md)), usable as a reference for importer parity |
| R64 | SKU catalogue and benefits per SKU | D | Unrecoverable-static | Own catalogue on the server |
| R65 | Download callable name, alternative bucket | I | Unrecoverable-static | Own backend |
| R66 | Remote Config readers (`large_bg_watermark`, `extra_feed_content`) | I | Unrecoverable-static | Not needed |
| R67 | 10 event classes without `toString` | I | Partial | Own event catalogue |

### 6.13 From docs 20–21

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R68 | `SceneExporterKt` defaults (sample rate, channels, AAC bitrate, rounding) | D | Needs-runtime-check | Own: 48 kHz stereo, AAC-LC 192/128 kbit/s by size, sizes rounded to even |
| R69 | MP4 coroutine body (rotation, silent scenes) | D | Partial | Own: portrait rotation optional per encoder caps; silent scenes export without an audio track |
| R70 | `checkCanExport` thresholds | D | Partial | Own pre-flight (§2.17) using own device caps |
| R71 | ExportListFragment and dispatch (menu id → params) | D | Partial | Own export sheet |
| R72 | Encoder/muxer inner lambdas, audio feeder | D | Resolved-smali | Own encoder loop. **Resolved-smali**: the original behaviour is now documented ([20 §5.3–§5.4](20-export-pipeline.md)), usable as a reference for importer parity |
| R73 | `ChooserResultReceiver` callback | D | Resolved-smali | Own share callback with tests. **Resolved-smali**: the original behaviour is now documented ([21 §2.2](21-share-and-links.md)), usable as a reference for importer parity |
| R50 | GIF palette and disposal | D | Resolved-other | Own GIF encoder (§2.18). **Resolved-other**: the original behaviour is now documented ([18 §2.4–§2.5](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md)), usable as a reference for importer parity |

### 6.14 From the smali resolution passes and the verification pass

| ID | Unknown | Type | Status (99) | Recommendation |
|---|---|---|---|---|
| R74 | `redeemTokens` optional request field | D | Resolved-smali | Own redeem API. **Resolved-smali**: `region` is an Amazon marketplace domain ([22 §10](22-account-iap-monetization.md)) |
| R75 | `Asx/C0055w6.n()` SetupAppUseCase runner | D | Resolved-smali | Own setup initializer (§2.1). **Resolved-smali**: sequential, only a CRITICAL error fails ([03 §6.1](03-startup-and-di.md)) |
| R76 | Template media-replace trigger | D | Partial | Own placeholder-swap flow in template preview (§2.26) |
| R77 | Trackball / orientation canvas gesture caller | D (+E for parity) | Needs-runtime-check | Standard virtual trackball; confirm on device only if parity matters ([14 §8.5](14-element-types-deep-dive.md)) |
| R78 | `EXPORT_LOCK` holder | D | Unrecoverable-static | Mutex around the export job (§2.17) |
| R79 | Compose palette values | D | Needs-runtime-check | Own design tokens; the XML AppTheme palette is a starting point ([10 §8.2](10-other-assets.md)) |
| R80 | AlightButton style values | D | Unrecoverable-static | Own component styles |
| R81 | Tutorial locale fallback key | D | Partial | Fall back to `en` |
| R82 | Remote UI settings consumers (landingTab, export menu items) | D | Partial | Own settings defaults (§2.23) |
| R83 | Paywall unlock parser coroutine | D | Partial | Own unlock grant table (§2.21) |

---

## 7. Phased roadmap

No calendar dates. Each milestone has exit criteria that can be demoed. Arrows are hard dependencies.

```mermaid
flowchart LR
  M0["M0 Foundations<br/>modules, CI, :core:time,<br/>:core:model tracks + easing,<br/>test harness, GL bootstrap"]
  M1["M1 MVP: single layer → MP4<br/>one image or video layer,<br/>transform + opacity, GLES3 render,<br/>Surface encoder + muxer"]
  M2["M2 Multi-layer editor core<br/>layers, keyframes, store + undo,<br/>own format save/load, autosave,<br/>preview player (video only)"]
  M3["M3 Audio + A/V sync<br/>decode, mix, gain, speed,<br/>Oboe clock, audio in export"]
  M4["M4 Editor UI<br/>timeline, panels framework,<br/>add layers, gizmos, home list"]
  M5["M5 Vector + text<br/>vector rasteriser, shapes,<br/>parametric shapes, strokes,<br/>decorations, text engine, drawing"]
  M6["M6 Effects<br/>effect format + registry,<br/>shader runtime, passes,<br/>blend modes, masks, effects v1"]
  M7["M7 Composition depth<br/>groups + nesting, retime,<br/>camera, parenting, speed ramps,<br/>repeat / time effects"]
  M8["M8 Scripting<br/>QuickJS host, script effects,<br/>path-follow and morph built-ins"]
  M9["M9 Export suite<br/>GIF, PNG/JPEG still + sequence,<br/>export cache, save to gallery, share"]
  M10["M10 Platform features<br/>packages, import, optional AM importer,<br/>cloud backup, accounts, billing,<br/>analytics, settings"]
  M11["M11 Hardening + release<br/>device caps, adaptive preview,<br/>perf budgets, golden suite on device farm"]
  M0 --> M1 --> M2
  M2 --> M3
  M2 --> M4
  M2 --> M5
  M4 --> M5
  M5 --> M6
  M4 --> M6
  M6 --> M7
  M3 --> M7
  M6 --> M8
  M7 --> M8
  M1 --> M9
  M6 --> M9
  M3 --> M9
  M4 --> M10
  M9 --> M10
  M7 --> M11
  M8 --> M11
  M10 --> M11
```

| Milestone | Scope | Exit criteria | Main risks |
|---|---|---|---|
| M0 Foundations | Gradle modules, CI (unit + instrumented), `:core:time` (integer ms, rational fps), `:core:model` tracks, interpolators, easing families, EGL/GLES3 bootstrap on a test activity | Easing and time unit suites green; a triangle renders offscreen and reads back | Over-engineering the model before UI feedback |
| M1 MVP | One layer (image or video) with static transform/opacity; decoder for one video; renderer single pass; MP4 H.264 export at project fps; no audio | Exported MP4 frame count and PTS exact; golden frames at 3 times match | Encoder quirks on first devices |
| M2 Editor core | Multiple layers, keyframes on transform/opacity, store + snapshot undo, own JSON format with migrations, atomic autosave, preview player with vsync and frame scheduling | Edit → save → kill → reopen restores; scrub shows exact frames; undo/redo property tests | Decoder pool under several video layers |
| M3 Audio | Audio layers and video audio, gain tracks, mix with limiter, speed with Sonic, loop, Oboe output, audio-master clock, AAC export | A/V sync tests within ±1 frame preview and ±half frame export; speed-changed clips audible | Clock anchoring across devices and Bluetooth |
| M4 Editor UI | Timeline (move, trim, keyframe drag, reorder, multi-select, snapping), panel framework, add-layer flow, transform gizmos, project list and create screen | Usability walkthrough; Compose screenshot tests | Gesture conflicts; scope creep |
| M5 Vector + text | Vector rasteriser with clip masks, freeform paths, ~15 parametric shapes, strokes with caps/joins/end decorations, borders/shadow/glow, text with fonts, justify, spacing, drawing layers with brush/eraser | Golden frames for shapes and text; path editor works | Text determinism; AA quality |
| M6 Effects | Own effect format, build-time bundle, registry, shader runtime with prelude, passes/buffers/iterations, blend modes (fixed + backdrop), clipping masks and mattes, effects v1 (40–60), effects panel | Each effect has golden frames and parameter-range tests | Content effort; GPU driver bugs |
| M7 Composition depth | Groups/nesting with precompose modes, retime methods, camera (perspective scale, fog, focus blur), parenting, speed ramps, repeat and time effects, text animator | Nested-render goldens; retime tables match spec | Performance of deep nesting |
| M8 Scripting | QuickJS host with budgets, script effect API, native path-follow/morph/shake built-ins | Timeout and exception tests; script effects goldens | JNI binding maintenance |
| M9 Export suite | GIF, PNG/JPEG stills and sequences, transparent PNG, export cache, preview screen, save to MediaStore, share | GIF delay and palette tests; export matrix on device farm | Long exports killed by OS |
| M10 Platform | Packages (own format), import (files, links), optional AM importer (counsel gated), cloud backup, sign-in, billing and entitlements, analytics, settings, remote flags | End-to-end purchase/restore in test track; package round trip | Backend scope; policy compliance |
| M11 Hardening | Device capability benchmark, adaptive preview resolution, memory budgets, crash-free sessions target, performance budgets, accessibility, localisation | Release candidate criteria met on the device matrix | Fragmentation |

---

## 8. Testing and validation strategy

### 8.1 Layers of testing

| Layer | What | Tools (**Rec**) |
|---|---|---|
| Pure unit (JVM) | Time maths, frame conversions, easing curves, keyframe evaluation, interpolators (incl. slerp), speed-curve integration and inversion, retime methods, trimming remap, parenting, camera projection, parameter accumulation, enable-target visibility, reducers, undo batching | JUnit 5 / Kotest, property-based tests (Kotest property or jqwik) |
| Format | Round trip, migrations, fuzzing, error positions | Kotest, Jazzer (coverage-guided fuzzing) |
| GPU golden frames | Renderer output for fixture compositions | Instrumented tests on emulator (SwiftShader) + device farm (Firebase Test Lab) |
| Media | Decode seek accuracy, export container checks, A/V sync | Instrumented tests, `MediaExtractor`/ffprobe analysis in CI |
| UI | Panels, timeline gestures, screens | Compose UI tests, Roborazzi/Paparazzi screenshot tests |
| Performance | Preview frame times, export speed, memory | Macrobenchmark, Perfetto traces, custom counters |
| Robustness | Kill-during-save, low storage, missing media, GL OOM, script timeouts | Instrumented chaos tests |

### 8.2 Golden-frame tests

1. **Fixtures** are compositions authored by the team in the native format (never AM assets): one fixture per feature (each blend mode, each easing on a moving square, each shape and stroke option, text alignments including justify, masks and clip groups, nested precompose modes, camera fog/focus, each effect at default and extreme parameters).
2. **Determinism**: bundle test fonts; seed all noise; fixed frame rates; render at fixed sizes (e.g. 256×256 and 1080×1920); disable adaptive downscaling; use `highp`.
3. **Comparison**: per-pixel maximum channel delta plus a perceptual score (SSIM or FLIP). Tolerances per backend: tight on SwiftShader (CI reference), looser per GPU family on the device farm. Store goldens per backend; regenerate only through a reviewed command.
4. **Coverage gate**: every effect definition must ship with at least one golden fixture and a parameter-sweep smoke test (compile + render at min/max of each parameter without GL errors).
5. **Preview = export check**: render the same fixture through the preview path and the export path (decode the MP4 frame) and compare within encoder tolerance.

### 8.3 Format round-trip tests

- `decode(encode(doc)) == doc` for generated documents (property-based generator over the model).
- `encode` is byte-stable (canonical output) across runs and locales (`Locale.setDefault` to `de`, `ar`, `tr` in tests).
- Every migration step has before/after fixtures; reject documents newer than `currentVersion` with a typed error.
- Fuzzing: random byte mutations and structural mutations must yield `Failed(FormatError)`, never another exception, never a hang.
- Package tests: zip-slip entries, duplicate names, missing manifest, hash mismatch, oversized entries.
- **AM importer (if built)**: a conformance corpus of projects the team creates in the stock app for its own testing (kept out of the public repository unless counsel approves), covering every `ffver`, element type, easing string, animator, edge decoration and retime method from [07](07-project-xml-format.md); assert structural mapping plus a rendered comparison against screenshots/exports taken from the stock app with documented tolerances. Unit-level fixtures can be hand-written from the specification in [07 §6](07-project-xml-format.md).

### 8.4 A/V sync tests

1. **Synthetic sync project**: a white flash frame every 1.000 s and a 1 kHz 10 ms beep at the same timeline times, at 24, 29.97, 30 and 60 fps, plus a variable-speed variant (speed ramp) and a nested-group variant.
2. **Export check**: decode the exported MP4; detect flash frames (luma threshold) and beep onsets (energy threshold on PCM); assert |video PTS − audio onset| ≤ half a frame duration for every event, and no drift over a 10-minute export. Account for AAC encoder priming (edit list) when reading audio.
3. **Preview check**: an instrumented build logs, for each presented frame, the audio clock time and the frame's timeline time (and `Choreographer` vsync); assert the offset stays within one display frame plus the reported output latency, on wired and Bluetooth outputs.
4. **Seek and loop**: repeated seeks and loop boundaries do not leave audio running ahead; scrubbing renders exact frames.
5. **Speed audio**: time-stretched clips keep their duration within one audio buffer and their pitch within a tolerance in "preserve pitch" mode.

### 8.5 Other targeted checks

| Area | Check | Source / spec ref |
|---|---|---|
| Export container | Frame count = ⌈duration·fps⌉ for the range; strictly increasing PTS; rotation metadata; codec, size, bitrate within encoder clamps; file plays in Media3 and in a desktop player | [20 §5.3–§5.4](20-export-pipeline.md), [20 §3.2](20-export-pipeline.md); §2.17 |
| GIF | Decode back: frame count, per-frame delays (G1), palette ≤ 256, transparency only when requested, loop extension present | [20 §5.5](20-export-pipeline.md), [18 §2](18-native-other-libs.md); §2.18, §5.2 |
| Storage crash safety | Kill the process at each step of the save algorithm; reopening always yields the previous or the new document, never a corrupt one | [08 §2.1](08-storage-packages-backup.md), [11 §7.1](11-editor-architecture.md); §2.2 |
| Scripting | Infinite loop is interrupted within budget; exceptions fall back to the unscripted layer; no thread leak after 1,000 effects created/destroyed | [15 §7.1](15-scripting-v8.md), [15 §7.4](15-scripting-v8.md); §2.11, §5.3 |
| Memory | Texture pool stays within budget under deep nesting and many effects; undo stays within its byte budget | [16 §8](16-rendering-pipeline.md), [11 §4](11-editor-architecture.md); §2.4, §2.8 |
| Performance budgets | Preview ≥ 30 fps for a reference project on a mid-range device at divisor ≤ 2; export ≥ 1× real time for 1080p30 reference | [12 §7.4](12-timeline-and-playback.md), [16 §10](16-rendering-pipeline.md); §2.14, §2.17 |
| Device matrix | A device farm (candidate option: Firebase Test Lab or similar) across Adreno, Mali, PowerVR, Xclipse; Android 8–16; low-RAM devices | [03 §8](03-startup-and-di.md), [01 §1](01-overview.md); §2.24 |

---

## Rebuild notes

The ten decisions that matter most (**Rec**):

1. **Keep the engine concepts, not the code:** immutable composition tree, normalised keyframe time, destination-key easing, declarative effects, premultiplied layer compositing, audio-master clock, one frame mapping shared by preview and export.
2. **Own native format** (versioned JSON) with migrations and a strict error model; AM import optional, late and counsel-gated (§3).
3. **Original effect library** authored clean-room; never ship or port AM shaders, scripts, effect XML or assets.
4. **GLES3 render backend behind an interface**, with a render graph per frame; Vulkan later if needed.
5. **NanoVG-class vector rasteriser** with an explicit clip-mask API; replaceable.
6. **Own media engine on MediaCodec** with a decoder pool and GOP-aware seeking; Media3 used for extractors and muxing utilities.
7. **Float audio bus, real SRC and time-stretch, Oboe output**; fix the silent speed-changed audio.
8. **QuickJS** with real timeouts; parametric shapes native in Kotlin.
9. **Server-authoritative entitlements**, Play Billing directly, declarative paywall policy, ads optional.
10. **Testing from day one:** golden frames, format round trips, A/V sync harness, device farm.

## Open questions

These need a product or business decision before or during planning:

1. **Platform scope.** Android only, or Kotlin Multiplatform with iOS later? (Affects whether `:core:*` must avoid JVM-only libraries and whether text/vector should be HarfBuzz/own rasteriser from the start.)
2. **Minimum SDK.** The original supports API 24 ([01 §1](01-overview.md)). API 26+ simplifies fonts, `ImageDecoder` needs 28, AAudio is best on 27+.
3. **AM project import:** in or out of the first public release? Requires counsel review (§3.4).
4. **Effect library v1 scope:** which 40–60 effects first, and who authors them?
5. **Backend:** Firebase versus own (Supabase, custom); this decides cloud backup, sharing, accounts and analytics vendors.
6. **Business model:** subscription tiers, which benefits are premium, whether ads and rewarded unlocks exist at all.
7. **Colour pipeline:** match AM-style gamma-space blending (faithful look) or move to linear-light / HDR (better quality, different look)?
8. **Templates and community sharing:** in scope for v1 (needs moderation, storage and link service) or later? Also whether a server-driven home feed and tutorials area exist. Scope of both is laid out in §2.26; §4 lists them as optional.
