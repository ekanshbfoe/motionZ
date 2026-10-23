# 01. Overview: stack, module map and layering

## Scope & sources

This document gives the big picture of Ultra Motion 6.6.6 (a modded Alight Motion build, package `com.alightcreative.motion`). It covers:

- the build identity and tech stack;
- a module map of every `com/alightcreative` subpackage and every obfuscated app package listed in the glossary, with file and line counts;
- an inventory of the third-party SDKs;
- the layering of the app;
- which parts are readable Java and which are PairIP-virtualized stubs.

Per-subsystem detail is in the wave docs (02 to 26).

Sources (paths are relative to `analysis/ultra-motion-6.6.6/`):
- `apktool/apktool.yml`, `apktool/AndroidManifest.xml`, `apktool/unknown/META-INF/*` (library version files, `com/android/build/gradle/app-metadata.properties`), `apktool/lib/*/`.
- `jadx/sources/**` (JADX 0.7.1 bridge; `package.json` records 36,754 classes and 5,404 resources).
- Counts below come from `find … -name '*.java' | wc -l`, `cat … | wc -l`, and a grep for `native` method declarations (`^\s+(public|private|protected)? (static)? (final)? native `). They were run on 2026-10-22 over `jadx/sources/`.

## 1. Build identity

| Item | Value | Evidence | Conf. |
|---|---|---|---|
| Package | `com.alightcreative.motion` | `apktool/AndroidManifest.xml:2` | Confirmed |
| Version | `6.6.6` (versionCode `66602026`) | `apktool/apktool.yml` `versionInfo` | Confirmed |
| min / target / compile SDK | 24 / 36 / 36 (Android 16) | `apktool/apktool.yml` `sdkInfo`; manifest `compileSdkVersion="36"` | Confirmed |
| App label | "Ultra Motion" (the mod renamed it; stock is "Alight Motion") | `apktool/res/values/strings.xml` `APKTOOL_RENAMED_0x7f140069` | Confirmed |
| Build flavor / type | `productionRelease` (Kotlin module `app_productionRelease`); the code checks the flavor with `"production".contains("maestro")`, which is always false | `apktool/unknown/META-INF/app_productionRelease.kotlin_module`; `jadx/sources/com/alightcreative/app/motion/activities/main/MainActivity.java:869` | Confirmed |
| Toolchain | AGP 8.9.1, Kotlin metadata 2.0.0, Hilt/Dagger 2.56 | `apktool/unknown/META-INF/com/android/build/gradle/app-metadata.properties:2` (`androidGradlePluginVersion=8.9.1`; same file at `jadx/resources/META-INF/com/android/build/gradle/app-metadata.properties`); `@Metadata(mv={2,0,0})`; `com.google.dagger_hilt-android.version` | Confirmed |
| Dex count | 9 (`smali` … `smali_classes9`) | `apktool/` | Confirmed |
| ABIs | `arm64-v8a`, `armeabi-v7a` (16 `.so` each), `extractNativeLibs=false` | `apktool/lib/`; manifest line 66 | Confirmed |
| Store build | Single fused base APK (`com.android.dynamic.apk.fused.modules=base`), with language splits merged (`res/xml/splits0.xml`) | manifest line 417 | Confirmed |
| APK SHA-256 | `a88f7f30…3678f` | `apk.sha256` | Confirmed |
| Decompiled size | 36,392 `.java` files in 945 top-level dirs, about 7.77 M lines; 4,882 `native` method declarations in 321 files | measured | Confirmed |

## 2. Tech stack summary

| Layer | Technology | Evidence | Conf. |
|---|---|---|---|
| Language | Kotlin (coroutines 1.10.2, kotlinx.serialization, kotlinx.datetime); some Java | `kotlinx_coroutines_core.version`; `kotlinx/` | Confirmed |
| UI | A mix of classic Views + ViewBinding (`SJ0/`, 166 binding classes) and Jetpack Compose 1.8.3 with Material3 (`Dj7/` design system, `D3C/`, `KA9/`, `p491zT/` …). Navigation 2.8.6, Fragment 1.8.8, AppCompat 1.7.1 | `androidx.compose.ui_ui.version`, `material3_release.kotlin_module` | Confirmed |
| DI | Hilt 2.56 (`@HiltAndroidApp`-style generated `Hilt_AlightMotionApplication` = `IvA/AbstractApplicationC1491Xo`, component = `IvA/AbstractC1497qz`) | [03](03-startup-and-di.md) | Confirmed |
| Persistence | SharedPreferences "Persist" object (`com/alightcreative/app/motion/persist/C7987j`, PairIP-stubbed), Room 2.7.2 (`AlightDatabase`, `unlock_feature`), DataStore 1.1.7, project files under `filesDir/projects` and `filesDir/media` | `com/alightcreative/room/AlightDatabase.java`; `HI0/afx.java:154` | Confirmed |
| Rendering | OpenGL ES 2.0+ (`uses-feature glEsVersion 0x20000`), custom EGL (`com/alightcreative/p285gl`, source package `com.alightcreative.gl`), shader assets (`assets/shaders`), NanoVG via JNI (`libalight-nanovg.so`) | manifest line 16; [16](16-rendering-pipeline.md), [17](17-native-nanovg.md) | Confirmed |
| Media | MediaCodec/MediaExtractor/MediaMuxer directly (`aUP/`, `p249aO/`, `p449tu/`), the Bending Spoons "Fellini" player (`p010B7/`, `Bn1/`), AndroidX Media3 1.7.1 (ExoPlayer, used for the export preview), libsamplerate (Kotlin port, `Mgn/`, `com/libsamplerate_kotlin`) | `androidx/media3/common/MediaLibraryInfo.java` (`VERSION="1.7.1"`); `ExportPreviewActivity` metadata | Confirmed |
| Scripting | V8 through Javet 4.1.4 (`libjavet-v8-android.v.4.1.4.so`), used by expression scripting (`p085I/Dsr` "JSWrapper") and by the BS Crisper rules engine (`kuA/C15851Ml`) | `jadx/sources/p085I/Dsr.java:125`; `kuA/C15851Ml.java:27` | Confirmed |
| Images | Fresco (image pipeline, animated GIF/WebP; SoLoader disabled), Coil (Compose), Glide (small, likely from an SDK), Lottie | `td9/C17163Ln.java:35`; manifest line 410 | Confirmed |
| Networking | OkHttp 4.12.0, Retrofit 2 + Moshi (BS SDKs: `Igx/InterfaceC1475j.java:48`, `nLb/InterfaceC16067n.java:163`), gRPC (Firestore), Firebase callables | `okhttp3/internal/Util.java:110` | Confirmed |
| Backend | Firebase (Auth + FirebaseUI, Firestore, Functions, Storage, Remote Config, App Check/Play Integrity, Crashlytics + NDK, Performance, Analytics, Installations/IID, Sessions, Dynamic Links) and the Bending Spoons "monorepo" SDK stack (Oracle backend at `alightmotionandroid.oracle.bendingspoonsapps.com`) | manifest lines 256-290; `zIC/AbstractC18140qz.java:109` | Confirmed |
| Monetization | Play Billing 7.1.1, BS Monopoly (purchase verification), BS Injet (web paywalls), AdMob + AppLovin MAX mediation via BS AdOrable | manifest line 316; [22](22-account-iap-monetization.md) | Confirmed |
| Protection | PairIP (Google Play Integrity "Automatic integrity protection": `libpairipcore.so` VM, `com/pairip/*`) plus SafeDK (AppLovin) bytecode instrumentation | `com/pairip/application/Application.java:10` | Confirmed |
| Mod layer | `p369k/ApplicationC15285` (ApkSignatureKillerEx), `p438s/` (`s.*`, 349 files, string decryption, asset hook `C18708`, injected providers) | [24](24-protection-and-mod.md) | Confirmed |

## 3. Module map: `com/alightcreative` (24 subpackages)

Counts are files / lines / `native` declarations. A native count on anything other than `nanovg` or `giflib` means PairIP-virtualized method stubs.

| Subpackage | Files | Lines | Natives | Role | Doc |
|---|---:|---:|---:|---|---|
| `account/` | 25 | 10,666 | 0 | Account and licensing model: `IAPBackend`, `IAPMiddleware`, `C7428n` (the `kgE.fuX` IAP-manager impl), `LicenseInfo`, `LicenseStore`, `SKUInfo`, `CreatorProgram`, `RankingProgram`, `CloudStorageConfig` | 22 |
| `app/` | 759 | 116,806 | 1,856 | Core app (`app/motion/...`, broken down below) | many |
| `backup/` | 14 | 5,910 | 1 | Cloud backup use cases (`domain/usecases/internal/*`) | 08 |
| `deviceinfo/` | 3 | 64 | 0 | `codectest` exceptions (`EncoderTestException`, `DecoderTestException`) used by the capability test | 03 |
| `export/` | 9 | 2,696 | 0 | `preview/ExportPreviewActivity` (Media3 player, share and QR), `projectpackage/` | 20, 21 |
| `ext/` | 1 | 40 | 0 | `TimestampAdapter` (Moshi) | 23 |
| `firebase/` | 2 | 156 | 0 | `DynamicLinkRequest` / `DynamicLinkResult` DTOs | 21 |
| `giflib/` | 1 | 21 | 3 (JNI) | `GIFLibWrapper` → `libalight-giflib.so` | 18 |
| `importer/` | 12 | 2,348 | 0 | `xml/ui/ImportActivity` and its ViewModel (zip and xml import), `xml/data/XmlValidationBackend`, `projectpackage/ElementDownloadActivity` | 02, 08 |
| `maineditor/` | 7 | 2,445 | 27 | `presetpreview/ui/PresetPreviewActivity` (Compose) | 13 |
| `mediacore/` | 1 | 316 | 0 | `naxyasync` helper | 19 |
| `monetization/` | 9 | 5,320 | 0 | `ui/PaywallActivity`, `stackedintro/StackedOffersPaywallActivity` | 22 |
| `monorepo/` | 9 | 1,022 | 0 | `settings/*` (Oracle settings entities such as `StackedIntroOffersEntity`) | 23 |
| `motion/` | 1 | 14,384 | 0 | `R.java` (resource IDs; the mod renamed some names) | — |
| `nanovg/` | 1 | 67 | 25 (JNI) | `NanoVGWrapper` → `libalight-nanovg.so` | 17 |
| `onboarding/` | 6 | 677 | 0 | `ui/OnboardingActivity` | 04 |
| `gl/` (JADX `p285gl`) | 8 | 441 | 0 | `GLPBufferContext`, `ShaderSourceLoader`, `egl/*`, GL exceptions | 16 |
| `room/` | 2 | 149 | 0 | `AlightDatabase` (Room) and its `_Impl` | 08, 22 |
| `share/` | 3 | 807 | 0 | Share helper (`AbstractC8322j`, FileProvider URIs), `ChooserResultReceiver` | 21 |
| `snap/` | 1 | 117 | 0 | `SnapGuide` (editor snapping) | 13 |
| `template/` | 9 | 1,793 | 70 | `importpreview/ui/TemplateImportPreviewActivity` (Compose, heavily stubbed) | 04, 21 |
| `time/` | 2 | 65 | 0 | `DurationFormatException`, timecode helper | 06 |
| `ttfparser/` | 1 | 11 | 0 | `MalformedFontFileException` (the parser itself is obfuscated elsewhere) | 10 |
| `widget/` | 55 | 13,808 | 61 | Custom views (sliders, color wheels, timeline widgets, …) | 13 |

### 3.1 `com/alightcreative/app/motion` breakdown

| Subpackage | Files | Lines | Natives | Role |
|---|---:|---:|---:|---|
| `AlightMotionApplication.java` | 1 | 209 | 0 | Real Application; see [03](03-startup-and-di.md) |
| `activities/` (root) | 345 | ≈30.1 K | — | `EditActivity` (619 natives), `AboutActivity`, `SettingsActivity`, `DevSettingsActivity`, `MyAccountActivity`, `ManageAccountActivity`, `AgreeDeleteAccountActivity`, `ColorPickerActivity`, `FontBrowserActivity`, `SaveToStorageActivity`, `DeviceMismatchNoticeActivity` and many editor helpers |
| `activities/main/` | 20 | 5,655 | — | `MainActivity` (326 natives), `C7838ci` MainViewModel, newfeature pager |
| `activities/edit/` | 14 | 4,365 | — | Editor widgets (`TimelineLayoutManager` with 93 natives, `ColorPickerWidget`) |
| `activities/mediabrowser/` | 5 | 3,768 | — | `MediaBrowser` |
| `activities/audiobrowser/` | 5 | 1,607 | — | `AudioBrowserActivity` |
| `activities/effectbrowser/` | 5 | 966 | — | `EffectBrowserActivity` |
| `activities/creatorprogram/` | 19 | 3,477 | — | Rewards, token redeem, Q&A |
| `activities/survey/` | 8 | 1,080 | — | `SurveyActivity` |
| (all of `activities/`) | 421 | 45,001 | 1,393 | |
| `scene/` (root) | 163 | ≈38.7 K | — | Document model (`Scene`, `SceneElement`, `SceneKt` with 99 natives, `Keyable*`, `ImageCacheKt`) |
| `scene/animators/` | 26 | 2,251 | — | Procedural animators |
| `scene/liveshape/` | 13 | 2,524 | — | Live shapes (`LiveShapeKt.initLiveShapes`) |
| `scene/rendering/` | 14 | 3,882 | — | `SceneRenderingKt.renderWithGpu` |
| `scene/scripting/` | 11 | 1,889 | — | V8 expressions |
| `scene/serializer/` | 3 | 1,541 | — | Project XML reader and writer |
| `scene/timemapping/` | 4 | 390 | — | Speed ramps |
| `scene/userparam/` | 14 | 7,021 | — | Effect user parameters |
| `scene/visualeffect/` | 23 | 3,998 | — | Effect XML parser and registry (`VisualEffectKt.initVisualEffects`) |
| `scene/bugfix/`, `scene/repeat/` | 2 | 444 | — | Media-replacement orientation fix-ups (`bugfix/MediaOrientationUpdaterKt`, [07 §5.3](07-project-xml-format.md)), repeater |
| (all of `scene/`) | 273 | 60,947 | 137 | |
| `easing/` | 16 | 2,014 | 0 | Easing curves |
| `persist/` | 7 | 2,181 | 326 | `C7987j` "Persist" preference store (every accessor is a PairIP stub) |
| `feed/` | 13 | 1,253 | 0 | Home feed models |
| `fonts/` | 7 | 1,490 | 0 | Font registry (`CN3.m51639nY` async font list load) |
| `project/` | 4 | 851 | 0 | Project metadata |
| `templates/` | 5 | 1,036 | 0 | `Template` (share URL `…/am/share/u/<uid>/p/<id>`) |
| `tutorial/` | 6 | 1,065 | 0 | `TutorialActivity` |
| `ranking/` | 4 | 726 | 0 | Creator ranking, `EditProfileActivity` |
| `error/`, `signin/` | 2 | 33 | 0 | Small types |

## 4. Module map: obfuscated app packages

Roles come from the glossary. Packages this audit identified are marked ★ (see GLOSSARY ADDITIONS in the hand-off).

| Package | Files | Lines | Natives | Role | Conf. |
|---|---:|---:|---:|---|---|
| `SJ0/` | 166 | 19,579 | 0 | ViewBinding classes | C |
| `p103KC/` | 115 | 5,143 | 69 | Main-screen fragments; `s6u` = MainActivity fragment-routing helpers ★ | I |
| `f0P/` | 187 | 40,143 | 315 | Editor property panels and fragments | I |
| `p484z/` (glossary "`z/`") | 68 | 5,062 | 0 | GL shaders, textures, effect renderer, shader loader `C18091n` | I |
| `WzY/` | 13 | 4,843 | 0 | Layer and path drawing | I |
| `p482yc/` | 64 | 10,941 | 33 | Timeline and layer list adapters | I |
| `p226Y/` | 57 | 4,082 | 44 | Effect browser | I |
| `Dj7/` | 38 | 34,563 | 26 | Compose design system | I |
| `D3C/` | 12 | 5,228 | 0 | Compose home | I |
| `KA9/` | 15 | 10,495 | 2 | Compose project and template lists | I |
| `p491zT/` | 18 | 16,073 | 38 | Compose project and template lists | I |
| `p036E/` | 12 | 9,053 | 11 | Template-import preview UI | I |
| `Vil/` | 14 | 9,802 | 0 | Preset preview UI | I |
| `p120M/` | 69 | 8,032 | 131 | Home feed, tutorials, project open, Crisper manager | I |
| `UO6/` | 40 | 2,490 | 106 | Export settings UI | I |
| `p160Qk/` | 12 | 4,477 | 0 | Export flow and analytics, `meta.json`, export cache cleanup | I |
| `gIX/` | 13 | 8,882 | 0 | Cloud and project-package backend | I |
| `HI0/` | 47 | 3,431 | 10 | File and dir utilities (`afx`: `projects/`, `media/`, …) | I |
| `QmE/` | 50 | 8,025 | 0 | Analytics event definitions and the `InterfaceC2792iF` EventLogger | I |
| `p113LM/` | 9 | 3,128 | 0 | `.amproj` writer and reader; `psW` = project file paths and orphan-media cleanup | I |
| `p177Si/` | 11 | 3,211 | 0 | ScenePlayer | I |
| `p010B7/` | 29 | 3,973 | 0 | Fellini player core | I |
| `Bn1/` | 6 | 2,764 | 0 | Fellini audio output | I |
| `LdY/` | 2 | 512 | 0 | UndoManager | I |
| `IvA/` | 15 | 3,031 | 0 | Hilt Application base plus the Dagger component | C |
| `p449tu/` | 22 | 4,242 | 0 | Media probe | I |
| `p249aO/` | 10 | 1,233 | 0 | Video frame decode | I |
| `p029Di/` | 4 | 1,821 | 0 | Audio decode and waveform | I |
| `p119Lv/` | 4 | 1,130 | 6 | Export orchestration | I |
| `aUP/` | 17 | 4,280 | 0 | Encoder and muxer | I |
| `bEC/` | 2 | 68 | 0 | Export provider wiring | I |
| `p017C6/` | 15 | 2,741 | 0 | Codec encode/decode benchmark (`l3D` CodecTest, `C0284s4` test config) | C |
| `p358j/` | 9 | 1,072 | 0 | Device capability check (DB lookup, benchmark runner, fallback) ★ | C |
| `p087IB/` | 7 | 1,796 | 0 | Shader source loader | I |
| `Mgn/` | 22 | 4,077 | 0 | libsamplerate coefficient tables | I |
| `p337f2/`, `p054Fb/` | 3 | 179 | 0 | Room DAO and migration | C |
| `kgE/` | 10 | 723 | 0 | IAP manager interface `fuX` | I |
| `td9/` | 20 | 2,239 | 9 | App initializers (`lej` interface plus 18 implementations) ★ | C |
| `zIC/` | 26 | 1,838 | 0 | `MonorepoHiltModule` (provides every BS SDK) ★ | C |
| `gpz/`, `Asx/` | 6 | 266 | 0 | Initializer list module; SetupAppUseCase ★ | C |
| `Igx/`, `nLb/` | 2 | 242 | 0 | Retrofit interfaces | C |
| `p369k/` | 8 | 1,051 | 0 | **Mixed:** mod `ApplicationC15285` (signature killer) and the BS AdOrable interface `InterfaceC15283n` ★ | C |
| `p438s/` | 349 | 38,092 | 1,194 | Mod layer `s.*` | C |
| `GJW/` | 108 | 7,389 | 0 | kotlinx.coroutines (relocated) | I |
| `p489zL/` | 2 | 205 | 0 | PicoX events Room DB | I |

## 5. Third-party SDK inventory

JADX counts cover only classes that kept readable package names. Much library code was moved into obfuscated packages (for example coroutines into `GJW/`).

### 5.1 Bending Spoons "monorepo" SDKs (`com/bendingspoons/*`, 163 readable files)

Alight Motion has been owned by Bending Spoons since 2023/24 (Inferred from the SDK stack). Every module is created in `zIC/AbstractC18140qz` ("MonorepoHiltModule"; its log tag is at `zIC/AbstractC18140qz.java:1029`).

| Module | Readable pkg | Role (from DI params, strings and activities) | Evidence | Conf. |
|---|---|---|---|---|
| Oracle | `com/bendingspoons/oracle` (31) | Backend config ("settings"), user and session, auth (`OracleLoginActivity`, `OracleAuthLauncherActivity`, `OracleCallbackActivity` `myapp://callback`), gift codes. Base URL `https://alightmotionandroid.oracle.bendingspoonsapps.com/`, app id `com.alightcreative.motion.android` | `zIC/AbstractC18140qz.java:109-112`; `p427qu/` (OracleService `Dsr`, OracleResponseStore `I28`) | C |
| Pico | `com/bendingspoons/pico` (24) | First-party analytics tracker (`Tracker.PicoProfiling`, Retrofit `nLb/`) | `td9/C17164Lu.java:141`; `CZF/` | C |
| PicoX | `com/bendingspoons/picox` (4) | Event persistence and upload (`picox_events` Room DB `p489zL/`) | `nKt/` | I |
| Concierge | `com/bendingspoons/concierge` (4) | Stable user and device IDs (`IDsActivity` secret menu) | `p030Dk/` | I |
| SpiderSense | `com/bendingspoons/spidersense` (13) | Diagnostics and logging sink (severity, "convert") | `p433rB/` | I |
| SecretMenu | `com/bendingspoons/secretmenu` (10) | Debug menu (`SecretMenuActivity`, `ExitActivity`) | `p270bH/` | C |
| Legal | `com/bendingspoons/legal` (7) | ToS, privacy and consent (PP/TOS fragment, privacy banner and settings) | `p101K0/` | I |
| Theirs | (no readable pkg) | Attribution, install referrer ("install_referrer_data") | `cKn/Wre` | I |
| Monopoly | `com/bendingspoons/monopoly` (13) | Purchase and subscription verification | `p230YV/` | I |
| AdOrable | `com/bendingspoons/adorable` (6) | Ads facade with two backends: AdMob (`aui/fuX`) and AppLovin MAX (`p404oP/fuX`, SDK key in source) | `zIC/AbstractC18140qz.java:1244-1321` | C |
| Injet | `com/bendingspoons/injet` (13) | In-app web content and paywalls (`InjetPresenterActivity`, bundled `injet/dist.zip`, app version code 1028425) | `zIC/AbstractC18140qz.java:382,1364` | C |
| Crisper | `com/bendingspoons/crisper` (11) | JS rules and decision engine on Javet (`crisper/mnt.js`), JSON actions such as `paywall`, `ad`, `popup`, `navigate`, `unlock_pro_features` | `td9/I28.java:138`; `xAo/C17694Ml.java:25-50` | C |
| ForceUpdater | `com/bendingspoons/forceupdater` (2) | Forced updates (`ForceUpdateActivity`); versioning URL `builds.mosaic-matrix.bendingspoons.com/AlightMotionAndroid/versioning.json` | `zIC/AbstractC18140qz.java:402`; `Dm5/` | I |
| Install | `com/bendingspoons/install` (2) | Install manager and events | `Fyf/` | I |
| Fellini | `com/bendingspoons/fellini` (13) | Media player, audio processing and export (most of it obfuscated into `p010B7/`, `Bn1/`) | [19](19-media-decode-and-audio.md) | I |
| Experiments, Networking, Serialization, UIComponent | 2 / 2 / 5 / 1 | A/B tests; `NetworkError`; JSON adapters; `OpenSourceLibrariesActivity` | readable dirs | I |

### 5.2 Google / Firebase

| SDK | Pkg (readable files) | Version | Role | Conf. |
|---|---|---|---|---|
| Firebase (common, Auth, FirebaseUI Auth, Firestore, Functions, Storage, Remote Config, App Check + Play Integrity, Crashlytics + NDK, Perf, Analytics, Installations, IID, Sessions, ABT, Dynamic Links) | `com/google/firebase` (374), `com/firebase/ui` (110) | — | Backend, auth, crash reporting. Default project `alight-creative`; secondary app "alt" on `alight-creative-staging` | C |
| Play Services (Ads, Auth, Measurement, Tasks …) | `com/google/android/gms` (9,969) | — | AdMob, Google sign-in | C |
| Play Billing | `com/android/billingclient` | 7.1.1 | IAP | C |
| Play Core / UMP | `com/google/android/play` (121), `com/google/android/ump` (6) | — | In-app review/update, consent | I |
| reCAPTCHA | `com/google/android/recaptcha` (536) | — | Firebase Auth | C |
| Material Components | `com/google/android/material` (153) | 1.12.0 | View UI | C |
| Guava, Gson, Protobuf, Tink, ZXing | `com/google/{common,gson,protobuf,crypto,zxing}` | — | Utilities; ZXing for share QR codes | I |
| ExoPlayer 2 (legacy) | `com/google/android/exoplayer2` (633) | 2.18.0 | Pulled in by ad SDKs (Fyber/Vungle) | I |

### 5.3 Ads and mediation

| SDK | Pkg | Version | Notes | Conf. |
|---|---|---|---|---|
| AppLovin SDK + MAX | `com/applovin` (790) | runtime `getVersion()` | MAX adapters: google 24.0.0.0, googleadmanager 24.0.0.0, facebook 6.21.0.0, inneractive 8.4.3.0, vungle 7.7.0.0 (`com/applovin/mediation/adapters/*/BuildConfig.java`) | C |
| AdMob mediation adapters | `com/google/ads/mediation/{admob,applovin,facebook,fyber,vungle}` | — | AdMob-side waterfall | C |
| Meta Audience Network + Facebook SDK | `com/facebook/{ads,appevents,login,…}` (404) | — | Ads, app events (auto-logging disabled in the manifest), Facebook login | C |
| Fyber / DT Exchange (Inneractive) | `com/fyber` (1,545), `com/digitalturbine` | — | Ads | C |
| Vungle / Liftoff | `com/vungle` (285) | 7.7.0 | Ads | C |
| IAB OM SDK | `com/iab/omid` (70) | — | Viewability | C |
| SafeDK | `com/safedk` (158) | — | AppLovin ad-quality instrumentation, injected into app bytecode (`safedk_*` wrappers, `DexBridge.appClassOnCreateBefore`) | C |

> **Mod note (Inferred):** the manifest declares no ad activities or init providers (no `com.google.android.gms.ads.AdActivity`, AppLovin `AppLovinFullscreenActivity`, Vungle activity, `MobileAdsInitProvider`, or `AppLovinInitProvider`). Only Fyber's activities remain. The SDK code is present, but full-screen AdMob, AppLovin and Vungle ads cannot be launched. The mod probably stripped them. See [02](02-manifest-and-components.md).

### 5.4 Other libraries

| Library | Pkg | Version | Role | Conf. |
|---|---|---|---|---|
| AndroidX Compose / Material3 / Navigation / Hilt-Navigation | `androidx/compose` (5,061) | 1.8.3 / — / 2.8.6 / 1.2.0 | UI | C |
| AndroidX Media3 (ExoPlayer, UI) | `androidx/media3` (1,178) | 1.7.1 | Export preview playback | C |
| Room | `androidx/room` (246) | 2.7.2 | `AlightDatabase`, PicoX DB | C |
| WorkManager | `androidx/work` (164) | 2.7.0 | Initialized by androidx-startup. **No app Worker subclasses**; only AdMob offline buffering uses it | C |
| DataStore, Credentials, Emoji2, ProfileInstaller, Window, Palette, Preference | `androidx/*` | 1.1.7, 1.3.0, … | Support | C |
| Javet (V8) | `com/caoccao/javet` (441) | 4.1.4 | JS engine | C |
| Fresco (+ animated GIF and WebP, native imagetranscoder and filters) | `com/facebook/imagepipeline` etc. | — | Image decode and caching; SoLoader disabled (`com.facebook.soloader.enabled=false`), so loading goes through `System.loadLibrary` (`y5Y/C17808w6`) | C |
| Coil (Compose) | `coil/` | — | Image loading in Compose | C |
| Lottie (+ Compose) | `com/airbnb/lottie` (6) | — | Animations | C |
| Glide | `com/bumptech/glide` (11) | — | Probably from an SDK | I |
| Balloon (skydoves) | `com/skydoves/balloon` | — | Tooltips | I |
| OkHttp / Okio | `okhttp3`, `okio` | 4.12.0 | HTTP | C |
| Retrofit + Moshi | `retrofit2`, `com/squareup/moshi` | — | REST (BS SDKs) | C |
| gRPC | `io/grpc` | — | Firestore transport | I |
| kotlinx (coroutines 1.10.2, serialization, datetime) | `kotlinx/` | — | Runtime | C |
| libsamplerate (Kotlin port) | `com/libsamplerate_kotlin` | — | Audio resampling (Neighbor / SincLow / SincMid modes; `MainActivity.java:928`) | C |
| Test leftovers: mockk, bytebuddy, junit, jacoco, objenesis, opentest4j | `io/mockk`, `net/bytebuddy`, `org/*` | — | Shipped by mistake, unused at runtime | I |

### 5.5 Native libraries (`apktool/lib/arm64-v8a`)

| Library | Size | Owner / loader | Conf. |
|---|---:|---|---|
| `libpairipcore.so` | 63.9 MB | PairIP VM; `System.loadLibrary("pairipcore")` in the `com.pairip.application.Application` static initializer (`com/pairip/application/Application.java:10`) | C |
| `libjavet-v8-android.v.4.1.4.so` | 35.3 MB | Javet `JavetLibLoader` (`com/caoccao/javet/interop/loader/JavetLibLoader.java:352`) | C |
| `libalight-giflib.so` | 2.6 MB | App; `lfy/AbstractC15901j` (`td9/psW.java:34-35`, `MainActivity.java:817-818`) | C |
| `libalight-nanovg.so` | 314 KB | App; same loader | C |
| `libcrashlytics*.so` (4) | — | Crashlytics NDK | C |
| `libapplovin-native-crash-reporter.so` | 860 KB | AppLovin | C |
| `libgifimage.so`, `libimagepipeline.so`, `libnative-imagetranscoder.so`, `libnative-filters.so`, `libstatic-webp.so` | — | Fresco (`Hwc/AbstractC1362w6`) | C |
| `libandroidx.graphics.path.so`, `libdatastore_shared_counter.so` | — | AndroidX | C |

## 6. Layering

```mermaid
flowchart TB
  subgraph L0[Bootstrap and protection]
    PAI[com.pairip.application.Application<br/>loads libpairipcore, StartupLauncher]
    MOD[p369k.ApplicationC15285<br/>mod signature killer]
    SDK[SafeDK DexBridge hooks]
  end
  subgraph L1[Application and DI]
    APP[AlightMotionApplication]
    HILT[IvA.Xo Hilt base and IvA.qz Dagger SingletonC]
    INIT[td9.* initializers<br/>phase 1 in Application.onCreate, phase 2 in AppSetup]
  end
  subgraph L2[UI]
    ACT[Activities: MainActivity, EditActivity, ImportActivity, Paywall ...]
    VIEWS[Views + ViewBinding SJ0, fragments p103KC/f0P/p482yc]
    COMPOSE[Compose Dj7, D3C, KA9, p491zT, p036E, Vil]
  end
  subgraph L3[Domain and editor]
    SCENE[scene model, keyframes, animators, userparam]
    EDIT[SceneHolderImpl, LdY UndoManager, p177Si ScenePlayer]
    FX[visualeffect and liveshape registries]
    SCRIPT[scripting via Javet V8]
  end
  subgraph L4[Engine]
    RENDER[scene/rendering, p484z GL, WzY, com.alightcreative.gl EGL]
    MEDIA[p449tu probe, p249aO video decode, p029Di audio, Fellini p010B7/Bn1]
    EXPORT[p119Lv, aUP encoder/muxer, p160Qk]
    NATIVE[libalight-nanovg, libalight-giflib, Mgn libsamplerate]
  end
  subgraph L5[Data and services]
    PERSIST[persist.C7987j prefs, Room AlightDatabase, files: projects/, media/]
    PKG[p113LM .amproj, importer, backup]
    CLOUD[gIX Firebase callables, Firestore, Storage]
    BS[Bending Spoons monorepo: Oracle, Pico, Monopoly, Injet, Crisper, AdOrable, Legal ...]
    IAP[kgE.fuX IAP manager / account.*]
  end
  PAI --> APP
  MOD -. superclass .-> HILT
  APP --> HILT --> INIT
  INIT --> FX & NATIVE & BS & CLOUD
  ACT --> VIEWS & COMPOSE
  ACT --> EDIT --> SCENE
  EDIT --> RENDER
  SCENE --> FX & SCRIPT
  RENDER --> NATIVE
  EDIT --> MEDIA
  EXPORT --> RENDER & MEDIA
  ACT --> PKG & IAP
  PKG --> PERSIST
  IAP --> BS
  CLOUD --> BS
```

The class hierarchy of the Application object is, from root to leaf:

`android.app.Application` → `p369k.ApplicationC15285` (mod) → `IvA.AbstractApplicationC1491Xo` (Hilt base) → `AlightMotionApplication` → `com.pairip.application.Application` (the class named in the manifest).

Evidence: `p369k/ApplicationC15285.java`, `IvA/AbstractApplicationC1491Xo.java:12`, `AlightMotionApplication.java:35`, `com/pairip/application/Application.java:8`. Confirmed. See [03](03-startup-and-di.md).

## 7. Readable vs PairIP-virtualized code

PairIP replaces chosen method bodies with `native` stubs that run in the `libpairipcore.so` VM. A second PairIP mechanism, `StartupLauncher.restoreMethod()`, binds 17 lifecycle methods by reflection to plain static Java bodies inside nested `c2020060317…22` classes, so those bodies **are readable** (`com/pairip/StartupLauncher.java:93-111`). `restoreString()` fills 1,511 string constants into obfuscated static fields at startup (`StartupLauncher.java:113`+).

| Status | Main classes | Natives | Effect on the audit |
|---|---|---:|---|
| Virtualized (largest) | `EditActivity` | 619 | Editor glue is opaque; rebuild from `SceneHolderImpl`, widgets and the data model |
| Virtualized | `persist/C7987j` (Persist prefs) | 326 | Key names come from getter and setter names (for example `getMaxLayers720`, `getDeviceCapsCheckVer`) |
| Virtualized | `MainActivity` | 326 | But `onCreate/onStart/onStop/onPause/onResume/onDestroy` are restored and readable (`MainActivity.java:751-930`) |
| Virtualized | `p246aD/AbstractC3848w6` (128), `f0P/C14104ZJ` (110), `f0P/C14185iP` (108), `UO6/C3238qf` (105), `SceneKt` (99), `f0P/C14280tC` (97), `TimelineLayoutManager` (93), `p120M/Sis` (91), `AboutActivity` (71), `p103KC/C1726Q` (65), `MyAccountActivity` (58) … | — | Partial |
| Virtualized (startup) | `td9/C17189vd` monorepo initializer (9), `main/C7838ci` MainViewModel (16) | 25 | See [03](03-startup-and-di.md) |
| Virtualized (mod) | `p438s/*` (1,194 in total; for example `C16889` with 112) | 1,194 | Mod internals; see [24](24-protection-and-mod.md) |
| Real JNI | `NanoVGWrapper` (25), `GIFLibWrapper` (3), Javet `V8Native` (187) | — | Native code is in the `.so` files |
| Readable | Scene model, serializers, effect parser, rendering, media decode, export, DI graph, initializers, capability test, importer | — | Most of the engine is recoverable |

The mod also encrypts string literals in some app classes, for example in `VisualEffectKt`, `share/AbstractC8322j` and `ExportPreviewActivity`, through `s.C1870x/C1871x.m880xx(...)` helpers. 25 `com/alightcreative` files use them (Confirmed by grep for `C1871[0-9].m880`).

## Rebuild notes

- **Keep these layers:** the scene model and XML formats, the effect and shape registries loaded at startup, the GL renderer with the NanoVG vector path, the MediaCodec decode/encode pipeline, and the device-capability limits (max layers per resolution). Everything else is replaceable.
- **Drop for a clean rebuild:** PairIP, SafeDK, the mod layer (`p369k`, `p438s`), and the Bending Spoons monorepo SDKs. Replace them with plain equivalents: one analytics facade, one remote-config source, Play Billing directly, and optional ads.
- **Suggested modern stack:** Kotlin, Compose for every screen (the original is half Views), Hilt or Koin, Room plus DataStore instead of a monolithic prefs object, coroutines and Flow, Media3 Transformer or raw MediaCodec for export, OpenGL ES 3 or Vulkan via a thin native renderer, and QuickJS or V8 (Javet) for expressions.
- **Keep the module boundaries this map shows:** `app` (UI shell) / `editor` / `scene-model` / `formats` (XML, `.amproj`) / `render` / `media` / `export` / `cloud` / `billing`.

## Open questions

- Were the missing AdMob/AppLovin/Vungle manifest components removed by the mod, or is ads-free mode intentional in this build? A stock 6.6.6 manifest is needed to compare. (Unknown)
- The exact purpose of the small BS modules `p053FZ` (session_key/key_id/algorithm, probably Oracle payload crypto) and `U5u/InterfaceC3195j` (probably Experiments). (Inferred)
- The AppLovin SDK version is computed at runtime (`AppLovinSdk.getVersion()`), so it is not statically known. (Unknown)
