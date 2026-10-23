# 24. Protection layer and the "Ultra Motion" mod

## Scope & sources

This doc tells the rebuild team which parts of the decompiled APK are **original Alight Motion**, which are **protection** (PairIP and related stubs), and which are the **third-party "Ultra Motion" mod**. It also explains why some code cannot be read. It pulls together facts already in [01](01-overview.md) §6–7, [02](02-manifest-and-components.md) §2.2–3, [03](03-startup-and-di.md) §1 and [09](09-effects-xml-format.md) §1, §15, and links to them rather than repeating them. It adds a quantitative stub census and a stock-vs-mod comparison, and it indexes every row in [99-roadblocks.md](99-roadblocks.md) by cause.

**Boundary.** Everything here is architectural description. The doc gives no method, code or key for getting past PairIP, signature verification, licence checks or the mod's effect encryption, and the audit made no attempt to decrypt anything. The rebuild needs none of this, because it drops all of these layers (§6).

Sources (paths are relative to `analysis/ultra-motion-6.6.6/`):

| Area | Files |
|---|---|
| PairIP Java side | `jadx/sources/com/pairip/{application/Application,StartupLauncher,RestoreMethod,VMRunner}.java` |
| PairIP native | `apktool/lib/{arm64-v8a,armeabi-v7a}/libpairipcore.so` (checked with `readelf`/`strings` only) |
| Mod Application | `jadx/sources/p369k/ApplicationC15285.java` |
| Mod `s.*` package | `jadx/sources/p438s/*.java` (349 files), `apktool/smali*/s/` (371 smali files across 9 dex) |
| Manifest, resources, signing | `apktool/AndroidManifest.xml`, `apktool/res/values/{strings,public}.xml`, `jadx/sources/com/alightcreative/motion/R.java`, `apktool/original/META-INF/CERT.RSA` |
| Mod content | `apktool/assets/effects/` (811 XML, `thumb/`) |
| Census script | `census.sh` (a recursive `grep -c` for `native` declaration lines over `jadx/sources`; it is a scratch tool and is not checked in) |

Confidence tags: **C** = Confirmed, **I** = Inferred, **U** = Unknown.

---

## 1. Layer model

```mermaid
flowchart TB
  subgraph APK["Ultra Motion 6.6.6 APK (re-signed by the mod)"]
    direction TB
    MODL["Mod layer<br/>p369k/ApplicationC15285 (signature spoof)<br/>s.* = p438s (349 files): string/number obfuscation,<br/>effect asset hook, 4 providers + 1 activity, Ultra shader hooks"]
    PROT["Protection layer<br/>com.pairip.* (4 files) + libpairipcore.so (63.9 MB)<br/>4,581 native-bound stubs, 20 VMRunner sites (inert)"]
    APP["Original Alight Motion<br/>com/alightcreative (941 files) + obfuscated app packages"]
    SDK["Third-party SDKs<br/>Bending Spoons monorepo, Firebase/GMS, ads, SafeDK, AndroidX, Javet…"]
    CONTENT["Content<br/>301 plaintext effects (stock) + 510 encrypted effects (mod)"]
  end
  MODL -- "hooks call sites in" --> APP
  MODL -- "decrypts at load" --> CONTENT
  PROT -- "replaces method bodies in" --> APP
  PROT -- "replaces method bodies in" --> SDK
  APP --> SDK
```

The Application class chain, superclass first, is `android.app.Application` → `p369k.ApplicationC15285` (mod) → `IvA.AbstractApplicationC1491Xo` (Hilt base) → `AlightMotionApplication` → `com.pairip.application.Application` (the class named in the manifest). This is **C**; the static-init order is in [03 §1](03-startup-and-di.md). The mod inserts itself at the **root** of the chain, so its static initializer runs before any app or PairIP code.

---

## 2. PairIP (protection layer)

### 2.1 Java side (`com/pairip/*`, 4 files, 1,694 lines)

| Class | Role | Evidence | Conf. |
|---|---|---|---|
| `com.pairip.application.Application` | Manifest Application. Its static initializer loads `libpairipcore` and calls `StartupLauncher.launch()`. `attachBaseContext`, `getBaseContext` and `getPackageName` are `native` (3 stubs), so the integrity and licence logic runs before `super.attachBaseContext` and cannot be read | `com/pairip/application/Application.java:9-21` | C (structure) / U (body) |
| `StartupLauncher` | Runs once (`launchCalled`). `restoreString()` writes about 1,430 string literals (1,429 assignment lines) into static fields of obfuscated holder classes. [03](03-startup-and-di.md) gives 1,511; the two counts may use different counting rules. `restoreMethod()` resolves 17 lifecycle `Method` handles whose bodies are **readable Java** in nested `$c2020060317…22` classes (MainActivity ×6, AlightMotionApplication, ImportActivity, Firebase Auth, Facebook CustomTab, Compose PreviewActivity, OracleCallback, GMS RevocationBoundService) | `com/pairip/StartupLauncher.java:84-111`, `:113`+ | C |
| `RestoreMethod` | Looks up a `Method` by exact `toGenericString()` through reflection | `com/pairip/RestoreMethod.java:22-34` | C |
| `VMRunner` | Entry point to the PairIP bytecode VM, `invoke(String vmByteCodeFile, Object[] args)`. **In this build the body just returns `null`.** 20 call sites in 20 **library** files (AndroidX AppCompat/WorkManager/Media3/Core, ExoPlayer 2, Facebook, Fyber, GMS Ads) pass 16-character bytecode ids such as `"0mjlnOUphANFIDuH"`. No matching bytecode files exist in `assets/` | `com/pairip/VMRunner.java:8-9`; e.g. `androidx/work/impl/workers/CombineContinuationsWorker.java:20` | C (observed) / I (the VM path was neutralised by the mod) |

There is **no** `com.pairip.licensecheck` package and no `LicenseActivity` in the manifest ([02 §2.3](02-manifest-and-components.md)). In stock Play builds that use PairIP licence checking, both are normally present, so the mod probably removed them (**I**).

### 2.2 `libpairipcore.so`

| Property | arm64-v8a | armeabi-v7a | Conf. |
|---|---|---|---|
| File size | 63,917,824 B (63.9 MB), the largest native lib, about 1.8× Javet/V8 | 60,300,948 B | C |
| Sections | `.text` ≈ 44 MB, `.data` ≈ 10 MB, `.rodata` ≈ 3 MB | — | C |
| Toolchain | Android clang 18.0.3 / LLD 18.0.3 (`.comment`) | — | C |
| Dynamic exports | `JNI_OnLoad` plus the libc++abi runtime (`__cxa_*`, `__gxx_personality_v0`), 94 FUNC exports in total. **No `Java_*` symbols** | — | C |
| NEEDED | `liblog`, `libc`, `libm`, `libdl` | — | C |
| Readable strings | No Java class names (`strings` finds 0 hits for `com/alightcreative`). Strings are stored encoded | — | C |

**Role (I).** Every non-library `native` stub in the app needs a JNI binding. No packaged `.so` exports matching `Java_*` symbols (the only ones are nanovg 48, giflib 3, Javet 166, datastore 4 and AppLovin crash reporter 3). So the stubs must be bound with `RegisterNatives` from a `JNI_OnLoad`. `libpairipcore` is loaded first, from the root Application's static initializer, which makes it the only plausible registrar. That covers the stubs in mod-injected `s.*` classes too, since no mod-specific `.so` exists ([99](99-roadblocks.md), "From docs 01–03").

**Attribution caveat (I/U).** Earlier docs call every `native` stub a "PairIP stub", and this doc keeps that label as a convention. The evidence is mixed, though:

- Genuine PairIP virtualisation uses `VMRunner.invoke(...)` sites. Here those 20 sites are inert.
- The ~4,600 `native` stubs share one mechanism with the mod's own `s.*` classes. Those classes cannot have existed when Google Play built the app.
- The library's `.text` is unusually large for a VM core.

These facts fit a Java-to-native step applied when the mod was built, with its runtime folded into the shipped `libpairipcore.so`, at least as well as they fit stock PairIP. Neither reading can be proved statically. **For the rebuild the difference does not matter: both kinds of body are equally unreadable and equally irrelevant.**

### 2.3 Stub census

Method: count lines whose modifiers include `native` in every `jadx/sources/**/*.java` file, then remove **real JNI** classes (Javet, NanoVG, giflib, Fresco/Facebook image code, Crashlytics NDK, AndroidX graphics-path, DataStore shared counter, AppLovin crash reporter, GMS `NativeOnCompleteListener`). Real JNI methods keep readable names and have a matching `.so`.

| Bucket | `native` decls | Files | Conf. |
|---|---:|---:|---|
| **All `native` declarations** | **4,882** | 321 | C |
| Real JNI (backed by a library export or a library's own `JNI_OnLoad`) | 301 | 22 | C |
| **Stubs (bodies unrecoverable)** | **4,581** | 299 | C |
| … in `com/alightcreative/**` | 2,015 | 28 | C |
| … in obfuscated app and BS packages (table 2.3.2) | 1,149 | 45 | C |
| … in the mod package `p438s` (`s.*`) | 1,194 | 213 | C |
| … in readable third-party library classes | 223 | 15 | C |

#### 2.3.1 `com/alightcreative`, by package and top classes (sorted by count)

| Package | Stubs | Files | Biggest classes (stubs) | Docs affected |
|---|---:|---:|---|---|
| `app/motion/activities/**` | 1,393 | 13 | `EditActivity` 619, `main/MainActivity` 326, `AboutActivity` 71, `MyAccountActivity` 58, `effectbrowser/EffectBrowserActivity` 39, `audiobrowser/C7662j` 38, `nSC` 36, `effectbrowser/…C7757j` 33, `AgreeDeleteAccountActivity` 30, `kO4` 21, `main/C7838ci` 16, `DialogInterfaceC7605R6` 13, `edit/widgets/TimelineLayoutManager` 93 | 04, 11, 12, 13, 19, 22 |
| `app/motion/persist` | 326 | 1 | `C7987j` (Persist prefs) 326 | 08, 13 |
| `app/motion/scene` | 137 | 3 | `SceneKt` 99, `TimeKt` 22, `SceneExporterKt` 16 | 05, 06, 07, 20 |
| `template/importpreview/ui` | 70 | 2 | `TemplateImportPreviewActivity` 43, `Dsr` 27 | 04, 08 |
| `widget` | 61 | 7 | `TimelineTrimmingBarView` 15, `LevelMeterView` 12, `TimelineVerticalBarView` 10, `nKK` 10, `TimelineSimpleHighlightView` 6, `C8409V1` 6, `EditTextEx` 2 | 12, 13 |
| `maineditor/presetpreview/ui` | 27 | 1 | `PresetPreviewActivity` 27 | 13 |
| `backup/domain/usecases` | 1 | 1 | `internal/C8232z` 1 | 08 |
| *(real JNI, excluded)* `nanovg` 25, `giflib` 3 | — | — | — | 17, 18 |

#### 2.3.2 Obfuscated packages (sorted by count)

| Package | Stubs | Role (from [00](00-glossary.md) or this audit) | Origin |
|---|---:|---|---|
| `f0P` | 315 | Editor property panels (`C14104ZJ` 110 ElementEditFragment, `C14185iP` 108 ProjectSettings, `C14280tC` 97 EffectsFragment) | app |
| `p120M` | 131 | Home feed and project list (`Sis` 91, `kO4` 25, `c7r` 15) | app |
| `p246aD` | 128 | `AbstractC3848w6`, a holder of 128 `static long` getters (Compose colour or design tokens, **I**) | app |
| `UO6` | 106 | Export settings UI (`C3238qf` 105) | app |
| `p103KC` | 69 | Main-screen fragments (`C1726Q` 65 CreateProject) | app |
| `p226Y` | 44 | Effect browser (`C3585M`) | app |
| `p491zT` | 38 | Compose project and template lists | app |
| `p450u` | 36 | Compose UI helpers (text-field and list lambdas, **I**) | app |
| `p482yc` | 33 | Timeline and layer UI, effect-category predicates (`AbstractC17893DT`) | app |
| `p002AB` | 31 | Dialog and Task helper with key `"u_check_result"` (update or check prompt, **I**) | app |
| `Dj7` | 26 | Compose design system | app |
| `CZF` | 21 | Pico analytics | BS SDK |
| `p389mA` | 20 | Compose home sections | app |
| `xAo` | 19 | Crisper | BS SDK |
| `nKt` | 17 | PicoX | BS SDK |
| `rWZ` | 14 | Export snapshot helpers | app |
| `p036E` | 11 | Template-import preview UI | app |
| `p044Eu`, `p098Je`, `HI0` | 10 each | BS MonetizationModule; paste-style; file utilities | BS / app / app |
| `td9`, `guf` | 9 each | Monorepo initializer `C17189vd`; use-case | app |
| `p154Q` | 8 | Injet rewarded-unlock | app/BS glue |
| `p428r` | 7 | Numeric keypad or value editor | app |
| `p119Lv`, `f52` | 6 each | Export orchestration; Templates tab | app |
| `p056Fg` | 4 | Share-link importer | app |
| `p146PB`, `p108Kp` | 3 each | Templates UI; Fellini VolumeShaper | app |
| `p057Fl`, `KA9` | 2 each | Compose components | app |
| `glP` | 1 | `ShouldShowPrivacyBannerUseCase` | app |

#### 2.3.3 Third-party library classes with stubs (223)

`androidx/swiperefreshlayout` 84 (`SwipeRefreshLayout` 62, `CircularProgressDrawable` 22), `com/firebase/ui/auth` 61 (`AuthMethodPickerActivity` 36, `AuthUI` 14, `FlowParameters` 11), `androidx/compose` 47 (`ui/graphics/Color` 26, `DefaultDebugIndication` 9, `RippleKt` 6, `PullToRefreshDefaults` 6), `com/google` 23 (ExoPlayer 2 `Mp3Extractor` 21, GMS `AndroidUtilsLight` 2, a certificate-hash helper), `com/bendingspoons/forceupdater` 5, `com/pairip` 3. Stubs in library code show that the protector picked methods by some criterion that cut across packages (**I**). A rebuild uses upstream libraries, so these do not matter.

#### 2.3.4 Which subsystems lose the most

| Subsystem | Stubs (approx.) | Impact |
|---|---:|---|
| Editor shell (EditActivity, property panels, Timeline LM, widgets, paste-style) | ≈1,150 | Highest. UI wiring is unreadable, but the model, rendering and serialisation underneath are readable ([11](11-editor-architecture.md)–[13](13-property-panels-and-tools.md)) |
| Home and project management (MainActivity, project list, CreateProject, templates) | ≈700 | High. Routing is inferred ([04](04-onboarding-home-projects.md)) |
| Preferences (`Persist`) | 326 | Medium. Key names and types survive in signatures ([08](08-storage-packages-backup.md)) |
| Scene and time helpers (`SceneKt`, `TimeKt`, `SceneExporterKt`) | 137 | Medium. Small pure functions, reconstructed from callers ([05](05-scene-model.md)–[07](07-project-xml-format.md)) |
| Export settings and preview | ≈130 | Medium ([20](20-export-pipeline.md)) |
| Account, About, effect browser, audio browser | ≈260 | Low to medium |
| Rendering, media decode, encoding, XML parse and serialise, effect parser | ≈0 | Fully readable |

### 2.4 How the audit worked around stubs

1. **Signatures and fields.** Stub declarations keep parameter and return types, and the classes keep their fields and Kotlin property names (for example `Persist.getMaxLayers720`). A stub's contract can usually be read off directly.
2. **Readable callers and callees.** Lambdas, inner classes, ViewModels, adapters and data classes around a stub are normal Java, so behaviour was reconstructed from what goes in and what is consumed.
3. **Restored lifecycle bodies.** The 17 `StartupLauncher.restoreMethod` targets (for example `MainActivity` onCreate/onStart/…) are readable and give the activity skeletons.
4. **Resources.** Layouts, view ids, menus, string values and `public.xml` ids survive. Only the resource *names* were renamed (§3.6).
5. **Constants.** Literals the mod hid behind its string and number helpers (§3.3) were recovered statically with a read-only decoder for citation purposes only ([09 §1](09-effects-xml-format.md)). None of those literals bear on protection.
6. **smali / `rea`.** These were used where JADX failed, not for native bodies.

Results are tagged **I** in the owning docs, and gaps are logged in [99](99-roadblocks.md).

---

## 3. The "Ultra Motion" mod layer

### 3.1 Identity and signing

| Fact | Evidence | Conf. |
|---|---|---|
| App label "Ultra Motion" (two string ids), plus extra strings "Ultra", "Telegram" and "ultramotionofficial.com" | `apktool/res/values/strings.xml` (`APKTOOL_RENAMED_0x7f140069`, `…6a`, `…83`, `…08dc` at :2333, `…0ce1` at :3517) | C |
| The About-screen `webSiteLink` and a social-link text (`instaText`) point at the mod's site and Telegram | `apktool/res/layout/APKTOOL_RENAMED_0x7f0d001c.xml:6`, `…0d0193.xml:58` | I |
| APK re-signed with a self-signed certificate whose subject is `O=ULTRA MOTION, C=PH` (valid 2024-12-31 to 2200; SHA256withRSA 2048), not Google's Play cert | `apktool/original/META-INF/CERT.RSA` | C |
| versionName 6.6.6, versionCode 66602026, min SDK 24, target SDK 36 | `apktool/apktool.yml` | C (whether the code matches stock is U) |

### 3.2 Application hook: `p369k/ApplicationC15285` (512 lines, 0 natives)

At a high level, this class is a public "APK signature killer" template, injected as the new root superclass of the Application chain. Its static initializer runs first in the process. It makes signature queries for the app's own package return the **original** Alight Motion signing certificate instead of the mod's. That defeats signature-based tamper and licence checks, and it also makes Crashlytics' `sigs` key report the original cert ([03 §1.1 S1, §3](03-startup-and-di.md)). It has a second, file-redirect capability that is present but disabled in this build. The rest of `p369k/` (7 files) is ordinary BS AdOrable code that shares the obfuscated package name. **C** for purpose; mechanism details are deliberately left out.

Rebuild relevance: **none**. Drop it.

### 3.3 Injected `s.*` package (`p438s`)

| Metric | Value | Conf. |
|---|---|---|
| Files (JADX) / smali files | 349 / 371, spread over all 9 dex files | C |
| Lines | 38,092 | C |
| Files with `native` methods / `native` decls | 213 / 1,194 | C |
| Original names | Unprintable Arabic-diacritic identifiers (`s.ۖۗ`, `s.ۚ۟ۧ۫`, …). JADX renamed them to `C16xxx`/`C18xxx` | C |

**Contents by role.**

| Group | Classes | What it does | Conf. |
|---|---|---|---|
| String-literal obfuscation | `C18709`–`C18715` (7 classes × 4 natives) | Each class has a `(short[], int, int, int) → String` pool decoder, a `(String) → String` decoder, and two `int`-returning helpers. **3,850 call sites in 210 files.** 84 of those files are outside `p438s`: 25 in `com/alightcreative` and the rest across about 40 obfuscated packages, Firebase UI, AndroidX and BS. The decoded text is needed only for citations. The scheme is described in [09 §1](09-effects-xml-format.md) and is not repeated here | C |
| Number and misc obfuscation | `C18716` (`m88076` String, `m88077` long, `m88078` int, `m88079` void) | Hides numeric constants and some strings. Used in 42 non-mod files (XOR-hidden constants in [99](99-roadblocks.md), docs 07–08, 12–13) | C |
| Junk-code predicates | `C18709.m88050()` and siblings | Opaque `if (helper() >= 0) System.out.println(decode(...))` blocks inserted into class initializers. 34 files, 12 of them outside `p438s`. They have no functional effect (**I**) | C (presence) |
| Effect asset hook | `C18708` | `m88045(AssetManager, path)` replaces `AssetManager.open` at **26 call sites** in 26 files: `VisualEffectKt`, `LiveShapeKt`, the shader loader `p484z/C18091n`, the capability CSV `p358j/C15139Xo`, `HI0/C1272Q`, and library sites in Media3, ExoPlayer 2, Room, WebKit, Fresco, Fyber, Meta and GMS Ads. It is pass-through for anything other than `effects/*.xml`. For those files it checks a 4-byte magic and, if it matches, passes the whole blob to native `m88047(byte[])` and caches the result in a process-wide map. Plaintext effects stream through unchanged (`p438s/C18708.java:23-59`, native at `:62`). Internals of `m88047` are **U** and out of scope | C |
| Manifest components | `ActivityC16756` = `s.ۖۘ` (5 natives); providers `C16755` = `s.ۖۗ`, `C16775` = `s.ۗۛ`, `C16777` = `s.ۗ۟`, `C16767` = `s.ۖۨ` (6 natives each) | See §3.4. Every method, including `onCreate`, is native | C (shape) / U (bodies) |
| "Ultra" render hooks | `C16826` (fragment-shader preamble), `C16854` (440 lines, readable) | The preamble adds the `acUltra*` uniforms and a `texture2DCv` wrapper ([09 §7](09-effects-xml-format.md)). `C16854.m81206/m81208/m81209` are called from app code: `p484z/C18072Y5.java:361` (uniform binding), `p484z/AbstractC18069V.java:270` (preamble), `WzY/C3473P.java:609,1141,1353,1712` (layer drawing). These are **mod features injected into the stock renderer** | C (code) / I (purpose: draw an effect's source outside or clipped to the layer quad) |
| Mod UI (likely) | `C16889` (112 natives), `C16843` (91), `C16819` (78), `C16799` (69), `C16763` (26), `RunnableC16913` (27), `RunnableC16915` (22), and click listeners `ViewOnClickListenerC168xx` | 12 files build `Dialog`s or `LinearLayout`s. `C16889` has no callers outside itself (entry presumably through native code). Probably the mod's own dialogs (about, update, Telegram) | I |
| Relocated code (not mod-authored) | e.g. `p438s/Wre` (2,504-line Compose component used by `Vil/AbstractC3364mz` and `p036E/AbstractC0738w6`), `C16766` (EditActivity back-press callback), `C16823`/`C16825`/`C16851` (scene, keyable and visual-effect helpers), an MP3 decode port (`s.lame.mpg.*`, 12 files), a QR decoder (`s.qr.*`, 5 files), `s.UmvMp4` (5 files) | The mod's obfuscator **moved** some stock app and library classes into `s` while renaming them. JADX cannot resolve the original `s.lame`/`s.qr` imports to separate files. Whether the MP3/QR/MP4 code is stock (relocated) or mod-added is **U**. `com/googleac/zxing` (2 exception classes) is a similarly relocated ZXing remnant | I |

So `p438s` is **not** pure mod code. A conservative split is about 50 mod-runtime files (helpers, hook, components, Ultra render, dialogs) and about 300 relocated stock classes. A rebuild treats both halves the same way: the relocated half is re-specified from its callers in the owning docs.

### 3.4 Injected activity and providers

| Component (manifest line) | Authority | initOrder | Runs | Conf. |
|---|---|---:|---|---|
| provider `s.ۖۗ` `C16755` (:67) | `com.alightcreative.motion.crashprovider` | 2147483647 | First of all providers, before `Application.onCreate` | C |
| activity `s.ۖۘ` `ActivityC16756` (:68) | — (not exported, translucent, `excludeFromRecents`, empty task affinity) | — | On demand. Its helpers take `Context`/`String`, so probably a toast or redirect screen | C / I |
| provider `s.ۗۛ` `C16775` (:69) | `…motion.permissionprovider` | 2147483646 | Second | C |
| provider `s.ۗ۟` `C16777` (:70) | `…motion.prefsprovider` | 100 | With FirebaseInitProvider (manifest order) | C |
| provider `s.ۖۨ` `C16767` (:71) | `…motion.guestprovider` | 99 | Before FirebaseUI's provider | C |

Using a ContentProvider as an early-init hook (providers start before `Application.onCreate`) is a common mod technique. From the authority names alone (**I**), the roles are probably crash or exception handling, a permission or integrity shim, seeding preferences (for example premium flags), and a guest or logged-in shim. Bodies are **U**; full table in [02 §3](02-manifest-and-components.md).

### 3.5 Encrypted mod effect content (counts only)

| Item | Count | Source |
|---|---:|---|
| `assets/effects/*.xml` total | 811 | C |
| Plaintext (stock schema reference) | 301 | C |
| Encrypted, magic `DC C5 A1 01` | 510 (3.66 MB). No other asset in the APK has this magic | C (scan of all assets) |
| Encrypted files that keep stock names (`cube`, `s3d-*`, …) | 16, including 9 premium-list ids | [09 §15](09-effects-xml-format.md) |
| Mod thumbnails `effects/thumb/<Category>/<stem>.webp` | 496 webp + 2 jpg in 12 folders: Procedural 130, Distort and Warp 83, Stylize 67, Color 61, 3D 58, Blur and Sharpen 27, Drawing 16, Move and Transform 16, Light and Glow 13, Matte and Mask 12, Transition 9, Other 4 | C |
| Stock thumbnail layout | Slug pairs at the `thumb/` root (368 files) | [09 §12](09-effects-xml-format.md) |
| Extra textures only encrypted effects can use (**I**) | 22 png + `LUT/` under `effects/textures/` | [09 §1](09-effects-xml-format.md) |

The effect-integrity digest (`"AMVESIG"` + all XML, [09 §2](09-effects-xml-format.md)) is computed over **decrypted** text, so it cannot match the stock expected digest without further mod changes (**I**).

### 3.6 Renamed resources

| Type | Renamed (`APKTOOL_RENAMED_0x…`) | Share of all ids |
|---|---:|---|
| string | 2,366 | |
| drawable | 1,659 | |
| color | 1,328 | |
| layout | 442 | |
| **Total** | **5,795** of 13,704 `<public>` ids | 42 % |

`R.java` field names for exactly these 5,795 ids were replaced with a very long junk prefix that carries an abusive anti-redistribution message, followed by an index and the id (`jadx/sources/com/alightcreative/motion/R.java`, for example line 9646). Resource ids, contents and view `@id/` names are intact, so the audit maps by id ([13 §3.1](13-property-panels-and-tools.md)). `unknown/res/drawable*` has 4 vector drawables apktool could not place (`about_bi`, `bi_alightmotion_dark`, `ic_bi_bg_none`, `ic_launcher_foreground`). These are branding assets, and whether they are stock or mod is **U**.

### 3.7 Stripped and neutralised components

| Component | State in this APK | Conf. |
|---|---|---|
| AdMob `AdActivity`, `MobileAdsInitProvider` | Code present, manifest entry missing | C (absence) / I (stripped) |
| AppLovin `AppLovinFullscreenActivity`, `AppLovinInitProvider`, MAX debugger activities | Same | C / I |
| Vungle `VungleActivity`, Meta `AudienceNetworkActivity` | Same | C / I |
| Fyber activities | **Still declared** (5) | C |
| PairIP `LicenseActivity`, `com.pairip.licensecheck.*` | Absent | C / I |
| PairIP VM entry `VMRunner.invoke` | Returns `null`, and no bytecode assets are present | C / I |

Source: [02 §2.3](02-manifest-and-components.md).

### 3.8 Stock vs mod: evidence-based difference table

| # | Aspect | Stock Alight Motion 6.6.6 (expected) | This APK | Evidence | Conf. |
|---|---|---|---|---|---|
| 1 | Label | "Alight Motion" | "Ultra Motion" | `strings.xml` `0x7f140069` | C |
| 2 | Signing cert | Google Play app-signing cert (embedded in the mod hook as the spoof target) | Self-signed "ULTRA MOTION, PH" | `original/META-INF/CERT.RSA`; [03 §1.1](03-startup-and-di.md) | C |
| 3 | Application root | `Application` → Hilt base → `AlightMotionApplication` → PairIP | Mod `ApplicationC15285` inserted at the root | §3.2 | C |
| 4 | Signature queries | Return the real cert | Return the original cert, spoofed | §3.2 | C |
| 5 | Manifest providers | Firebase, FirebaseUI, FileProvider, Facebook, androidx-startup, ad init providers | +4 `s.*` providers, −AdMob/AppLovin init providers | §3.4, §3.7 | C / I |
| 6 | Manifest activities | Includes ad activities and PairIP `LicenseActivity` | +`s.ۖۘ`, −ad activities (except Fyber), −LicenseActivity | §3.7 | I |
| 7 | Effects | Plaintext stock effects (≈301) | +510 encrypted mod effects and a categorised thumbnail tree | §3.5 | C (counts) / I (stock count) |
| 8 | Asset loading | Direct `AssetManager.open` | 26 call sites routed through the `s.C18708` hook | §3.3 | C |
| 9 | Shader preamble and rendering | `ac*` uniforms only | +`acUltra*` uniforms, `texture2DCv`, injected calls in `p484z`/`WzY` | §3.3 | C |
| 10 | String and number literals | Plain (apart from PairIP `restoreString`) | ≈3,850 decoder calls in 210 files; hidden numeric constants | §3.3 | C |
| 11 | Resource names | Normal (R8-shrunk) names | 5,795 renamed, with junk R-field names | §3.6 | C |
| 12 | Class names | R8-obfuscated (`AbstractC…`, `p123X/…`) | Plus an `s` package with unprintable names, and stock classes relocated into it | §3.3 | C / I |
| 13 | PairIP VM path | Active | `VMRunner.invoke` returns `null`; no bytecode files | §2.1 | C / I |
| 14 | `native` stubs in app code | Present if PairIP virtualised them | 4,581 bound by `libpairipcore.so`. The share that is stock is **U** | §2.2 | U |
| 15 | Ads | AdMob, AppLovin, Vungle, Meta and Fyber active | Only Fyber launchable | §3.7 | I |
| 16 | Branding links | alightcreative.com, Instagram and similar | ultramotionofficial.com, Telegram | §3.1 | I |

A stock 6.6.6 APK would be needed to move rows 6, 7, 14 and 15 to **C**.

---

## 4. First-party vs third-party inventory

Counts are JADX `.java` files (36,392 total). Details are in [01 §3–5](01-overview.md).

| Bucket | Files | Notes | Origin |
|---|---:|---|---|
| `com/alightcreative/**` | 941 | App code, 2,015 stubs, 28 real JNI | **Original (Alight)** |
| Obfuscated top-level packages (934 dirs) | 6,895 | A mix of original app code (see [00](00-glossary.md)), BS SDK internals, and relocated libraries (for example kotlinx.coroutines in `GJW/`, libsamplerate tables in `Mgn/`) | Mixed |
| `p438s` (`s.*`) | 349 | About 50 mod-runtime classes and about 300 relocated stock classes | **Mod** (+ relocated) |
| `p369k` | 8 | `ApplicationC15285` (mod), plus 7 BS AdOrable files | Mod + BS |
| `com/pairip` | 4 | Protection shim | **Protection** |
| `com/bendingspoons` | 163 | BS monorepo SDKs (Oracle, Pico, Crisper, Injet…) | First-party vendor (owner) |
| `com/google` (+ `com/firebase`, `com/android`) | 12,160 + 110 + 96 | GMS, Firebase, Material, ExoPlayer 2, Play Billing | Third-party |
| Ads (`com/applovin`, `com/fyber`, `com/vungle`, `com/facebook`, `com/iab`, `com/digitalturbine`) | 790 + 1,545 + 285 + 404 + 70 + 2 | Ad SDKs and the Facebook SDK | Third-party |
| `com/safedk` | 158 | AppLovin ad-quality bytecode instrumentation | Third-party (build-time injected) |
| `com/caoccao` | 441 | Javet (V8) | Third-party |
| `androidx` + `android` | 10,063 + 56 | Jetpack | Third-party |
| `kotlin`, `kotlinx`, `okhttp3`, `okio`, `io`, `org`, `coil`, `bolts`, other `com/*` | ≈2,200 | Runtime and libraries | Third-party |
| `com/googleac/zxing` | 2 | Relocated ZXing exceptions | Third-party (relocated) |

Native libs ([01 §6](01-overview.md), [17](17-native-nanovg.md), [18](18-native-other-libs.md)): first-party `libalight-nanovg.so` and `libalight-giflib.so`; protection `libpairipcore.so`; everything else is third-party (Javet/V8, Fresco, Crashlytics, AndroidX, DataStore, AppLovin). **No mod-specific `.so` exists.**

---

## 5. Roadblock index by cause

Every row of the consolidated [99-roadblocks.md](99-roadblocks.md) master table, grouped by its first-listed cause. IDs (R1…R83) and statuses are those in 99; the Doc § column points to the owning section. Rows marked **Resolved** were recovered after the first pass (from smali, plaintext shaders and samples, XOR-decoded constants or Ghidra) and need no workaround beyond the documented behaviour.

### 5.1 PairIP / native-bound stubs

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R1 | PairIP stub bodies (umbrella): `EditActivity` (619), `persist/C7987j` Persist accessors (326), `MainActivity` (326), `SceneKt` (99), `TimelineLayoutManager` (93), `SceneExporterKt` (16), preview/import Compose screens | PairIP | Unrecoverable-static | [24 §2.3](24-protection-and-mod.md), [05 §2.1](05-scene-model.md), [08 §4.3](08-storage-packages-backup.md) |
| R4 | `TimeKt` (21 time and frame conversion functions) | PairIP | Partial | [06 §2.1](06-keyframes-easing-animators.md) |
| R8 | `com.pairip.application.Application.attachBaseContext` / `getPackageName` | PairIP | Unrecoverable-static | [03 §1](03-startup-and-di.md), [24 §2.1](24-protection-and-mod.md) |
| R9 | Mod providers `s.ۖۗ`/`s.ۗۛ`/`s.ۗ۟`/`s.ۖۨ` and mod activity `s.ۖۘ` | PairIP (native-bound mod code; no mod `.so`) | Unrecoverable-static | [02 §3](02-manifest-and-components.md), [24 §3.4](24-protection-and-mod.md) |
| R10 | `td9/C17189vd` MonorepoInitializer | PairIP (`n()`) | Unrecoverable-static | [03 §6.1](03-startup-and-di.md) |
| R11 | `C7838ci` MainViewModel and MainActivity intent helpers | PairIP | Unrecoverable-static | [03 §6.2](03-startup-and-di.md), [04 §3.1](04-onboarding-home-projects.md) |
| R13 | Effect browser category membership | PairIP (predicates in `p482yc/AbstractC17893DT`) | Partial | [09 §3.3](09-effects-xml-format.md) |
| R14 | Effect signature check | PairIP (comparison probably in MainActivity) | Partial | [09 §2](09-effects-xml-format.md) |
| R18 | `SceneKt.hasUniqueIds` / `uniquifyIds` / `externalMediaSequence` / `copyUpdatingElement` | PairIP (part of R1) | Unrecoverable-static | [05 §2.1](05-scene-model.md), [07 §1](07-project-xml-format.md) |
| R30 | Free-path knot editing gestures (add, delete, convert knots, drag handles) | PairIP (probably in `EditActivity` or `f0P`/`p482yc` controllers) | Unrecoverable-static | [14 Open questions](14-element-types-deep-dive.md) |
| R34 | `TimelineLayoutManager` layout, draw, scroll and pinch (93 stubs) | PairIP (part of R1) | Unrecoverable-static | [12 §2–§4](12-timeline-and-playback.md) |
| R35 | `EditActivity` timeline and player glue | PairIP (part of R1) | Unrecoverable-static | [12 §4](12-timeline-and-playback.md), [11 §2.5](11-editor-architecture.md) |
| R38 | `ElementEditFragment` (97), `EffectsFragment` (110), `ProjectSettingsFragment` (108) | PairIP | Unrecoverable-static | [13 §1.1, §3.1](13-property-panels-and-tools.md) |
| R39 | Effect browser, template-import and preset-preview hosts | PairIP | Unrecoverable-static | [13 §5.2, §6.1](13-property-panels-and-tools.md) |
| R44 | `EditActivity` wiring (onCreate, click handlers, action dispatch, popup menus, clipboard) | PairIP (part of R1) | Unrecoverable-static | [11 §2.5, §8](11-editor-architecture.md) |
| R45 | `MainActivity` tab factories, project open/rename/duplicate/delete, intent dispatch | PairIP (part of R1) | Unrecoverable-static | [04 §3, §5, §7](04-onboarding-home-projects.md) |
| R46 | CreateProject size maths, premium limits, default names | PairIP (65 natives) plus mod encryption | Partial | [04 §7.2–§7.3](04-onboarding-home-projects.md) |
| R47 | Paste-style application (`p098Je/C1581Ml`) | PairIP | Partial | [11 §5.3](11-editor-architecture.md) |
| R52 | VolumeShaper `p108Kp/C1936C` | PairIP | Partial | [19 §6.2](19-media-decode-and-audio.md) |
| R53 | `AudioListFragment` / `AudioBucketFragment` `activities/audiobrowser/C7662j` (38 stubs; same class logged by waves 12–13 and 18–19) | PairIP | Unrecoverable-static | [19 §6.9](19-media-decode-and-audio.md), [13 §5.4](13-property-panels-and-tools.md) |
| R56 | Attribution of 4,581 `native` stubs (stock PairIP vs mod) | PairIP | Unrecoverable-static | [24 §2.2–§2.3](24-protection-and-mod.md) |
| R57 | 20 `VMRunner.invoke` sites in library code | PairIP | **Resolved-other** | [24 §2.1](24-protection-and-mod.md) |
| R58 | Mod dialogs in `p438s` | PairIP (native-bound mod code; no callers) | Unrecoverable-static | [24 §3.3](24-protection-and-mod.md) |
| R61 | RewardedAdUnlockUseCase `p154Q/C2653eO` | PairIP (8 stubs) | Partial | [22 §8.3](22-account-iap-monetization.md) |
| R62 | CrisperManager trigger/init (`xAo/I28`) | PairIP | Partial | [22 §5.1](22-account-iap-monetization.md) |
| R66 | Readers of Remote Config `large_bg_watermark` / `extra_feed_content` | PairIP or mod encryption | Unrecoverable-static | [23 §6.3](23-backend-network-analytics.md) |
| R68 | `SceneExporterKt` defaults (16 stubs: sample rate, channels, audio bitrate, `idrInterval`, odd-size rounding, `opaque`) | PairIP (part of R1) | Needs-runtime-check | [20 §3.4](20-export-pipeline.md) |
| R69 | `p119Lv/AbstractC2089n.fuX` (MP4 coroutine) | PairIP | Partial | [20 §5.3](20-export-pipeline.md) |
| R70 | `SceneKt.checkCanExport` | PairIP | Partial | [20 §3.3](20-export-pipeline.md), [05 §2.1](05-scene-model.md) |
| R71 | ExportListFragment and EditActivity export dispatch | PairIP | Partial | [20 §2.1](20-export-pipeline.md) |
| R80 | AlightButton style values (`Dj7/fuX`) | PairIP | Unrecoverable-static | [10 §8.5](10-other-assets.md) |

### 5.2 Mod: encryption, obfuscation, renaming, rewrite

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R2 | 510 of 811 effect XMLs are encrypted (magic `DC C5 A1 01`), including their thumbnails under `thumb/<Category>/` and any scripts inside them | Mod encryption | Unrecoverable-static | [09 Open questions](09-effects-xml-format.md), [24 §3.5](24-protection-and-mod.md), [15 Open questions](15-scripting-v8.md) |
| R6 | `BlendingMode.EXCLUDE` id, `StrokeEnd.FilledSquare` id, `<media>` `infoUpdated` attribute | Mod encryption | Needs-runtime-check | [05 §6.4](05-scene-model.md), [07 §2.7](07-project-xml-format.md) |
| R17 | Resource names renamed (`APKTOOL_RENAMED_*`), including layout and menu resources | Mod encryption (resource renaming) | **Resolved-other** | [24 §3.6](24-protection-and-mod.md), [13 §3.1](13-property-panels-and-tools.md), [12 §2.1](12-timeline-and-playback.md) |
| R19 | Effect attribute literals in `VisualEffectKt`; `infoUpdated`/`src` writer constants | Mod encryption | Partial | [07 §4.6](07-project-xml-format.md) |
| R21 | Encrypted pref defaults and editor Intent keys (`newProjectAspect`, `drawingTool`, `thumbBounds`, `p113LM/Wre` extras, …) | Mod encryption | Needs-runtime-check | [08 §4.3](08-storage-packages-backup.md) |
| R26 | XOR-hidden constants (autosave debounce 400 ms, scene bounds 16..4096, fphs 1200..192000, preview matte and lasso colours) | Mod encryption (integer obfuscation) | Needs-runtime-check | [08 §2.1](08-storage-packages-backup.md), [04 §7.3](04-onboarding-home-projects.md), [16 Open questions](16-rendering-pipeline.md) |
| R37 | `AudioThumbnailView` constants | Mod encryption (integer XOR) | **Resolved-other** | [19 §6.8](19-media-decode-and-audio.md) |
| R48 | `C18716.m88076` strings | Mod encryption (native-bound string helper) | Unrecoverable-static | [24 §3.3](24-protection-and-mod.md) |
| R51 | Encrypted strings in media probe `p449tu/AbstractC17290r` | Mod encryption | Needs-runtime-check | [19 §2.1](19-media-decode-and-audio.md) |
| R63 | UI benefit checks discarded at 15 sites | Mod rewrite | **Resolved-other** | [22 §12](22-account-iap-monetization.md) |
| R65 | Shared-project download callable name, alternative bucket | Mod encryption | Unrecoverable-static | [23 §4.1](23-backend-network-analytics.md) |
| R79 | Compose palette values (`p246aD/AbstractC3848w6`) | Mod encryption plus PairIP getters | Needs-runtime-check | [10 §8.2](10-other-assets.md) |
| R81 | Tutorial locale fallback key | Mod encryption | Partial | [04 §6.3](04-onboarding-home-projects.md), [23 §3.1](23-backend-network-analytics.md) |

### 5.3 JADX decompilation failure

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R5 | `TimeMappingKt.interpolatedKeyframes` | JADX failure (`JadxOverflowException`) | **Resolved-smali** | [06 §8.3](06-keyframes-easing-animators.md) |
| R7 | `KeyableKt.smoothedVector2DAtTime` | JADX failure (garbled branches) | **Resolved-smali** | [06 §3.5](06-keyframes-easing-animators.md) |
| R20 | `SceneUpgraderKt` step to ffver 106 | JADX failure (decompiled code discards the `copyUpdatingElement` result) | Partial | [07 §5.2](07-project-xml-format.md) |
| R23 | `p113LM/Dsr.m7052nr` MissingMediaResolver | JADX failure (region overflow) | **Resolved-smali** | [08 §5.5](08-storage-packages-backup.md) |
| R24 | `backup/.../fuX.m52104J2` interrupted-upload registry (`CloudUploadInterruptions`) | JADX failure (region overflow) | **Resolved-smali** | [08 §8.2](08-storage-packages-backup.md) |
| R25 | `p113LM/psW` unique-name generator | JADX failure (region overflow) | **Resolved-smali** | [08 §5.2](08-storage-packages-backup.md) |
| R27 | `SceneElementRenderingKt.renderGeneralElementSelectionAndEditMode` | JADX failure (type inference) | **Resolved-smali** | [14 §11](14-element-types-deep-dive.md), [16 §7](16-rendering-pipeline.md) |
| R28 | `TextElementTypeImpl.render` branches | JADX failure (block duplication) | **Resolved-smali** | [14 §2.2, §2.4](14-element-types-deep-dive.md) |
| R31 | `ScriptExecutorKt.runScriptsInternal` control flow | JADX failure | **Resolved-smali** | [15 §4.2](15-scripting-v8.md) |
| R40 | Backing-store trigger loop in `renderWithGpu` (`SceneRenderingKt.java:376-418`) | JADX failure (garbled control flow) | **Resolved-smali** | [16 §4.2](16-rendering-pipeline.md) |
| R59 | `s.lame` / `s.qr` / `s.UmvMp4` | JADX failure (relocated; imports unresolved) | Partial | [24 §3.3](24-protection-and-mod.md) |
| R60 | `C7428n` licence pipeline (`uG` / `UF` / `EN`; originally logged as `m49855uG` computeActiveLicenses) | JADX failure (region overflow) | **Resolved-smali** | [22 §3.4](22-account-iap-monetization.md) |
| R72 | `aUP/CN3` inner lambdas and audio feeder | JADX failure ("Method not decompiled") | **Resolved-smali** | [20 §5.3–§5.4](20-export-pipeline.md) |
| R73 | `ChooserResultReceiver.onReceive` callback | JADX failure (missing invoke) | **Resolved-smali** | [21 §2.2](21-share-and-links.md) |
| R74 | `redeemTokens` optional request field | JADX failure (emptied `if` body) | **Resolved-smali** | [22 §10](22-account-iap-monetization.md) |
| R75 | `Asx/C0055w6.n()` SetupAppUseCase runner | JADX failure | **Resolved-smali** | [03 §6.1](03-startup-and-di.md) |
| R83 | Paywall unlock parser `p336f/AbstractC13812Ew$j.invokeSuspend` | JADX failure (region overflow) | Partial | [22 §13](22-account-iap-monetization.md), [22 §8.3](22-account-iap-monetization.md) |

### 5.4 Stripped native libraries

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R3 | All native libraries are stripped (umbrella; specific libraries in R34, R43, R44, R51) | Stripped native | Partial | [17](17-native-nanovg.md), [18](18-native-other-libs.md) |
| R33 | Javet/V8 build flags | Stripped native (part of R3) | Partial | [15 §10](15-scripting-v8.md), [18 §1.2](18-native-other-libs.md) |
| R42 | NanoVG tessellator internals | Stripped native (part of R3) | Partial | [17 §4](17-native-nanovg.md) |
| R50 | giflib encoder internals; GIF palette, transparency and disposal | Stripped native (part of R3) | **Resolved-other** | [18 §2.4–§2.5](18-native-other-libs.md), [20 §5.5](20-export-pipeline.md) |

### 5.5 Not shipped in the APK

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R12 | Ad manifest components missing | Not shipped (probably stripped by the mod) | Unrecoverable-static | [02 §2.3](02-manifest-and-components.md), [24 §3.7](24-protection-and-mod.md) |
| R16 | Raw videos and sample media (22 tutorial/onboarding videos, `samplemedia/`) | Not shipped | Unrecoverable-static | [10 §6](10-other-assets.md) |

### 5.6 Other: no readable caller, server data, dead code, by design, not traced (not protection-related)

| ID | Area | Cause detail | Status | Doc § |
|---|---|---|---|---|
| R15 | `srcType="user"` texture | No readable caller (`C18072Y5` throws NotImplemented) | Partial | [09 §4.2](09-effects-xml-format.md) |
| R22 | `am-internal:///SHA1.ext` URIs in bundled presets | No readable caller (no handler or bundled target) | Unrecoverable-static | [08 §5.4](08-storage-packages-backup.md), [07 §3.3](07-project-xml-format.md) |
| R29 | MASK/EXCLUDE on opaque targets | Other (program shaders not inspected at first) | **Resolved-other** | [14 §10.2](14-element-types-deep-dive.md), [16 §5](16-rendering-pipeline.md) |
| R32 | JS failure behaviour | Other (by design: no try/catch on the JS thread) | **Resolved-smali** | [15 §7.4](15-scripting-v8.md) |
| R36 | Audio clock anchoring | Other (not fully traced) | Partial | [12 §7.3](12-timeline-and-playback.md), [19 §6.7](19-media-decode-and-audio.md) |
| R41 | Legacy video texture cache `p484z/C18102tI` and legacy texture/PTS caches | Other (dead code) | **Resolved-smali** | [19 §3.6](19-media-decode-and-audio.md), [16 §8.4](16-rendering-pipeline.md) |
| R43 | 23 exported JNI functions with no Java declarations | Other (older wrapper or R8 removal) | Unrecoverable-static | [17 §2.3](17-native-nanovg.md) |
| R49 | Prefs and theme with no readers: `grayTheme` / `AppThemeSubtle`, `watermark`, `testEEA`, `iapPrompt*`, `useTestAds` | No readable caller | Unrecoverable-static | [04 §8.1.2](04-onboarding-home-projects.md), [10 §8.1](10-other-assets.md) |
| R54 | Audio `loop` in the Fellini path | Other (not visible in Java) | Partial | [19 §6.2](19-media-decode-and-audio.md) |
| R55 | Speed-changed audio is silent | Other (by design, `p108Kp/I28:197-204`) | **Resolved-other** | [19 §6.2](19-media-decode-and-audio.md) |
| R64 | SKU catalogue and benefits per SKU | Server data | Unrecoverable-static | [22 §2.4](22-account-iap-monetization.md) |
| R67 | 10 `QmE` event classes without `toString` | Other (R8) | Partial | [23 §7.2](23-backend-network-analytics.md) |
| R76 | Template media-replace trigger (`AbstractC8337aC.qie` via accessor `aC.O`) | No readable caller (only PairIP preview code) | Partial | [07 §5.3](07-project-xml-format.md) |
| R77 | Trackball / orientation canvas gesture | No readable caller | Needs-runtime-check | [14 §8.5](14-element-types-deep-dive.md) |
| R78 | `EXPORT_LOCK` user | No readable caller (PairIP only) | Unrecoverable-static | [16 §3.4](16-rendering-pipeline.md) |
| R82 | Remote UI settings consumers (landingTab, export menu items) | No readable caller | Partial | [22 §11](22-account-iap-monetization.md) |

Of the 83 rows, 31 (≈ 37 %) are PairIP or native-bound stubs and 13 (≈ 16 %) are mod obfuscation or rewrite; the remaining 39 are tooling, stripped symbols, absent content, missing callers or server data. By status: 16 Resolved-smali, 7 Resolved-other, 25 Partial, 28 Unrecoverable-static, 7 Needs-runtime-check (full cause × status matrix in [99](99-roadblocks.md#summary-by-cause--status)). Every JADX-failure row except R20, R59 and R83 has been re-read from smali. None of the PairIP or mod roadblocks block a rebuild, because every one has a data-model or caller-based workaround.

---

## 6. Rebuild notes: what to ignore entirely

| Ignore | Why | Replace with |
|---|---|---|
| `com/pairip/*`, `libpairipcore.so`, `StartupLauncher` string and method restoration | Protection only; no product behaviour | Normal R8 obfuscation; Play Integrity API server-side if needed |
| `p369k/ApplicationC15285` | Mod signature spoof | Nothing |
| All of `p438s` mod runtime: string and number helpers, junk predicates, `C18708` hook, 4 providers, `s.ۖۘ`, mod dialogs | Mod only | Plain literals; `AssetManager.open` |
| 510 encrypted effects, `thumb/<Category>/` tree, textures used only by them | Third-party content of unknown licence; unreadable | The 301 plaintext effects as the schema reference ([09](09-effects-xml-format.md)); your own effect library |
| `acUltra*` uniforms and `texture2DCv` source-outside-quad modes | Mod feature | Optional. If wanted, specify an "extend beyond layer bounds" effect option from scratch |
| `APKTOOL_RENAMED_*` names and junk R fields | Mod renaming | Fresh resource names |
| `VMRunner` sites in libraries | Inert | Upstream libraries |
| SafeDK instrumentation | Ad-quality SDK | Nothing, or the current SDK if ads are kept |
| Effect integrity digest + delayed crash | Fragile anti-tamper | A signed effect manifest verified at load ([09 Rebuild notes](09-effects-xml-format.md)) |

**Keep and re-specify** the behaviour behind stubbed methods. It is product logic (editor wiring, Persist keys, scene helpers, export settings) and is reconstructed in the owning docs from readable surroundings. Also keep the relocated stock classes in `p438s` (for example the `Wre` Compose component, scene and keyable helpers), using the spec in the docs that use them.

Suggested approach: a clean Kotlin codebase with no runtime protection, ordinary R8, and Play Integrity verification on the backend for premium entitlements ([22](22-account-iap-monetization.md)).

---

## Open questions

- Are the 4,581 `native` stubs produced by stock Google PairIP, or by a Java-to-native step run when the mod was built and folded into `libpairipcore.so`? (U; needs a stock 6.6.6 APK for comparison)
- Is the shipped `libpairipcore.so` stock? Its 63.9 MB size and the absence of `VMRunner` bytecode assets suggest it has been modified. (U)
- Which `p438s` classes are mod-authored and which are relocated stock code, especially the MP3 (`s.lame`), QR (`s.qr`) and `s.UmvMp4` code? (I/U)
- What do the 4 mod providers, the mod activity and the dialog classes (`C16889` …) actually do? (U)
- How many plaintext effects and thumbnails does stock 6.6.6 ship? Were any stock effects replaced by encrypted versions beyond the 16 that keep stock names? (U)
- Is the "Ultra" string (`0x7f140083`) mod branding or the stock premium tier name? (`is_premium_ultra_user` exists in stock BS code, [03](03-startup-and-di.md).) (U)
- Why does the `restoreString` count here (1,429 assignment lines) differ from the 1,511 in 01/03? The counting method probably differs (multi-line or non-`SzFN…` holders). (I)
