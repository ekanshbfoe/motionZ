# 03. Startup and dependency injection

## Scope & sources

This document traces everything from process start to the first interactive home screen:

- the Application class chain and its static initializers (PairIP, the mod signature killer, Hilt);
- the order in which ContentProviders run;
- the Hilt/Dagger graph (every singleton binding);
- the two initializer phases: phase 1 runs blocking in `Application.onCreate`; phase 2, "AppSetup", runs behind a setup fragment on `MainActivity`;
- the order native libraries are loaded;
- Firebase, Bending Spoons (BS) and ads SDK initialization;
- the readable parts of `MainActivity.onCreate`;
- the device capability check (`p358j`, `p017C6`, `assets/data/device_capabilities.csv`).

Paths are relative to `analysis/ultra-motion-6.6.6/`.

Main sources:
- `jadx/sources/com/pairip/{application/Application,StartupLauncher,RestoreMethod}.java`
- `jadx/sources/p369k/ApplicationC15285.java`
- `jadx/sources/IvA/*` (`AbstractApplicationC1491Xo`, `AbstractC1497qz`, `AbstractC1488C`, `AbstractC1495n`)
- `jadx/sources/com/alightcreative/app/motion/AlightMotionApplication.java`
- `jadx/sources/gpz/AbstractC14625j.java`
- `jadx/sources/td9/*.java`
- `jadx/sources/Asx/*`
- `jadx/sources/p357i6/*`
- `jadx/sources/zIC/AbstractC18140qz.java`
- `jadx/sources/com/alightcreative/app/motion/activities/main/{MainActivity,C7838ci,Wre,g9s}.java`
- `jadx/sources/p103KC/s6u.java`
- `jadx/sources/p358j/*`, `jadx/sources/p017C6/*`
- `apktool/smali_classes3/Asx/w6.smali` (for the method JADX failed to decompile)

## 1. Application class chain

```text
android.app.Application
 └─ p369k.ApplicationC15285            (mod: "ApkSignatureKillerEx")
     └─ IvA.AbstractApplicationC1491Xo  (Hilt_AlightMotionApplication: component holder, inject())
         └─ com.alightcreative.app.motion.AlightMotionApplication  (real app)
             └─ com.pairip.application.Application   (manifest android:name; PairIP wrapper)
```

Evidence: `p369k/ApplicationC15285.java` ("k.ۜ۟ extends Application"), `IvA/AbstractApplicationC1491Xo.java:12`, `AlightMotionApplication.java:35`, `com/pairip/application/Application.java:8`. Confirmed.

### 1.1 Static initialization (class load), in JVM superclass-first order

| Step | Class `<clinit>` | What it does | Evidence | Conf. |
|---|---|---|---|---|
| S1 | `p369k.ApplicationC15285` | Mod-injected "APK signature killer" (a public template). It runs first and makes signature queries for this package report the original Alight Motion certificate instead of the mod's re-signing certificate. A second, file-redirect capability is present but disabled. Mechanism details are intentionally omitted; see [24 §2](24-protection-and-mod.md). Not part of stock Alight Motion; the rebuild drops it. | `p369k/ApplicationC15285.java:310-312` (static block) | C |
| S2 | `IvA.AbstractApplicationC1491Xo` | `StartupLauncher.launch()` | `IvA/AbstractApplicationC1491Xo.java:32-34` | C |
| S3 | `AlightMotionApplication` | (no static init) | | C |
| S4 | `com.pairip.application.Application` | `System.loadLibrary("pairipcore")`, then `StartupLauncher.launch()` (a no-op the second time) | `com/pairip/application/Application.java:9-12` | C |

`StartupLauncher.launch()` (`com/pairip/StartupLauncher.java:84-92`) is synchronized and runs once (guarded by `launchCalled`):
- `restoreString()` (line 113+) assigns 1,511 decrypted string constants to static fields of obfuscated holder classes. The app later reads these instead of literals.
- `restoreMethod()` (lines 93-111) resolves **17** `java.lang.reflect.Method` handles by exact `toGenericString()` through `RestoreMethod.get` (`com/pairip/RestoreMethod.java:22-34`). The lifecycle methods dispatch through these handles:

| Handle field | Target static method (readable body) |
|---|---|
| `ARvULgsejMmTuN.hQu` | `AlightMotionApplication$c2020060317.onCreate(app)` |
| `KDyatQ.PBSlRS` / `.EYOFMHHoF` / `.ZMClKvQ` / `.AWYoSThvOO`, `OAxfmSwmk.DBkyctLEdU`, `xkISd.nEMxZtIktN` | `MainActivity$c2020060321.onCreate`, `…17.onStart`, `…20.onPause`, `…18.onStop`, `…22.onResume`, `…19.onDestroy` |
| `KDyatQ.CpuCzIwfbrkdid` | `ImportActivity$c2020060317.onCreate` |
| others | `GenericIdpActivity` and `RecaptchaActivity` `onCreate/onResume`, `CustomTabActivity` `onCreate/onDestroy`, `PreviewActivity.onCreate`, `OracleCallbackActivity.onCreate`, `RevocationBoundService.onBind` |

Note: S2 runs `StartupLauncher` **before** `libpairipcore` is loaded (S4). This works because `restoreString` and `restoreMethod` are pure Java. Confirmed.

### 1.2 Instance phase (framework order)

1. `ActivityThread` creates `com.pairip.application.Application` and calls **`attachBaseContext(Context)`**. This method is `native` (PairIP VM); so are `getBaseContext()` and `getPackageName()` (`com/pairip/application/Application.java:14-21`). Inferred behavior: it runs the PairIP integrity and license logic, then `super.attachBaseContext`. `getPackageName` may be virtualized so tampering is harder to detect. **Unknown body.**
2. ContentProviders are installed in descending `initOrder` (§2).
3. **`Application.onCreate()`** runs (§3).

## 2. ContentProvider phase (before `Application.onCreate`)

| Order | Provider | initOrder | Work | Conf. |
|---|---|---:|---|---|
| P1 | `s.ۖۗ` crashprovider (mod) | 2147483647 | `native onCreate` (Unknown; probably installs the mod runtime or a crash handler) | I |
| P2 | `s.ۗۛ` permissionprovider (mod) | 2147483646 | `native onCreate` (Unknown) | I |
| P3 | `s.ۗ۟` prefsprovider (mod) | 100 | `native onCreate` (Unknown) | I |
| P4 | `FirebaseInitProvider` | 100 | `FirebaseApp.initializeApp(context)` for the **default** app (project `alight-creative`, from resource strings). Crashlytics, Analytics and Perf collection stay disabled by manifest meta-data until runtime consent | C |
| P5 | `s.ۖۨ` guestprovider (mod) | 99 | `native onCreate` (Unknown) | I |
| P6 | `AuthUiInitProvider` | 90 | Stores the app context for FirebaseUI | C |
| P7 | `FileProvider` | 0 | Parses `@xml/file_paths` lazily | C |
| P8 | `FacebookInitProvider` | 0 | Facebook SDK early init (auto-logging is off) | C |
| P9 | `androidx.startup.InitializationProvider` | 0 | `WorkManagerInitializer` (default `Configuration`; **the app defines no Workers**, only AdMob offline buffering uses WorkManager), `EmojiCompatInitializer`, `ProcessLifecycleInitializer`, `ProfileInstallerInitializer` | C |

Order among equal `initOrder` values (P3/P4, P7/P8/P9) follows manifest order. (Inferred from the platform's sort.)

## 3. `Application.onCreate` chain

```mermaid
sequenceDiagram
  participant FW as ActivityThread
  participant PA as pairip.Application
  participant AMA as AlightMotionApplication
  participant XO as IvA.Xo (Hilt base)
  participant DAG as IvA.qz$fuX (SingletonC)
  participant RB as runBlocking(main)
  FW->>PA: onCreate()  (inherited)
  PA->>AMA: onCreate()
  AMA->>AMA: ARvULgsejMmTuN.hQu.invoke(null,this)  [restored method]
  Note over AMA: c2020060317.onCreate: SafeDK log + DexBridge.appClassOnCreateBefore(app)
  AMA->>AMA: APP = this  (IvA.AbstractC1495n.f6023n)
  AMA->>AMA: if SDK>=34 ZipPathValidator.clearCallback()
  AMA->>XO: super.onCreate()
  XO->>XO: rl(): once -> componentManager.generatedComponent()
  XO->>DAG: DaggerSingletonC.builder().applicationContextModule(ctx).build()
  DAG-->>XO: component
  XO->>DAG: injectAlightMotionApplication(app)
  DAG->>AMA: iapManager = aYN.get() (C7428n)
  DAG->>AMA: initializers = xMQ()  (13 phase-1 initializers)
  XO->>FW: android.app.Application.onCreate()
  AMA->>RB: runBlocking { for (i in initializers) i.n() }
  RB-->>AMA: (sequential, main thread)
  AMA->>AMA: registerActivityLifecycleCallbacks(currentActivity tracker)
```

Details (Confirmed):
- `AlightMotionApplication.onCreate()` (`AlightMotionApplication.java:198-200`) only invokes the restored handle. The real body is `m49941x8e617fbf` (`:162-170`), wrapped by SafeDK's `c2020060317.onCreate` (`:49-55`).
- `AbstractC1495n.f6023n` is a global static `APP` accessor (`IvA/AbstractC1495n.java:8-21`). Code that is not injected uses it, for example the capability benchmark and the emulator initializer.
- `ZipPathValidator.clearCallback()` on API 34+ turns off Android 14's zip path-traversal guard. The app unzips `.amproj` and project packages itself (`AlightMotionApplication.java:164-166`). **Security note:** a rebuild must validate zip entry paths itself.
- Hilt inject: `IvA/AbstractApplicationC1491Xo.java:47-60` → `IvA/AbstractC1497qz.java:1525-1530` (`wTp`) → `AbstractC1488C.m5446n` (iapManager) and `m5447rl` (initializers).
- The initializer loop is `AlightMotionApplication$j` (`:58-105`), launched with `GJW.AbstractC1103aC.m3983rl(null, block)`. That is `kotlinx.coroutines.runBlocking` (`GJW/AbstractC1103aC.java:42-46` → `m3982n`, which captures `Thread.currentThread()`). So **phase 1 blocks the main thread** until every initializer's `n()` returns. Several initializers start their own background work (threads or `GlobalScope`), so the blocking is short.
- Activity tracking: `AlightMotionApplication$n` sets `currentActivity` in `onActivityResumed` and clears it on paused, stopped or destroyed if it is the same instance (`:109-159`).
- `onTrimMemory(level)`: for level 10 (`RUNNING_LOW`), 15 (`RUNNING_CRITICAL`) or 80 (`COMPLETE`), it calls `ImageCacheKt.trimImageCacheMemory(true)` (`:203-208`).
- `usingFirebaseEmulator` is set by the emulator initializer (§4, step 5).

## 4. Phase 1 initializers (13, blocking in `Application.onCreate`)

Interface: `td9.lej { suspend fun n(): Result<Unit, AppError> }` (`td9/lej.java:6-9`).

Every implementation wraps its body in `x0X.AbstractC17679w6.m84524n { … }` (try/catch into `Either`). It then maps a failure to `ga6.C14600j` (AppError: severity, category, domain) and logs it as an `InterfaceC2793j.xZD(error)` event through the EventLogger (`p121M3/AbstractC2205j.java:7-34`).

The DI module lists the parameters in one order (`gpz/AbstractC14626n.java:24-25`). The **execution order is the list built in `gpz/AbstractC14625j.java:59`**:

| # | Initializer (obf) | Name (param) | Work | Severity on fail | Thread | Evidence |
|---|---|---|---|---|---|---|
| 1 | `td9/C17168Pl` | firebaseAppCheckInitializer | `FirebaseApp.initializeApp(ctx)` (idempotent), then `FirebaseAppCheck.getInstance().installAppCheckProviderFactory(V3I.C3296n.rl())`, i.e. the **Play Integrity** provider factory (Inferred from the registrar list) | ERROR | main | `td9/C17168Pl.java:34-40` |
| 2 | `td9/C17191z` | firebaseCrashlyticsInitializer | Sets Crashlytics custom keys: `chipset` (`z8.Wre.mUb().n()`), `product`=`Build.PRODUCT`, `totalMem`, `abis` (comma-joined `SUPPORTED_ABIS`), `sigs` (first 8 hex chars of SHA-1 of each signing cert; the mod's PackageInfo hook (S1) makes this report the **original** cert). Creates `Persist.deviceID` (random UUID) if it is empty and sets it as the Crashlytics userId | ERROR | main | `td9/C17191z.java:73-101` |
| 3 | `td9/psW` | splitInstallInitializer | Loads native libs `alight-nanovg` then `alight-giflib` through `lfy/AbstractC15901j` (a SplitInstallHelper clone: `System.loadLibrary`, falling back to `System.load(nativeLibraryDir/lib<name>.so)`) | ERROR | main | `td9/psW.java:33-36`; `lfy/AbstractC15901j.java:9-26` |
| 4 | `td9/C17190w6` | appVersionInitializer | Reads `firstInstallTime`. If it is before 1607270000000 (2020-12-06) and `installedAppVersions` lacks `"3.5"`, adds `"3.5"`. Always adds `"5.0.273.1028425"`. Sets `installDateTimestamp` to now if it is 0 | WARNING | main | `td9/C17190w6.java:61-81` |
| 5 | `td9/l3D` | firebaseEmulatorInitializer | Always creates a **secondary FirebaseApp named `"alt"`** with options decoded from XOR'ed int arrays (`c ^ (3*i)`): projectId `alight-creative-staging`, appId `1:1085723979695:android:…`, an API key (Inferred field mapping). If `Persist.useFirebaseEmulator` is set and `firebaseEmulatorAddress` is non-blank and has no `:`, it points Firestore (port 8080, persistence off), Functions (5001), Storage (9199) and Auth (9099) at that host for both the default and "alt" apps, and sets `APP.usingFirebaseEmulator=true` | ERROR | main | `td9/l3D.java:66-125` |
| 6 | `td9/fuX` | **engineDataInitializer** | (a) `fonts.CN3.m51639nY()` starts the font-list loader thread once (CountDownLatch-gated getters). (b) `VisualEffectKt.initVisualEffects(ctx, "effects", iapManager)` starts a background thread, guarded by the atomic `visualEffectsInitState`, that parses `assets/effects/*` into the effect registry, with IAP gating. (c) `LiveShapeKt.initLiveShapes(ctx, "shapes")` starts the `"liveShapesLoader"` thread, guarded by `liveShapesInitState`, that fills `loadedLiveShapes` by id | ERROR | spawns 3 threads | `td9/fuX.java:57-62`; `scene/visualeffect/VisualEffectKt.java:621-651`; `scene/liveshape/LiveShapeKt.java:98-118`; `fonts/CN3.java:629-636` |
| 7 | `td9/C17174aC` | facebookSdkInitializer | `FacebookSdk.sdkInitialize(ctx)` (`com.facebook.C10036s4.m60164v`), then `AppEventsLogger.activateApp(app)` | ERROR | main | `td9/C17174aC.java:36-43` |
| 8 | `td9/SPz` | firebaseFunctionsInitializer | Calls the Firebase callable **`getProjectPackageFreeUserMaxDownloadSize`** (async). On success with a Long it stores `Persist.projectPackageFreeUserMaxDownloadSize`. A null result or an exception logs an APP_SETUP ERROR | ERROR | async (Tasks) | `td9/SPz.java:81-90`, `:25-75` |
| 9 | `td9/C17158Ew` | firebaseInstanceIdInitializer | `FirebaseInstanceId.getInstance().getInstanceId()`, logs the token at debug (`"IID_TOKEN"`) | ERROR | async | `td9/C17158Ew.java:34-73` |
| 10 | `td9/C17188u` | firebaseRemoteConfigInitializer | `FirebaseRemoteConfig.setDefaultsAsync({extra_feed_content:"[]", large_bg_watermark:false, lag_feedback:0})`. **No fetch here** | ERROR | async | `td9/C17188u.java:34,54-60` |
| 11 | `td9/C17163Ln` | frescoInitializer | Builds an `ImagePipelineConfig` with the downsample mode set to `ALWAYS`, then `Fresco.initialize(ctx, config)` (`Hwc/AbstractC1362w6.m4814t`). The native loader is `System.loadLibrary`, because SoLoader is disabled | ERROR | main | `td9/C17163Ln.java:35-41` |
| 12 | `td9/C17173Zs` | usageCountInitializer | If more than 24 h have passed since `lastAppExecution`: set it to now and increment `appDay`. Always increments `sessionNumber` | WARNING | main | `td9/C17173Zs.java:47-57` |
| 13 | `td9/C17183o` | fetchRewardPricesInitializer | Fire-and-forget in `GlobalScope` (`GJW.RzR`). If the network is available (`XoT.fuX.Ik`), calls the callable **`fetchGifts`** with `{campaign:"ccip_2023", platform:"android"}`. It expects `{result:"success", gifts:{id:number}}`, or `{result:"error", reason:"campaign-not-found"}` (→ exception). The gifts map is converted to `Map<String,Long>` and saved through `cg.C7363qz` (RewardPricesRepository). Failures are logged under CONTENT_CREATOR | ERROR (async) | background | `td9/C17183o.java:244-304`; `cg/EnumC7361n.java:9` |

None of these initializers can **abort** startup: each result is only logged. Severities are INFO, WARNING, ERROR or CRITICAL (`ga6/C14600j.java:81-85`). Categories include `app_setup`, `import`, `scene`, `preset`, `content_creator`, `creator_ranking`, `premade_content` and `home_feed` (`:25-34`). Domains are `unknown`, `io`, `network`, `illegal_state` and `ranking` (`:55-60`).

## 5. Hilt / Dagger graph

### 5.1 Component structure

| Piece | Obf | Role | Evidence |
|---|---|---|---|
| `Hilt_AlightMotionApplication` | `IvA/AbstractApplicationC1491Xo` | Holds `ApplicationComponentManager` (`BGJ.C0148Ml`); `generatedComponent()`; `inject()` once | `IvA/AbstractApplicationC1491Xo.java:14-60` |
| `DaggerAlightMotionApplication_HiltComponents_SingletonC` | `IvA/AbstractC1497qz` (2,762 lines) | Builder `$I28` (`m5506n(ApplicationContextModule)`, `m5507rl()` build) | `IvA/AbstractC1497qz.java:844-864` |
| SingletonC impl | `IvA/AbstractC1497qz$fuX` | 50 scoped providers (`$fuX$j` switch 0-49), unscoped factories | `:1144-1789` |
| ActivityRetainedC / ActivityC / FragmentC / ViewC / ViewModelC / ServiceC | `$aC`, `$n`, `$Ml`, `$o`, … | Activity, fragment and view injectors; ViewModel factory switch (≈22 ViewModels) | `:1824-2760` |
| ApplicationContextModule | `sMY/C17031j` (`AbstractC17033w6.n` = `@ApplicationContext Context`, `AbstractC17032n.n` = `Application`) | | imports at `:284-286` |
| DoubleCheck / Provider | `D23/C0392j.m1420t` (DoubleCheck.provider), `D23/AbstractC0394w6.m1425t` (Preconditions.checkNotNull) | | |
| Monorepo module | `zIC/AbstractC18140qz$j` (log tag "MonorepoHiltModule") plus static `zIC/*` provide-factories | Builds every BS SDK | `zIC/AbstractC18140qz.java:1145-1433` |
| Initializer module | `gpz/AbstractC14625j$j` | Two `@Provides List<lej>`: phase 1 (13) and phase 2 (5) | `gpz/AbstractC14625j.java:45-70` |

### 5.2 Singleton bindings (index = `$fuX$j` case)

`ctx` = `@ApplicationContext`. "→" = depends on.

| # | Field | Provides (role) | Built from | Conf. |
|---|---|---|---|---|
| 0 | `aYN` / `WPU` | **`kgE.fuX` IAP manager** = `com.alightcreative.account.C7428n` | IAPMiddleware(1), Crisper(3), Monopoly(12), `cd.g9s`(16), `C16701n`(17), `p414p7.C16287j`, GetAlightSettings(18), EventLogger | C |
| 1 | `nr` | `IAPMiddleware` | IAPBackend(2) | C |
| 2 | `t` | `IAPBackend` | — | C |
| 3 | `az` | **Crisper** `InterfaceC17063n` (Javet-JS rules engine; impl `kuA/C15851Ml`) | ctx, `xAo.C17694Ml` action parser, SpiderSense(4), Pico(6) | C |
| 4 | `J2` | **SpiderSense** `rB.InterfaceC16674Ml` | ctx, OkHttp(5) | C |
| 5 | `O` | `OkHttpClient()` (plain) | — | C |
| 6 | `qie` | **Pico** `CZF.I28` | ctx, OkHttp, SpiderSense, Concierge(7), InstallManager(9), OracleResponseStore(10) | C |
| 7 | `KN` | **Concierge** `Dk.InterfaceC0614n` | ctx, SecretMenu(8), SpiderSense | C |
| 8 | `Uo` | **SecretMenu** `bH.CN3` | ctx, SpiderSense | C |
| 9 | `xMQ` | **InstallManager** `Fyf.InterfaceC1049w6` | ctx, Concierge | I |
| 10 | `gh` | **OracleResponseStore** `qu.I28` | ctx, SecretMenu, SpiderSense, OracleService(11) | C |
| 11 | `mUb` | **OracleService** `qu.Dsr` | ctx, OkHttp, SpiderSense, Concierge, InstallManager | C |
| 12 | `Ik` | **Monopoly** `YV.Wre` | ctx, OracleResponseStore, OracleService, Theirs(13), Pico, SecretMenu, SpiderSense | C |
| 13 | `ck` | **Theirs** (attribution) `cKn.Wre` | ctx, Concierge, SpiderSense, Pico, Legal(14), SecretMenu | I |
| 14 | `HI` | **Legal** `K0.InterfaceC1639n` | ctx, SecretMenu, SpiderSense, OracleService, OracleResponseStore, Pico, PicoX(15) | C |
| 15 | `ty` | **PicoX** `nKt.InterfaceC16062n` | ctx, Concierge | I |
| 16 | `r` | `cd.g9s` (Monopoly purchase-state helper) | Monopoly, EventLogger | I |
| 17 | `o` | `rO.C16701n` (Concierge-backed OnCompleteListener, ID sync) | Concierge, EventLogger | I |
| 18 | `S` / `XQ` | **GetAlightSettingsUseCase** `nYs.I28` ("oracleAppSettings") | Experiments-like `U5u.InterfaceC3195j`(19) | C |
| 19 | `Z` | `U5u.InterfaceC3195j` (Oracle-settings-backed store, probably Experiments) | OracleResponseStore, SpiderSense | I |
| 20 | `ViF` | `cg.C7363qz` **RewardPricesRepository** | ctx | C |
| 21 | `nY` | `WK.I28` (feature registry, "feature") | — | I |
| 22 | `g` | **`AlightDatabase`** (Room) | ctx (`fgG.AbstractC14452n`) | C |
| 23 | `X` / `e` | `NuI.Wre` **InterstitialAdLauncher** selector | AdMob interstitial(24), AppLovin interstitial(26), GetAlightSettings | C |
| 24 | `iF` | `ScC.InterfaceC3023n` AdMob interstitial | ctx, AdOrable-AdMob(25), Pico, PicoX, SpiderSense | C |
| 25 | `te` | **AdOrable (AdMob backend)** `k.InterfaceC15283n` via `aui/fuX` | ctx, Legal, SecretMenu, SpiderSense | C |
| 26 | `E2` | AppLovin interstitial | ctx, AdOrable-AppLovin(27), … | C |
| 27 | `fD` | **AdOrable (AppLovin MAX backend)** via `p404oP/fuX`, with the MAX SDK key | ctx, Legal, SecretMenu, SpiderSense | C |
| 28 | `s7N` / `nHg` | `NuI.fuX` **RewardedAdLauncher** selector | AdMob rewarded(29), AppLovin rewarded(30) | C |
| 29-30 | `T`, `N` | `ScC.InterfaceC3024w6` rewarded (AdMob / AppLovin) | | C |
| 31 | `rV9` | **Injet** `kP.InterfaceC15337n` (app version 1028425) | Application, SecretMenu, SpiderSense, OkHttp, OracleResponseStore, Pico, GetAlightSettings, AdsModule(32), AlightMonetizationModule(33) | C |
| 32 | `wTp` | `Eu.C0797w6` **AdsModule** (Injet bridge) | Application, rewarded and interstitial launchers, `NuI.C2420Ml` GetAdUnitId | C |
| 33 | `v` | `Eu.C0794Ml` **AlightMonetizationModule** (Injet bridge to Monopoly and IAP) | Application, Monopoly, OracleResponseStore, SpiderSense, IAP | C |
| 34 | `bzg` | `Q.C2659w6` (Injet rewarded-ad unlock: "watch_ad", "try_it_first") | Injet, `Q.C2653eO`, `WK.C3430n` | I |
| 35 | `Xw` | `eQ.fuX` from `R.AbstractC2811Ml(ctx)` | ctx | I |
| 36 | `jB` | `cg.Dsr` | ctx | I |
| 37 | `U` / `P5` | `LD.C1968w6` (SecretMenu items for IAP) | SecretMenu, IAP | I |
| 38 | `p5` / `eF` | `w.C17561w6` **GetMonorepoLib / customerSupport** `InterfaceC17560n` | Gimme-like `FZ.InterfaceC0911n`(39), Legal | I |
| 39 | `M7` | `FZ.InterfaceC0911n` (Oracle secure-payload / session crypto: "session_key", "key_id", "algorithm") | ctx, SecretMenu, Concierge, SpiderSense, OracleResponseStore | I |
| 40 | `E` | **ForceUpdater** `Dm5.InterfaceC0618n` | ctx, OracleResponseStore | I |
| 41 | `M` / `FX` | `glP.I28` | GetAlightSettings, EventLogger | I |
| 42 | `J` / `D` | **`Asx.C0055w6` SetupAppUseCase** (phase-2 runner) | `m5532B()` (5 initializers), EventLogger | C |
| 43 | `B` | `NuI.C2424aC` GetAdOrableUseCase | `NuI.C2429n` (selects backend 25 or 27) | C |
| 44 | `a` / `I` | `backup…internal.l3D` (backup storage) | — | I |
| 45 | `GR` | `v5Z.C17507j` | ctx | I |
| 46 | `Nxk` | `XmlValidationBackend` | — | C |
| 47 | `Y` / `k` | `glP.C14606j` **ShouldShowPrivacyBannerUseCase** | GetMonorepoLib | C |
| 48-49 | `dR0`/`z`, `piY`/`ijL` | `Zo7.C3808j`, `Zo7.C3809n` | GetMonorepoLib | I |

**EventLogger** (`QmE.InterfaceC2792iF`) is **unscoped**: `m5569r()` creates `ao.C7088j(loggerDelegates)` each time it is requested. The delegates come from `m5536FX()` (`IvA/AbstractC1497qz.java:1552-1554`):

| # | Delegate | Destination |
|---|---|---|
| 1 | `wR.C17614n` | Theirs / attribution (e.g. `subscription_started`) |
| 2 | `wR.C17615w6` | Crashlytics breadcrumbs |
| 3 | `pc7.C16418j` | No-op (stripped debug logger) |
| 4 | `jg.C15256j` | Pico (lazy) |
| 5 | `Cs3.C0365j` | SpiderSense (export and auth events) |

All five are Confirmed (they appear in `IvA/AbstractC1497qz.java` and their source files).

```mermaid
flowchart LR
  OK[OkHttp]-->SS[SpiderSense]
  SS-->SM[SecretMenu]-->CON[Concierge]
  CON-->IM[InstallManager]
  OK & SS & CON & IM-->OS[OracleService]-->ORS[OracleResponseStore]
  ORS & CON & IM & SS-->PICO[Pico]
  CON-->PX[PicoX]
  ORS & OS & SM & PICO & PX-->LEGAL[Legal]
  CON & PICO & LEGAL-->TH[Theirs]
  ORS & OS & TH & PICO-->MONO[Monopoly]
  ORS-->SET[GetAlightSettings]
  PICO & SS-->CR[Crisper]
  MONO & CR & SET-->IAP[IAP manager C7428n]
  LEGAL-->ADM[AdOrable AdMob] & ADL[AdOrable AppLovin]
  ADM & ADL-->ADS[AdsModule]
  MONO & IAP-->AMM[AlightMonetizationModule]
  ADS & AMM & ORS & PICO & SET-->INJ[Injet]
  IAP-->APP((AlightMotionApplication))
  INIT1[13 phase-1 initializers]-->APP
```

## 6. Phase 2: AppSetup (on `MainActivity`, behind a fragment)

### 6.1 Runner

`Asx/C0055w6` **SetupAppUseCase** (singleton 42; states in `Asx/EnumC0053j`: `NOT_STARTED`, `STARTED`, `COMPLETED`, `FAILED`). JADX failed on `n()`, so its logic was recovered from smali (`apktool/smali_classes3/Asx/w6.smali`):

1. Log `QmE.C2779Ml` ("Started"). Set state = `STARTED`.
2. For each initializer **in order**, `await i.n()` and collect the results.
3. `t(results)` looks for the first `Left(AppError)` whose severity is `CRITICAL`.
   - None found: state = `COMPLETED`, log `QmE.C2795n` ("Completed"), return `Right(Unit)`.
   - Found: state = `FAILED`, log `QmE.C2803w6("Failed(appSetupError=<message or throwable>)")`, return `Left(error)`.

Re-checked against smali (pass 2). **Confirmed (smali)**, with these details: the log comes before the state change (`apktool/smali_classes3/Asx/w6.smali:192-196`). Initializers are awaited **sequentially** through `td9/lej.n()`, and every one runs even if an earlier one returned `Left`; there is no short-circuit (`:202-265`). `t()` returns the first result whose left value has `ga6/j.nr() == ga6.j$w6.CRITICAL` (enum `INFO`, `WARNING`, `ERROR`, `CRITICAL`). `Left` results with a lower severity are ignored, and so the outcome is `COMPLETED` (`:47-105`). The failure message is `error.rl()` (message) or, when that is null, `error.O().toString()` (throwable) (`:325-350`). States map as `Asx/j.n=NOT_STARTED`, `t=STARTED`, `O=COMPLETED`, `J2=FAILED`.

Phase-2 list (`gpz/AbstractC14625j.java:62-69`):

| # | Initializer | Work | Evidence | Conf. |
|---|---|---|---|---|
| 1 | `td9/C17167Ml` **cleanupInitializer** | Fire-and-forget in `GlobalScope` on `Dispatchers.IO`. (a) `p160Qk/AbstractC2767r.m9942gh` deletes each `cache/export/<id>/` dir whose `meta.json` shows the last export or share time is older than `min(14, shareCount+5)` days. (b) `m9947r` prunes `cache/share/` the same way. (c) `p113LM/psW.m7126gh` deletes files in `filesDir/media/` that no project XML references (orphan media). Always returns success right away | `td9/C17167Ml.java:72-74,132`; `p160Qk/AbstractC2767r.java:279-330,365+`; `p113LM/psW.java:210+`; `HI0/afx.java:154` | C (age rule) / I (orphan logic) |
| 2 | `td9/C17189vd` **monorepoInitializer** | **PairIP stub**: `n()` and 8 helpers are `native` (`td9/C17189vd.java:232-256`). Readable inner lambdas build Pico user properties: `firebase_id`, `firebase_auth_providers`, `external_storage_authorization_read/write`, `is_premium_user`, `is_premium_ultra_user` (`:180-200`), plus a second lambda with only the auth providers. Reconstruction: start Oracle (`OracleService` setup / `OracleResponse` handling via `m82144O(OracleResponse)`), register those Pico user-property providers, start Theirs/attribution, warm Injet and GetMonorepoLib, and return Right unless something critical fails | constructor `:206`; natives `:232-256` | I |
| 3 | `td9/C17165M` **monetizationInitializer** | `iapManager.n()`: start the IAP manager (billing connection, license refresh) | `td9/C17165M.java:32-35` | C (call) / I (meaning) |
| 4 | `td9/I28` **crisperInitializer** | Script = `settings.crisperScript` (Oracle) **or** asset `crisper/mnt.js` (`xAo.lej` LoadCrisperScriptAsset). Log the event, `crisper.loadScript(script)`. Set the context JSON `{platform:"android", is_first_session, session_number, install_date_timestamp, settings:<oracle settings>}`, log it, and pass it to `crisper.setContext`. Register a provider that returns `{server_time_millis: safeTimeWithOffset()}`. Then each `InterfaceC17715w6` provider in the injected list (`m5552Xw` → `c8G.C7264j`) registers its functions with Crisper | `td9/I28.java:120-222` | C |
| 5 | `td9/C17164Lu` **privacyLibraryInitializer** | Push Oracle settings to Pico (`nHg`, `iF` flags). Register `Tracker.PicoProfiling(ctx,"Alight Motion", enabled = pico.isProfilingEnabled, onChange → pico.setProfiling)` with the Legal privacy module. Get AdOrable through `GetAdOrableUseCase`, then initialize it with three consent "vendors" (`C13776n`, `C15203n`, `C15201Ml`) | `td9/C17164Lu.java:84-180` | I |

### 6.2 UI wiring

`MainActivity`'s ViewModel is `activities/main/C7838ci`. Its injected fields are `getAlightSettingsUseCase`, `setupAppUseCase`, `getMonorepoLibUseCase` and `shouldShowPrivacyBannerUseCase` (field names at `C7838ci.java:125-133`). The constructor branches on `setupAppUseCase.state` (`:133-145`):

| State | UiState emitted (`main/g9s`) | One-shot effect (`main/Wre`) |
|---|---|---|
| `NOT_STARTED` | `Loading` | `LaunchInitialization` |
| `STARTED` | `Loading` | — |
| `COMPLETED` / `FAILED` | `SetupCompleted` | — |

(The mapping of the `$EnumSwitchMapping` indexes to states is Inferred from ordinal order.)

The other effects are `LaunchOnboarding`, `LaunchPPTos`, `ShowPrivacyBanner`, `ShowPrivacySettings`, `ClosedSideMenuPrivacySettings` and `RunIntroFlowCompleted` (`main/Wre.java`). `C7838ci`'s remaining logic is `native` (16 stubs, `C7838ci.java:148-191`).

`LaunchInitialization` → `p103KC/s6u.m6403O`: adds **AppSetupFragment** (`p357i6/C14822Ml`, source name `com/alightcreative/setup/ui/AppSetupFragment.kt`) under the tag `"app_setup_fragment"`. Its ViewModel `p357i6/Wre` (AppSetupViewModel) works like this (`p357i6/Wre.java`):
- emit `Loading`, then `setupAppUseCase.n()`;
- `Right` → effect `SetResult`, which sets the fragment result `"setup_key"`;
- `Left(err)` → `NetworkError` if `err.domain == NETWORK`, otherwise `GenericError` (Compose shows retry UI).

`MainActivity` listens for `"setup_key"` (`s6u.m6404Uo`). When it arrives, it removes the fragment and runs `onInitialized` (`MainActivity.m51208s`, `MainActivity.java:832`). The privacy flow then runs through the fragment-result keys `requestPPTOS` (`resultPPTOSKey`), `requestPrivacyBanner` (`resultPrivacyBannerKeyOpenSettings`; a missing key → `finish()`) and `requestPrivacySettings` (`…DidSaveChanges`, `…IsFromIntroFlow`), with the fragments `PPTOS_fragment`, `AlightPrivacyBanner_fragment` and `AlightPrivacySettings_fragment` (`p103KC/s6u.java:42-200`). Confirmed.

## 7. `MainActivity.onCreate` (restored, readable)

Source: `MainActivity$c2020060321.onCreate` (`MainActivity.java:807-912`). The `$NNN` helpers are PairIP stubs that wrap framework or app calls.

1. `SplashScreen.installSplashScreen(activity)` (`:809`), then `super.onCreate`.
2. Create the Injet presenter-helper `C2569Ml(activity, eventLogger)` and launch a lifecycle coroutine `CN3`.
3. Attach `p154Q.fuX` (Injet rewarded-unlock) to the activity.
4. **Inside `try`:**
   1. `loadLibrary("alight-giflib")`, then `loadLibrary("alight-nanovg")` (`:817-818`; a second load is harmless).
   2. Set the crash/analytics key `device_category` (`HI0.afx.Uo`).
   3. Create two `SceneThumbnailMaker`s: `"projectListThumbnails"` at 512×512 and `"projectListShareThumbnails"` at 1200×1200 (`:823-824`).
   4. Inflate `SJ0.UGc` (the main layout).
   5. Register the fragment-result listeners for setup and privacy (§6.2).
   6. Register the onboarding launcher.
   7. `AB.AbstractC0013eO.ck(...)` (home tabs wiring).
   8. **Run the device capability check (§8):** `C15137Ml(activity, eventLogger).n(force=false, onComplete=MainActivity::vl)` (`:869`).
   9. Call more stubbed setup (`Om$022`, `S$024`), then `AbstractC7822Ml.gh(onElementLibraryLoaded)` and `.xMQ()` (element-library preload), `lH$025`, `Hq$026`, `ZZU$027` (intent and deep-link handling, Inferred).
   10. Bind the side-menu layout (`MKd`), then observe the ViewModel's UiState (`g9s`) and effects (`Wre`).
5. **`catch (UnsatisfiedLinkError)`** → start `DeviceMismatchNoticeActivity`, then `finish()` (`:903-908`). This is the only user-visible failure for a wrong ABI or missing libraries.

Other restored callbacks (`:751-930`):
- `onStart`/`onStop` add and remove FirebaseAuth listeners.
- `onPause` sets `isPaused` and releases the thumbnail makers' GL resources.
- `onDestroy` releases the thumbnail makers and unregisters `purchaseStateObserver`.
- `onResume` refreshes the debug audio-resampler toggles (`Neighbor`, `SincLow`, `SincMid`).

## 8. Device capability check

| Piece | Obf | Role |
|---|---|---|
| `CapabilityChecker` interface | `p358j/InterfaceC15142j.n(force, onComplete)` | |
| Production impl | `p358j/C15137Ml` | DB lookup → benchmark → guess |
| Emulator / "maestro" impl | `p358j/C15141eO` | Hard-coded values. Dead code in production (`"production".contains("maestro")` is false) |
| DB lookup | `p358j/C15139Xo` | `assets/data/device_capabilities.csv` |
| Benchmark | `p358j/C15140aC` (+ `p017C6/l3D` CodecTest) | Encode a synthetic clip, then decode N parallel streams |
| Result | `p358j/C15145qz` DeviceCapabilities(maxLayers720/1080/1440/2160, maxRes); `maxResWithVideo()` = the highest resolution with layers > 0, else 540 | |
| Persist reporting | `p358j/AbstractC15136C` | Copies the values into Crashlytics keys |

### 8.1 Algorithm (`C15137Ml.n`, `p358j/C15137Ml.java:62-128`, Confirmed)

```text
db = CapabilityDb(ctx)
if force: db.lookup(apply=false)                 # refresh flag only, then fall through to the benchmark
else:
  if Persist.deviceCapsCheckSuccess && deviceCapsCheckVer == 4: onComplete(); return
  if db.lookup(apply=true): onComplete(); return
if deviceCapsCheckVer != 4: ver=4; attempts=0; prod=""; success=false
if attempts < 3 || force || success:
   attempts++; source="Incomplete Check"
   show non-cancelable horizontal ProgressDialog (title/msg res 0x7f140112/0x7f140113)
   thread { Benchmark(activity, dialog, logger).run { onComplete() } }
   return
if db.lookup(apply=true): onComplete(); return
# fallback "Guess"
maxLayers720=1, 1080=0, 1440=-1, 2160=-1, maxRes=1080, maxResWithVideo=720,
prod=Build.PRODUCT, bypassed=true, ver=4, source="Guess"
log event "device_caps_check_bypass" {product, model, manufacturer, chipset, attempts}
copy to Crashlytics; onComplete()
```

### 8.2 CSV database (`C15139Xo`, `p358j/C15139Xo.java:36-140`)

- **Key:** `sha1(upper(replace(Build.PRODUCT + ":" + Build.BOARD, ',', '-')))`, lower-cased hex, **first 7 chars**.
- **Columns** (no header row in the file): `device_hash, maxLayers720, maxLayers1080, maxLayers1440, maxLayers2160, maxRes`. Values are ints; `-1` means unsupported. The file has 3,474 rows. Example row: `0012fa1,4,4,4,4,2160`.
- The file is opened through the mod asset hook `s.C18708.m88045(assets, "data/device_capabilities.csv")`. It is a plain CSV in the APK.
- Parse errors are logged with the tag `"CapabilityCheck"` and skipped.
- **Time guard:** if `System.currentTimeMillis() <= 1647600000000` (2022-03-18), the DB is ignored and treated as unavailable.
- On a hit:
  - set `deviceCapsAvailableInDb = true`;
  - if `apply`, persist `maxLayers*`, `maxRes`, `maxResWithVideo`, `deviceCapsCheckProd=Build.PRODUCT`, `bypassed=false`, `attempts=0`, `success=true`, `source="Database"`, `ver=4`;
  - mirror 8 Crashlytics keys.

### 8.3 Benchmark (`C15140aC.xMQ`, `p358j/C15140aC.java:323-553`)

1. Query `MediaCodecList` for the max supported heights of AVC and HEVC encoders and decoders.
2. Compute `cap = max(min(avcEnc, avcDec), min(hevcEnc, hevcDec))`.
3. Test the configs `1280×720`, `1920×1080`, `2560×1440` and `3840×2160` (each at 1000 kbps-class with 4 layers, `p017C6/UGc.rl(w,h,1000,4,…)`), dropping any whose height is above `cap`.
4. For each config, run `p017C6/l3D(config, appCtx).r(progress)`. This encodes frames with a MediaCodec encoder and feeds them to a growing set of parallel decoders, with timeouts (`EncoderTestException` / `DecoderTestException`). The result per resolution is:
   - `layers` = the number of concurrent decoders that kept up;
   - `0` if decoding produced output but no extra layer;
   - `-1` on failure.
   The progress dialog is updated through the callback `n`.
5. Persist:
   - `maxLayers{720,1080,1440,2160}` (missing → -1);
   - `maxRes` = the largest resolution with a result ≥ 0 (else 540);
   - `maxResWithVideo` = the largest with a result > 0 (else 540);
   - `prod`, `bypassed=false`, `success=true`, `source="Capability Check"`;
   - the Crashlytics keys.
6. Log the event **`device_caps_check_result`** with `product`, `model`, `manufacturer`, `chipset`, `attempts`, `maxLayers*`, `maxRes`, `testVer=4`, `elapsed`, `availMem`, `totalMem`, `uptimeMillis`, `screenSize` ("long,short"), `cpuInfo` (parsed from `/proc/cpuinfo`: `implementer.part.variant` set), and `max{Avc,Hevc}{Enc,Dec}Height`.

Consumers of `maxLayers*` and `maxRes`: the editor (media-layer limit) and export (resolution cap). The `VideoResolutionTooHighException` (width, height, maxRes) seen in `p056Fg/afx.java:2393-2400` is one of them. See [20](20-export-pipeline.md), [11](11-editor-architecture.md).

## 9. Native library load order (whole app)

| Order | Library | Trigger | Evidence |
|---|---|---|---|
| 1 | `libpairipcore.so` | `com.pairip.application.Application.<clinit>` | `com/pairip/application/Application.java:10` |
| 2 | `libcrashlytics*.so` | Crashlytics NDK registrar during FirebaseApp init (P4) | `com/google/firebase/crashlytics/ndk/JniNativeApi.java:36` |
| 3 | `libalight-nanovg.so`, `libalight-giflib.so` | Phase-1 initializer #3 (`td9/psW`) | `td9/psW.java:34-35` |
| 4 | Fresco natives (`libimagepipeline`, `libnative-imagetranscoder`, `libnative-filters`, `libgifimage`, `libstatic-webp`) | On demand after `Fresco.initialize` (#11), through `y5Y/C17808w6` | `y5Y/C17808w6.java:9` |
| 5 | `libalight-giflib.so`, `libalight-nanovg.so` (again) | `MainActivity.onCreate` | `MainActivity.java:817-818` |
| 6 | `libjavet-v8-android.v.4.1.4.so` | First `V8Host.getV8Instance()`: Crisper `loadScript` (phase 2, #4) or the first scripted element (`p085I/Dsr.java:125`) | `com/caoccao/javet/interop/loader/JavetLibLoader.java:352` |
| 7 | `libapplovin-native-crash-reporter.so` | AppLovin SDK init (AdOrable, phase 2) | `com/applovin/impl/sdk/NativeCrashReporter.java:176` |
| 8 | `libandroidx.graphics.path.so`, `libdatastore_shared_counter.so` | AndroidX on demand | |

## 10. SDK initialization summary

| SDK | Where | When | Conf. |
|---|---|---|---|
| Firebase default app | `FirebaseInitProvider` | provider phase | C |
| Firebase "alt" (staging) app | `td9/l3D` | phase 1 #5 | C |
| App Check (Play Integrity) | `td9/C17168Pl` | phase 1 #1 | I (factory) |
| Crashlytics keys | `td9/C17191z`, capability check | phase 1 #2; MainActivity | C |
| Remote Config defaults | `td9/C17188u` | phase 1 #10 (fetching happens elsewhere, Unknown) | C |
| Functions callables | `td9/SPz`, `td9/C17183o` | phase 1 #8, #13 | C |
| Facebook SDK | `FacebookInitProvider` + `td9/C17174aC` | provider + phase 1 #7 | C |
| Fresco | `td9/C17163Ln` | phase 1 #11 | C |
| BS monorepo (Oracle, Pico, Legal, Theirs, Injet …) | Hilt singletons (lazy) + `td9/C17189vd` | first injection + phase 2 #2 (stub) | C/I |
| IAP / Billing | `td9/C17165M` → `kgE.fuX.n()` | phase 2 #3 | C |
| Crisper (Javet) | `td9/I28` | phase 2 #4 | C |
| AdOrable (AdMob / AppLovin) | `td9/C17164Lu` | phase 2 #5 | I |
| WorkManager | androidx-startup | provider phase (unused by app) | C |
| Effects / shapes / fonts registries | `td9/fuX` | phase 1 #6 (background threads) | C |

## Rebuild notes

- **Two-phase init is a good pattern; keep it.**
  - Phase 1 is a small, synchronous, crash-safe list: crash reporting, native libs, the asset registries kicked off on background threads, and usage counters.
  - Phase 2 is a suspendable "setup" that a UI can await and retry: remote config, billing, rules engine, consent and ads.
  - Model each initializer as `suspend fun init(): Result<Unit, AppError>` with a severity, and let only `CRITICAL` block the app.
- **Start the asset registries early and off the main thread.** They are effects (`assets/effects`), live shapes (`assets/shapes`) and the font list. Make every consumer await a ready signal; the original uses CountDownLatch and atomic init flags.
- **Device capabilities:**
  - Keep the 7-char SHA-1 device-hash CSV lookup with the same key derivation (`PRODUCT:BOARD`, commas → `-`, upper-case). It lets you reuse `device_capabilities.csv` as is.
  - Implement the benchmark fallback with MediaCodec (encode one stream, then add parallel decoders until one falls behind), with a "Guess" default after 3 failed attempts: 720p×1 layer, maxRes 1080, video 720.
  - Store the results versioned (`ver=4`).
- **Validate zip paths yourself.** The original disables Android 14's `ZipPathValidator`.
- **Drop all of this:** PairIP static loaders, restored-method reflection, SafeDK wrappers, the mod `killPM` signature spoof, the always-created staging Firebase app, and the emulator wiring (keep a debug-only switch if useful).
- **DI:** a Hilt graph with one `@Singleton` per SDK facade is fine. Replace the BS monorepo with a few interfaces: `RemoteSettings`, `Analytics`, `Billing`, `Consent`, `Ads`, `Paywall`.

## Open questions

- What `com.pairip.application.Application.attachBaseContext` (native) does: license check, integrity, or something the mod changed. (Unknown, see [24](24-protection-and-mod.md))
- The bodies of the 4 mod providers that run before `Application.onCreate`. (Unknown)
- The exact behavior of `td9/C17189vd` (monorepo initializer, PairIP). In particular, can it return a `CRITICAL` error and so leave the app in the `FAILED` setup state? (Inferred above)
- Where Remote Config `fetchAndActivate` is called. Not in either initializer list; probably in a stubbed MainActivity or ViewModel path. (Unknown)
- The identities of `U5u.InterfaceC3195j`, `FZ.InterfaceC0911n`, `eQ.fuX` and `cg.Dsr`. (Inferred labels only)
