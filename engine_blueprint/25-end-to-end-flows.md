# 25. End-to-end flows

## Scope & sources

This document stitches the subsystem docs (01–24) into user-journey walkthroughs. Each walkthrough has a Mermaid `sequenceDiagram` and a numbered step table with the columns **step, component (role + obf path), data in → out, doc reference, confidence**. It adds no new subsystem detail of its own; where a step crosses a doc boundary, the hand-off was checked against the JADX sources and the check is cited. The last section lists contradictions found between docs and which side the source supports.

Sources:

- Primary evidence: the blueprint docs, cited as `[NN §x](NN-file.md)`.
- Spot checks, paths relative to `analysis/ultra-motion-6.6.6/jadx/sources/`: `com/alightcreative/app/motion/scene/liveshape/LiveShapeKt.java:98-125`, `HI0/afx.java:41-46`, `p113LM/Wre.java:75-377` (XOR string pool decoded with a read-only script), `com/alightcreative/app/motion/activities/C7627VS.java:904-1204`, `p103KC/C1726Q.java:254-290`, `com/alightcreative/account/C7428n.java:2945-2946,4034,4112-4115`, `p056Fg/afx.java:2371-2386`, `com/alightcreative/importer/xml/p287ui/C8250w6.java:37-152`, `r53/InterfaceC16664aC.java`, `r53/C16659C.java:332-348`, `p160Qk/AbstractC2767r.java:122-172`, `xAo/rv6.java:10`, `com/alightcreative/app/motion/activities/main/MainActivity.java:812-822`, `f0P/C14104ZJ.java:147`, `f0P/C14280tC.java:48`, `p177Si/fuX.java:1783,1808-1824`, `apktool/lib/*`.

Conventions:

- Confidence uses **C** (Confirmed), **I** (Inferred) and **U** (Unknown). A step inherits the weakest confidence of the evidence it depends on. Most **I** steps sit on a PairIP stub ([24 §2.3](24-protection-and-mod.md)), mainly in `EditActivity` (619 stubs) and `MainActivity` (326).
- Times are integer ms on the timeline, fps is stored as `fphs = fps × 100`, and keyframe times are fractions of the element's lifetime ([06 §2](06-keyframes-easing-animators.md)).
- `SH` is `SceneHolderImpl`, `PH` is `ProjectHolder (p113LM/Wre)`, `UM` is `UndoManager (LdY/C2066j)`, `SP` is `ScenePlayer (p177Si/fuX)`.

---

## 1. Cold start → home screen

```mermaid
sequenceDiagram
  autonumber
  participant OS as Android (ActivityThread)
  participant PA as pairip.Application (manifest)
  participant MOD as Mod layer (p369k, s.* providers)
  participant PR as SDK providers (Firebase, FileProvider, startup)
  participant AMA as AlightMotionApplication
  participant DAG as Hilt SingletonC (IvA/AbstractC1497qz)
  participant P1 as Phase-1 initializers (td9/*)
  participant BG as Loader threads
  participant MA as MainActivity
  participant VM as MainViewModel (main/C7838ci)
  participant SET as AppSetupFragment (p357i6)
  participant P2 as SetupAppUseCase (Asx/C0055w6)
  participant CAP as CapabilityChecker (p358j/C15137Ml)
  participant HOME as HomeFragment (D3C/C0398Ml)
  participant PLR as ProjectListRefresher (project/AbstractC7992j)
  OS->>PA: class load chain (mod clinit, StartupLauncher, loadLibrary pairipcore)
  OS->>PA: attachBaseContext (native, PairIP)
  OS->>MOD: s.* providers (initOrder 2^31-1, 2^31-2, 100, 99)
  OS->>PR: FirebaseInitProvider, AuthUi, FileProvider, Facebook, androidx-startup
  OS->>AMA: onCreate (restored body)
  AMA->>DAG: build component, inject iapManager + 13 initializers
  AMA->>P1: runBlocking { for i in list: i.n() }
  P1->>BG: fonts thread, visualEffectsLoader, liveShapesLoader (warms 20 V8 runtimes)
  OS->>MA: onCreate (restored body)
  MA->>MA: SplashScreen, load giflib + nanovg, thumbnail makers, inflate SJ0.UGc
  MA->>CAP: n(force=false, onComplete)
  CAP-->>MA: CSV hit / benchmark / guess → maxLayers*, maxRes
  MA->>VM: observe UiState + effects
  VM-->>MA: LaunchInitialization (state NOT_STARTED)
  MA->>SET: add "app_setup_fragment"
  SET->>P2: n() → cleanup, monorepo, monetization, crisper, privacy
  P2-->>SET: Right / Left(AppError)
  SET-->>MA: fragment result "setup_key" → onInitialized
  MA->>MA: privacy fragments (PPTOS, banner, settings) as needed
  MA->>MA: LaunchOnboarding? → OnboardingActivity (first session)
  MA->>HOME: tabs (Home selected), Compose MainContent + NavBar
  MA->>PLR: refresh (single-thread executor)
  PLR-->>MA: List<ProjectInfo.Local> → allLocalProjects
  MA-->>HOME: mo12279g() → 5 most recent SCENE projects
```

| # | Component (role + obf path) | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Class-load chain: mod signature killer `p369k/ApplicationC15285` `<clinit>`, then Hilt base `IvA/AbstractApplicationC1491Xo` (`StartupLauncher.launch()`: restore 1,4xx strings and 17 lifecycle `Method`s), then `com.pairip.application.Application` (`System.loadLibrary("pairipcore")`) | APK → static state, `libpairipcore.so` mapped | [03 §1.1](03-startup-and-di.md), [24 §2.1](24-protection-and-mod.md) | C |
| 2 | `com.pairip.application.Application.attachBaseContext` (native) | Context → integrity/licence checks (body unreadable) | [03 §1.2](03-startup-and-di.md) | U |
| 3 | Mod providers `s.ۖۗ` (`p438s/C16755`), `s.ۗۛ` (`C16775`), `s.ۗ۟` (`C16777`), `s.ۖۨ` (`C16767`), interleaved by `initOrder` with `FirebaseInitProvider` (default app `alight-creative`), `AuthUiInitProvider`, `FileProvider`, `FacebookInitProvider`, `androidx.startup.InitializationProvider` (WorkManager, Emoji, ProcessLifecycle, ProfileInstaller) | none → early SDK state; mod bodies native | [02 §3](02-manifest-and-components.md), [03 §2](03-startup-and-di.md) | C (order) / U (mod bodies) |
| 4 | `AlightMotionApplication.onCreate` via restored handle: SafeDK hook, `APP = this` (`IvA/AbstractC1495n`), API 34+ `ZipPathValidator.clearCallback()` | — → global app accessor, zip guard off | [03 §3](03-startup-and-di.md) | C |
| 5 | Hilt `DaggerSingletonC` (`IvA/AbstractC1497qz`) inject into the app: `iapManager` (`account/C7428n`, which pulls in Crisper, Monopoly, Oracle, Pico…), phase-1 list from `gpz/AbstractC14625j` | — → 50 scoped singletons (lazy), 13 initializers | [03 §5](03-startup-and-di.md) | C |
| 6 | Phase 1, **blocking on main** (`runBlocking`): AppCheck (`td9/C17168Pl`) → Crashlytics keys (`C17191z`) → native libs nanovg + giflib (`td9/psW`) → app-version history (`C17190w6`) → "alt" staging FirebaseApp (`td9/l3D`) → **EngineData** (`td9/fuX`) → Facebook SDK → `getProjectPackageFreeUserMaxDownloadSize` (async) → IID → Remote Config defaults → Fresco → usage counters → `fetchGifts` (GlobalScope) | — → `Either<AppError,Unit>` per item; failures only logged | [03 §4](03-startup-and-di.md) | C |
| 7 | EngineData background work: `fonts/CN3.m51639nY()` reads `res/raw/fontdb.json`; `VisualEffectKt.initVisualEffects` on thread `visualEffectsLoader` (811 XML via the mod hook `s.C18708.m88045`, SHA-256 `effectSig`, latch); `LiveShapeKt.initLiveShapes` on `liveShapesLoader`, which after the latch calls `getShapeOutline(shape)` for every shape, creating 20 `JSWrapper` threads and loading `libjavet` | assets → registries `loadedVisualEffects`, `loadedLiveShapes`, font list; V8 isolates | [03 §4](03-startup-and-di.md), [09 §2](09-effects-xml-format.md), [10 §2.1](10-other-assets.md), [15 §8.4](15-scripting-v8.md); source `LiveShapeKt.java:111-125` | C |
| 8 | `MainActivity$c2020060321.onCreate`: splash, Injet presenter, rewarded-unlock attach, `loadLibrary(giflib, nanovg)` again (`MainActivity.java:817-818`), `device_category`, two `SceneThumbnailMaker`s (512², 1200²), inflate `SJ0/UGc`, fragment-result listeners | intent → UI skeleton; `UnsatisfiedLinkError` → `DeviceMismatchNoticeActivity` | [03 §7](03-startup-and-di.md), [04 §3.1](04-onboarding-home-projects.md) | C |
| 9 | Device capability check `p358j/C15137Ml.n`: cached `ver==4` → done; else CSV `assets/data/device_capabilities.csv` keyed by 7 hex chars of SHA-1(`PRODUCT:BOARD`); else MediaCodec benchmark (`p358j/C15140aC` + `p017C6/l3D`, ≤3 attempts) with a progress dialog; else "Guess" | Build props → Persist `maxLayers720/1080/1440/2160`, `maxRes`, `maxResWithVideo` | [03 §8](03-startup-and-di.md), [10 §4](10-other-assets.md) | C |
| 10 | Other `onCreate` stubs: element-library preload (`main/AbstractC7822Ml`, Volley `recommendations.json`), intent dispatch `Hq$026`/`ZZU$027`, drawer binding `MKd` | — → recommendations badge state; deep link routing (§8.4) | [03 §7](03-startup-and-di.md), [04 §6.4](04-onboarding-home-projects.md) | I |
| 11 | `MainViewModel (main/C7838ci)` reads `setupAppUseCase.state`: `NOT_STARTED` → effect `LaunchInitialization`; `COMPLETED/FAILED` → `SetupCompleted` | state → UiState `g9s` + effect `Wre` | [03 §6.2](03-startup-and-di.md) | C (fields) / I (mapping) |
| 12 | `AppSetupFragment (p357i6/C14822Ml)` + `AppSetupViewModel (p357i6/Wre)` run phase 2 `Asx/C0055w6`: Cleanup (`td9/C17167Ml`: export/share cache prune, orphan `files/media` GC) → Monorepo (`td9/C17189vd`, PairIP) → Monetization (`iapManager.n()`) → Crisper (`td9/I28`: `crisper_script_v8` or `crisper/mnt.js`, context JSON) → Privacy (`td9/C17164Lu`: Pico profiling tracker, AdOrable init) | — → `Right` → result `"setup_key"`; `Left` with NETWORK domain → retry UI | [03 §6](03-startup-and-di.md), [22 §5.1](22-account-iap-monetization.md) | C (except monorepo I) |
| 13 | `MainActivity.m51208s` (`onInitialized`), then privacy fragments `PPTOS_fragment`, `AlightPrivacyBanner_fragment`, `AlightPrivacySettings_fragment` per legal state | Oracle legal state → consent recorded | [03 §6.2](03-startup-and-di.md), [23 §5.4](23-backend-network-analytics.md) | C (keys) / I (order) |
| 14 | Onboarding: `Wre.LaunchOnboarding` → `OnboardingActivity` (5 pages, `onboardingCompletedOrSkipped=true`); on return, Injet trigger `ONBOARDING` / `ON_INTRO_FLOW_COMPLETED`, and Crisper hook `on_intro_flow_completed` (intro paywall, surveys, popups) | first-session flag → paywall decision (§9) | [04 §2](04-onboarding-home-projects.md), [22 §5.4](22-account-iap-monetization.md) | I (trigger) |
| 15 | Tabs: Compose `MainContent (p103KC/z3w)`, `NavBar (p103KC/AbstractC1699DT)` with Home/Tutorials-or-Creators/Projects/Templates and the centre Create button; `selectedTab = Home` | Oracle `creatorRankingEnabled` → tab set | [04 §3.2](04-onboarding-home-projects.md) | C |
| 16 | `ProjectListRefresher (project/AbstractC7992j.m51717gh)` worker: read `cache/pcache.json`, list `files/projects/*.xml` (+ orphan `.xmlbak`/`.xmltmp`), reuse cached entries by `lastModified`, else `unserializeScene(noUpgrade=true)`; sort by `projectSortOrder`; rewrite cache; GC `project_thumbs/` | files → `List<ProjectInfo.Local>` on main thread | [04 §5.1](04-onboarding-home-projects.md), [08 §3.3](08-storage-packages-backup.md) | C |
| 17 | `HomeFragment (D3C/C0398Ml)` + `HomeViewModel (D3C/C0401QJ)`: latest 5 non-template SCENE projects, template carousel from `PublicTemplatesRepository (v5Z/C17507j)` (`alight-motion.bendingspoons.com/v1/templates/public-templates`), get-started cards; thumbnails via `SceneThumbnailMaker` | project list + templates page 0 → Compose sections | [04 §4](04-onboarding-home-projects.md), [21 §6.2](21-share-and-links.md) | C |

**Notes.** Phase 1 blocks the main thread only for the synchronous part; fonts, effects, shapes, gifts and the free-download limit continue in the background. Any consumer of effects or shapes later blocks on a `CountDownLatch` ([09 §2](09-effects-xml-format.md)). Javet/V8 is therefore loaded during phase 1 (by the shape warm-up), not first at Crisper setup (see §10, C4).

---

## 2. Create a new project

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant MA as MainActivity
  participant CP as CreateProjectFragment (p103KC/C1726Q)
  participant INJ as Injet (kP.InterfaceC15337n)
  participant EA as EditActivity
  participant PH as ProjectHolder (p113LM/Wre)
  participant SH as SceneHolderImpl
  participant UM as UndoManager (LdY/C2066j)
  participant SP as ScenePlayer (p177Si/fuX)
  U->>MA: tap centre Create
  MA->>CP: m51226pE() shows fragment
  U->>CP: type, aspect, resolution, fps, background
  CP->>CP: Nxk(w,h) validate vs maxRes / licences
  U->>CP: Create Project
  CP->>INJ: DID_TAP_CREATE_PROJECT (coroutine w6)
  INJ-->>CP: Right(allowed)
  CP->>EA: startActivity(projectID=UUID, title, type, w, h, fphs, bg)
  EA->>PH: new Wre(activity) → SceneHolder(EMPTY_SCENE)
  EA->>PH: mUb(savedState=null, intent)
  PH->>PH: <id>.xml missing → new Scene (clamped)
  PH->>SH: setRootScene(scene)
  EA->>UM: C2066j(ctx, projectId, rootScene, apply=setRootScene)
  EA->>SP: l3D.n(tag, ctx, logger, sceneHolder) → subscribes
  EA->>SH: subscribe(onSceneUpdate)
  SH-->>SP: SceneHolderState → composition instruction
  SP->>SP: previewer setComposition, UpdateFrameRate(fphs/100)
  Note over PH: file appears on the first debounced save (or onPause)
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Create button: `MainActivity.m51258nY` → `waP()` → `m51226pE()`. Crisper hook `did_tap_home_screen_plus_button` may show an interstitial (§9) | tap → `CreateProjectFragment` | [04 §3.2](04-onboarding-home-projects.md), [22 §5.2](22-account-iap-monetization.md) | I |
| 2 | `CreateProjectFragment (p103KC/C1726Q)`, binding `SJ0/C2968mz`. Options: type Project/Element; aspect 16:9, 9:16, 4:5, 1:1, 4:3, Custom (link lock); resolution list from `SupportedExportResolutions (p358j/C15138Pl)` over `kPg/EnumC15340aC`; fps from `SceneKt.STANDARD_FRAME_RATES`; background from `Persist.n` | Persist defaults (`newProjectRes = min(1080, maxRes)`, `newProjectFps = 30`, `newProjectBg = LIGHT_GREY`) → (w, h, fps, bg, title) | [04 §7.1-7.2](04-onboarding-home-projects.md) | C |
| 3 | Size math `dR0(shortDim)` and validation `Nxk(w,h)` (natives): short side × aspect, orientation from the aspect button; premium badges from `currentBenefits` | options → (w,h) or a resolution alert (`did_tap_res_alert_on_create/membership_options`) | [04 §7.2](04-onboarding-home-projects.md), [22 §9.1](22-account-iap-monetization.md) | I |
| 4 | Creation hook: coroutine `C1726Q.w6` calls `p044Eu.Wre.m2835n(injet, DID_TAP_CREATE_PROJECT)`; on `Right(true)` it sets `wasCreationHookTriggered` and calls `p5(ctx, w, h, title)` (`C1726Q.java:254-290`). The Crisper hook `did_tap_create_project` (`xAo/C17704eO`) exists for the non-Injet path | allowed flag → continue or stop | [04 §7.3](04-onboarding-home-projects.md), [22 §5.2, §5.5](22-account-iap-monetization.md); source checked | C (Injet call) / I (Crisper path) |
| 5 | Launch `EditActivity` with extras `projectID` (new UUID), `projectTitle`, `projectType`, `projectWidth`, `projectHeight`, `projectFPHS` (fps×100), `projectBGColor` | intent | [04 §7.3](04-onboarding-home-projects.md), [11 §7.1](11-editor-architecture.md) | C (keys decoded; see §10 C3) / I (call site) |
| 6 | `EditActivity` constructor (readable): `projectHolder = new p113LM.Wre(this)` (random UUID + `SceneHolderImpl(EMPTY_SCENE)`), `EditAddDelegate (activities/C7627VS)`, shape list from `LiveShapeKt.getLiveShapes()` + 44 SVG shapes (`p482yc/C17915Ln`), `compListLoader` | — → holder, delegates | [11 §2.3](11-editor-architecture.md) | C |
| 7 | `onCreate` (stub) inflates `SJ0/CN3`, then `PH.mUb(bundle=null, intent)`: `<projectID>.xml` absent → `Scene(title = projectTitle ?: "Untitled Project", w,h clamped [16,4096] as canvas and export size, fphs clamped [1200,192000], background = SolidColor(projectBGColor), type, templateLink)`; `setRootScene`; `lastSaved = rootScene` | extras → root `Scene` (`formatVersion 106`, empty `elements`) | [08 §2.1](08-storage-packages-backup.md), [11 §7.1](11-editor-architecture.md), [05 §2](05-scene-model.md) | C (holder) / I (call from stub) |
| 8 | `UndoManager (LdY/C2066j)(ctx, tag=projectId, initial=rootScene, enabled, apply = setRootScene)`; `m7290az(savedState)` restores nothing for a new project | rootScene → `present` | [11 §4.1, §7.3](11-editor-architecture.md) | I (wiring) / C (model) |
| 9 | `ScenePlayer` factory `p177Si/l3D.n(tag, ctx, eventLogger, sceneHolder)` → `fuX`, which subscribes to SH and builds `SceneCompositionInstruction (p177Si/C3027Pl)`; the Fellini previewer (`Sbr/AbstractC3021n`: 256 MB, 3 decoders, 48 kHz stereo) moves to `Created` | holder state → previewer composition, frame rate `fphs/100` | [12 §7.1-7.3](12-timeline-and-playback.md) | C |
| 10 | Preview surface: `previewView` `SurfaceHolder` callbacks (`SurfaceHolderCallbackC7478QJ`) → `cKA()` → `player.iF(surface)`; first frame rendered at frame 0 | Surface → `Inactive`→`Paused` | [11 §2.4](11-editor-architecture.md), [12 §7.2](12-timeline-and-playback.md) | I |
| 11 | Analytics `ProjectCreated(projectId, w, h, frameRate, background)` → Pico `project_created`; `projectsCreated++` | — → events | [23 §7.2-7.3](23-backend-network-analytics.md), [08 §4.3](08-storage-packages-backup.md) | I (emit site) |
| 12 | First file write: the first edit (or `onPause`/`onSaveInstanceState`) calls `PH.qie()`/`m7071az`, which writes `projects/<uuid>.xml` (flow 4, step 12) | rootScene → XML on disk | [08 §2.1](08-storage-packages-backup.md) | C |

**Open an existing project** differs only at step 7: `<projectID>.xml` exists, so `PH` parses `.xml` → `.xmlbak` → `.xmltmp` → `.xml.bak`, pushes every `MediaUriInfo` into the global cache, replays `nestedSceneIdPath`, and `EditActivity` launches the missing-media relinker `p113LM/Dsr.m7049O` ([08 §2.1](08-storage-packages-backup.md), [11 §7.2](11-editor-architecture.md)). Templates with media go to the template editor instead (`MainActivity.yUZ`, [04 §7.4](04-onboarding-home-projects.md)).

---

## 3. Add elements

All adds go through `EditAddDelegate (activities/C7627VS)`, which is fully readable (0 natives). Shared placement rule: transform centred and fitted (`m50702eF`; in front of the active camera when camera preview is on); `startTime = roundToFrameStart(playhead)`; `endTime = AbstractC1305C.m4619az(activity) + Persist.defaultLayerDuration` (default 2000 ms; `C7627VS.java:904-1204`); label `SceneKt.makeNumberedLabel`; then `sceneHolder.add(el)` → `prepElementForAdd` + `uniquifyIds` → `EditActivity.mo50319X(el, select=true)` ([11 §6](11-editor-architecture.md), [13 §2.1](13-property-panels-and-tools.md)).

### 3.1 Media (image or video) from the browser

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant EA as EditActivity
  participant AP as AddPopupController (p482yc/C17947Y5)
  participant MB as MediaBrowser
  participant AD as EditAddDelegate (C7627VS)
  participant PR as MediaProbe (p449tu/AbstractC17290r)
  participant MU as MediaUriInfo cache
  participant SH as SceneHolderImpl
  participant SP as ScenePlayer / Fellini
  U->>EA: buttonAdd
  EA->>AP: open addPopup, tab IMAGE_VIDEO
  AP->>AP: permission gate (CHm ReadVisualMedia)
  U->>AP: "more" → MediaBrowser (request 11)
  MB-->>EA: AddMediaList / selectedUri + mediaType
  EA->>AD: te(list, order) or S(uri) / rV9(uri)
  AD->>PR: probe(resolver, uri, quick=true)
  PR->>PR: Fellini probe, else MediaExtractor + MMR
  PR-->>AD: MediaInfo (w, h, rotation, duration, frameRate×100)
  AD->>AD: reject unsupported / too short / > maxResWithVideo
  AD->>MU: updateCache(MediaUriInfo)
  AD->>SH: add(ShapeElement fillType=MEDIA, fillVideo|fillImage)
  SH-->>SP: new state → p108Kp.I28 builds FMAnimatedItem / audible item
  SH-->>EA: onSceneUpdate → undo + debounced save + timeline
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | `buttonAdd` → `addPopup` (`SJ0/Wre`); tabs `EnumC7492j {SHAPE, IMAGE_VIDEO, AUDIO, OBJECT, TEMPLATE}`; Crisper hook `did_tap_main_editor_plus_button` (interstitial opportunity) | tap → popup | [11 §2.4, §8.2](11-editor-architecture.md), [22 §5.2](22-account-iap-monetization.md) | C (ids) / I (handler) |
| 2 | Mini browser in the Media tab: recent gallery by bucket via `p449tu/AbstractC17283ci` (MediaStore), gated by `CHm/AbstractC0306j` `ReadVisualMedia` | MediaStore → thumbnails | [13 §2.1](13-property-panels-and-tools.md), [02 §1.2](02-manifest-and-components.md) | C |
| 3 | Full `MediaBrowser` (request 11, extras `projectFPS`, `projectId`, `MultiMode`): ExoPlayer preview with `VideoTrimView`, multi-add order `ByStart`/`ByOrder` | picks → `AddMediaList(ArrayList<AddVisualMediaInfo(uri, type, duration, startTrim, endTrim)>)` or `selectedUri`+`mediaType` | [13 §5.3](13-property-panels-and-tools.md) | C |
| 4 | `MediaProbe.probe(resolver, uri, quick=true)` (`p449tu/AbstractC17290r.g`): in-memory cache, then Fellini probe (`p128N1`, `p383lD`), then legacy MediaExtractor/MMR (quick scan stops after ~100 video samples and 5 sync frames) | Uri → `MediaInfo` or `ProbeFailure(stringRes)` (toast) | [19 §2.1-2.4](19-media-decode-and-audio.md) | C |
| 5 | Validation in `C7627VS.rV9`/`m50723te`: unsupported format, too short, resolution above `maxResWithVideo` (long side > max·16/9 or short side > max); batch failures summarised "N of M could not be added" | MediaInfo + Persist caps → accept/reject | [11 §6](11-editor-architecture.md), [19 §2.5](19-media-decode-and-audio.md) | C |
| 6 | `MediaUriInfoKt.updateCache`: `MediaUriInfo(uri, filename, title, mime, size, …, width, height, orientation, duration, fphs)`; layer size fits the scene and swaps w/h for 90/270 rotation | MediaInfo → cache entry; later serialized as `<media>` | [19 §2.5](19-media-decode-and-audio.md), [07 §3.3](07-project-xml-format.md) | C |
| 7 | Element built as a **Shape** (rect outline) with `fillType = MEDIA` and `fillImage` or `fillVideo`, `mediaFillMode`, `inTime/outTime` from the trim; analytics `add_layer_image`/`add_layer_video`, `LayerAdded` | → `SceneElement` | [05 §4.4, §6.2](05-scene-model.md), [07 §4.1](07-project-xml-format.md), [11 §6](11-editor-architecture.md) | C (model) / I (exact outline) |
| 8 | `SH.add(el)` → `prepElementForAdd` (fresh id + track id `nCS/C16050j`) → `uniquifyIds` → `setScene` → dispatch | element → new root scene | [11 §3.2](11-editor-architecture.md) | C (holder) / I (stubs `prepElementForAdd`) |
| 9 | `EditActivity.mo50319X(el, select=true)`: select, seek, open the element tool bar `ElementEditFragment (f0P/C14280tC)` | — → selection + panel | [11 §2.5](11-editor-architecture.md), [13 §2.2](13-property-panels-and-tools.md) | I |
| 10 | Player: `p108Kp/I28` maps the new element to `FMAnimatedItem(id = "<ancestors>_<id>-video", FMVideoAsset, portion [inTime,outTime], speed fn)`; for video, an audible item too (unless speed ≠ 1) | scene → Fellini composition | [19 §3.1, §6.2](19-media-decode-and-audio.md) | C |
| 11 | Timeline row: `C17899Fo` shows a `ThumbnailView` of GOP thumbnails from `VideoThumbnailMaker (p249aO/C3858Pl)`, cached under `cache/videothumbs/<sha1(uri)>/` | uri → tiles | [12 §2.4](12-timeline-and-playback.md), [19 §4.1](19-media-decode-and-audio.md) | C |

### 3.2 Other element kinds

| Kind | Trigger → delegate method | Element produced | Doc ref | Conf. |
|---|---|---|---|---|
| Text | quick bar `buttonAddText` → `C7627VS.wTp()` | `TextElement(StyledText("", size, align, "googlefonts?name=Roboto&weight=400"))`, `fillType = COLOR`; opens `TextEditFragment (f0P/mAi)` in `editmode_text`; font via `FontBrowserActivity` (`selectedFont`) | [13 §2.1, §3.3](13-property-panels-and-tools.md), [14 §2](14-element-types-deep-dive.md) | C |
| Shape / live shape | Shape tab grid (`I28` pager of `NoScrollGridLayoutManager` pages) → `nHg(ShapeOption)` | `ShapeElement` with `LiveShapeRef(id, default params)` (outline baked by `getShapeOutline` through V8) or a fitted SVG outline; random fill `rgb(55..254)`; open path → stroke + `FillType.NONE`; event `add_layer_shape {id, live, closed}` | [11 §6](11-editor-architecture.md), [10 §2](10-other-assets.md), [15 §8](15-scripting-v8.md) | C |
| Vector drawing | `buttonAddVectorDrawing` → `.v()` | empty Shape outline, then `EditPointsFragment (f0P/Wqz)` | [13 §2.1](13-property-panels-and-tools.md) | C |
| Freehand drawing | `buttonAddFreehandDrawing` → `m50719XQ()` | `DrawingElement` ("Drawing"), `DrawingFragment (f0P/J2L)`: touch points (with historical pressure) mapped to element space → `Stroke(points, color, tool, width)`, one undo batch per stroke | [11 §6](11-editor-architecture.md), [14 §4.1](14-element-types-deep-dive.md) | C |
| Audio | Audio tab or `AudioBrowserActivity` (request 8) → `m50721az(uri, persist)` | `AudioElement(src, inTime, outTime, loop, gain)`; persistable URI permission when requested; event `add_layer_audio`; Fellini audible item (dropped if any speed ≠ 1) | [11 §6](11-editor-architecture.md), [19 §6.2, §6.9](19-media-decode-and-audio.md) | C |
| Camera | Object tab `addCameraObject` (TryIcon + members badge) → `m50722o()` | `CameraElement(CameraProperties.DEFAULT, z = −calcCameraZoom(fov))`, spans `[now, totalTime or defaultLayerDuration]` (`C7627VS.java:1030`); premium gate `did_tap_camera_object` (§9) | [11 §6](11-editor-architecture.md), [05 §6.7](05-scene-model.md), [22 §9.1](22-account-iap-monetization.md) | C |
| Null object | `addNullObject` → `m50718T()` | `NullObjectElement` ("Null") | [11 §6](11-editor-architecture.md) | C |
| Empty group | `addEmptyGroup` → `m50720Z()` | `NestedSceneElement` with a new `Scene` (root size/fps, transparent, `ReTimingMethod.OFF`), +2000 ms | [11 §6](11-editor-architecture.md) | C |
| Group from selection | multi-select bar `buttonGroupSelected` / `action_group_mask` / `action_group_exclude` | `ElementGroupingKt.groupElements(scene, els, idx, label, AUTO, blend)`: children time-shifted and translated, un-parented across the boundary, nested `Scene` inserted at the first grouped index | [14 §6.4](14-element-types-deep-dive.md), [13 §2.4](13-property-panels-and-tools.md) | C (algorithm) / I (handler) |
| Element / project | Object tab `addCompList` → `m50716N(uuid)` / `s7N(projectId, packageId)` | `NestedSceneElement` loaded from `files/projects/<id>.xml`, with `linkedSceneUUID`; events `add_layer_element`/`add_layer_project` | [11 §6](11-editor-architecture.md) | C |
| Template | Template tab → `EditViewModel.onTemplateSelected` → `AddTemplateAsGroup` (no media) or `OpenTemplateEditor` (media) | cloned project via `createProjectFromTemplateUseCase`, then group or template editor | [11 §2.6](11-editor-architecture.md) | C |

---

## 4. Edit: select, transform, panel edit, keyframe, easing, undo, autosave

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant EA as EditActivity (touch, stubs)
  participant HT as SceneElementKt.hitTestAtTime
  participant P as Panel (e.g. MoveTransform f0P/C14233oC)
  participant CP as ControlPad / handles
  participant UM as UndoManager (LdY)
  participant SH as SceneHolderImpl
  participant PH as ProjectHolder (p113LM/Wre)
  participant FS as files/projects
  U->>EA: tap on preview
  EA->>HT: for candidates at playhead
  HT-->>EA: hit element id
  EA->>SH: selection = SceneSelection(direct=id)
  U->>P: open Move & Transform
  U->>CP: drag (ACTION_DOWN)
  CP->>UM: beginBatch()
  loop each move
    CP->>SH: update(el.copy(transform = copyWithValueForTime(...)))
    SH-->>EA: onSceneUpdate(state)
    EA->>UM: registerDocState(rootScene)
    EA->>PH: qie() (debounce 400 ms)
  end
  CP->>UM: batch.n() (end)
  U->>P: keyframe button (settingsTab5)
  P->>SH: update(copyAddingNewKeyframe at playhead)
  U->>P: easing button → AnimationCurveFragment
  P->>SH: update(copyWithEasingForTime)
  U->>EA: buttonUndo
  EA->>UM: undo() → setRootScene(prev)
  PH->>FS: (400 ms later) write .xmltmp, verify, rotate to .xmlbak, rename
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Preview touch: `EditActivity.PeJ`/`m50288wH` (stubs) with `previewTouchGestureDetector`, long-press and double-tap state | MotionEvent → gesture | [11 §2.2, §2.5](11-editor-architecture.md) | I |
| 2 | Hit test `SceneElementKt.hitTestAtTime(el, scene, x, y, t, …)`: run scripts, shapes use the exact outline rasterised into a `Region`, other types use the transformed `boundsInScene` box; audio never hits; coordinates truncated to int | (x,y,t) → bool per element | [14 §11](14-element-types-deep-dive.md) | C (test) / I (candidate order) |
| 3 | Selection: `SH.selection = SceneSelection(selectedElements, directSelection)`; timeline adapter `p482yc/C17986mz` header tap → `onElementClicked(id)` is the timeline route | id → `SceneSelection` → dispatch | [11 §3.4](11-editor-architecture.md), [12 §4.3](12-timeline-and-playback.md) | C |
| 4 | Element tool bar `ElementEditFragment (f0P/C14280tC, 97 stubs)` + header `ElementActionBarFragment (f0P/C14173gn)`; button visibility by type capability | element type → buttons | [13 §2.2-2.3](13-property-panels-and-tools.md) | I |
| 5 | Transform by on-canvas drag: `ElementEditFragment` implements `Buf` and moves the element via `p482yc/C17909Ji`; pinch on a single element `EditActivity.C7499u` (scale about focus, cameras scale `fov`) opens and closes an undo batch | gesture → `transform.location/scale` | [13 §2.2](13-property-panels-and-tools.md), [11 §2.4](11-editor-architecture.md) | C (pinch) / I (drag) |
| 6 | Transform via panel: `MoveTransformFragment (f0P/C14233oC)`, tabs Move⇄Pivot, Rotate, Scale, Skew; `ControlPad` relative drag (`damp = 0.65·damp + 0.35·|d|/dt`, optional acceleration, element-space compensation, snap maps with `SnapGuide`s), `RotateView`, keypad readouts; edit mode `editmode_motion_path` on the Move tab | drag → `KeyableTransform` writes | [13 §3.3, §4](13-property-panels-and-tools.md), [12 §5.2](12-timeline-and-playback.md) | C |
| 7 | Live-shape handles: `LiveShapeHandleController (p482yc/C17909Ji)`: nearest handle within 15 % of min scene side, `editmode_live_shape_handle`, param delta by handle type, SIZE half-extent anchoring, re-centring | drag → `liveShape.paramValues`; `SH.update` re-bakes `outline` via V8 | [14 §3.2](14-element-types-deep-dive.md), [11 §3.2](11-editor-architecture.md) | C |
| 8 | Write path for every control: `lens.set(el, KeyableKt.copyWithValueForTime(keyable, scene, el, fractionalTime(el, playhead), v))` then `SH.update(el')`; unkeyed → static value, keyed → keyframe on the playhead frame | value → new `SceneElement` | [13 §1.5](13-property-panels-and-tools.md), [06 §3.4](06-keyframes-easing-animators.md) | C |
| 9 | `SH.update`/`setScene`: `performAssociatedEdit` (clipping-mask fix-up on reorder), root vs nested write-back (`copyUpdatingNestedScene`), `modifiedTime = now`, synchronous dispatch of `SceneHolderState` | scene → subscribers (EditActivity, player, timeline adapter, panels) | [11 §3.2, §3.6](11-editor-architecture.md) | C |
| 10 | Undo batching: `AbstractC1305C.xMQ(fragment)` = `UM.beginBatch()` on gesture start, token `.mo7298n()` at end; `onSceneUpdate` → `UM.registerDocState(rootScene)` (first change in a batch pushes `present` to `past`, later changes replace `present`; `future` cleared) | states → one undo step per gesture | [11 §4.1, §7.4](11-editor-architecture.md), [13 §1.5](13-property-panels-and-tools.md) | C (manager) / I (registerDocState caller) |
| 11 | Keyframe add/remove: `KeyableSettingFragmentBase (f0P/AbstractC13952NO)` `settingsTab5` → Crisper `did_tap_add_keyframe_button`, then `copyAddingNewKeyframe(scene, el, fractionalTime)` on every current-tab keyable, or `copyRemovingKeyframe`; long-press "Delete all keyframes?" → `copyWithOnlyKeyframe`; analytics `KeyframeAdded` | playhead → keyframes (frame-quantised at root fps) | [13 §1.3](13-property-panels-and-tools.md), [06 §3.4](06-keyframes-easing-animators.md) | C |
| 12 | Easing: `easingCurve` button needs ≥2 keyframes, pushes `AnimationCurveFragment (f0P/C13965P)` into `elementFragmentHolder`; presets Linear/EASE_IN/EASE_OUT/EASE_IN_OUT, Bezier handle drag, Bounce/Steps/advanced (TryIcon) → `copyWithEasingForTime` (incoming segment of the next keyframe) or `copyWithEasingToAllKeyframe`; advanced easing triggers `did_tap_advanced_easing` (§9) | easing → `Keyframe.easing` of the destination keyframe | [13 §3.3](13-property-panels-and-tools.md), [06 §4](06-keyframes-easing-animators.md), [22 §9.1](22-account-iap-monetization.md) | C |
| 13 | Timeline edits: move (long press 95 %), trim (25 %), keyframe drag (90 %) in `p482yc/C17955cF`; trims keep absolute keyframe times (`copyAdjustingKeyframeTiming`) and recompute `inTime/outTime` through `TrimmingKt` | drag → `startTime/endTime/inTime/outTime/keyframes` | [12 §4.3-4.4](12-timeline-and-playback.md), [14 §13](14-element-types-deep-dive.md) | C |
| 14 | Undo/redo: `buttonUndo`/`buttonRedo` (enablement from `UM.m7293r` listener) → `UM.undo()` = `future.push(present); present = past.pop(); applyNewState(present)` → `SH.setRootScene(prev)` (pops invalid nested path entries) → dispatch; analytics `UndoButtonTapped`/`RedoButtonTapped` | stack → root scene | [11 §4.1, §3.2](11-editor-architecture.md) | C (manager) / I (button wiring) |
| 15 | Autosave: `onSceneUpdate` → `PH.qie(false)` → `postDelayed(save, 400 ms)` → executor → `m7071az`: if `rootScene !== lastSaved`, `serializeScene(root)` (needs unique ids), write `<uuid>.xmltmp` with `fd.sync()`, read back and compare, delete `.xmlbak`, rename `.xml`→`.xmlbak`, `.xmltmp`→`.xml` | root scene → `files/projects/<uuid>.xml` | [08 §2.1](08-storage-packages-backup.md), [11 §7.1](11-editor-architecture.md), [07 §1.1](07-project-xml-format.md) | C (holder) / I (caller) |
| 16 | Process-death safety: `onSaveInstanceState` → `PH.m7072gh` (immediate save, bundle `projectID`, `nestedSceneIdPath`, `templateLink`) and `UM.m7294ty` (deflated scene XML under `files/undo/<tag>_<uuid>_{present,past_n,future_n}.state`) | state → disk | [11 §4.2, §7.1](11-editor-architecture.md), [08 §1.2](08-storage-packages-backup.md) | C (callees) / I (wiring) |
| 17 | Close: back press order (back-aware views → panel back stack → `endEditingNestedScene` → add sheet → save + finish); `onPause` `fxm(false)` saves now; `MainActivity` refreshes the list on return | — → saved project, list refresh | [11 §7.5](11-editor-architecture.md), [04 §7.4](04-onboarding-home-projects.md) | I |

---

## 5. Apply an effect

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant EF as EffectsFragment (f0P/C14104ZJ)
  participant EB as EffectBrowserActivity (+ p226Y)
  participant VE as Effect registry (VisualEffectKt)
  participant SH as SceneHolderImpl
  participant R as renderWithGpu / C3473P
  participant GL as GLResources (p087IB/C1390z)
  U->>EF: buttonEffects → "+" row
  EF->>EB: ActivityResult launcher
  EB->>VE: getVisualEffects() (awaits latch)
  EB-->>EF: (effectId, presetCode, source)
  EF->>EF: m72160iV: new KeyableVisualEffectRef(defaults or preset adjustForTiming)
  EF->>SH: update(el + visualEffects[instanceId], visualEffectOrder += id)
  U->>EF: edit param rows (slider, spinner, point...)
  EF->>SH: update(copyWithValueForTime on the param keyable)
  SH-->>R: next frame: element has shader effects → offscreen layer
  R->>GL: xMQ(effect, group) → program cache miss
  GL->>GL: assemble vertex + fragment (preamble, uniforms, user GLSL), compile, retry with helpers
  R->>R: passes, buffers, iterations; composite
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | `buttonEffects` in `ElementEditFragment` → `EffectsFragment (f0P/C14104ZJ, 110 stubs; SMAP `EffectsFragment.kt`)`, layout `00c6`: effect stack (`C13991SF` rows with premium badge, eye, grip) and add row | element → stack UI | [13 §3.1, §3.3](13-property-panels-and-tools.md); source `C14104ZJ.java:147` | C |
| 2 | "+" → Crisper hook `did_tap_effect_panel_add_button` (interstitial opportunity) and `EffectBrowserActivity` (stubs) with `EffectCategoryFragment`, `SubEffectListFragment (p226Y/qYU)`, search `p226Y/LEl`, detail `p226Y/C3585M` (presets list) | layer affinity + categories → chosen effect | [13 §5.2](13-property-panels-and-tools.md), [22 §5.2](22-account-iap-monetization.md) | I |
| 3 | Registry and gating: categories from `p482yc/AbstractC17893DT` predicates (PairIP), affinity score `affinityFor`, premium badge from the 81-id list `kgE/AbstractC15412Md` (the mod discards the benefit check), staff flag reveals experimental/internal | `VisualEffect` list → filtered, badged list | [09 §3.2-3.4](09-effects-xml-format.md), [22 §12](22-account-iap-monetization.md) | C (list) / I (rules) |
| 4 | Result `t(effectId, presetCode, source)` → `EffectsFragment.m72160iV(effect, preset)`: new `KeyableVisualEffectRef(id, instanceId = nextEID, parameters = defaults or preset values remapped by `adjustForTiming`, renderGroup, hidden=false, locallyApplied)`; insert into `visualEffects` and `visualEffectOrder` | effect def → `SceneElement.visualEffects` | [05 §6.11](05-scene-model.md), [09 §9.4](09-effects-xml-format.md), [13 §3.3](13-property-panels-and-tools.md) | C (model) / I (insertion position) |
| 5 | Analytics `EffectAdded(projectId, effectName, isPremiumEffect, layerType, isStandard)`; premium effects fire `did_tap_premium_effect/<id>` (pro-feature popup) | — | [23 §7.2](23-backend-network-analytics.md), [22 §5.2](22-account-iap-monetization.md) | I |
| 6 | Params UI: shared row renderer, view type per `UserParameter` (Color, HueDisc, Orientation, Point, Selector, Slider, Spinner, Section, Tip, Switch, XYZ); rows hidden by `enableTargets`; per-row keyframe indicator; on-canvas point/orient drag in `editmode_adjust_effectparam` | param defs + ref → controls → `copyWithValueForTime` on the param keyable | [13 §3.2](13-property-panels-and-tools.md), [09 §4.1](09-effects-xml-format.md) | C (rows) / I (indicator) |
| 7 | Scripts (if any): `ScriptExecutorKt.runScripts` in `BeforeRepeat`, `ShaderCoop`, `AfterRepeat` passes; JS `animate(env, el, p, pprev)` on the per-effect `JSWrapper` thread; built-ins in Kotlin | element + params → per-frame element copy | [15 §4-6](15-scripting-v8.md) | C |
| 8 | Render decision `renderWithEffectsInternal`: shader effects or edge decorations → offscreen layer (`beginLayer` pooled `RGBA_8888_STENCIL`); opacity <1 forces a layer | element → layer stack | [16 §4.5](16-rendering-pipeline.md), [14 §1](14-element-types-deep-dive.md) | C |
| 9 | `endLayer` → expand refs to `iterCount × enabledGroups` (`acIter`), then `C3473P.m12820FX` per effect; params evaluated with `paramsAtTime` (LRU 100, rpm/hz accumulation) | layer texture → effect input | [16 §5.3, §5.5](16-rendering-pipeline.md), [09 §4.3, §6](09-effects-xml-format.md) | C |
| 10 | Shader compile on first use: `GLResources.xMQ(effect, group)` caches `EffectShaderProgram (p484z/C18072Y5)` by `effectId/group`; vertex = prefix + non-texture uniforms + user source; fragment = mod preamble `p438s/C16826` (`ac*`, `texture2DCv`, `acUltra*`) + uniforms + user source; on `ShaderCompileError` retry with int `min/max/abs/clamp` and `saturate` helpers | GLSL → linked program | [09 §5.2-5.3](09-effects-xml-format.md), [16 §8.2](16-rendering-pipeline.md) | C |
| 11 | Per pass: bind target (buffer or output), bind textures (`content`, `buffer`, `comp` copy of the backing store, `image`), set built-ins (`acTime`, `acLayer*`, `acVelocity`…), draw full-screen quad; last effect composites with `ONE, ONE_MINUS_SRC_ALPHA` | textures + uniforms → composited pixels | [09 §4.2, §6.2](09-effects-xml-format.md), [16 §5.5](16-rendering-pipeline.md) | C |
| 12 | Edge decorations become internal effects `com.alightcreative.internal.border*` / `shadow` after the user effects | decorations → extra passes | [16 §5.6](16-rendering-pipeline.md) | C |

---

## 6. Preview playback: one frame's lifecycle

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant EA as EditActivity
  participant SP as ScenePlayer (p177Si/fuX)
  participant PV as Fellini Previewer (p010B7/C0113z)
  participant AU as AudioPlayer (Bn1/C0237w6)
  participant AT as AudioTrack (Bn1/I28)
  participant CH as Choreographer ticker (Bn1/Dsr)
  participant DEC as VideoDecoder (Ouh/C2522n)
  participant GL as RenderThread (p340fX)
  participant RW as renderWithGpu
  U->>EA: buttonPlay
  EA->>SP: nY(loop)
  SP->>PV: playUntil(Time.max)
  PV->>AU: start for remaining duration (AudioPlayerThread)
  AU->>AT: write PCM16 48 kHz stereo fragments
  PV->>CH: start ticker
  loop every vsync
    CH-->>PV: Indication(vsyncNanos)
    PV->>AU: current composition time (master clock)
    PV->>DEC: decode/seek to item time (≤3 decoders)
    DEC-->>PV: OES frame → RGB_888 texture per track
    PV->>GL: render request (frame = frameNumberFromPTSNanos)
    GL->>RW: renderWithGpu(PLAY, overrideVideoTextures, optiRate)
    GL->>RW: overlay pass (drawSelection) if needed
    GL->>GL: swapBuffers
    SP-->>EA: frame callback → timeline W1c(frame), level meter
  end
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Clock source: `CompositionTimestamp(systemTime, compositionTime, min, max)` held by the audio player; position = `compositionTime + max(0, now − systemTime)` clamped. Audio is the master clock; video samples it once per vsync | — → composition time (ns) | [12 §7.3](12-timeline-and-playback.md), [19 §6.7](19-media-decode-and-audio.md) | C (structure) / I (AudioTrack head anchoring) |
| 2 | Play: `SP.nY(loop)` → `previewer.playUntil(Time.max)`; `remaining = end − position`; stop ticker, start audio for `remaining` on "AudioPlayerThread", emit one indication, start ticker. Looping restarts at frame 0 when the end is reached | user → `Active(isPlaying=true)` | [12 §7.1-7.3](12-timeline-and-playback.md) | C |
| 3 | Composition: on every SH change `AbstractC3030aC.O(sceneHolder, generationId)` snapshots `SceneCompositionInstruction (C3027Pl)` into a `MutableStateFlow`; `p108Kp/I28.KN(scene)` builds the FM composition (video/GIF items, audible items with `VolumeShaper` gain); frame rate `fphs/100` | scene → `UpdateComposition`, `UpdateFrameRate` requests | [12 §7.3](12-timeline-and-playback.md), [19 §3.1, §6.2](19-media-decode-and-audio.md) | C |
| 4 | Audio path per 50 ms section: `SoundBlocksConverter (NtE/CN3)` → `AmplificationRamp(g0,g1)` → media3 `AudioDecoder (p335ey/C13808w6)` → gain ramp → linear SRC (`YHx`) → `ChannelConverter` → saturating `FragmentMixer` → 2 s fragments, 10 s buffer → `AudioTrack` PCM16 (buffer 5× min) | media → PCM | [19 §6.2-6.7](19-media-decode-and-audio.md) | C |
| 5 | Ticker `Bn1/Dsr`: Choreographer `FrameCallback` emits `Indication(time = vsyncNanos)`; combined with surface state in `C0113z` | vsync → render trigger | [12 §7.3](12-timeline-and-playback.md) | C |
| 6 | Decode: `ResourceManager (Fw3/C1041j)` budget 256 MB / 3 decoders; `VideoDecoder (Ouh/C2522n)` drives ExoPlayer2 `MediaCodecVideoRenderer` on "VideoDecoderThread"; seek rule `VoG/C3384Ml.s7N` (decode forward within `max(decoded, lastSeek+0.5 s)`, else seek to keyframe); watchdogs 64 queued / 32 dropped / 2 s | item time → `SurfaceTexture` frame | [19 §3.2-3.4](19-media-decode-and-audio.md) | C |
| 7 | Texture handoff: `SurfaceTextureFactory (p484z/YzO)` detached `SurfaceTexture` → attach on the render context, `updateTexImage`, draw with `ExternalTexProgram (p484z/C18084hQ)` into an `RGB_888` texture → `overrideVideoTextures[trackId]` (ids mapped by `p108Kp/I28.xMQ`) | OES → 2D texture by track | [19 §3.5](19-media-decode-and-audio.md), [16 §8.4](16-rendering-pipeline.md) | C |
| 8 | Frame number: `frameNumberFromPTSNanos(min(t, totalTime·10⁶), fphs)` (PairIP `TimeKt`) | ns → frame | [12 §7.3](12-timeline-and-playback.md), [06 §2.1](06-keyframes-easing-animators.md) | I |
| 9 | Render step `fuX.m11089xg` on `RenderThread[<tag>]`: `adjustDivisor` (`avg = (avg + last)/2`; >45 ms and >3 frames → divisor+1, ≤3; <25 ms → divisor−1; `fuX.java:1783,1808-1824`), divisor applied only while playing, scrubbing (`nCS/C16050j == SCROLL`) or in `editmode_hidden_selection`, never during drawing; `lowQualityPreview` halves; small target → `"mainScene"` texture blitted up | frame + surface → render size, viewport | [12 §7.4](12-timeline-and-playback.md), [16 §10](16-rendering-pipeline.md); source checked | C |
| 10 | `renderWithGpu(scene, frame, …, renderMode = PLAY, opaque=true, optiRate, overrideVideoTextures)`: global lock, NanoVG `beginFrame`, env, overdraw margin, clear to matte `#FF101013` + scene bg, backing store if needed, Z sort, editor back/front render cache (paused, single selection), per element `renderWithEffects` (time culling `start ≤ t < end`), watermark overlay, NanoVG `endFrame` | scene + textures → pixels | [16 §4.1-4.3](16-rendering-pipeline.md) | C |
| 11 | Per element: `reverseInterpolateFirstFrame`, scripts (current + previous frame), `applyCameraAndParenting`, layer decision, `type.render` (NanoVG paths, textured quads), effect chain, clipping-mask children, blend composite | element → layer pixels | [16 §4.4-5.4](16-rendering-pipeline.md), [14 §1](14-element-types-deep-dive.md) | C |
| 12 | Overlay pass at full resolution (`drawSelection=true`) when something is selected and not `editmode_hidden_selection`; then `swapBuffers` (failure → Crashlytics + dummy surface) | selection → gizmos | [16 §7, §11](16-rendering-pipeline.md) | C |
| 13 | Callbacks: frame flow → `EditActivity` → timeline `W1c(frame)` (playhead follows, no scroll echo), level meter `SP.Uo(frame)` with peak decay, lag measurement (`lagFrames` from −30, "Experiencing Preview Lag?" once) | frame, peak → UI | [12 §7.2](12-timeline-and-playback.md), [11 §2.4](11-editor-architecture.md) | C (flows) / I (lag notice) |
| 14 | GL OOM: `OpenGLOutOfMemoryException` → `oomCount++`, `gl_out_of_memory` event, clear video cache, `trimImageCacheMemory(true)`, skip frame | error → recovery | [16 §11](16-rendering-pipeline.md) | C |

**Scrub (paused).** Timeline scroll changes `internalScrollX`; `dispatchScrollEvents` coalesces into one frame notification per message loop → `EditActivity` seek → `SP.HI(frame)` → `previewer.seek(Time(timeFromFrameNumber))` → one indication → one render in `PAUSE` mode ([12 §2.2, §7.1](12-timeline-and-playback.md)).

---

## 7. Export MP4 (plus GIF and image sequence)

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant EA as EditActivity
  participant CR as CrisperManager (xAo/I28)
  participant EL as ExportListFragment (UO6/C3238qf)
  participant LA as ExportLauncher (p160Qk/AbstractC2767r)
  participant FL as ExportFlow (p160Qk/AbstractC2763j)
  participant SE as SceneExporter (p119Lv/Wre)
  participant PIPE as FelliniExportPipeline (p119Lv/AbstractC2089n)
  participant ENC as MediaExporter (aUP/fuX)
  participant PV as ExportPreviewActivity
  participant SV as SaveToStorageActivity
  U->>EA: share button
  EA->>CR: did_tap_main_editor_present_export_dialog (watermark v2 popup)
  EA->>EL: show sheet (rows from export_menu_items)
  U->>EL: VIDEO row, resolution, codec, fps, quality
  EL->>EA: mo11925E2(id, ExportInfo, templateToggle)
  EA->>CR: did_tap_main_editor_export/video (rewarded ad / paywall)
  EA->>EA: blockers (xhQ/I28) → pro-feature dialog / ads
  EA->>LA: ViF(scene, ExportParams, "mp4", "video/mp4")
  LA->>FL: xMQ(...)
  FL->>FL: cache key, checkCanExport, progress dialog
  FL->>SE: exportScene (lock + wakelock)
  SE->>PIPE: ty → te (video path)
  PIPE->>ENC: adjusted settings, encoders + muxer
  loop PTS i/fps
    PIPE->>PIPE: renderWithGpu(EXPORT) into encoder surface
  end
  ENC-->>FL: EOS, muxer.stop → ExportOutcome
  FL-->>LA: ExportFlowResult
  LA->>CR: on_export_completed
  LA->>PV: AbstractC3635eO.m13476n(extras)
  U->>PV: Save → SV (MediaStore) / Share → ShareHelper
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | `share` button (nav bar) → Crisper `did_tap_main_editor_present_export_dialog` (watermark popup when `watermark_v2_enabled`), then `ExportListFragment (UO6/C3238qf, 105 stubs)` rows from Oracle `export_menu_items` | — → menu | [11 §8.2](11-editor-architecture.md), [20 §2.1](20-export-pipeline.md), [22 §5.4](22-account-iap-monetization.md) | I |
| 2 | Per-mode settings `ExportInfo (UO6/C3244w6)` persisted in `videoExportInfo`: resolution (short side, gated by `maxLayers* > 0`), codec AVC/HEVC, fps FULL/REDUCED/LOW (`UO6/AbstractC3232iF`), quality 0–100; estimate via `FileSizeEstimator` and `BitrateCalculator` (table × fps factor × 0.5 for HEVC) | Persist + scene → `ExportInfo` | [20 §2.2-2.5](20-export-pipeline.md) | C |
| 3 | `EditActivity.mo11925E2(id, exportInfo, isTemplateToggledOn, …)` (stub) → Injet `DID_TAP_MAIN_EDITOR_EXPORT` (`EditActivity$C7473Md`) or Crisper `did_tap_main_editor_export/video` | menu id → monetization gate (§9) | [11 §2.4](11-editor-architecture.md), [22 §5.2](22-account-iap-monetization.md) | C (Injet hook class) / I (dispatch) |
| 4 | Export blockers `ExportProFeatureChecker (xhQ/I28)`: member effects, advanced easing, layer parenting, camera, minus live Room unlocks; "watch N ads" flow `xAo/C17709qf` (7-day unlock) | scene + benefits → blocker list | [22 §8.3, §9.2](22-account-iap-monetization.md) | C |
| 5 | Watermark options `GetWatermarkOptionsUseCase (fVJ/C14440Ml).mo73286rl(projectId)` → `WatermarkOptions(shouldHide, newDesign)` | licence + unlock → options | [22 §7](22-account-iap-monetization.md), [20 §6](20-export-pipeline.md) | C (the mod forces hide; §9) |
| 6 | `SceneExporterKt.exportParamsVideo(scene, exportInfo, …)` (PairIP): `ExportParams(w,h short side, audioBitrate, videoBitrate, idrInterval, fphs, VIDEO_MPEG4, audio, video, startFrame=0, endFrame, "video/avc"|"video/hevc", "audio/mp4a-latm", …)` | ExportInfo → `ExportParams` | [20 §3.2, §3.4](20-export-pipeline.md) | I |
| 7 | `ExportLauncher.ViF` (`p160Qk/AbstractC2767r.java:157`) launches `ExportFlow.xMQ` in `lifecycleScope` | params → flow | [20 §4.1](20-export-pipeline.md); source checked | C |
| 8 | Flow: validate extension; empty range alert; cache key `SHA1(scene.sha1 + params.toString() + placement)`; cache hit returns early (appends share date); `checkCanExport` (PairIP) → "This project cannot be exported" + Export anyway; delete old file; `export_begin`, `Started` | params → `cache/export/<key>/<title>.mp4` path | [20 §4.2-4.5](20-export-pipeline.md), [08 §9](08-storage-packages-backup.md) | C (flow) / I (checks) |
| 9 | `runExport`: `lockForExport()`, wakelock `AlightMotion::Export`, progress dialog with cancel → `job.cancel` | — → running job | [20 §4.3](20-export-pipeline.md) | C |
| 10 | `SceneExporter.exportScene` (`p119Lv/Wre`): `RenderingThreadExecutor("felliniExport", recordable EGL)`, `SceneExportCompositionInstruction`, `FelliniExportPipeline.ty` → MP4 → `te` (body PairIP) | — → progress flow | [20 §5.1-5.3](20-export-pipeline.md) | C / I (te body) |
| 11 | Settings adjust `H64/C1246j`: nearest encoder size (≤8 px alignment), clamped bitrate (`aUP/C3894Xo`, `C3904j`); portrait → rotated landscape + `setOrientationHint(90)` | `FMExportSettings` → device-supported params | [20 §5.3-5.4](20-export-pipeline.md) | C |
| 12 | `MediaExporter (aUP/fuX)`: video encoder Surface input (`COLOR_FormatSurface`, `i-frame-interval 1`, float frame rate), async callback on "Exporter handler"; AAC encoder fed PCM16 from the Fellini mix; codec-name fallback; `MediaMuxer(fd, MPEG_4)` started once all tracks have formats | frames + PCM → MP4 | [20 §5.4](20-export-pipeline.md), [19 §6.11](19-media-decode-and-audio.md) | C (video) / I (audio feeder) |
| 13 | Frame clock `k9w/AbstractC15301j.J2`: `t_i = range.start + i/fps`; compositor `HI(executor)` renders `frameNumberFromPTSNanos(t_i)` with `renderWithGpu(EXPORT, topLevel=true, watermark)` (video lookups use frame, then frame−1…−5), `eglPresentationTimeANDROID(t_i − start)` | PTS → encoded frame | [20 §5.2-5.3](20-export-pipeline.md), [16 §3.3](16-rendering-pipeline.md) | C |
| 14 | Progress `FMProgressValue` → `ExportProgress(round(p·durationMs), durationMs)` → dialog `%` and ETA text | — → UI | [20 §4.4](20-export-pipeline.md) | C |
| 15 | Result: `projectsExported++`, `export_uniqueproject_complete` (first time), `export_complete`, `ExportFlowCompleted`, `meta.json` (`ExportMetadata`); failure → `"MP4 Export Failed"` dialog with device caps string | outcome → `ExportFlowResult` | [20 §4.3, §8](20-export-pipeline.md) | C |
| 16 | Post: Crisper hook `on_export_completed` (`AbstractC2767r.java:172`, `xAo/rv6`; no branch in mnt.js 8.10.0), then `ExportPreviewLauncher (Y48/AbstractC3635eO.m13476n)` with `DATA_FILE`, `SAVETOSTORAGETARGET`, `MIMETYPE`, `EXPORT_SNAPSHOT`… | result → preview activity | [20 §7.1](20-export-pipeline.md), [22 §5.2](22-account-iap-monetization.md); source checked | C |
| 17 | `ExportPreviewActivity`: Media3 player; **Save** → `SaveToStorageActivity` (API 29+: MediaStore `Movies/Alight Motion`, pending flag, copy; API <29: copy + MediaScanner); **Share** → `ShareHelper.T` with FileProvider Uri and a "Save to storage" `LabeledIntent`, chooser result via `ChooserResultReceiver` → `share_exportedmedia{target}` | file → gallery copy or external app | [20 §7.1-7.2](20-export-pipeline.md), [21 §2-3](21-share-and-links.md) | C |

**Variants.**

| Variant | Differences from the MP4 path | Doc ref | Conf. |
|---|---|---|---|
| GIF (`action_export_gif`) | `exportParamsGif` (`format = GIF`, no audio); "GIF Export Warning" when short side > 640, fphs > 3100 or > 20 s; `PIPE.gh` image path with `GifExportContext (p160Qk/g9s)`: `GIFLibWrapper.newInstance(path, w, h, loop=0, MedianCut, dither=false)`, PBuffer `C18059OU(w,h)`, per frame `writeGLFrame(delayCs)` (`glReadPixels`, exact palette ≤256 colours else Leptonica median cut, GCE transparent index 255, rows written bottom-up); first frame delay 0; preview via Fresco; saved to `Pictures/Alight Motion` | [20 §5.5](20-export-pipeline.md), [18 §2.3-2.5](18-native-other-libs.md) | C |
| Image sequence (`action_export_image_sequence`) | `exportParamsImageSeqInZip` (`PNG_ZIP`/`JPEG_ZIP`, `opaque = format != PNG`); `ImageSeqZipExportContext (p160Qk/DAz)`: entries `%04d_<delayCs>.<ext>` via readback + `Bitmap.compress`; ZIP has no public save dir (share only) | [20 §3.1, §5.6](20-export-pipeline.md) | C (context) / I (params) |
| Current frame PNG (`action_export_current_frame_png`) | `exportParamsImage` one-frame range, `SingleImageExportContext (p160Qk/C2758Z)` | [20 §5.6](20-export-pipeline.md) | C / I |
| Template toggle | `TemplateExportFlow (gIX/afx.t)` uploads the package first, builds link/QR images, inserts a 3 s QR intro/outro card with a no-watermark window, then the MP4 path | [21 §6.1](21-share-and-links.md), [20 §7.4](20-export-pipeline.md) | C |

---

## 8. Share and import

### 8.1 Share a project package (alight.link)

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant L as ProjectPackageShareLauncher (gIX/Dsr)
  participant S as ProjectPackageShare (gIX/AbstractC14533QJ)
  participant PK as ProjectPackager (p113LM/iwV)
  participant FN as Firebase Functions
  participant ST as Firebase Storage
  participant R as Result adapter (gIX/C14529M)
  U->>L: SHARE_PROJECT (editor) or project list Export
  L->>L: signed in? else sign-in prompt (PJ9/DAz)
  L->>S: mUb(projects, scenes, snapshots, thumbnailMaker)
  S->>PK: WPU(target cache/share/t<ms>/<name>.amproj)
  PK-->>S: (requiredEffects, maxFFVer), content sig
  S->>S: thumbnails 1200/512/256/128
  S->>FN: makeAMProjectPackageId{packageSize}
  S->>ST: share/u/<uid>/p/<pid>/{projectfiles.zip, meta.json, thumbs}
  S->>FN: registerAMProjectPackage{packageInfo}
  S->>FN: getProjectMetadata → shortLink
  S-->>R: link, largePackage, liteAvailable
  U->>R: share link / QR / copy
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Entry: editor menu `SHARE_PROJECT` (`action_share_project`, Crisper `did_tap_main_editor_export/project_package` → paywall for free users) or project list selection Export | project ids → launcher | [20 §2.1](20-export-pipeline.md), [22 §5.4](22-account-iap-monetization.md) | I |
| 2 | `ProjectPackageShareLauncher (gIX/Dsr).J2/xMQ`: confirm "Share N projects"; signed-in check (`FirebaseAuth.uid`), else `SignInPopupShown`, FirebaseUI via `PJ9/DAz`, retry | → upload or sign-in | [21 §5.1](21-share-and-links.md) | C |
| 3 | `ProjectPackager (p113LM/iwV)`: collect `externalMediaSequence` URIs, unique entry names, stream media bytes with SHA-1, rewrite URIs to `amproj:<entry>`, pretty XML per project, `manifest.txt` (`SHA1:filename`) | projects + media → `.amproj` ZIP | [08 §5.1-5.2](08-storage-packages-backup.md) | C |
| 4 | Upload: `makeAMProjectPackageId{packageSize, acctTestMode}` → `packageId` + `freeUserMaxDownloadSize`; Storage `share/u/<uid>/p/<pid>/`; `registerAMProjectPackage{packageInfo: SharedProjectPackageInfo}`; `getProjectMetadata` for `shortLink`; analytics `share_projectpkg_*` | file → link | [08 §7.1-7.2](08-storage-packages-backup.md), [23 §4.1](23-backend-network-analytics.md) | C |
| 5 | Result screen: share link text "Import Alight Motion Project: <link>", QR JPEG (500×500 ZXing) share/save, copy link | link → external apps | [21 §5.3](21-share-and-links.md) | C |

### 8.2 Share as plain XML

`EXPORT_XML` → `XmlShare (p384lK/AbstractC15891n.rl)`: one project → `serializeScene(pretty=true)` shared as `<title>.xml`, `text/xml`; several → zip of raw `projects/<id>.xml` as `alight_motion_xml_<ts>.zip`, `application/zip`; events `Started/Completed/Failed` with `exportFormat = 0x7f0a0080` ([21 §4](21-share-and-links.md), [08 §6.3](08-storage-packages-backup.md)). **C**. Media is **not** included.

### 8.3 Import: `.amproj`, XML, zip

```mermaid
sequenceDiagram
  autonumber
  participant OS as Android
  participant IA as ImportActivity
  participant VM as ImportViewModel (importer/xml/p287ui/C8250w6)
  participant UC as ImportTemplateUseCase (r53/InterfaceC16664aC)
  participant V as validateProjectPackageXML
  participant P as XmlSceneParser (r53/CN3)
  participant W as ImportProjectWriter (Ko8/UGc)
  OS->>IA: VIEW/SEND uri (+ MIME)
  IA->>VM: ck(uri, intent.type)
  alt text/xml or application/xml
    VM->>UC: importXML(uri)
  else application/zip
    VM->>UC: importXMLsInZip(uri) (only *.xml entries)
  else anything else (incl. null, octet-stream)
    VM-->>IA: "Unsupported file type"
  end
  UC->>V: {xmlString} → {xmlIsSafe}
  UC->>P: unserializeScene, reject PRESET, strip unknown effects, peak media ≤1000
  UC->>W: new UUID.xml, templateLink = source uri, importedXmlIds += uri
  VM-->>IA: CloseWithSuccess / CloseWithError → toast + finish
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | `ImportActivity` filters: `alightmotion:` VIEW, SEND zip/xml, SEND/VIEW `*.amproj` (file/content) | intent → `onCreate` (restored body) | [02 §5.2](02-manifest-and-components.md) | C |
| 2 | `ImportViewModel (C8250w6).ck(uri, type)`: dispatch by MIME only; XML → `importXML`, zip → `importXMLsInZip` (`r53/InterfaceC16664aC`, impl `r53/C16659C`, which reads only entries ending `.xml`, `C16659C.java:342-348`); other or null type → "Unsupported file type" | uri + MIME → coroutine | [02 §5.2](02-manifest-and-components.md), [08 §6.1-6.2](08-storage-packages-backup.md); source checked | C |
| 3 | Server validation `XmlValidationBackend` → callable `validateProjectPackageXML{xmlString}` → `xmlIsSafe` | text → bool | [08 §6.2](08-storage-packages-backup.md) | C |
| 4 | `XmlSceneParser (r53/CN3)`: parse, reject `type == PRESET`, drop unknown effect ids recursively, `makeMediaComp` peak ≤1000 | XML → `Scene` | [08 §6.2](08-storage-packages-backup.md), [07 §1.2](07-project-xml-format.md) | C |
| 5 | `ImportProjectWriter (Ko8/UGc)`: new `<uuid>.xml`, `templateLink = source uri`, `importedXmlIds += uri`; post-step `r53/C16669w6` | scene → project file; project shows under "Your Templates" (isXml) | [08 §2.2](08-storage-packages-backup.md), [04 §5.1](04-onboarding-home-projects.md) | C |
| 6 | Result: toast and `finish()`; ImportActivity never opens the editor | — | [04 §9](04-onboarding-home-projects.md) | C |

**`.amproj` through ImportActivity.** A `.amproj` delivered with `application/zip` takes the XML-in-zip path, so its media entries and `manifest.txt` are ignored and the `amproj:` URIs stay unresolved (missing media). With `application/octet-stream` or no MIME it fails as "Unsupported file type". The real package importer `ProjectPackageImporter (p113LM/qYU.m7157Xw)` is reached only from the link, cloud and element-download paths ([21 open question 5](21-share-and-links.md)). **I** (consequence) / **C** (dispatch).

**Projects tab XML import** goes through `MainTabProjectListFragment (p120M/Sis)` `xmlImporter` → `importXml(uri, type)` → the same use case, with progress `"Uploading XML"` and effects `HandleXMLImportSuccess/Error` ([04 §5.2](04-onboarding-home-projects.md)). **I** (VM stubs).

### 8.4 Import from an alight.link / share URL

```mermaid
sequenceDiagram
  autonumber
  participant OS as Android
  participant MA as MainActivity (stub dispatch)
  participant LI as AlightLinkImporter (p056Fg/afx)
  participant DL as DynamicLinkResolver (p466wQ/AbstractC17611w6)
  participant FN as Firebase Functions
  participant ST as Firebase Storage
  participant IM as ProjectPackageImporter (p113LM/qYU)
  OS->>MA: VIEW https://alight.link/xyz?source=qr
  MA->>LI: m3328eF(activity, uri, …)
  LI->>LI: signed in (iapManager.ck()) or forced? else sign-in first
  LI->>DL: rewrite alight.link → alight.page.link; resolveDynamicLink
  DL-->>LI: /am/share/u/<uid>/p/<pid>
  LI->>FN: getProjectMetadata{uid, pid, appBuild}
  LI->>LI: compatibility (maxFFVer, requiredEffects), popup (alink_popup)
  LI->>FN: requestProjectDownload{liteVersion}
  LI->>ST: download → cache/share/import_<ms>.tmp
  LI->>IM: m7157Xw(file, onFail, templateLink = share path)
  IM->>IM: manifest, video resolution pre-check, extract media → files/media/<hash>.<ext>
  IM->>IM: remap amproj: → am:, new UUIDs per scene
  IM-->>LI: ProjectImportResult (missing/media counts)
  LI-->>MA: onImportComplete → tdZ(packageId, result) → open editor / template editor
```

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | `MainActivity` filters `alight.to`, `alightcreative.page.link`, `alight.page.link`, `alightcreative.com/am/share/u/`; dispatch in stubs `Qg8`/`Hq$026`/`ZZU$027`. Other entries: feed `SaveElement`, Templates `KN(uri)`, bottom sheet `Import(uri)`, `ElementDownloadActivity`, tutorials | intent → link | [02 §5.1](02-manifest-and-components.md), [04 §9](04-onboarding-home-projects.md) | I (dispatch) |
| 2 | `p056Fg/afx.m3328eF`: event `a(uid, pid)`; if `iapManager.ck()` (signed-in flag, see §10 C5) or forced → import; else sign-in first. Oracle `sign_in_disabled_pp_import` can skip sign-in | link → import or sign-in | [21 §7.3](21-share-and-links.md), [22 §2.5](22-account-iap-monetization.md); source `afx.java:2371-2386` | C |
| 3 | `DynamicLinkResolver.nr`: `?source=`, rewrite host, `AppOpenedFromLink`, callable `resolveDynamicLink{short_link} → {long_link}`; must start `/am/share/u/` | short link → long path | [21 §7.2](21-share-and-links.md) | C |
| 4 | `getProjectMetadata` → `SharedProjectPackageInfo`, `download` gate (`allowed`, `sub-required-size`, `sub-required-other`, `not-allowed`); compatibility check; popup with thumbnail and project list | ids → decision | [21 §7.3](21-share-and-links.md), [08 §7.3](08-storage-packages-backup.md) | C |
| 5 | `requestProjectDownload{uid, pid, platform, appBuild, liteVersion}` → `downloadUri`; download to `cache/share/import_<ms>.tmp` | → package file | [21 §7.3](21-share-and-links.md) | C |
| 6 | `qYU.m7157Xw`: manifest required; video pre-check against `maxResWithVideo` (`VideoResolutionTooHighException`); extract manifest-listed media to `files/media/<proxyHash>.<ext>`; `unserializeScene(isPackage=true)` (drops `local` easing prefix, `locallyApplied=false`), remap `amproj:`/`am-docs:` → `am:`; write each scene to a new UUID with `templateLink`; bucket SCENE/ELEMENT/PRESET | zip → `ProjectImportResult` | [08 §5.3](08-storage-packages-backup.md) | C |
| 7 | Completion: `alink_import_complete`, "Missing Media" dialog if needed, `tdZ(packageId, result)` → editor, template editor (`TemplateImportPreviewActivity`) or preset preview | result → navigation | [04 §9](04-onboarding-home-projects.md), [13 §6](13-property-panels-and-tools.md) | I |

### 8.5 Cloud backup round trip

| # | Component | Data in → out | Doc ref | Conf. |
|---|---|---|---|---|
| 1 | Trigger: editor `CLOUD_BACKUP` (`action_upload_to_cloud`) → `EditActivity.AW8(projectInfo, triggerPoint, overwrite)`, or project list Cloud sub-tab / `R3E`; Crisper `did_tap_cloud_project_upload`; analytics `CloudUploadRequested` | project → upload request | [11 §2.5](11-editor-architecture.md), [04 §3.3](04-onboarding-home-projects.md), [22 §5.2](22-account-iap-monetization.md) | I |
| 2 | `CloudUploadInterruptions (backup/…/fuX).register(uid,pid)` | → `unfinishedCloudUploadTimestamps` | [08 §8.2](08-storage-packages-backup.md) | C |
| 3 | `UploadToCloud (backup/…/C8217Ml)`: thumbnail `thumb-med.jpg`, `ProjectPackager.WPU` → `cache/cloud/t<ms>/<name>.amproj`, quota check (`CloudStorageLimitReached`), reuse linked cloud id or `makeCloudProjectPackageId`, upload `projectfiles.zip`, `meta.json` (`CloudProjectPackage`), thumb to `cloud/u/<uid>/p/<cloudId>/`, `link(uid, localId, cloudId)` | project → cloud copy; temp file deleted | [08 §8.1-8.2](08-storage-packages-backup.md) | C |
| 4 | Server mirrors metadata into Firestore `account/<uid>/projects`; `GetCloudProjects (backup/…/l3D)` listener → `ProjectInfo.Cloud` list; status SYNCED/OUT_OF_SYNC/NOT_UPLOADED/NOT_DOWNLOADED from `cloudSyncTimeMillis` | Firestore → list + badges | [08 §8.1-8.2](08-storage-packages-backup.md), [23 §6.1](23-backend-network-analytics.md) | I (server write) / C (listener) |
| 5 | Download: `DownloadFromCloud (backup/…/C8223eO)`: `projectfiles.zip` → `cache/cloud/import_<ms>.tmp`; target local id (overwrite linked id or new UUID with " [1]"); `qYU.m7155X(file, projectId)`; relink and set sync time | cloud → local project | [08 §8.2, §5.3](08-storage-packages-backup.md) | C |
| 6 | Delete: `DeleteFromCloud (C8212C)` removes the three files and unlinks | — | [08 §8.2](08-storage-packages-backup.md) | C |

---

## 9. Monetization touchpoints along the journey (descriptive)

This section only maps where gates and hooks fire. It describes structure, not how to avoid them. Hook semantics are in [22 §5](22-account-iap-monetization.md). The mod discards the UI benefit checks at 15 sites and forces the watermark helper to "hide" ([22 §12](22-account-iap-monetization.md)); the stock behaviour is shown here.

```mermaid
flowchart LR
  A[Cold start] -->|on_intro_flow_completed| P1[intro paywall / survey / popups]
  B[Home tab tap / plus] -->|did_tap_home_screen_*| I1[interstitial check]
  C[Create project] -->|Injet DID_TAP_CREATE_PROJECT / did_tap_create_project| P2[paywall then maybe interstitial]
  C -->|res alert| P3[did_tap_res_alert_on_create/membership_options]
  D[Editor: add keyframe / add effect / plus] -->|did_tap_add_keyframe_button, did_tap_effect_panel_add_button, did_tap_main_editor_plus_button| I1
  E[Premium effect, advanced easing, parenting, camera] -->|did_tap_<feature>| PF[pro-feature popup: trial / ad / try]
  PF -->|watch_ad| RU[rewarded ad → Room unlock 168 h]
  F[Export dialog] -->|did_tap_main_editor_present_export_dialog| WM[watermark v2 popup]
  G[Export format] -->|did_tap_main_editor_export/*| GX[rewarded ad or paywall]
  G --> BL[blockers xhQ/I28 → watch N ads, 7 days]
  H[Package share / import / cloud] -->|project_package, package_import, cloud hooks| P4[paywall / size gate]
  K[Export completed] -->|on_export_completed| N[no branch in 8.10.0]
```

| # | Journey point | Hook / gate (emitter) | Typical outcome (free user, mnt.js 8.10.0) | Doc ref | Conf. |
|---|---|---|---|---|---|
| 1 | Phase 2 setup | `iapManager.n()` (Monopoly collector, SKU fetch, account doc listener), Crisper `loadScript` + context | `PurchaseState` published; `active_benefits` pushed to Crisper | [03 §6.1](03-startup-and-di.md), [22 §3.2](22-account-iap-monetization.md) | C |
| 2 | After onboarding / first launch | `on_intro_flow_completed` (`xAo/C17693M`); Injet `ONBOARDING`/`ON_INTRO_FLOW_COMPLETED` | price-decrease counter, surveys, intro paywall (playful / cloud tiers / yearly), "Alight 5" or creator popup | [22 §5.4](22-account-iap-monetization.md), [04 §2](04-onboarding-home-projects.md) | C (script) / I (trigger site) |
| 3 | Home tab taps, home plus, open project | `did_tap_home_screen_tab/*`, `did_tap_home_screen_plus_button`, `did_tap_open_project` | interstitial frequency check | [22 §5.2, §5.4](22-account-iap-monetization.md) | C |
| 4 | Create project | Injet `DID_TAP_CREATE_PROJECT` (confirmed in `C1726Q`); Crisper `did_tap_create_project`; resolution or fps above free cap → `did_tap_res_alert_on_create/membership_options` | dismissable paywall, maybe interstitial | [04 §7.3](04-onboarding-home-projects.md), [22 §5.2](22-account-iap-monetization.md) | C / I |
| 5 | Editor add, keyframe, effect add | `did_tap_main_editor_plus_button`, `did_tap_add_keyframe_button` (`xAo/Dsr`, fired in `AbstractC13952NO`), `did_tap_effect_panel_add_button` | interstitial check | [13 §1.3](13-property-panels-and-tools.md), [22 §5.2](22-account-iap-monetization.md) | C |
| 6 | Pro features in the editor | `did_tap_premium_effect/<id>`, `did_tap_advanced_easing`, `did_tap_layer_parenting`, `did_tap_camera_object` (or Injet `ProFeatureGateway p154Q/C2650Pl` when `is_injet_enabled`) | pro-feature popup; "watch an ad" → `unlock_pro_features` 168 h per project; "try it first" → allowed in editor, blocks export | [22 §5.5, §8.3, §9.1](22-account-iap-monetization.md) | C |
| 7 | Watermark | `did_tap_watermark/delete*`; `WatermarkOptions` from `fVJ/C14440Ml` (editor: hide if benefit or v2 enabled; export: hide only with benefit/unlock) | paywall, or 24 h rewarded unlock | [22 §7](22-account-iap-monetization.md), [20 §6](20-export-pipeline.md) | C (use case) / I (stock helper) |
| 8 | Export | `did_tap_main_editor_present_export_dialog`, `did_tap_main_editor_export/<format>` / `did_tap_project_list_export/<format>`, blockers `xhQ/I28`, "watch N ads" `xAo/C17709qf` | rewarded ad (blocking on dismiss); package/cloud formats → paywall | [22 §5.4, §8.3, §9.2](22-account-iap-monetization.md) | C |
| 9 | After export | `on_export_completed` (`xAo/rv6`, fired in `p160Qk/AbstractC2767r.java:172`) | no action in 8.10.0 | [20 §4.1](20-export-pipeline.md), [22 §5.2](22-account-iap-monetization.md) | C |
| 10 | Share page close | `did_tap_share_page_close` | interstitial | [22 §5.2](22-account-iap-monetization.md) | C |
| 11 | Package share and import | `ProjectPackageSharing` benefit; free download size limit (`getProjectPackageFreeUserMaxDownloadSize`, `download = sub-required-size` with lite offer); `did_tap_project_package_import/alert/membership_options` | paywall or lite download | [22 §9.1](22-account-iap-monetization.md), [21 §7.3](21-share-and-links.md) | C |
| 12 | Cloud | `did_tap_cloud_get_more_space`, `did_tap_cloud_project_upload/download`; quota by `CloudStorageLow/High` and `client_config/cloud_storage` | paywall; `full_storage_<n>MB` error | [22 §9.1](22-account-iap-monetization.md), [08 §8.2](08-storage-packages-backup.md) | C |
| 13 | My Account | `did_tap_account/membership_options`, `did_tap_account_get_discount`, Injet `DID_TAP_ACCOUNT_MEMBERSHIP_OPTIONS` | paywall (members get the upsell) | [04 §8.3](04-onboarding-home-projects.md), [22 §5.4](22-account-iap-monetization.md) | C |
| 14 | Purchase | Paywall → `PurchaseBillingManager (cd/g9s)` → Monopoly → `verifyPurchase` / account doc → `PurchaseState` | benefits recomputed; welcome dialog on resume | [22 §3.7, §6](22-account-iap-monetization.md) | C |

---

## 10. Cross-doc consistency

Contradictions between docs, with the side the source supports. "Checked" means the cited source was read for this doc.

| # | Doc A says | Doc B says | Source verdict | Evidence |
|---|---|---|---|---|
| C1 | [17 §Scope](17-native-nanovg.md): "Only an arm64-v8a build ships (`apktool/lib/` has no other ABI directory). **Confirmed.**" | [01 §1](01-overview.md), [18 §1](18-native-other-libs.md): both `arm64-v8a` and `armeabi-v7a` ship 16 libraries each, including `libalight-nanovg.so` (196,168 B on v7a) | **01/18 are right.** `apktool/lib/` contains both ABI directories with the same 16 files | `ls apktool/lib/*` (checked) |
| C2 | [19 §4.1](19-media-decode-and-audio.md) and its architecture diagram: thumbnail directory is `files/videothumbs` | [08 §1.1](08-storage-packages-backup.md): `HI0/afx.m4455HI` returns `cacheDir/videothumbs` | **08 is right** (cache dir) | `HI0/afx.java:41-46` (checked) |
| C3 | [08 §2.1, Open question 2](08-storage-packages-backup.md): ProjectHolder Intent extra and Bundle key names and the default title are encrypted and **Unknown** | [11 §7.1](11-editor-architecture.md), [04 §7.3](04-onboarding-home-projects.md): keys are `projectID`, `nestedSceneIdPath`, `projectTitle`, `projectType`, `projectWidth`, `projectHeight`, `projectFPHS`, `projectBGColor`, `templateLink`; default title "Untitled Project" | **11 is right.** The XOR pool in `p113LM/Wre` decodes to exactly these strings | `p113LM/Wre.java:75` pool; decoded offsets 129, 146, 175, 231, 243, 277, 289, 327, 339 (checked) |
| C4 | [03 §9](03-startup-and-di.md): `libjavet` is loaded on the first `V8Host.getV8Instance()`, "Crisper `loadScript` (phase 2, #4) or the first scripted element" | [15 §8.4](15-scripting-v8.md), [10 §2.1](10-other-assets.md): `initLiveShapes` warms every shape with `getShapeOutline(shape)` on the `liveShapesLoader` thread, creating 20 `JSWrapper` runtimes | **15 is right.** V8 loads during phase 1 (#6, EngineData) on the background loader thread, before Crisper | `LiveShapeKt.java:111-125` (checked) |
| C5 | [02 §5.1](02-manifest-and-components.md): in `p056Fg/afx.m3328eF`, "if the user is premium (`iapManager.ck()`)… it imports the link directly" | [22 §2.5](22-account-iap-monetization.md): `ck()` is the **signed-in** flag | **22 is right.** `mo49875ck()` returns `f63835r`, the same flow object as `f63805Ik`, which is set to `firebaseUser != null` | `C7428n.java:2945-2946, 4034, 4112-4115`; `p056Fg/afx.java:2384` (checked) |
| C6 | [24 §2.3.2](24-protection-and-mod.md): "`f0P`… (`C14104ZJ` 110 ElementEditFragment, `C14185iP` 108 ProjectSettings, `C14280tC` 97 EffectsFragment)" | [13 §3.1](13-property-panels-and-tools.md), [99](99-roadblocks.md): `C14104ZJ` = EffectsFragment (110), `C14280tC` = ElementEditFragment (97) | **13/99 are right**; 24 swaps the two names | SMAP headers `f0P/C14104ZJ.java:147` (`EffectsFragment.kt`) and `f0P/C14280tC.java:48` (`ElementEditFragment.kt`) (checked) |
| C7 | [13 §2.1](13-property-panels-and-tools.md): new-element default durations are "in the PairIP part of `C7627VS` (**Inferred**)" and new elements run "to the project end or a default duration" | [11 §6](11-editor-architecture.md): `C7627VS` is readable; end = `roundToFrameEnd(now) + defaultLayerDuration` (groups +2000 ms) | **11 is right.** `C7627VS` has no `native` methods; every add uses `m4619az(activity) + Persist.defaultLayerDuration`; only the camera uses `totalTime` (falling back to `defaultLayerDuration + now`) | `C7627VS.java:904, 918, 989, 1030, 1189, 1204` (checked) |
| C8 | [22 §5.1](22-account-iap-monetization.md): the remote script key is `crisper_script_v8` | [03 §6.1](03-startup-and-di.md): "Script = `settings.crisperScript` (Oracle)" | Not a real conflict: 03 uses the Kotlin property name, 22 the JSON key of `AlightSettingsEntity`. Use `crisper_script_v8` for the wire format | [22 §11](22-account-iap-monetization.md) |
| C9 | [23 §4.1](23-backend-network-analytics.md), [08 §7.3](08-storage-packages-backup.md): the download callable name is encrypted, "probably `requestProjectDownload`" (**Inferred**) | [21 §7.3](21-share-and-links.md): names `getProjectMetadata` and `requestProjectDownload` decoded at `p056Fg/afx.java:2090-2093` (**Confirmed (decoded)**) | **21 supersedes** 08/23 (decoded with the same XOR scheme verified in C3). Not re-decoded here | [21 §7.3](21-share-and-links.md) |
| C10 | [04 §7.3](04-onboarding-home-projects.md) diagram: "Injet hook DID_TAP_CREATE_PROJECT" | [22 §5.2](22-account-iap-monetization.md): Crisper hook `did_tap_create_project` (`xAo/C17704eO`) | Both exist. `C1726Q` calls **Injet** in its readable coroutine; the Crisper hook object exists for the Crisper path (the switch between them sits in stubs) | `p103KC/C1726Q.java:254-290` (checked) |
| C11 | [24 §2.1](24-protection-and-mod.md): `restoreString()` writes about 1,430 literals | [01 §7](01-overview.md), [03 §1.1](03-startup-and-di.md): 1,511 | Counting method differs (24 acknowledges it). Neither affects the rebuild | [24 Open questions](24-protection-and-mod.md) |
| C12 | [24 §2.3.1](24-protection-and-mod.md): `TimeKt` has 22 stubs | [06 §2.1](06-keyframes-easing-animators.md), [99](99-roadblocks.md): 21 functions (plus the constant `NS_PER_MS`) | Minor counting difference (24 likely counts a synthetic bridge). Treat 21 functions as the spec surface | [06 §2.1](06-keyframes-easing-animators.md) |
| C13 | [20 §5.5](20-export-pipeline.md), [20 Open question 5](20-export-pipeline.md): GIF palette scope, transparency and disposal are native and **Inferred/Unknown** | [18 §2.4-2.5](18-native-other-libs.md): global table from frame 1 plus local tables every frame, GCE `packed=0x05` (disposal 1, transparent index 255), loop via NETSCAPE2.0, rows bottom-up (**Confirmed** from Ghidra) | **18 supersedes** 20 | [18 §2.4](18-native-other-libs.md) |
| C14 | [12 §7.4](12-timeline-and-playback.md) step 1: "keep a running average of render time" | [16 §10](16-rendering-pipeline.md): `avg = (avg + last)/2` | Consistent; 16 gives the exact update (`fuX.java:1783`). 12's step 10 "(25·new + 75·old)/100" is a different statistic (frame stats), not the divisor average | `p177Si/fuX.java:1783, 1808-1824` (checked) |
| C15 | [00 Glossary](00-glossary.md): `p085I/Dsr` "JSWrapper" listed under Crisper context in early drafts | [15 §9](15-scripting-v8.md): `p085I` is used only by scene scripting; Crisper builds its own runtime in `kuA/C15851Ml` | **15 is right**; the glossary row is already corrected ("Corrected in doc 15") | [00](00-glossary.md) row `p085I/Dsr` |
| C16 | [04 §9](04-onboarding-home-projects.md) diagram: ImportActivity calls "vm.import(uri, type) (r53/C16659C)" for `.amproj, xml, zip` | [08 §5.3, §6](08-storage-packages-backup.md): `.amproj` packages are read by `p113LM/qYU` | Both are true for different entry points; ImportActivity never reaches `qYU`. An `.amproj` sent with `application/zip` is processed as a zip of XMLs and loses its media (§8.3) | `C8250w6.java:73-152`, `r53/C16659C.java:342-348` (checked) |
| C17 | [16 §5.3](16-rendering-pipeline.md), [10 §1.2](10-other-assets.md): `C18065R6` = CheckerOutProgram (MASK on opaque target), `C18046Fl` = CheckerInProgram (EXCLUDE) | [00 Glossary](00-glossary.md): "`p484z/C18065R6`, `C18046Fl` MASK and EXCLUDE compositing programs" | Consistent (glossary is the coarse label). [14 §10.2](14-element-types-deep-dive.md) uses the same mapping | — |

---

## Rebuild notes

1. **Keep the hand-offs, not the classes.** Each flow above crosses the same few seams: `Scene` snapshot → `SceneHolder` dispatch → (undo, autosave, player, timeline, panels); `Scene` → Fellini composition → frame clock → `renderWithGpu`; `ExportParams` → encoder pipeline → cache dir → preview → MediaStore/share. A rebuild should make each seam an explicit interface with immutable inputs.
2. **Startup.** Two phases are worth keeping: a short synchronous list (crash reporting, native libs, kick-off of effect/shape/font registries on background threads with ready signals) and a suspendable, retryable setup (settings, billing, rules, consent). Do not warm a JS runtime per live shape at startup; compute default outlines lazily or precompute them at build time (C4).
3. **Create/open.** Pass `(id, title, type, w, h, fphs, bg)` and let the editor build and clamp the scene. Do not write the file until the first save; keep the xml → xmlbak → xmltmp → legacy restore order and replay the nested path.
4. **Edit loop.** One holder, synchronous observers, whole-document undo with gesture batches, a 400 ms debounced atomic save keyed on object identity, and a separate immediate save on pause and on saving instance state.
5. **Effects.** Resolve the effect definition at insert time, store only id + instance id + keyable params, compile shaders lazily per `(effectId, group)` with the helper-overload fallback, and keep the pass/buffer/iteration semantics of [09 §6](09-effects-xml-format.md).
6. **Playback.** Audio is the master clock; video samples it per vsync; decode budget 3 decoders/256 MB; adaptive preview divisor (45/25 ms, max ÷3) only while playing or scrubbing; full-resolution overlay pass.
7. **Export.** Reuse the preview compositor and the same PTS→frame mapping; surface-input encoders with nearest-size fallback; muxer starts after all formats; cache by content hash; cancellation via structured concurrency. Fix the known defects: speed-changed audio is silent, `loop` is ignored for audio, GIF delays are shifted by one frame and index 255 is always transparent ([18 §2.3, §2.5](18-native-other-libs.md), [19 §6.2](19-media-decode-and-audio.md)).
8. **Import.** Sniff content (`PK\3\4` vs `<?xml`) instead of trusting the MIME type, and route `.amproj` files to the package importer, not the XML-in-zip path (C16). Keep server-side XML validation and the local PRESET/unknown-effect/media-peak checks.
9. **Links and cloud.** Keep the long-link form `alightcreative.com/am/share/u/<uid>/p/<id>` as canonical, resolve short links through your own service, gate by metadata before download, and import with the share path as provenance.
10. **Monetization.** Model hooks as stable string ids with a typed action schema and `block_flow`. Implement the gates as real conditions; the mod's discarded checks are not a reference.

## Open questions

1. `EditActivity` and `MainActivity` glue (onCreate order, preview touch hit-testing and tap cycling, toolbar state machine, export menu id → `ExportParams` mapping, intent dispatch) remains PairIP; every **I** step in §2-§4 and §7 depends on it ([99 R1](99-roadblocks.md)).
2. Which path calls `UndoManager.registerDocState` (presumably `onSceneUpdate` on root identity change) and whether selection-only changes are recorded ([11 Open questions](11-editor-architecture.md)).
3. Whether the Crisper hook `did_tap_create_project` is ever fired when Injet is disabled, or only Injet's `DID_TAP_CREATE_PROJECT` (C10).
4. Whether any readable or stubbed path imports a raw `.amproj` opened from a file manager through the package importer (`qYU`), or whether such files always fail or lose media (C16, [21 Open question 5](21-share-and-links.md)).
5. The exact `SceneExporterKt.exportParams*` defaults (audio rate, channels, bitrates, rounding) and the `checkCanExport` thresholds ([20 Open questions](20-export-pipeline.md)).
6. Where production Remote Config `fetchAndActivate` runs, which affects the feed and lag-feedback config in flows 1 and 6 ([03](03-startup-and-di.md), [23](23-backend-network-analytics.md)).
7. How `CompositionTimestamp.systemTime` is anchored to the `AudioTrack` playback head (A/V sync accuracy in flow 6, [12 Open questions](12-timeline-and-playback.md)).
