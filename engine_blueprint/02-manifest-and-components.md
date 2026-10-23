# 02. Manifest and components

## Scope & sources

This document covers everything declared in `apktool/AndroidManifest.xml` (419 lines):

- application attributes, permissions, `<queries>` and `<uses-feature>`;
- all 72 activities, split into app, mod and SDK groups;
- the 9 providers, 12 services and 14 receivers;
- deep links and file intent filters;
- `<meta-data>` flags, the FileProvider paths and the network security config.

For each app component it also names the Java entry point that handles it. Paths are relative to `analysis/ultra-motion-6.6.6/`. Manifest line numbers come from `grep -n` on `apktool/AndroidManifest.xml`.

Other sources: `apktool/res/xml/{file_paths,image_share_filepaths,network_security_config,ad_services_config,splits0}.xml`, `apktool/res/values/strings.xml`, `jadx/sources/IvA/AbstractC1497qz.java` (Hilt injection targets), `jadx/sources/com/alightcreative/importer/xml/p287ui/*`, `jadx/sources/CHm/AbstractC0306j.java` (runtime permission sets).

## 1. Manifest header and `<application>`

| Attribute | Value | Line | Notes | Conf. |
|---|---|---|---|---|
| `package` | `com.alightcreative.motion` | `apktool/AndroidManifest.xml:2` | | C |
| `compileSdkVersion` | 36 ("16") | `apktool/AndroidManifest.xml:2` | min 24 / target 36 come from `apktool.yml` | C |
| `installLocation` | `auto` | `apktool/AndroidManifest.xml:2` | | C |
| `<uses-feature glEsVersion>` | `0x20000` (GLES 2.0), required | `apktool/AndroidManifest.xml:16` | The renderer needs at least GLES 2 | C |
| `android:name` | `com.pairip.application.Application` | `apktool/AndroidManifest.xml:66` | PairIP wrapper. Its chain is `AlightMotionApplication` → `IvA.Xo` → mod `p369k.ApplicationC15285` (see [03](03-startup-and-di.md)) | C |
| `appComponentFactory` | `androidx.core.app.CoreComponentFactory` | `apktool/AndroidManifest.xml:66` | | C |
| `allowBackup` | `true` (no `dataExtractionRules` or `fullBackupContent`) | `apktool/AndroidManifest.xml:66` | ADB/cloud backup of app data is allowed by default | C |
| `largeHeap` | `true` | `apktool/AndroidManifest.xml:66` | Needed for video editing | C |
| `hardwareAccelerated` | `true` | `apktool/AndroidManifest.xml:66` | | C |
| `extractNativeLibs` | `false` | `apktool/AndroidManifest.xml:66` | `.so` files are mmapped from the APK. `lfy/AbstractC15901j` falls back to `nativeLibraryDir` | C |
| `usesCleartextTraffic` | `false`; the `networkSecurityConfig` allows cleartext only for `fonts.gstatic.com` (with subdomains) | `apktool/AndroidManifest.xml:66`; `res/xml/network_security_config.xml` | Google Fonts download | C |
| `theme` | `@style/AppTheme.NoActionBar` | `apktool/AndroidManifest.xml:66` | | C |
| `enableOnBackInvokedCallback` | `false` | `apktool/AndroidManifest.xml:66` | Uses the legacy back handling | C |
| `supportsRtl` | `true` | `apktool/AndroidManifest.xml:66` | | C |
| `label` | `@string/APKTOOL_RENAMED_0x7f140069` = "Ultra Motion" | `apktool/AndroidManifest.xml:66` | Mod rename | C |

### 1.1 Permissions

| Permission | Line | Used for (evidence) | Conf. |
|---|---|---|---|
| `ACCESS_NETWORK_STATE` | `apktool/AndroidManifest.xml:3` | `XoT/fuX.m13276Ik` isNetworkAvailable (`XoT/fuX.java:44-48`) | C |
| `READ_MEDIA_IMAGES`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, `READ_MEDIA_VISUAL_USER_SELECTED` | `apktool/AndroidManifest.xml:4-7` | Media import. Permission sets are chosen by SDK level (table 1.2) | C |
| `READ_EXTERNAL_STORAGE` (maxSdk 32) | `apktool/AndroidManifest.xml:8` | Media on API ≤ 32 | C |
| `WRITE_EXTERNAL_STORAGE` (maxSdk 28) | `apktool/AndroidManifest.xml:9` | Export to public storage on API < 29 | C |
| `INTERNET` | `apktool/AndroidManifest.xml:10` | Everything online | C |
| `POST_NOTIFICATIONS` | `apktool/AndroidManifest.xml:11` | No call site in readable app code. Probably a merged SDK permission or used by a PairIP-stubbed path | I |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | `apktool/AndroidManifest.xml:12` | No readable call site. May be used by the export path (stubbed) | I |
| `WAKE_LOCK`, `VIBRATE` | `apktool/AndroidManifest.xml:13-14` | WorkManager, Firebase, ads; `VIBRATE` probably for editor haptics | I |
| `com.google.android.gms.permission.AD_ID` | `apktool/AndroidManifest.xml:15` | Ads, analytics | C |
| `com.android.vending.BILLING` | `apktool/AndroidManifest.xml:54` | Play Billing 7.1.1 | C |
| `ACCESS_WIFI_STATE`, `BIND_GET_INSTALL_REFERRER_SERVICE`, `ACCESS_ADSERVICES_{ATTRIBUTION,AD_ID,TOPICS,CUSTOM_AUDIENCE}`, `c2dm.RECEIVE`, `READ_GSERVICES`, `FOREGROUND_SERVICE` | `apktool/AndroidManifest.xml:55-63` | Merged from SDKs: ads, Install Referrer, Privacy Sandbox (`res/xml/ad_services_config.xml` allows all), Firebase, WorkManager | C |
| `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (signature) | `apktool/AndroidManifest.xml:64-65` | AndroidX `ContextCompat.registerReceiver(..., NOT_EXPORTED)` on older APIs | C |

### 1.2 Runtime permission groups (`CHm/AbstractC0306j`)

The app does not request manifest permissions directly. It uses four permission-set objects (`CHm/AbstractC0306j.java:31-182`), and `CHm/AbstractC0307n.m1072n` checks every entry with a predicate.

| Set (`toString`) | API ≥ 34 | API 33 | API ≤ 32 |
|---|---|---|---|
| `ReadVisualMedia` (map perm → required?) | IMAGES=false, VIDEO=false, VISUAL_USER_SELECTED=true | IMAGES=true, VIDEO=true | READ_EXTERNAL_STORAGE=true |
| `ReadAudio` | READ_MEDIA_AUDIO | READ_MEDIA_AUDIO | READ_EXTERNAL_STORAGE |
| `ReadStorage` | IMAGES, AUDIO, VIDEO, VISUAL_USER_SELECTED | IMAGES, AUDIO, VIDEO | READ_EXTERNAL_STORAGE |
| `WriteStorage` | (none) when API ≥ 29 | (none) | WRITE_EXTERNAL_STORAGE when API < 29 |

On API 34, `ReadVisualMedia` passes with only the partial "selected photos" grant (the boolean marks the key permission). The Monorepo initializer reads `ReadStorage` and `WriteStorage` and reports them as `external_storage_authorization_read/write` user properties (`td9/C17189vd.java:180-200`; `XoT/fuX.java:173-199`). Confirmed.

### 1.3 `<queries>` (`apktool/AndroidManifest.xml:17-53`)

The app declares package visibility for:
- generic `VIEW`+`BROWSABLE` on `http` and `https`;
- the package `com.facebook.katana`;
- the Play Billing bind actions (`InAppBillingService.BIND`, `BillingOverrideService.BIND`);
- Custom Tabs;
- calendar `INSERT` (`vnd.android.cursor.dir/event`), `sms` VIEW, `tel:` DIAL (ad SDK MRAID);
- `com.digitalturbine.ignite.cl.IgniteRemoteService`.

Confirmed.

## 2. Activities (72)

| Group | Count |
|---|---:|
| `com.alightcreative.*` (app) | 30 |
| `s.*` (mod) | 1 |
| `com.bendingspoons.*` | 12 |
| `com.firebase.ui.*` (FirebaseUI Auth) | 12 |
| `com.google.*` (Firebase Auth internal, GMS sign-in, GoogleApiActivity, PlayCore) | 5 |
| `com.facebook.*` | 3 |
| `com.fyber.*` | 5 |
| `com.android.billingclient.*` | 2 |
| `androidx.*` (compose tooling, credentials) | 2 |

Total: 72 (Confirmed by `grep -c '<activity '`).

### 2.1 App activities (30)

"Hilt" means the activity has a members-injector in the Dagger component (`IvA/AbstractC1497qz.java`, the `$n` ActivityC inject methods). All are `screenOrientation="portrait"` unless noted.

| # | Activity | Line | Exported / launch / theme | Hilt | Role | Doc |
|---|---|---|---|---|---|---|
| 1 | `app.motion.activities.main.MainActivity` | `apktool/AndroidManifest.xml:86` | **exported**, `singleTop`, `Theme.App.Starting` (SplashScreen), `adjustPan` | yes | Launcher. Home, app setup, deep links, device-capability check | 03, 04 |
| 2 | `app.motion.activities.EditActivity` | `apktool/AndroidManifest.xml:129` | parent=MainActivity, `BarsA10`, `adjustPan`, label "EditActivity" | yes | Main editor (619 PairIP stubs) | 11 |
| 3 | `importer.xml.ui.ImportActivity` | `apktool/AndroidManifest.xml:165` | **exported**; filters in §5 | yes | Import of `.amproj`, zip and xml | 08 |
| 4 | `app.motion.activities.DeviceMismatchNoticeActivity` | `apktool/AndroidManifest.xml:72` | not exported | yes | Shown when native libs fail to load (`UnsatisfiedLinkError` in `MainActivity` onCreate, `MainActivity.java:903-908`) | 03 |
| 5 | `monetization.stackedintro.StackedOffersPaywallActivity` | `apktool/AndroidManifest.xml:74` | `exported=false`, AppCompat DayNight | no (VM-injected) | Stacked intro offers paywall | 22 |
| 6 | `app.motion.activities.AboutActivity` | `apktool/AndroidManifest.xml:132` | `BarsWhite` | yes | About | 04 |
| 7 | `app.motion.activities.SaveToStorageActivity` | `apktool/AndroidManifest.xml:133` | `Theme.Transparent`, no orientation lock | yes | Save an export to public storage | 20 |
| 8 | `app.motion.activities.ColorPickerActivity` | `apktool/AndroidManifest.xml:134` | `BarsA11` | yes | Full-screen color picker | 13 |
| 9 | `app.motion.activities.main.newfeature.NewFeaturePagerActivity` | `apktool/AndroidManifest.xml:135` | | yes | "What's new" pager | 04 |
| 10 | `app.motion.activities.SettingsActivity` | `apktool/AndroidManifest.xml:162` | `BarsGray` | yes | Settings (`res/xml/preferences.xml`) | 04 |
| 11 | `app.motion.activities.mediabrowser.MediaBrowser` | `apktool/AndroidManifest.xml:163` | `BarsA9` | yes | Media picker | 19 |
| 12 | `app.motion.activities.audiobrowser.AudioBrowserActivity` | `apktool/AndroidManifest.xml:164` | `BarsA9` | no | Audio picker | 19 |
| 13 | `app.motion.activities.MyAccountActivity` | `apktool/AndroidManifest.xml:204` | `BarsGray` | yes | Account | 22 |
| 14 | `app.motion.tutorial.TutorialActivity` | `apktool/AndroidManifest.xml:205` | | yes | Tutorials (also opens share links, `TutorialActivity.java:458-477`) | 04 |
| 15 | `app.motion.activities.ManageAccountActivity` | `apktool/AndroidManifest.xml:206` | `BarsWhite` | no | Account management | 22 |
| 16 | `app.motion.activities.AgreeDeleteAccountActivity` | `apktool/AndroidManifest.xml:207` | `BarsGray` | yes | Account deletion consent | 22 |
| 17 | `export.preview.ExportPreviewActivity` | `apktool/AndroidManifest.xml:208` | `BarsExport` | yes | Post-export preview (Media3), share, QR | 20, 21 |
| 18 | `app.motion.activities.DevSettingsActivity` | `apktool/AndroidManifest.xml:209` | `BarsGray` | yes | Developer settings (`res/xml/dev_preferences.xml`) | 04 |
| 19 | `app.motion.activities.effectbrowser.EffectBrowserActivity` | `apktool/AndroidManifest.xml:210` | `BarsS9`, `adjustNothing` | no | Effect browser | 13 |
| 20 | `app.motion.activities.FontBrowserActivity` | `apktool/AndroidManifest.xml:211` | `BarsFontBrowser` | yes | Font browser | 10 |
| 21 | `importer.projectpackage.ElementDownloadActivity` | `apktool/AndroidManifest.xml:212` | | yes | Downloads a shared element or project package (`/am/share/u/` URLs) | 08, 21 |
| 22 | `monetization.ui.PaywallActivity` | `apktool/AndroidManifest.xml:213` | `adjustResize` | no (VM) | Paywall | 22 |
| 23 | `app.motion.activities.survey.SurveyActivity` | `apktool/AndroidManifest.xml:214` | `adjustResize` | yes | Survey | 04 |
| 24 | `onboarding.ui.OnboardingActivity` | `apktool/AndroidManifest.xml:215` | `adjustResize` | yes | Onboarding | 04 |
| 25 | `template.importpreview.ui.TemplateImportPreviewActivity` | `apktool/AndroidManifest.xml:216` | `BarsWhite`, `adjustResize` | no (VM) | Template import preview (Compose) | 04 |
| 26 | `maineditor.presetpreview.ui.PresetPreviewActivity` | `apktool/AndroidManifest.xml:217` | `BarsA10` | yes | Preset preview | 13 |
| 27 | `app.motion.activities.creatorprogram.rewardlist.CreatorRewardListActivity` | `apktool/AndroidManifest.xml:218` | | yes | Creator program rewards | 04 |
| 28 | `app.motion.activities.creatorprogram.redeem.RedeemTokensActivity` | `apktool/AndroidManifest.xml:219` | | yes | Redeem tokens | 04 |
| 29 | `app.motion.activities.creatorprogram.qas.ui.QAsActivity` | `apktool/AndroidManifest.xml:220` | | yes | Q&A | 04 |
| 30 | `app.motion.ranking.ui.editprofile.EditProfileActivity` | `apktool/AndroidManifest.xml:221` | `noHistory` | yes | Creator ranking profile | 04 |

Hilt injection also covers `ColorPickerWidget` (a View), `AlightMotionApplication` itself, and about 25 fragments (`p103KC`, `f0P`, `p226Y`, `p482yc`, `UO6`, `p120M` …). Confirmed: list at `IvA/AbstractC1497qz.java`, inject methods.

### 2.2 Mod activity

| Activity | Line | Attributes | Behavior | Conf. |
|---|---|---|---|---|
| `s.ۖۘ` (`p438s/ActivityC16756`) | `apktool/AndroidManifest.xml:68` | not exported, `excludeFromRecents`, empty `taskAffinity`, translucent | All methods are `native`: `onCreate`, plus 4 private helpers taking `Context`/`String` (`p438s/ActivityC16756.java:11-23`). Probably the mod's toast or "about mod" splash screen. Body unknown | I |

### 2.3 SDK activities (41)

| SDK | Activities (line) | Notes |
|---|---|---|
| Bending Spoons | `uicomponent.opensource.OpenSourceLibrariesActivity` (`apktool/AndroidManifest.xml:73`), `forceupdater.internal.ForceUpdateActivity` (`apktool/AndroidManifest.xml:222`), `injet.ui.InjetPresenterActivity` (`apktool/AndroidManifest.xml:223`, singleTop), `injet.ui.InjetClearBackgroundPresenterActivity` (`apktool/AndroidManifest.xml:224`), `adorable.internal.HardcodedAdActivity` (`apktool/AndroidManifest.xml:227`), `oracle.secretmenu.RedeemGiftCodeActivity` (`apktool/AndroidManifest.xml:228`), `oracle.OracleLoginActivity` (`apktool/AndroidManifest.xml:229`), `oracle.impl.authentication.OracleAuthLauncherActivity` (`apktool/AndroidManifest.xml:230`), `oracle.impl.authentication.OracleCallbackActivity` (`apktool/AndroidManifest.xml:231`, **exported**, `myapp://callback`), `concierge.ui.secretmenu.IDsActivity` (`apktool/AndroidManifest.xml:239`), `secretmenu.ui.SecretMenuActivity` (`apktool/AndroidManifest.xml:313`), `secretmenu.ui.items.exit.ExitActivity` (`apktool/AndroidManifest.xml:314`) | `myapp://callback` is a generic scheme that any app could also register. See Open questions |
| FirebaseUI Auth | `KickoffActivity`, `SingleSignInActivity`, `CredentialSaveActivity`, `RecoverPasswordActivity`, `EmailActivity`, `PhoneActivity`, `WelcomeBackIdpPrompt`, `WelcomeBackPasswordPrompt`, `WelcomeBackEmailLinkPrompt`, `EmailLinkCatcherActivity`, `EmailLinkErrorRecoveryActivity`, `AuthMethodPickerActivity` (`apktool/AndroidManifest.xml:243-254`) | All not exported; providers come from `AuthUiInitProvider` |
| Firebase Auth | `GenericIdpActivity` (`apktool/AndroidManifest.xml:291`, exported, `genericidp://firebase.auth/`), `RecaptchaActivity` (`apktool/AndroidManifest.xml:299`, exported, `recaptcha://firebase.auth/`) | `onCreate/onResume` are restored by PairIP `StartupLauncher` (`com/pairip/StartupLauncher.java:97-110`) |
| Google | `auth.api.signin.internal.SignInHubActivity` (`apktool/AndroidManifest.xml:311`), `common.api.GoogleApiActivity` (`apktool/AndroidManifest.xml:322`), `play.core.common.PlayCoreDialogWrapperActivity` (`apktool/AndroidManifest.xml:411`) | |
| Credentials | `androidx.credentials.playservices.HiddenActivity` (`apktool/AndroidManifest.xml:310`) | Credential Manager |
| Facebook | `FacebookActivity` (`apktool/AndroidManifest.xml:141`), `CustomTabActivity` (`apktool/AndroidManifest.xml:142`, **exported**, schemes `fb<facebook-app-id>`, `@string/…0x7f140776` = placeholder "fb_your_app_id", `fbconnect://cct.com.alightcreative.motion`), `CustomTabMainActivity` (`apktool/AndroidManifest.xml:315`) | The placeholder scheme is a leftover from a build template |
| Play Billing | `ProxyBillingActivity` (`apktool/AndroidManifest.xml:317`), `ProxyBillingActivityV2` (`apktool/AndroidManifest.xml:318`) | |
| Fyber (DT Exchange) | `InneractiveInternalBrowserActivity`, `InneractiveFullscreenAdActivity`, `InneractiveRichMediaVideoPlayerActivityCore`, `InternalStoreWebpageActivity`, `FyberReportAdActivity` (`apktool/AndroidManifest.xml:412-416`) | The only ad activities left in the manifest |
| Compose tooling | `androidx.compose.ui.tooling.PreviewActivity` (`apktool/AndroidManifest.xml:325`, **exported**) | A debug artifact shipped in release. It can be launched externally (low risk; it only renders composable previews by FQN) |

**Missing components (Inferred, mod-stripped):** the manifest declares none of these, even though their code is in the APK:
- `com.google.android.gms.ads.AdActivity`;
- `MobileAdsInitProvider`;
- AppLovin `AppLovinFullscreenActivity`, `AppLovinInitProvider` and the MAX debugger activities (whose classes exist in `com/applovin/mediation/MaxDebugger*Activity.java`);
- Vungle `VungleActivity`;
- Meta `AudienceNetworkActivity`;
- PairIP's `com.pairip.licensecheck.LicenseActivity` (no `licensecheck` package in `com/pairip/`).

So ad playback through AdMob/AppLovin/Vungle/Meta, and the Play license check, cannot start.

## 3. Providers (9)

Android creates providers after `Application.attachBaseContext` and before `Application.onCreate`, in **descending `initOrder`** order (ties keep manifest order).

| Order | Provider | Authority | initOrder | Line | Exported / grants | Role | Conf. |
|---|---|---|---:|---|---|---|---|
| 1 | `s.ۖۗ` (`p438s/C16755`) | `com.alightcreative.motion.crashprovider` | 2147483647 | `apktool/AndroidManifest.xml:67` | no | Mod. Every CRUD method and `onCreate` is `native` (`p438s/C16755.java:12-27`). Runs first of all providers. Probably installs a crash handler or the mod runtime | I |
| 2 | `s.ۗۛ` (`p438s/C16775`) | `…motion.permissionprovider` | 2147483646 | `apktool/AndroidManifest.xml:69` | no | Mod, all native. Possibly a permission or signature bypass | I |
| 3 | `s.ۗ۟` (`p438s/C16777`) | `…motion.prefsprovider` | 100 | `apktool/AndroidManifest.xml:70` | no | Mod, all native. Possibly preference seeding (premium flags) | I |
| 4 | `com.google.firebase.provider.FirebaseInitProvider` | `…motion.firebaseinitprovider` | 100 | `apktool/AndroidManifest.xml:324` | no, `directBootAware` | Creates the default FirebaseApp from `google-services` strings (`project_id=alight-creative`, `google_app_id=1:414370328124:android:f1394131c8b84de3`, `res/values/strings.xml`) | C |
| 5 | `s.ۖۨ` (`p438s/C16767`) | `…motion.guestprovider` | 99 | `apktool/AndroidManifest.xml:71` | no | Mod, all native. Possibly a guest-account or "logged-in" shim | I |
| 6 | `com.firebase.ui.auth.data.client.AuthUiInitProvider` | `…motion.authuiinitprovider` | 90 | `apktool/AndroidManifest.xml:255` | no | FirebaseUI context setup | C |
| 7 | `androidx.core.content.FileProvider` | `com.alightcreative.app.motion.fileprovider` | 0 | `apktool/AndroidManifest.xml:136` | no, `grantUriPermissions` | Sharing exports, links and QR codes. Paths in §6 | C |
| 8 | `com.facebook.internal.FacebookInitProvider` | `…motion.FacebookInitProvider` | 0 | `apktool/AndroidManifest.xml:326` | no | Facebook SDK early init | C |
| 9 | `androidx.startup.InitializationProvider` | `…motion.androidx-startup` | 0 | `apktool/AndroidManifest.xml:339` | no | Runs `WorkManagerInitializer`, `EmojiCompatInitializer`, `ProcessLifecycleInitializer`, `ProfileInstallerInitializer` (`apktool/AndroidManifest.xml:340-343`) | C |

Note: the FileProvider authority is `com.alightcreative.app.motion.fileprovider`, which does **not** use the package-name prefix. Every other authority uses `com.alightcreative.motion.*`. A rebuild must keep this string if it wants to stay compatible with existing shared `content://` URIs. That only matters inside a single install, so a rebuild can choose freely.

## 4. Services (12) and receivers (14)

**The app declares no services of its own.** Every service comes from an SDK.

| Kind | Component | Line | Exported | Owner |
|---|---|---|---|---|
| service | `com.google.firebase.components.ComponentDiscoveryService` | `apktool/AndroidManifest.xml:256` | no | Firebase. Registrars (`apktool/AndroidManifest.xml:257-289`): Firestore, App Check + Play Integrity, Auth, Crashlytics + NDK, Functions, Analytics, Perf, Storage, Sessions, IID, Remote Config, Installations, Common, ABT, DataTransport |
| service | `androidx.credentials.playservices.CredentialProviderMetadataHolder` | `apktool/AndroidManifest.xml:307` | no | Credentials |
| service | `com.google.android.gms.auth.api.signin.RevocationBoundService` | `apktool/AndroidManifest.xml:312` | yes (protected by a GMS permission) | GMS sign-in (`onBind` restored by PairIP, `StartupLauncher.java:104`) |
| service | `AppMeasurementService`, `AppMeasurementJobService` | `apktool/AndroidManifest.xml:320-321` | no | Analytics |
| service | `com.google.firebase.sessions.SessionLifecycleService` | `apktool/AndroidManifest.xml:323` | no | Firebase Sessions |
| service | `SystemAlarmService`, `SystemJobService` (exported, `BIND_JOB_SERVICE`), `SystemForegroundService` | `apktool/AndroidManifest.xml:345-347` | | WorkManager |
| service | `androidx.room.MultiInstanceInvalidationService` | `apktool/AndroidManifest.xml:389` | no | Room |
| service | `TransportBackendDiscovery`, `JobInfoSchedulerService` | `apktool/AndroidManifest.xml:405-408` | no | DataTransport |
| receiver | `com.alightcreative.share.ChooserResultReceiver` | `apktool/AndroidManifest.xml:139` | not exported (no filter) | **App.** The target of the `PendingIntent` passed to `Intent.createChooser`. In `onReceive` it scans the extras for the `ComponentName` the user picked, logs package, label and component, and calls the callback held in `AbstractC8322j.f73131n` (a `WeakReference<Function1>`) (`com/alightcreative/share/ChooserResultReceiver.java`) |
| receiver | `AppMeasurementReceiver` | `apktool/AndroidManifest.xml:319` | no | Analytics |
| receiver | `CurrentAccessTokenExpirationBroadcastReceiver`, `AuthenticationTokenManager$CurrentAuthenticationTokenChangedBroadcastReceiver` | `apktool/AndroidManifest.xml:327-332` | no | Facebook |
| receiver | WorkManager: `ForceStopRunnable$BroadcastReceiver`, 4× `ConstraintProxy$*` (disabled), `RescheduleReceiver` (disabled), `ConstraintProxyUpdateReceiver`, `DiagnosticsReceiver` (exported, `DUMP`) | `apktool/AndroidManifest.xml:348-384` | | WorkManager |
| receiver | `androidx.profileinstaller.ProfileInstallReceiver` | `apktool/AndroidManifest.xml:391` | exported, `DUMP` | Baseline profiles |
| receiver | `AlarmManagerSchedulerBroadcastReceiver` | `apktool/AndroidManifest.xml:409` | no | DataTransport |

## 5. Intent filters, deep links and file handling

### 5.1 `MainActivity` (`apktool/AndroidManifest.xml:87-127`)

| # | Filter | Scheme / host / path | autoVerify | Purpose | Conf. |
|---|---|---|---|---|---|
| F1 | `MAIN` + `LAUNCHER` | — | — | Launcher | C (`apktool/AndroidManifest.xml:87-90`) |
| F2 | `VIEW` `DEFAULT` `BROWSABLE` | `http(s)://alight.to` | yes | Short links (marketing and shares) | C (`apktool/AndroidManifest.xml:91-97`) |
| F3 | same | `http(s)://alightcreative.page.link` | yes | Firebase Dynamic Links (legacy) | C (`apktool/AndroidManifest.xml:98-104`) |
| F4 | same | `http(s)://@string/importing_firebase_dynamic_link` = `alight.page.link` | yes | Firebase Dynamic Links for imports | C (`apktool/AndroidManifest.xml:105-111`) |
| F5 | same | `http(s)://@string/…0x7f1408d1` = `alightcreative.com`, `pathPrefix=/am/share/u/` | yes | Shared project and element URLs `…/am/share/u/<firebaseUid>/p/<templateId>` (`com/alightcreative/app/motion/templates/Template.java:351`) | C (`apktool/AndroidManifest.xml:112-118`) |
| F6 | `VIEW` | `https://alight-creative.firebaseapp.com/__/auth/links` and `https://alight-creative-staging.firebaseapp.com/__/auth/links` | yes | Firebase email-link sign-in | C (`apktool/AndroidManifest.xml:119-127`) |

**Routing (partly Inferred).** MainActivity's intent processing runs inside PairIP-stubbed helpers (`MainActivity.Hq$026`, `ZZU$027`, …, `MainActivity.java:880-881`), so the dispatch code cannot be read. The readable classifier used everywhere else treats a URI as a share link when `host.endsWith(".link")` or `path.startsWith("/am/share/u/")`. This appears in `p120M/C2184qf.java:1539`, `p120M/xTb.java:275` and `TutorialActivity.java:458`. Such URIs go to `p056Fg/afx.m3328eF(activity, uri, …)` (`p056Fg/afx.java:2371`):
1. It logs an analytics event with the parsed link info.
2. If the user is premium (`iapManager.ck()`) or the caller forces it, it imports the link directly.
3. Otherwise it first runs a `FirebaseAuth` sign-in callback (probably anonymous sign-in) and then imports.

`ElementDownloadActivity` rewrites any URL that contains `/am/share/u/` to `http://alightcreative.com/am/share/u/<rest before ';'>` (`com/alightcreative/importer/projectpackage/ElementDownloadActivity.java:163-166`). Email-link sign-in (F6) is handed to FirebaseUI `EmailLinkCatcherActivity`. Full detail is in [21](21-share-and-links.md).

### 5.2 `ImportActivity` (`apktool/AndroidManifest.xml:166-202`)

| # | Actions | Data | Purpose |
|---|---|---|---|
| I1 | `VIEW` + `DEFAULT` + `BROWSABLE` | scheme `alightmotion` (any host or path) | Custom-scheme import links (`apktool/AndroidManifest.xml:166-171`) |
| I2 | `SEND` | mime `application/zip`, `application/xml`, `text/xml` | Share a project zip or XML into the app (`apktool/AndroidManifest.xml:172-178`) |
| I3 | `SEND`, `VIEW` | `file://*/…\.amproj` (pathPattern `.*\\.amproj`) | Open `.amproj` from file managers (`apktool/AndroidManifest.xml:179-184`) |
| I4 | `SEND`, `VIEW` | `content://*/…\.amproj` | Same, for `content:` URIs (`apktool/AndroidManifest.xml:185-190`) |
| I5 | `SEND`, `VIEW` | `file://`, `mimeType="*/*"`, `.amproj` | Matches when a MIME type is supplied (`apktool/AndroidManifest.xml:191-196`) |
| I6 | `SEND`, `VIEW` | `content://`, `mimeType="*/*"`, `.amproj` | Same (`apktool/AndroidManifest.xml:197-202`) |

**Handler (Confirmed).** `ImportActivity.onCreate` is a PairIP-restored body and is readable (`com/alightcreative/importer/xml/p287ui/ImportActivity.java:78-95`):
1. It sets up edge-to-edge and a Compose screen.
2. It takes `uri = intent.data ?: intent.getParcelableExtra(EXTRA_STREAM)`.
3. It calls `ImportViewModel.ck(uri, intent.type)` (`C8250w6.java:223-245`). The ViewModel then does the following:
   - It logs an import-started event.
   - If `uri == null`, it logs a failure and emits the error "No data received." (fatal=true).
   - If the type is `application/xml` or `text/xml`, it launches the XML import coroutine (`C8250w6$n`).
   - If the type is `application/zip`, it launches the zip import coroutine (`C8250w6$w6`). Smali confirms both branches (`apktool/smali*/com/alightcreative/importer/xml/ui/w6.smali`, method `ck`).
   - Any other type, **including `null`**, logs a failure and emits the error "Unsupported file type" (fatal=true).

**Edge case (Inferred).** An `alightmotion://` VIEW intent normally has no MIME type, and `.amproj` VIEW intents often arrive as `application/octet-stream`. With this logic both fail with "Unsupported file type", unless the sender sets a zip or xml type. `.amproj` is a zip package ([08](08-storage-packages-backup.md)). A rebuild should sniff content (zip magic `PK\3\4` versus `<?xml`) instead of trusting the MIME type.

### 5.3 SDK deep links

| Component | Data |
|---|---|
| `OracleCallbackActivity` | `myapp://callback` (Oracle OAuth return) (`apktool/AndroidManifest.xml:236`) |
| `GenericIdpActivity` | `genericidp://firebase.auth/` (`apktool/AndroidManifest.xml:296`) |
| `RecaptchaActivity` | `recaptcha://firebase.auth/` (`apktool/AndroidManifest.xml:304`) |
| `CustomTabActivity` | `fb<facebook-app-id>://`, `fb_your_app_id://`, `fbconnect://cct.com.alightcreative.motion` (`apktool/AndroidManifest.xml:153,159`) |

## 6. FileProvider paths

`@xml/file_paths` (referenced at `apktool/AndroidManifest.xml:137`):

| name | root | path | Used by |
|---|---|---|---|
| `share` | `cache-path` | `share/` | Share helper (`com/alightcreative/share/AbstractC8322j.java:133,200,513-524`); the Cleanup initializer prunes it (`p160Qk/AbstractC2767r.m9947r`) |
| `export` | `cache-path` | `export/` | Export outputs and `meta.json`; pruned by `p160Qk/AbstractC2767r.m9942gh` (see [03](03-startup-and-di.md) §6.2) |
| `debug` | `cache-path` | `debug/` | Debug dumps (DevSettings) |

`res/xml/image_share_filepaths.xml` (`files-path image_provider/`) exists but is not referenced in the manifest. It is probably left over from an SDK image provider. (I)

## 7. `<meta-data>`

| Key | Value | Line | Effect |
|---|---|---|---|
| `firebase_crashlytics_collection_enabled` | false | `apktool/AndroidManifest.xml:75` | Crashlytics is off until enabled at runtime (consent) |
| `firebase_performance_collection_enabled` | false | `apktool/AndroidManifest.xml:76` | Perf is off |
| `firebase_analytics_collection_enabled` | false | `apktool/AndroidManifest.xml:80` | Analytics is off by default |
| `google_analytics_default_allow_{analytics_storage,ad_storage,ad_personalization_signals,ad_user_data}` | false | `apktool/AndroidManifest.xml:81-84` | Consent Mode v2 defaults to deny |
| `com.facebook.sdk.AutoLogAppEventsEnabled` / `AdvertiserIDCollectionEnabled` | false | `apktool/AndroidManifest.xml:77-78` | Facebook auto-logging is off |
| `com.facebook.sdk.ApplicationId` | `@string/…0x7f140774` = `1736402916450835` | `apktool/AndroidManifest.xml:242` | |
| `com.facebook.sdk.ClientToken` | `@string/…0x7f140775` (redacted) | `apktool/AndroidManifest.xml:140` | |
| `com.google.android.gms.ads.APPLICATION_ID` | `ca-app-pub-<admob-app-id>…` | `apktool/AndroidManifest.xml:85` | AdMob app ID |
| `com.google.android.gms.ads.DELAY_APP_MEASUREMENT_INIT` | true | `apktool/AndroidManifest.xml:79` | |
| `com.google.android.gms.ads.flag.OPTIMIZE_INITIALIZATION` / `OPTIMIZE_AD_LOADING` | true | `apktool/AndroidManifest.xml:225-226` | |
| `com.google.android.gms.ads.AD_MANAGER_APP` | true | `apktool/AndroidManifest.xml:240` | |
| `com.google.android.play.billingclient.version` | 7.1.1 | `apktool/AndroidManifest.xml:316` | |
| `com.facebook.soloader.enabled` | false | `apktool/AndroidManifest.xml:410` | Fresco uses `System.loadLibrary` (`y5Y/C17808w6.java:9`) |
| `com.android.dynamic.apk.fused.modules` | base | `apktool/AndroidManifest.xml:417` | |
| `android.support.PARENT_ACTIVITY` (on EditActivity) | `.activities.main.MainActivity` | `apktool/AndroidManifest.xml:130` | Up navigation |
| `uses-library` `androidx.window.extensions`, `androidx.window.sidecar`, `android.ext.adservices` | required=false | `apktool/AndroidManifest.xml:337-338`, `apktool/AndroidManifest.xml:390` | |

## Rebuild notes

- **Minimum component set:**
  - a launcher Activity, plus an editor and an import entry (either one exported activity with deep-link routing or separate activities);
  - a FileProvider with `cache/share`, `cache/export` and `cache/debug`;
  - a chooser-result receiver if you want "shared to X" analytics (optional).
- **Deep links to keep for compatibility:** App Links on `alight.to` and `alightcreative.com/am/share/u/…` (the `*.page.link` Dynamic Links service is shut down; treat them as legacy), plus the email-link auth path if you use Firebase email-link sign-in.
- **File import:** register for `.amproj` (`application/zip`), `.xml` and `text/xml`. Decide by **content sniffing**, not by the incoming MIME type (see §5.2).
- **Permissions:** use `READ_MEDIA_VISUAL_USER_SELECTED` (partial photo access) on 34+; prefer the system Photo Picker so you need no storage permission at all; drop `WRITE_EXTERNAL_STORAGE` and use MediaStore on 29+.
- **Leave out of a release build:** the exported Compose `PreviewActivity`, the placeholder Facebook scheme, and the generic `myapp://callback`.
- **Startup work:** avoid ContentProvider-based init where you can (only Firebase needs it). Run startup work through an explicit initializer list ([03](03-startup-and-di.md)).

## Open questions

- What the four mod providers (`s.ۖۗ`, `s.ۗۛ`, `s.ۗ۟`, `s.ۖۨ`) and the mod activity `s.ۖۘ` do. They are all `native`, and their bodies are in VM code or code registered at runtime. (Unknown, see [24](24-protection-and-mod.md))
- Whether the stock 6.6.6 manifest has the AdMob/AppLovin/Vungle/Meta activities and the PairIP license activity. This would confirm they were stripped. (Unknown)
- The exact MainActivity intent dispatch (VIEW data → which screen), because the helpers are PairIP stubs. (Inferred above)
- Whether `alightmotion://` links are handled anywhere besides `ImportActivity`. Grep finds no readable consumer of the scheme. (Unknown)
