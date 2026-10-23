# 23. Backend, network and analytics

## Scope and sources

This doc covers everything that leaves the device: the HTTP stacks (OkHttp, Retrofit, Volley, Firebase SDKs), every host and endpoint, every Firebase callable with its request and response fields, Firestore documents, Storage paths, Remote Config keys, App Check, Crashlytics, Performance, and the analytics pipeline (`QmE` event catalog, composite EventLogger, sinks). It also covers the server-driven content features: home feed (`getFeedContent`), creator ranking, tutorials, element recommendations, templates gallery, force update and legal (privacy policy and terms of service) acceptance.

It is written for understanding and for designing the rebuild's own backend. It names credentials only to say that they exist. It contains no key values and no instructions for getting around server checks.

Related docs (linked, not repeated):
- [03](03-startup-and-di.md): initializer order, Hilt graph, the EventLogger delegate list, App Check and Crashlytics initializers.
- [08](08-storage-packages-backup.md): `.amproj` packages, the share and cloud upload flows, `meta.json`, the Storage layout `share|cloud/u/<uid>/p/<id>/`, and the `validateProjectPackageXML` import check.
- [22](22-account-iap-monetization.md): entitlements, licenses, SKUs, paywalls, `mnt.js`, ads and the meaning of the IAP and creator-program callables. The Oracle `settings` entity (`AlightSettingsEntity`) is also documented there.
- [21](21-share-and-links.md): deep links and share links (planned). `resolveDynamicLink` is listed here only as a contract.

Paths are relative to `analysis/ultra-motion-6.6.6/`. Java is under `jadx/sources/`.

---

## 1. Architecture overview

```mermaid
flowchart LR
  subgraph App["App code (com.alightcreative, obfuscated app packages)"]
    UI[Screens / ViewModels]
    EL["EventLogger (QmE.InterfaceC2792iF)<br/>composite ao/C7088j"]
    FFN["Firebase callables<br/>(FirebaseFunctions.getHttpsCallable)"]
    VOL["Volley queue (p176Sa/AbstractC3019n)"]
  end
  subgraph BS["Bending Spoons monorepo SDKs (one OkHttpClient, zIC module)"]
    ORA[Oracle]
    PICO[Pico]
    PX[PicoX]
    SPI[SpiderSense]
    INJ[Injet]
    LEG[Legal]
    MON[Monopoly]
    FU[ForceUpdater]
  end
  subgraph G["Google / Firebase"]
    FS[(Firestore)]
    ST[(Storage)]
    FN[(Cloud Functions)]
    RC[(Remote Config)]
    AC[(App Check)]
    CR[(Crashlytics)]
    FA[(Analytics)]
    AU[(Auth)]
  end
  UI --> FFN --> FN
  UI --> FS
  UI --> ST
  UI --> VOL --> AL["alightcreative.com/appdata/*<br/>alight-motion.bendingspoons.com"]
  UI --> EL
  EL --> PICO & SPI & CR
  EL --> TH["Theirs → Firebase Analytics"] --> FA
  ORA --> OH["alightmotionandroid.oracle.bendingspoonsapps.com"]
  PICO --> PH["api.pico.bendingspoonsapps.com"]
  PX --> PXH["api.picox.bendingspoons.com"]
  SPI --> SH["spidersense.bendingspoons.com"]
  INJ --> MM["builds.mosaic-matrix.bendingspoons.com"]
  LEG --> ORA
  MON --> ORA
  FU --> ORA
```

There are four separate network stacks. **Confirmed**

| Stack | Used by | Notes |
|---|---|---|
| Firebase SDKs (gRPC/HTTPS inside the SDK) | Auth, Firestore, Storage, Functions, Remote Config, App Check, Crashlytics, Analytics, Performance, Installations | Default `FirebaseApp` (project `alight-creative`) plus an optional `"alt"` app for staging (§6.6) |
| OkHttp 4 plus Retrofit 2 plus Moshi | Bending Spoons SDKs (Oracle, Pico, PicoX, SpiderSense, Injet, Legal, Monopoly) | A single plain `new OkHttpClient()` is provided by `MonorepoHiltModule.m85823X` (`zIC/AbstractC18140qz.java:1193-1195`); each SDK calls `newBuilder()` and adds its own interceptors |
| Volley (`com.android.volley`) | Alight's own static JSON: tutorials, element recommendations, templates gallery | Singleton `RequestQueue` from `Volley.newRequestQueue(appContext)` (`p176Sa/AbstractC3019n.java:16`) |
| Ad SDKs' own stacks | AppLovin MAX (shaded OkHttp `com.applovin.shadow.okhttp3`), AdMob, mediation adapters, SafeDK | Out of scope here; see [22](22-account-iap-monetization.md) |

---

## 2. Bending Spoons SDK backends

### 2.1 Hosts

| Host / URL | Component | Evidence | Conf. |
|---|---|---|---|
| `https://alightmotionandroid.oracle.bendingspoonsapps.com/` | Oracle (setup, settings, users, purchases, legal) | `zIC/AbstractC18140qz.java:109` (Oracle config `C`, env `PRODUCTION`, `bspId = "com.alightcreative.motion.android"` at `:112`) | Confirmed |
| `https://api.pico.bendingspoonsapps.com` (prod), `https://api.staging.pico.bendingspoonsapps.com` (staging) | Pico event upload | `PMG/AbstractC2591w6.java:17,38` | Confirmed |
| `https://api.picox.bendingspoons.com/v1/events` | PicoX (profiling and user-properties events) | `nKt/InterfaceC16062n.java:88` | Confirmed |
| `https://spidersense.bendingspoons.com` | SpiderSense (technical and debug events) | `GjB/AbstractC1216n.java:16` | Confirmed |
| `https://builds.mosaic-matrix.bendingspoons.com/AlightMotionAndroid/versioning.json` | Injet web-bundle versioning file | `zIC/AbstractC18140qz.java:402` | Confirmed |
| `https://alight-motion.bendingspoons.com` | Public templates API (Alight team service on BS infra) | `v5Z/C17507j.java:770` | Confirmed |

**Correction to the plan wording:** the mosaic-matrix URL is not the force-update source. It is the `versioning.json` for **Injet** (the in-app web bundle). Its model is `VersioningFile{freezeVersions: List<Freeze>, latestVersion: LatestVersion}` with `getWebAppUrlAndSignature(nativeBuildNumber)` (`p000/VersioningFile.java`, module `injet_release`). The URL can be overridden by the Oracle setting `injet_versioning_file_url` (`nYs/C16091j.m78503Ik`, read at `zIC/AbstractC18140qz.java:400-402`). The bundled fallback is the asset `injet/dist.zip` (`:382`). Force update comes from Oracle settings (§2.5). **Confirmed**

### 2.2 Retrofit interfaces

Only three Retrofit endpoints exist in the whole app (a search for `@GET/@POST/...` annotations outside third-party ad and Google code finds only these). **Confirmed**

| Interface | Method | Path | Params | Body / response | Evidence |
|---|---|---|---|---|---|
| SpiderSenseApi (`Igx/InterfaceC1475j`) | POST | `/v2/public/apps/{bspId}/events` | path `bspId`, query `should_sample: Boolean` | body `NetworkPacket{events: List<DebugEventForBackend>, sentAt: Double, userId: String}` → `Response<Unit>` | `Igx/InterfaceC1475j.java:54-56` |
| SpiderSenseApi | GET | `/v1/public/setup/{bspId}` | path `bspId`, query `user_id`, `app_version` | → `SpiderSenseServerSettings{rules: List<SamplingRuleEntity>, sendNextBatchInterval: Float}` | `:58-60` |
| PicoApi (`nLb/InterfaceC16067n`) | POST | `/v4/events` | | body `PicoNetworkPacket{delta: Int, events: List<PicoNetworkEvent>, lastEventTimestamp: Double}` → `PicoNetworkInterface.SuccessResponse` | `nLb/InterfaceC16067n.java:178-180` |

`DebugEventForBackend` fields: `id, createdAt: Double, severity, categories: List<String>, description, errorCode, info: Map<String,Any>` (`com/bendingspoons/spidersense/domain/network/entities/DebugEventForBackend.java`). `SamplingRuleEntity` is a small rule tree of named boolean entries (`.../sampling/SamplingRuleEntity.java`). **Confirmed**

SpiderSense Retrofit is built with Moshi plus a BS number adapter, the KotlinJsonAdapterFactory and `asLenient()` (`Igx/InterfaceC1475j.java:42`). **Confirmed**

### 2.3 OkHttp interceptors

Pico client build order (`nLb/InterfaceC16067n.java:149-170`). **Confirmed**

| # | Interceptor | Behavior | Evidence |
|---|---|---|---|
| 1 | Gzip request compressor `rN0/C16699j` | If the request has a body and no `Content-Encoding`, gzip the body and set `Content-Encoding: gzip` | `rN0/C16699j.java:59-62` |
| 2 | Backend-config interceptor (`La/AbstractC2064w6`) wrapping **Sesame signer** `HPn/C1301Ml` | Adds `Sesame-Timestamp` (ms), `Sesame-Request-Id` (UUID), `Sesame-Signature` and `Sesame-Protocol: Sha512`. The signature is HMAC-SHA512 over `"<url>:<lowercased encoding of the body bytes>:<timestamp>:<requestId>"` (formatted with `Locale.ROOT`; body encoder `HPn/I28.m4589rl` → `AbstractC17728j.m84607n`, Inferred hex/hash) with an app-embedded key. **The key exists in the binary; its value is not recorded here.** | `HPn/C1301Ml.java:46-83` |
| 3 | Pico header interceptor | `Pico-Version: 2.8.3`, `Pico-Client-ID` (from the IDs config; on failure a CRITICAL SpiderSense event `header/clientId/error` is sent), `Pico-Tester: <bool>`, `Bsp-Id` | `nLb/InterfaceC16067n.java:110-126` |
| 4 | `HttpLoggingInterceptor(Level.BODY)` | Full body logging (no-op in release unless a logger is installed) | `:85-89` |
| — | Optional `CertificatePinner` | Applied if the backend config supplies one | `:162-165` |

**Oracle request headers** (built in `p422qE/SPz`, the `OracleServiceHeaderProvider`, `:379-511`). **Confirmed**

| Header | Value source |
|---|---|
| `Platform`, `OS-Version`, `Device-Type`, `Device-Manufacturer`, `Device-Model` | Device info |
| `Build-Number`, `Build-Version` | App build (1028425) and version name |
| `Bsp-Id` | `com.alightcreative.motion.android` |
| `First-Install-Timestamp`, `Is-Old-User` | Install info |
| `Language`, `Country`, `Environment` | Locale; `Environment` = Production or Development |
| `Backup-Persistent-Id`, `Non-Backup-Persistent-Id` | Concierge IDs (backed-up and device-local) |
| `Android-Id`, `App-Set-Id`, `Aaid`/`Adid` | Optional device identifiers |
| `Last-Settings-Hash` | Hash of the cached settings, for conditional refresh |
| `Spooner-Secret` | Internal/QA secret (present in code; value not recorded) |
| `settings-response-version: v2`, `Is-App-Running-In-Background`, `is-signup-session`, `custom-attributes` | Request context |
| `Authorization: Bearer <identityToken>` | Oracle identity token from `User.authentication.identityToken` (`:511`) |

### 2.4 Oracle endpoints

All Oracle calls go through `p427qu.Dsr` (OracleService) with a `KPz/C1796j(path, OracleHttpRequestMethod, …, body)` request object. **Confirmed**

| Method | Path | Body / purpose | Evidence |
|---|---|---|---|
| GET | `v2/users/setup` | Main setup call → `OracleResponse` (or `ErrorResponse`) | `p422qE/AbstractC16472Ew.java:89` |
| POST | `v2/users/legal` | `LegalRequest{privacyPolicy:{version}, termsOfService:{version}}` (accept legal versions) | `com/bendingspoons/legal/network/AbstractC9313j.java:77` |
| POST | `v2/purchases/verify/google` | Monopoly purchase verification. Request `{purchases: List<{orderId, packageName, productId, purchaseTime, purchaseToken}>}` → `{transactions: Map<String, TransactionResponse{errorCode?, productId…}>}` | `com/bendingspoons/monopoly/contracts/OraclePurchaseVerifier.java:490` |
| POST | `v2/users/gift_code/redeem` | `GiftCodeRedemptionRequest(code)` | `Yd3/AbstractC3698n.java:61` |
| DELETE | `v2/secret/users` | Secret menu: delete the Oracle user | `Yd3/AbstractC3697j.java:59` |
| GET | `v2/secret/experiments`, `v2/secret/all-experiments` | Secret menu: read experiment segments | `p468wV/AbstractC17621w6.java:97,102` |
| PUT | `v2/secret/experiments` | Secret menu: force segments (`Map<String,Int>`) | `p468wV/AbstractC17620n.java:64` |
| PUT / DELETE | `v2/secret/exclude-from-segmentation` | Secret menu | `p468wV/AbstractC17619j.java:60`, `AbstractC17618Ml.java:59` |
| DELETE | `v2/secret/terms_of_service`, `v2/secret/privacy_notice` | Secret menu: reset legal acceptance | `p187U2/AbstractC3194n.java:78`, `AbstractC3193j.java:78` |

The `v2/secret/*` endpoints are only reachable from the BS SecretMenu (debug tooling). A rebuild does not need them. **Inferred**

**`OracleResponse`** (`com/bendingspoons/oracle/models/OracleResponse.java`). **Confirmed**

| Field | Type | Notes |
|---|---|---|
| `me` | `User` | `id`, `activeSubscriptions[]{id, planId, productId, features[], expiry…}`, `activeSubscriptionsIds`, `activeBundleSubscriptions`, `nonConsumablesIds`, `availableConsumableCredits: Map<String,Int>`, `privacyNotice{lastAcknowledgedVersion}`, `termsOfService{lastAcceptedVersion, requiredConsents}`, `authentication{authUrl, identityToken{token, expirationDate}, refreshToken}` |
| `settings` | `Settings` | `minRequiredBuildNumber`, `minSuggestedBuildNumber`, `experiments: Map<String,Int>`, `isBaselineUser`, `isSpoonerDevice`, review-prompt tuning (`softReviewTriggersFactor`, `firstSoftReviewTriggersFactorDivider`, `hardReviewTriggersFactor`, `maxReviewRequestsPerVersion`, `minTimeBetweenReviewRequests`, `minTimeAfterAcceptedReviewRequest`), legal (`privacyUrl`, `privacyVersion`, `tosUrl`, `tosVersion`, `tosEffectiveDate`, `tosUpdateMessage`, `privacyRequestEmail`, `privacyRequestEmailCC`, `privacyRequestUrlTemplate`), payload encryption (`encryptionAlgorithm`, `encryptionKeyId`, `encryptionPublicKey`) |
| `products` | `Products` | `subscriptions[]`, `nonConsumables[]` (`{id, planId, status, features: Set, secondaryApps[]{bspId, planId}}`), `consumables[]` (`{id, status, consumableCredits}`) |
| `legalNotifications` | `{toNotifyPrivacyPolicy, toNotifyTermsOfService}` | Drives the legal-update popup |
| `settingsHash`, `defaultSettingsUrl`, `overridesUrl` | String | App-specific settings are downloaded separately from these URLs and merged (`p422qE`: modes `defaults_url_only`, `defaults_and_overrides_url`; metrics `defaults_download_duration`, `fetch_settings_outcome`) |
| `rawBody` | String | Cached verbatim |

`ErrorResponse{error, errorCode, httpCode, message}`. The app-specific settings entity is `com.alightcreative.monorepo.settings.AlightSettingsEntity`; its 50-odd keys (ads, creator program, Injet, watermark, onboarding…) are documented in [22](22-account-iap-monetization.md). **Confirmed**

### 2.5 Force update

`ForceUpdater (Dm5/InterfaceC0618n)` is built from the OracleResponseStore only (`zIC/AbstractC18140qz.java:1375-1377`). Its provider lambda reads the cached `OracleResponse.settings.minRequiredBuildNumber` (`Dm5/InterfaceC0618n.java:74-78`). When the installed build is lower, the SDK starts `com.bendingspoons.forceupdater.internal.ForceUpdateActivity` (a blocking screen that sends the user to the store). `minSuggestedBuildNumber` is available for a soft prompt. **Confirmed** (comparison and UI are Inferred; the activity body is SDK code)

### 2.6 Other SDK wiring

| SDK (facade) | Network role | Evidence |
|---|---|---|
| Concierge (`p030Dk`) | Provides `Backup-Persistent-Id` / `Non-Backup-Persistent-Id` and custom IDs; no endpoint of its own | `zIC:1253-1258` |
| InstallManager (`Fyf`) | Install-referrer info for Oracle and Pico | `zIC:1218-1221` |
| Pico (`CZF.I28`) | Event pipeline to `/v4/events`; uses Oracle settings for experiments | `zIC:1400-1408` |
| PicoX (`nKt`) | Profiling events and user properties to `api.picox…/v1/events`; batch payload `NetworkPayload{events, delta, lastEventTimestamp}` (`p278cO/NetworkPayload.java`) | `zIC:1427-1430` |
| SpiderSense (`p433rB`) | Technical events, error reports, setup/sampling | `zIC:1368-1372` |
| Legal (`p101K0`) | Privacy and ToS acceptance through Oracle `v2/users/legal`; consent trackers (§6.5) | `zIC:1299-1313` |
| Monopoly (`p230YV`) | Google Play Billing plus Oracle purchase verification; events to Pico | `zIC:1277-1296`; see [22](22-account-iap-monetization.md) |
| Theirs (`cKn`) | Third-party analytics bridge (Firebase Analytics, Adjust-style attribution) | `zIC:1261-1274` |
| Injet (`p372kP`) | Web-bundle UI runtime, app version `1028425` | `zIC:1354-1365` |

**PicoX user properties** sent on every batch (`zIC/AbstractC18140qz.java:855-879`, class `qz`, app UUID constant present at `:839`). **Confirmed**

| Key | Value |
|---|---|
| `firebase_id` | Firebase Auth uid or `""` |
| `firebase_auth_providers` | List of provider ids |
| `external_storage_authorization_read` / `_write` | Permission state strings |
| `is_premium_user` | The IAP manager's benefit set contains every "premium" bit (`EnumC15408K` set `m77111n`) |
| `is_premium_ultra_user` | Contains every "ultra" bit (`m77112rl`) |

**Pico user envelope** (`com/bendingspoons/pico/domain/entities/network/*`): `PicoNetworkEvent{id, app, type, timestamp, requestTimestamp, data, user}`; `user = {ids: Map, additionalInfo: Map, info: PicoNetworkBaseUserInfo{appLanguage, appVersion, bundleVersion, country, language, locale, device{platform, manufacturer, model, androidVersion, osBuildId, osVersionRelease, screenSize}, timezone{name, seconds, daylightSaving}, experiment: Map<String,Int>, installedBeforePico, isBaseline, isFree}}`. **Confirmed**

**Ad revenue to Pico and Firebase** (`zIC/AbstractC18140qz.java:985-1135`): every ad impression logs a Pico event `AdsRevenue` with `action_kind` and `action_info`, and a Firebase Analytics `ad_impression` with `ad_platform`, `ad_source`, `ad_format`, `ad_unit_name`, `value`, `currency` (default `USD`). **Confirmed**

---

## 3. Alight static content and service endpoints

| URL | Client | Purpose | Evidence | Conf. |
|---|---|---|---|---|
| `https://alightcreative.com/appdata/am/tutorial-data/android.json` (staging `https://alight-creative-staging.firebaseapp.com/appdata/am/tutorial-data/android.json`) | Volley `StringRequest` | Tutorials, tips, sample projects | `tutorial/TutorialActivity.java:103-106,435-460` | Confirmed |
| `https://alightcreative.com/appdata/am/elements/recommendations.json` (staging on `alight-creative-staging.firebaseapp.com`) | Volley | Element library recommendations | `activities/main/AbstractC7822Ml.java:184-186` | Confirmed |
| `https://alightcreative.com/elements?embed=true` | WebView | Element download browser (see [08](08-storage-packages-backup.md) §7.3) | `importer/projectpackage/ElementDownloadActivity.java:316-323` | Confirmed |
| `https://alight-motion.bendingspoons.com/v1/templates/public-templates?limit=200&offset=<page*200>` | Volley typed request `p176Sa/C3018j` → `List<Template>` | Templates gallery, paged by 200 and cached per page in memory | `v5Z/C17507j.java:679-700` | Confirmed |
| `POST https://alight-motion.bendingspoons.com/v1/templates/public-templates/<templateId>/increment-downloads-count` | Volley `StringRequest(POST)` | Download counter; blank IDs throw | `v5Z/C17507j.java:530-545` | Confirmed |
| `https://alight-fonts.firebaseapp.com/appdata/fontthumbs/20180905A/webp/<family>.webp` | Fresco | Font preview thumbnail fallback when `assets/fontthumb/<family>.webp` is missing | `activities/C7977zP.java:375-390` | Confirmed |
| Google downloadable fonts (`com.google.android.gms.fonts` provider) | `FontsContract` / `FontRequest` | Font files (cached in `files/dlfonts/`) | `fonts/CN3.java:613-656`; `HI0/afx.java:67` | Confirmed |
| `https://alightcreative.com/am/share/u/<uid>/p/<id>` | Link format | Share and template links (`Template.downloadUri`) | `templates/Template.java:43,351` | Confirmed |
| `https://alightcreative.com/amhelpcenter`, `/amuserguide`, `/amsampleprojects`, YouTube channel | Browser intents | Help links in Tutorials | `TutorialActivity.java:109-118` | Confirmed |
| `https://www.alightcreative.com/ranking_program_tos.pdf`, `ranking_program_pp.pdf`, `creator_program_tos.pdf`, `creator_program_pp.pdf` | Browser intents | Creator ranking and creator program legal PDFs | `activities/main/C7859r.java:166,183`; `k9D/C15297n.java:197,202` | Confirmed |
| `https://play.google.com/store/account/subscriptions?sku=<sku>` | Browser intent | Manage subscription | `activities/VCI.java:205`; `PaywallActivity.java:1646` | Confirmed |

The `stagingFeed` debug preference switches tutorials, recommendations, the element WebView and the feed to staging (§5.1). **Confirmed**

### 3.1 `tutorial-data/android.json` schema

Root: `{tutorials: [], tips: [], sampleProjects: []}` (`TutorialActivity.java:209-225`). **Confirmed**

Parsing is done by hand with `org.json` in `TutorialActivity.HBN` (`TutorialActivity.java:206-238`): each array is walked in order and each element is passed to the entity's `JSONObject` constructor. The localized `title`/`desc` objects are converted to `Map<String,String>` with Gson. A missing required key throws `JSONException` and the whole refresh fails. **Confirmed**

| Array | Entity class | Fields read (JSON key: type) | Getters used by UI | Evidence |
|---|---|---|---|---|
| `tutorials` | `TutorialInfo` | `image: String`, `desc: Map<lang,String>`, `youtube: String`, `pos: Int`, `title: Map<lang,String>` | image, title, desc, youtube (no getter for `pos`) | `com/alightcreative/app/motion/tutorial/entities/TutorialInfo.java:28-56` |
| `tips` | `TipInfo` | `image: String`, `desc: Map`, `pos: Int`, `title: Map` | image, title, desc (no getter for `pos`) | `tutorial/entities/TipInfo.java:19-47` |
| `sampleProjects` | `SampleProjectInfo` | `projectLink: String`, `image: String`, `textColor: String` (parsed with `Color.parseColor`, so `#RRGGBB` or `#AARRGGBB`), `pos: Int`, `title: Map` (no `desc`) | image, title, projectLink, textColor | `tutorial/entities/SampleProjectInfo.java:27-55`; `p103KC/giR.java:46-54` |

Note: an earlier revision of this table put `textColor` on `tips`; it is read only by `SampleProjectInfo` (`SampleProjectInfo.java:31`). **Confirmed**

`pos` is parsed but never exposed, so display order is the JSON array order. **Confirmed** (no getter) / **Inferred** (server pre-sorts by `pos`)

**Localized string selection** (`LocalizedMap.pick (Iy/AbstractC1501w6.m5651t)`, `p092Iy/AbstractC1501w6.java:205-248`): the map's keys are offered to `ConfigurationCompat` locale matching (`getFirstMatch`); if nothing matches, `Locale.ENGLISH` is used. The chosen language tag is lowercased and the map is scanned: an exact key match returns at once; otherwise the first key that is a prefix of the tag wins (for example `pt` for `pt-br`); otherwise the value under a fixed fallback key (the literal is mod-encrypted; **Inferred** `en`); otherwise the first entry. **Confirmed** (algorithm) / **Inferred** (fallback key)

**Binding to UI** (`TutorialActivity.RQ`, `TutorialActivity.java:300-330`; `Gu` = `p071Gu/`): **Confirmed**

| List | Adapter / holder | Row content | Tap action |
|---|---|---|---|
| Tutorials | `TutorialListAdapter (Gu/SPz)` → `TutorialViewHolder (Gu/C1238r)`, binding `SJ0/Z5b` | Fresco image from `image`; title and desc via the locale picker | Play button → `TutorialActivity.Uf(youtube)`: logs `TutorialsYoutubePostOpened(link)` (`j$Iuj`) and opens the link (`TutorialActivity.java:380-383`; `p071Gu/C1238r.java`) |
| Tips | `TipAdapter (KC/C1750g)` → holder `KC/C1704H` | image, title, desc | none |
| Sample projects | `SampleProjectAdapter (KC/C1702FP)` → holder `KC/giR` | image, title tinted with `textColor`; only shown when the list has at least 4 items, and only the first 4 are used, laid out in a 2-column grid sized to the recycler height (`TutorialActivity.java:316,418`) | `TutorialActivity.hRu(projectLink)` (`:454-484`): if the host ends with `.link` or the path starts with `/am/share/u/`, it goes through the common share-link import router `Fg/afx.m3328eF` (`p056Fg/afx.java:2371`; see [08](08-storage-packages-backup.md)); otherwise it shows a toast, GETs the URL with Volley, parses the body as scene XML, forces `SceneType.ELEMENT`, writes it under a new UUID and finishes (`:487-500`) |

**Getting-started guide items** (static, not from JSON): `TutorialCommonGuideItem (Gu/l3D)` holds `title?`, `desc`, `imgName: @RawRes Int?`, `bgColor: Int?`, `bottomDesc?` (`p071Gu/l3D.java`, `toString`). `GuideItemAdapter (Gu/C1232c)` → `GuideItemViewHolder (Gu/UGc)` turns `imgName` into `android.resource://<pkg>/<rawId>` and plays it in a looping `VideoView`; null fields hide their views (`p071Gu/C1232c.java`, `p071Gu/UGc.java`). Two fragments build the lists from string resources and bundled clips: `GettingStartedFragment (KC/nKK)` (`t_add_720`, `t_adjust_720`, `t_animation_720`, `t_export_720`, the first item being text-only on a colored background; `p103KC/nKK.java:65-97`) and `NextStepsFragment (KC/ys8)` (`t_next_easingcurve_720_2`, `t_next_effect_720_2`, `t_next_blending_720`, `t_next_element_720`, `t_next_masking_720`; `p103KC/ys8.java:65-97`). `nKK` is pushed after `GettingStartedButtonTapped` (`j$qYU`, `TutorialActivity.java:199-203`) and `ys8` after `NextStepsButtonTapped` (`j$Mo`, `:249-253`); both use back-stack tag `GettingStarted`. The last `nKK` item (`t_export_720`) also sets `bottomDesc` (`p103KC/nKK.java:84`). **Confirmed**

Dependency injection into `TutorialActivity` goes through `TutorialActivity_MembersInjector (Gu/AbstractC1229QJ)`: `eventLogger`, `iapManager`, `crisperManager`, `getAlightSettingsUseCase`, `injet` (`p071Gu/AbstractC1229QJ.java`). `Gu/InterfaceC1241z.nY(TutorialActivity)` is the Hilt entry-point injector interface. **Confirmed** (fields) / **Inferred** (Hilt roles)

### 3.2 `recommendations.json` schema

A JSON array of `{title, thumbnail, download}` (`p103KC/afx.java:8-10`). Processing (`AbstractC7822Ml.java:100-180`): **Confirmed**
1. Each item gets a key = hex SHA-1 of `download`.
2. `Persist.seenElementDownloads: Map<sha1, firstSeenMillis>` records new keys with the current time. On the very first fetch all keys are stored as `-1` (so nothing shows as new).
3. `ElementLibrary(recommendations, newestRecommendation = max(firstSeen))`. A "new" badge shows when `newestRecommendation > 0 && Persist.elementTabVisitTimestamp < newestRecommendation`.

### 3.3 Templates API model

`Template` (`templates/Template.java:198`, Moshi `@JsonClass`): `firebase_user_id`, `template_id`, `created_at`, `original_template_id`, `video_url`, `thumbnail_url`, `downloads_count: Int`, `tags: List<String>` (wrapped as `Template.Tag`). The download link is the share URL `alightcreative.com/am/share/u/<firebase_user_id>/p/<template_id>`, so a template is a published project package (see [08](08-storage-packages-backup.md)). Local state lives in a DataStore: `seenTemplateIdsKey`, `savedTemplateIdsKey`, `hasEverSwipedReelsVerticallyKey` (`v5Z/C17507j.java:774-776`). **Confirmed**

---

## 4. Firebase Cloud Functions (callables)

All callables use the default `FirebaseFunctions` instance (`com.google.firebase.functions.C12879n.mUb.m67391t()`), region default, through `getHttpsCallable(name)` = `m67382ck(name)` (`com/google/firebase/functions/C12879n.java:330`). The feed can use the `"alt"` app instead (§5.1). Two wrapper styles exist. **Confirmed**
- **Typed** (`p466wQ/C17603QJ` "typedCall", `IAPBackend.C7417j`, `C7416Ml`, `XmlValidationBackend.C8242j`): the request DTO is serialized with the app Moshi (`HI0/AbstractC1262Lu`), converted to `JSONObject`, sent, and the response is parsed back with Moshi. Each call is logged as `WrappedHttpsCallable: <name> OUT/IN` (`gIX/AbstractC14533QJ.java:547-556`).
- **Untyped**: a `Map` is passed and the response `Map` is read key by key.

Every callable follows the convention `result: "success" | "error"`, with `reason` or `errorCode`/`errorMessage` on errors.

### 4.1 Callable catalog

| Callable | Request | Response | Caller | Conf. |
|---|---|---|---|---|
| `getAccountStatusAndLicenses` | `AccountStatusRequest{platform, amVersionCode: Long, amVersionName, amBuildCode: Long, amBuildName, appInstance, appDay: Long, acctTestMode}` | `AccountStatusResponse{result, licenses: List<BackendLicenseInfo>, accountCreatedMillis?, msTime?, warnings?: List<String>}` | `account/IAPBackend.java:86,248,3430` | Confirmed |
| `getIAPSkus` | `SKUInfoRequest{apiVersion: Int, iaptest: Boolean, acctTestMode}` | `SKUInfoResponse{msTime, skus: List<SkuInfo{sku, type, period, benefits[], expires, can_purchase, default_priority, main_option, show: Set}>}` | `IAPBackend.java:791,873,882,3437` | Confirmed |
| `userSessionBegan` | `UserSessionBeginRequest{platform, amVersionCode, amVersionName, amBuildCode, amBuildName, appInstance, appDay, expectedAccountVersion: Long, acctTestMode}` | `UserSessionBeginResponse{result}` | `IAPBackend.java:1119,1262,3448` | Confirmed |
| `verifyPurchase` | `VerifyPurchaseRequest{productId, orderId, skuType, token}` | `VerifyPurchaseResponse{valid, status, expiryTimeMillis, startTimeMillis, autoRenewing?, cancelReason?, testPurchase, accountLinkStatus, source, cached?, msTime?}` | `IAPBackend.java:1312,1414,3457` | Confirmed |
| `fetchGifts` | `{campaign: "ccip_2023", platform: "android"}` | `{result:"success", gifts: Map<giftId, Number>}` or `{result:"error", reason:"campaign-not-found"}` | `td9/C17183o.java:248,268-290` | Confirmed |
| `redeemTokens` | `{campaign, gift: <giftId>, platform:"android", email, phone?, region?}` (`region` = an Amazon marketplace domain, recovered from smali; see [22 §10](22-account-iap-monetization.md))`` | `{result:"success"}` or `{result:"error", reason ∈ {unauthenticated, insufficient-tokens, gift-not-found, campaign-not-found}}` | `activities/creatorprogram/redeem/fuX.java:95-143` | Confirmed |
| `getRanking` | `{campaign: "iar_2023"}` | `{result, reason?, ranking: List<{downloads: Int, tiktok?, instagram?, youtube?}>}`; entries without any social handle are dropped | `Jfs/C1597n.java:115-194` | Confirmed |
| `setAccountProperty` (ranking opt-in/out) | `{campaign:"iar_2023", data:{accepted: Boolean, socials?: Map<"tiktok"\|"youtube"\|"instagram", handle>}}` | `{result, reason?}` | `Jfs/CN3.java:273-355` | Confirmed |
| `setAccountProperty` (creator program join) | `{campaign:"ccip_2023"}` | `{result}`; failure logged as `AcceptCreatorProgramUseCaseError("unable_to_set_campaign")` | `p435rO/C16700j.java:74-80` | Confirmed |
| `setAccountProperty` (device id) | `{devid: <Persist.deviceID>}` | `{result}`; errors `unable_to_set_device_id`, `unable_to_get_device_id` | `p435rO/C16701n.java:126-137` | Confirmed |
| `getProjectPackageFreeUserMaxDownloadSize` | none | `Number` → `Persist.projectPackageFreeUserMaxDownloadSize` | `td9/SPz.java:30-104` | Confirmed |
| `makeAMProjectPackageId` | `ProjectPackageIDRequest{packageSize: Long, acctTestMode}` | `ProjectPackageIDResponse{result, packageId?, errorCode?, errorMessage?, freeUserMaxDownloadSize?}` | `gIX/AbstractC14533QJ.java:2737` | Confirmed |
| `registerAMProjectPackage` | `RegisterAMProjectPackageRequest{packageId, packageInfo: SharedProjectPackageInfo, acctTestMode}` | `{result}` | `gIX/AbstractC14533QJ.java:2738` | Confirmed |
| `getProjectMetadata` | `AlightLinkMetadataRequest{uid, pid, platform, appBuild: Int, acctTestMode}` | `AlightLinkMetadataResponse{result, info?: SharedProjectPackageInfo, download?, liteVersionAvailable?, freeUserMaxDownloadSize?, message?, errorCode?, errorMessage?}` | `gIX/AbstractC14533QJ.java:3458`; `p056Fg/afx.java:2092` | Confirmed |
| *(encrypted name, probably `requestProjectDownload`)* | `RequestProjectDownloadRequest{uid, pid, platform, appBuild, liteVersion: Boolean, acctTestMode}` | `RequestProjectDownloadResponse{result, downloadUri}` | `p056Fg/afx.java:2094` | Inferred (name) |
| `makeCloudProjectPackageId` | `ProjectPackageIDRequest{packageSize, acctTestMode}` | `ProjectPackageIDResponse` | `backup/domain/usecases/internal/C8217Ml.java:965` | Confirmed |
| `validateProjectPackageXML` | `ValidateXmlRequest{xmlString}` | `ValidateXmlResponse{xmlIsSafe: Boolean}` | `importer/xml/data/XmlValidationBackend.java:55,105,576` | Confirmed |
| `getFeedContent` | `FeedContentRequest` (§5.1) | `FeedContentResponse{result, feed: Feed, feedHash, serverTimestamp: Long}` | `p120M/C2184qf.java:1289` | Confirmed |
| `resolveDynamicLink` | `DynamicLinkRequest{shortLink}` | `DynamicLinkResult{result, longLink?, reason?}` | `p466wQ/AbstractC17611w6.java:538-569`; `firebase/DynamicLink*.java` | Confirmed |

Notes:
- `acctTestMode` is `Persist.acctTestMode` for staff users (the IAP manager's `isStaffUser`) and `"normal"` otherwise (see [08](08-storage-packages-backup.md) §8.1, [22](22-account-iap-monetization.md)). **Confirmed**
- `appBuild` and `amVersionCode` are 1028425; in `p056Fg/afx` the constant is XOR-hidden by the mod (`1028212 ^ key`). **Confirmed**
- `BackendLicenseInfo{productId, type, period, store, orderNumber, expires?, valid?, autoRenewing?, benefits: List<String>, label: Map<String,String>, details: Map<String,String>}` (`account/BackendLicenseInfo.java`). Entitlement semantics are in [22](22-account-iap-monetization.md). **Confirmed**
- Timestamps in callable and `meta.json` JSON use the Moshi `TimestampAdapter`: `{"seconds": Long, "nanoseconds": Int}` both ways (`ext/TimestampAdapter.java`). This answers the open point in [08](08-storage-packages-backup.md) §7.2. **Confirmed**
- Campaign IDs: `CREATOR_PROGRAM = "ccip_2023"`, `RANKING_PROGRAM = "iar_2023"` (`cg/EnumC7361n.java:9-10`). **Confirmed**

---

## 5. Server-driven content features

### 5.1 Home feed (`getFeedContent`)

Owner: the feed fragment `p120M/C2184qf` (also the Crisper manager host). **Confirmed** (`p120M/C2184qf.java:1265-1420`)

```mermaid
sequenceDiagram
  participant F as FeedFragment (p120M/C2184qf)
  participant RC as Remote Config
  participant FN as getFeedContent
  participant P as Persist
  F->>F: guard isRefreshing; show spinner
  F->>F: pick Functions instance: default, or "alt" app if stagingFeed && staff && !emulator
  F->>RC: activate(); getString("feed_ab_tags")
  F->>FN: FeedContentRequest{..., abTestTags, cachedFeedHash = P.lastFeedHash}
  FN-->>F: {result, feed, feedHash, serverTimestamp}
  alt feedHash == P.lastFeedHash
    F->>P: reuse P.lastSerializedFeed (parse on background)
  else new hash
    F->>P: store lastSerializedFeed, lastFeedHash
  end
  F->>F: render cards and notices; on error show error state
```

**`FeedContentRequest`** (`feed/FeedContentRequest.java`, built at `C2184qf.java:1310-1336`):

| Field | Value |
|---|---|
| `platform` | `"android"` |
| `appPackage`, `versionName`, `versionCode` | PackageInfo |
| `deviceProduct`, `deviceModel` | `Build.PRODUCT`, model |
| `deviceCategory` | `HI0.afx.m4461Uo(context)` (phone or tablet class) |
| `language` | First locale's language tag |
| `osver` | `Build.VERSION.SDK_INT` as string |
| `appday` | `Persist.appDay` |
| `benefits` | Wire names of the user's `EnumC15408K` entitlement bits |
| `sig` | Signing-certificate digests joined with `"."` |
| `debugMode` | `"ignorePublishDate"` if staff and `feedIgnorePubDate`, else `"normal"` |
| `projectCount`, `elementCount`, `exportCount` | `Persist.lastSeenProjectCount`, `lastSeenElementCount`, `projectsExported` |
| `installDate` | `firstInstallTime` |
| `abTestTags` | Remote Config `feed_ab_tags`, split on comma and space, blanks dropped |
| `cachedFeedHash` | `Persist.lastFeedHash` |

**Feed model** (`feed/*.java`). **Confirmed**

| Type | Fields / values |
|---|---|
| `Feed` | `cards: List<FeedCard>`, `notices: List<FeedNotice>` |
| `FeedCard` | `id, category: FeedCategory, layout, lang, publishDate: Long, title, subtitle, textHtml: List<String>, phoneImage, tabletImage: FeedCardImage, buttons: List<FeedCardButton>, effects: List<String>` |
| `FeedCardImage` | `src, width, height, crop, gravity, overlay: FeedCardOverlay, action: FeedAction` |
| `FeedCardButton` | `label, icon: FeedCardButtonIcon, action: FeedAction` |
| `FeedNotice` | `id, text, icon: FeedNoticeIcon, customIconUrl, appDay: Int, action` |
| `FeedAction` | `type: FeedActionType, target, id` |
| `FeedActionType` | `none, View, YouTube, youtubePlaylist, youtubeChannelById, youtubeChannelByName, Instagram, Twitter, SaveElement, Email, survey, newFeaturePopup, InAppNavigation` |
| `FeedCategory` | `news, updates` |
| `FeedCardOverlay` | `none, play` |
| `FeedCardButtonIcon` | `none, link` |
| `FeedNoticeIcon` | `twitter, youtube, instagram, custom` |

The `extra_feed_content` Remote Config default (`"[]"`) suggests extra cards can be injected from Remote Config; no reader was found in readable code. **Inferred**

### 5.2 Creator ranking and creator program

- **Ranking** (`Jfs/`): `getRanking({campaign:"iar_2023"})` builds a leaderboard of `{downloads, socials[]}`. Opt-in and opt-out go through `setAccountProperty` with `accepted` and `socials`. The user's own status is read live from Firestore `account/<uid>.campaigns.creatorRankingProgram{status, rank?, downloads, socials{instagram, tiktok, youtube}}` (§6.1). ToS and privacy PDFs are opened from `activities/main/C7859r.java:166,183`. Feature flags: Oracle settings `creator_ranking_enabled`, `creator_ranking_standby`. **Confirmed**
- **Creator program** (tokens and gifts): join → `setAccountProperty({campaign:"ccip_2023"})`; token balance and download count come from Firestore `account/<uid>.campaigns.creatorProgram{tokenCount: Double, downloadCount: Long}`; the gift price list comes from `fetchGifts` at startup (phase-1 initializer #13); redemption uses `redeemTokens`. UI and reward logic are in [22](22-account-iap-monetization.md). **Confirmed**

### 5.3 Tutorials and recommendations

See §3.1 and §3.2. Both are plain Volley GETs with no auth and no caching beyond Volley's HTTP cache. Tutorials honor `stagingFeed`. **Confirmed**

### 5.4 Legal (privacy policy and terms of service)

Two layers exist. **Confirmed** unless marked.
1. **App-local flag:** `Persist.agreedPrivacy` and `agreedPrivacyPolicyVersion` are set by `RecordAgreedPPTOSVersionUseCase (Zo7/C3809n)`. `GetPPTOSTypeUseCase (Zo7/C3808j)` returns "new user" when `newInstall && !agreedPrivacy`. Otherwise it asks BS Legal for the pending legal-update version and returns it (or null). These feed the legal ViewModel `Fl/C1004z` (onboarding consent screen; also opens policy URLs). **Inferred** (screen role)
2. **BS Legal / Oracle:** `OracleResponse.legalNotifications{toNotifyPrivacyPolicy, toNotifyTermsOfService}` plus `settings.{privacyUrl, privacyVersion, tosUrl, tosVersion, tosEffectiveDate, tosUpdateMessage}` decide whether to show an update notice. Acceptance is posted to `v2/users/legal` with both versions.

The UI side (privacy banner, privacy settings screen and the PP/TOS consent and update screens driven by `Fl/C1004z`) is described in [04 §8.15](04-onboarding-home-projects.md#815-privacy-banner-privacy-settings-and-legal-screens).

### 5.5 Force update

See §2.5.

---

## 6. Firebase services

### 6.1 Firestore

| Path | Access | Model (fields) | Evidence | Conf. |
|---|---|---|---|---|
| `account/{uid}` | Snapshot listener while signed in (read-only from the client) | `AccountDoc{documentFormatVersion: Long, accountCreated: Timestamp, licenses: List<BackendLicenseInfo>, cloud: CloudStorageStatus{allowedStorage, availableStorage, usedStorage: Long}, campaigns: Campaigns{creatorProgram: {downloadCount: Long, tokenCount: Double}, creatorRankingProgram: {downloads: Int, rank: Int?, status: String, socials: {instagram, tiktok, youtube}}}}` | `account/C7428n.java:4046`; `account/AccountDoc.java`, `Campaigns.java`, `CreatorProgram.java`, `RankingProgram.java`, `SocialsData.java`, `CloudStorageStatus.java` | Confirmed |
| `client_config/cloud_storage` | Snapshot listener (global, always) | `CloudStorageConfig{benefitValues: CloudBenefitValues{default, lowTier, highTier: Long}}` (bytes of cloud quota per tier) | `account/C7428n.java:4060`; `CloudStorageConfig.java`, `CloudBenefitValues.java` | Confirmed |
| `account/{uid}/projects` | Snapshot listener in the cloud screen | `FirestoreCloudProjectPackage` (same fields as `CloudProjectPackage`, see [08](08-storage-packages-backup.md) §8.1) | `backup/domain/usecases/internal/l3D.java:105` | Confirmed |

The client never writes Firestore. All writes are server-side (callables and Storage triggers). Listener errors are classified in `C7428n` (`m49813Qu`, `T3L`: permission-denied versus other) and reported. **Confirmed** (no write calls found)

### 6.2 Storage

| Path | Contents | Doc |
|---|---|---|
| `share/u/<uid>/p/<packageId>/` | `projectfiles.zip`, `meta.json`, `thumb-large.jpg` (1200), `thumb-med.jpg` (512), `thumb-small.jpg` (256), `thumb-tiny.jpg` (128) | [08](08-storage-packages-backup.md) §7 |
| `cloud/u/<uid>/p/<cloudProjectId>/` | `projectfiles.zip`, `meta.json`, `thumb-med.jpg` | [08](08-storage-packages-backup.md) §8 |

Bucket: default `alight-creative.appspot.com` (resource `google_storage_bucket`). `p056Fg/afx.java:2088` can switch to a second `FirebaseStorage` on another `FirebaseApp` with a bucket name hidden by mod string encryption (staging download path). `ManageAccountActivity.java:1092` also uses Storage (account deletion cleanup, Inferred). **Confirmed** (paths)

### 6.3 Remote Config

| Key | Default | Reader | Conf. |
|---|---|---|---|
| `extra_feed_content` | `"[]"` | none found in readable code | Confirmed (default) |
| `large_bg_watermark` | `false` | none found in readable code (likely an encrypted literal in PairIP or mod code) | Confirmed (default) |
| `lag_feedback` | `0` | `EditActivity.java:3165`: `lagFeedbackConfig = getLong(<encrypted key>)`, almost certainly `lag_feedback` | Inferred (key) |
| `feed_ab_tags` | none (empty string) | `p120M/C2184qf.java:1292` | Confirmed |

Defaults are set in phase-1 initializer `td9/C17188u` (`:34,55-57`). Fetching: the feed calls `activate()` before each read (`C2184qf.java:1291`); the dev settings screen has "Reload Remote Config", which runs `fetch(10 s)` then activate (`qHw/C16526vd.java:826-835`). No production `fetchAndActivate` call site is readable (see [03](03-startup-and-di.md) open questions). **Confirmed**

Most feature flags do **not** live in Firebase Remote Config. They come from Oracle settings (`AlightSettingsEntity`, [22](22-account-iap-monetization.md)) and experiments (`Settings.experiments`).

### 6.4 App Check, Crashlytics and Performance

- **App Check:** Play Integrity provider installed in phase 1 (`td9/C17168Pl`, [03](03-startup-and-di.md)). The SDK's REST endpoints are `firebaseappcheck.googleapis.com/v1/projects/*/apps/*:generatePlayIntegrityChallenge`, `:exchangePlayIntegrityToken` and `:exchangeDebugToken`. Tokens are attached automatically to Functions, Firestore and Storage calls. **Confirmed** (SDK strings)
- **Crashlytics custom keys** (all `setCustomKey` call sites in app code). **Confirmed**

| Key | Value | Set in |
|---|---|---|
| `chipset`, `product` (`Build.PRODUCT`), `totalMem`, `abis`, `sigs` | Device and signing info | `td9/C17191z.java:76-92` |
| userId | `Persist.deviceID` | `td9/C17191z.java:98` |
| `maxRes`, `maxResWithVideo`, `maxLayers720`, `maxLayers1080`, `maxLayers1440`, `maxLayers2160`, `deviceCapsCheckAttempts`, `deviceCapsCheckBypassed` | Device capability results | `p358j/AbstractC15136C.java`, `p358j/C15139Xo.java` |
| `videoCodecCount` | Codec count | `qcD/CN3.java:91,131` |
| `gl_ctx_count`, `gl_memsize`, `gl_texcount` | GL resource tracer | `p484z/rv6.java` |
| `tag` | Current Fellini asset-mapping tag | `p108Kp/C1947w6.java:34-36` |

  Breadcrumb logs: `error_severity`, `error_category`, `error_domain` before `recordException(AppError)`, and `crisper_evaluate:`, `crisper_script:`, `crisper_app_info:` lines (`p467wR/C17615w6.java`). `device_category` is set as an analytics user property in MainActivity (`MainActivity.java:821`).
- **Performance:** collection is off by manifest (`firebase_performance_collection_enabled=false`, `apktool/AndroidManifest.xml:76`) until consent. The app starts a custom trace around each preview render unless `Persist.disableRenderPerformanceTrace` (`p177Si/fuX.java:1711-1713`); the trace name is mod-encrypted. OkHttp calls made by Oracle and Injet are wrapped by the Perf network instrumentation (`p084Ht/AbstractC1357j.m4775n`, used at `p422qE/C16497u.java:398`, `p441sP/C17036Pl.java:279`). **Confirmed** (trace name Unknown)

### 6.5 Consent

Manifest defaults turn off Crashlytics, Analytics and Performance collection and all Google Analytics consent signals (`AndroidManifest.xml:75-84`). BS Legal owns a list of `Tracker`s (Firebase Analytics, Firebase Profiling, Pico Profiling, AppLovin, Adjust, Google Mobile Ads and the ad networks: Fyber, InMobi, IronSource, Meta, Mintegral, MobileFuse, Pangle, Smaato, Unity, Verve, Vungle; `com/bendingspoons/legal/privacy/Tracker.java`). The Firebase tracker maps consent to `setConsent(ANALYTICS_STORAGE)`; the profiling tracker maps it to `AD_STORAGE`, `AD_USER_DATA` and `AD_PERSONALIZATION` (`jXF/I28.java:40-62`). **Confirmed**

### 6.6 Staging app and emulator

`FirebaseEmulatorInitializer (td9/l3D)` always creates a second `FirebaseApp` named `"alt"`. Its options are built from XOR-obfuscated int arrays (`m82125t`, `(i*3) ^ v`; this includes an API key, not recorded). When `Persist.useFirebaseEmulator` and an address without a port are set, both apps are pointed at the emulator: Firestore 8080, Functions 5001, Storage 9199, Auth 9099 (`td9/l3D.java:84-105`). Staff users with `stagingFeed` use the `alt` app for the feed. **Confirmed**

Firebase project resources: `project_id = alight-creative`, `firebase_database_url = https://alight-creative.firebaseio.com` (unused by code), `google_storage_bucket = alight-creative.appspot.com`; `google_api_key`, `google_app_id`, `default_web_client_id`, `gcm_defaultSenderId` and `google_crash_reporting_api_key` are present (values not recorded) (`apktool/res/values/strings.xml`). **Confirmed**

---

## 7. Analytics pipeline

### 7.1 EventLogger and sinks

`EventLogger (QmE/InterfaceC2792iF.mo9980n(event))` is a single method. The composite `ao/C7088j` forwards each event to every `InterfaceC2804yg` delegate in a `Set` (`ao/C7088j.java:18-27`). The delegates are created in `IvA/AbstractC1497qz.m5536FX` (`:1552-1554`). **Confirmed**

```mermaid
flowchart LR
  E["InterfaceC2793j event"] --> C["ao/C7088j composite"]
  C --> T["wR/C17614n Theirs sink"]
  C --> K["wR/C17615w6 Crashlytics sink"]
  C --> N["pc7/C16418j no-op"]
  C --> P["jg/C15256j Pico sink"]
  C --> S["Cs3/C0365j SpiderSense sink"]
  T -->|"AnalyticsLog(name,bundle)<br/>MonetizationSubscriptionStarted→subscription_started"| FA["Firebase Analytics (jXF/I28)"]
  K -->|"ErrorOccurred, crisper_* logs"| CR[Crashlytics]
  P -->|"jg/AbstractC15257n snake_case events"| PI["Pico /v4/events"]
  S -->|"account / setup / export / monetization categories"| SS[SpiderSense]
```

| Sink | Accepts | Output | Evidence |
|---|---|---|---|
| Theirs `wR/C17614n` | `MonetizationSubscriptionStarted` → `trackEvent("subscription_started")`; `AnalyticsLog(name, bundle)` → `trackEvent(name, bundle as Map<String,String>)`. Gate `f111734O` is always true | `jXF/I28.trackEvent` → `FirebaseAnalytics.logEvent` | `p467wR/C17614n.java:57-115`; `jXF/I28.java:97-117` |
| Crashlytics `wR/C17615w6` | `ErrorOccurred(AppError)`, Crisper events `qf`, `lej`, `iwV` | `log()` breadcrumbs plus `recordException` | `p467wR/C17615w6.java` |
| No-op `pc7/C16418j` | everything | nothing (stripped debug logger) | `pc7/C16418j.java` |
| Pico `jg/C15256j` | About 85 events (table 7.3) mapped to `jg/AbstractC15257n` subclasses; the wire name comes from `jg/AbstractC15258w6.m76642n` and params from a `C16426Ml` map | `CZF.I28` Pico tracker (`Wre.m76646n(pico, name, params)`) | `p366jg/C15256j.java:19-285` |
| SpiderSense `Cs3/C0365j` | Account (`account_manager/*`: account deletion, sign in/out, unlink), app setup, first-paywall setup, dynamic-link import, settings download failure, subscriptions, export operations (`export/export_operation`, `export/save` with `export_format` and `project_ids`), `monetization/paywall_shown`, `account/properties/error`, `ErrorOccurred` (`error_domain`, `error_throwable`) | SpiderSense debug events with category paths and severities | `Cs3/C0365j.java:146-390` |

### 7.2 Event catalog (`QmE/InterfaceC2793j`, 198 types)

Each event is a Kotlin data class or object. The logical name and parameters below come from each class's `toString()`. The "Forwarded to" column shows the sinks that consume it. Events with no entry there reach only the no-op sink in this build: they were once destined for a now-stripped logger, or they are consumed by PairIP-hidden code. Names in *italics* are inferred because the class has no `toString`. **Confirmed** (names and params) / **Inferred** (italic names, Pico mapping by name match)

| Event (logical) | `QmE.j$` class | Params | Forwarded to | Evidence |
|---|---|---|---|---|
| *(CreatorProgramRewardRedeemed, I)* | `DAz` | reward, email, phone?, 2 longs |  | `QmE/InterfaceC2793j.java:315` |
| *(AdMobCMPConsentGathered, I)* | `I28` |  | Pico `admob_cmp_consent_gathered` | `QmE/InterfaceC2793j.java:786`; `p366jg/C15256j.java:69` |
| *(CrisperLinkOpened, I)* | `Ln` | hook, link | Pico `crisper_link_opened` | `QmE/InterfaceC2793j.java:1266`; `p366jg/C15256j.java:103` |
| *(RankingSocialLinkOpened, I)* | `QhI` | socialMedia |  | `QmE/InterfaceC2793j.java:1987` |
| *(CreatorProgramRewardSelected, I)* | `ci` | rewardType |  | `QmE/InterfaceC2793j.java:3204` |
| *(CrisperAppInfo, I)* | `iwV` | appInfo (JSON) | Crashlytics log `crisper_app_info:` | `QmE/InterfaceC2793j.java:4068`; `p467wR/C17615w6.java:25` |
| *(CrisperScriptLoaded, I)* | `lej` | script | Crashlytics log `crisper_script:` (first 1000 chars) | `QmE/InterfaceC2793j.java:4366`; `p467wR/C17615w6.java:21` |
| *(QA/secret-menu action, I)* | `nKK` | qaType |  | `QmE/InterfaceC2793j.java:4552` |
| *(CrisperEvaluate, I)* | `qf` | hook | Crashlytics log `crisper_evaluate:` | `QmE/InterfaceC2793j.java:5054`; `p467wR/C17615w6.java:17` |
| *(unnamed, U)* | `C18784u` | 3 booleans |  | `QmE/InterfaceC2793j.java:5847` |
| AcceptCreatorProgramUseCaseError | `C18778j` | description, errorCode | SpiderSense | `QmE/InterfaceC2793j.java:4122`; `Cs3/C0365j.java:482` |
| AccountDeletionCompleted | `C18780n` |  | SpiderSense | `QmE/InterfaceC2793j.java:4502`; `Cs3/C0365j.java:209` |
| AccountDeletionFailed | `w6` | exception | SpiderSense | `QmE/InterfaceC2793j.java:5898`; `Cs3/C0365j.java:214` |
| AddLayerButtonTapped | `Wre` | projectId |  | `QmE/InterfaceC2793j.java:2669` |
| AddLayerMenuTemplateTabOpened | `CN3` | projectId |  | `QmE/InterfaceC2793j.java:204` |
| AdMobCMPConsentFailed | `Ml` | errorCode, message | Pico `admob_cmp_consent_failed` | `QmE/InterfaceC2793j.java:1532`; `p366jg/C15256j.java:72` |
| AnalyticsLog | `fuX` | name, bundle | Theirs→Firebase Analytics (`name`) | `QmE/InterfaceC2793j.java:3694`; `p467wR/C17614n.java:113` |
| AppOpenedFromLink | `Dsr` | link, source |  | `QmE/InterfaceC2793j.java:415` |
| BlendingAndOpacityButtonTapped | `aC` | projectId |  | `QmE/InterfaceC2793j.java:2961` |
| BorderAndShadowButtonTapped | `C` | projectId |  | `QmE/InterfaceC2793j.java:145` |
| CloudDownloadCancelled | `C18781o` |  | Pico `cloud_download_cancelled` | `QmE/InterfaceC2793j.java:4611`; `p366jg/C15256j.java:81` |
| CloudDownloadCompleted | `qz` | isProjectOverridden | Pico `cloud_download_completed` | `QmE/InterfaceC2793j.java:5193`; `p366jg/C15256j.java:83` |
| CloudDownloadFlowStarted | `Pl` |  | Pico `cloud_download_flow_started` | `QmE/InterfaceC2793j.java:1809`; `p366jg/C15256j.java:85` |
| CloudDownloadRequested | `Xo` |  | Pico `cloud_download_requested` | `QmE/InterfaceC2793j.java:2697`; `p366jg/C15256j.java:87` |
| CloudProjectDeleted | `eO` |  | Pico `cloud_project_deleted` | `QmE/InterfaceC2793j.java:3471`; `p366jg/C15256j.java:89` |
| CloudUploadCancelled | `C18785z` |  | Pico `cloud_upload_cancelled` | `QmE/InterfaceC2793j.java:6260`; `p366jg/C15256j.java:91` |
| CloudUploadCompleted | `QJ` | isProjectOverridden | Pico `cloud_upload_completed` | `QmE/InterfaceC2793j.java:1918`; `p366jg/C15256j.java:93` |
| CloudUploadFailed | `l3D` | errorKind | Pico `cloud_upload_failed` | `QmE/InterfaceC2793j.java:4268`; `p366jg/C15256j.java:95` |
| CloudUploadFlowStarted | `C18773c` |  | Pico `cloud_upload_flow_started` | `QmE/InterfaceC2793j.java:3108`; `p366jg/C15256j.java:97` |
| CloudUploadMainButtonTapped | `s4` |  | Pico `cloud_upload_main_button_tapped` | `QmE/InterfaceC2793j.java:5437`; `p366jg/C15256j.java:99` |
| CloudUploadRequested | `UGc` | requestTriggerPoint | Pico `cloud_upload_requested` | `QmE/InterfaceC2793j.java:2402`; `p366jg/C15256j.java:101` |
| ColorAndFillButtonTapped | `Q` | projectId |  | `QmE/InterfaceC2793j.java:1888` |
| CopyLayerTapped | `r` | projectId |  | `QmE/InterfaceC2793j.java:5225` |
| Countdown24HrsPaywallMyAccountCtaTriggered | `SPz` |  |  | `QmE/InterfaceC2793j.java:2147` |
| CreatorProgramClaimButtonTapped | `g9s` |  |  | `QmE/InterfaceC2793j.java:3814` |
| CreatorProgramInsufficientTokensAlertShown | `afx` |  |  | `QmE/InterfaceC2793j.java:3029` |
| CreatorProgramJoinButtonTapped | `Z` |  |  | `QmE/InterfaceC2793j.java:2775` |
| CreatorProgramJoined | `Ew` |  |  | `QmE/InterfaceC2793j.java:481` |
| DuplicateLayerTapped | `M` | projectId |  | `QmE/InterfaceC2793j.java:1325` |
| EditDrawingButtonTapped | `rv6` | projectId |  | `QmE/InterfaceC2793j.java:5407` |
| EditGroupButtonTapped | `vd` | projectId |  | `QmE/InterfaceC2793j.java:5867` |
| EditPointsButtonTapped | `Lu` | projectId |  | `QmE/InterfaceC2793j.java:1294` |
| EditShapeButtonTapped | `C18776h` | projectId |  | `QmE/InterfaceC2793j.java:3891` |
| EditTextButtonTapped | `K` | projectId |  | `QmE/InterfaceC2793j.java:1068` |
| EffectAdded | `psW` | projectId, effectName, isPremiumEffect, layerType, isStandard |  | `QmE/InterfaceC2793j.java:4981` |
| EffectGuideButtonTapped | `Md` | projectId, effectName |  | `QmE/InterfaceC2793j.java:1431` |
| Effects3dButtonTapped | `P` | projectId |  | `QmE/InterfaceC2793j.java:1778` |
| EffectsBlurButtonTapped | `C18779m` | projectId |  | `QmE/InterfaceC2793j.java:4384` |
| EffectsButtonTapped | `iF` | projectId |  | `QmE/InterfaceC2793j.java:4014` |
| EffectsColorAndLightButtonTapped | `yg` | projectId |  | `QmE/InterfaceC2793j.java:6130` |
| EffectsDistortionWarpButtonTapped | `pO` | projectId |  | `QmE/InterfaceC2793j.java:4902` |
| EffectsDrawingAndEdgeButtonTapped | `Sis` | projectId |  | `QmE/InterfaceC2793j.java:2169` |
| EffectSearchButtonTapped | `Zs` | projectId |  | `QmE/InterfaceC2793j.java:2896` |
| EffectsMatteMaskKeyButtonTapped | `l4Z` | projectId |  | `QmE/InterfaceC2793j.java:4300` |
| EffectsMoveTransformButtonTapped | `mz` | projectId |  | `QmE/InterfaceC2793j.java:4471` |
| EffectsOpacityVisibilityButtonTapped | `OU` | projectId |  | `QmE/InterfaceC2793j.java:1705` |
| EffectsOtherButtonTapped | `C18782p` | projectId |  | `QmE/InterfaceC2793j.java:4814` |
| EffectsProceduralButtonTapped | `O` | projectId |  | `QmE/InterfaceC2793j.java:1629` |
| EffectsRepeatButtonTapped | `LEl` | projectId |  | `QmE/InterfaceC2793j.java:1207` |
| EffectsTextButtonTapped | `gnv` | projectId |  | `QmE/InterfaceC2793j.java:3860` |
| ElementClosed | `fg` | projectId |  | `QmE/InterfaceC2793j.java:3638` |
| ElementCreated | `KH` | projectId, projectWidth, projectHeight, frameRate |  | `QmE/InterfaceC2793j.java:1099` |
| ElementOpened | `Mf` | projectId |  | `QmE/InterfaceC2793j.java:1467` |
| ElementPropertiesButtonTapped | `o7q` | projectId |  | `QmE/InterfaceC2793j.java:4634` |
| ErrorOccurred | `xZD` | error | SpiderSense; Crashlytics recordException | `QmE/InterfaceC2793j.java:5986`; `Cs3/C0365j.java:259`; `p467wR/C17615w6.java:29` |
| ExportFlowCompleted | `M5` | exportSnapshot, qrCodeGenerationError | Pico `export_completed` | `QmE/InterfaceC2793j.java:1353`; `p366jg/C15256j.java:106` |
| ExportFlowStarted | `YzO` | exportSnapshot | Pico `export_started` | `QmE/InterfaceC2793j.java:2742`; `p366jg/C15256j.java:109` |
| ExportSaved | `QaP` | exportSnapshot | Pico `export_saved` | `QmE/InterfaceC2793j.java:1954`; `p366jg/C15256j.java:119` |
| ExportShared | `FKk` | exportSnapshot | Pico `export_shared` | `QmE/InterfaceC2793j.java:504`; `p366jg/C15256j.java:121` |
| ExportSharedExternalApp | `Fl` | packageName, error |  | `QmE/InterfaceC2793j.java:588` |
| ExportUiCloseButtonTapped | `R6` |  | Pico `export_ui_close_button_tapped` | `QmE/InterfaceC2793j.java:2031`; `p366jg/C15256j.java:123` |
| ExportUiScrolled | `RzR` | exportPage | Pico `export_ui_scrolled` | `QmE/InterfaceC2793j.java:2091`; `p366jg/C15256j.java:125` |
| ExternalStorageAuthorizationResponseGiven | `pq` | externalStorageAuthorization, authorizationType, location, projectIds |  | `QmE/InterfaceC2793j.java:4933` |
| FAQRankingButtonClicked | `kO4` |  |  | `QmE/InterfaceC2793j.java:4197` |
| GetSubscriptionFailed | `hQ` | sku | SpiderSense | `QmE/InterfaceC2793j.java:3945`; `Cs3/C0365j.java:398` |
| GettingStartedButtonTapped | `qYU` |  |  | `QmE/InterfaceC2793j.java:5031` |
| GroupLayerButtonTapped | `RGN` | projectId, layersType |  | `QmE/InterfaceC2793j.java:2054` |
| HelpCenterButtonTapped | `B` |  |  | `QmE/InterfaceC2793j.java:84` |
| HomeCreateProjectPlusButtonTapped | `xuv` |  |  | `QmE/InterfaceC2793j.java:6065` |
| HomeFeedPostOpened | `c7r` | link |  | `QmE/InterfaceC2793j.java:3130` |
| ImportXmlCompleted | `C18783t` | numberImportsAttempted, numberImportsCompleted, importSource |  | `QmE/InterfaceC2793j.java:5483` |
| ImportXmlFailed | `cA` |  |  | `QmE/InterfaceC2793j.java:3158` |
| ImportXmlStarted | `g9` |  |  | `QmE/InterfaceC2793j.java:3791` |
| ImportXmlTapped | `L0y` |  |  | `QmE/InterfaceC2793j.java:1185` |
| JoinRankingButtonTapped | `CM` | joinRankingSource |  | `QmE/InterfaceC2793j.java:176` |
| KeyframeAdded | `crp` | projectId, layerType |  | `QmE/InterfaceC2793j.java:3217` |
| KeyframeCurveAdded | `Ogx` | projectId, layerType, curveType |  | `QmE/InterfaceC2793j.java:1736` |
| KeyframeCurveEdited | `DC` | projectId, layerType, curveType |  | `QmE/InterfaceC2793j.java:345` |
| LayerAdded | `T` | projectId, layerType |  | `QmE/InterfaceC2793j.java:2270` |
| LayerMenuButtonTapped | `V1` | projectId |  | `QmE/InterfaceC2793j.java:2494` |
| LayerParentingAdded | `oXP` | projectId, parentLayerType, childLayerType |  | `QmE/InterfaceC2793j.java:4688` |
| LayerParentingButtonTapped | `U4` | projectId, layerType |  | `QmE/InterfaceC2793j.java:2365` |
| ManageSubscriptionButtonTapped | `h6y` |  |  | `QmE/InterfaceC2793j.java:3922` |
| MaximumQuotaAlertShown | `tI` |  |  | `QmE/InterfaceC2793j.java:5613` |
| MaxResolutionCheckCompleted | `lS` | maxResolution, maxResolutionNoVideo |  | `QmE/InterfaceC2793j.java:4331` |
| MdtContentLibraryCategoryItemTapped | `Pmq` | categoryId |  | `QmE/InterfaceC2793j.java:1832` |
| MdtContentLibraryClosed | `mrQ` |  |  | `QmE/InterfaceC2793j.java:4448` |
| MdtContentLibraryContentItemTapped | `C18777i` | contentItemId, location |  | `QmE/InterfaceC2793j.java:3977` |
| MdtContentLibraryMainEditorEntryPointTapped | `Pp` | projectId |  | `QmE/InterfaceC2793j.java:1860` |
| MdtContentLibraryMainEditorPresetEntryPointTapped | `N` | projectId |  | `QmE/InterfaceC2793j.java:1601` |
| MdtContentLibraryTemplateTabEntryPointTapped | `IG` |  |  | `QmE/InterfaceC2793j.java:877` |
| MediaTabTapped | `FPL` | projectId |  | `QmE/InterfaceC2793j.java:560` |
| MembershipOptionsButtonTapped | `Y5` |  |  | `QmE/InterfaceC2793j.java:2720` |
| MissingMediaAlertShown | `nSC` |  |  | `QmE/InterfaceC2793j.java:4565` |
| MonetizationPurchaseCanceled | `ozJ` | productId, hook | Pico `monetization_purchase_canceled` | `QmE/InterfaceC2793j.java:4767`; `p366jg/C15256j.java:127` |
| MonetizationPurchaseCompleted | `C18774dT` | productId, hook, numberOfSessions, isFirstPaywall, subscriptionTier, paywallType | Pico `monetization_purchase_completed` | `QmE/InterfaceC2793j.java:3254`; `p366jg/C15256j.java:131` |
| MonetizationPurchasePending | `AZy` | productId, hook | Pico `monetization_purchase_pending` | `QmE/InterfaceC2793j.java:36`; `p366jg/C15256j.java:134` |
| MonetizationSubscriptionStarted | `S` |  | Theirs `subscription_started` | `QmE/InterfaceC2793j.java:2124`; `p467wR/C17614n.java:111` |
| MoreSampleProjectsButtonTapped | `V` |  |  | `QmE/InterfaceC2793j.java:2471` |
| MoveAndTransformButtonTapped | `Qik` | projectId |  | `QmE/InterfaceC2793j.java:2000` |
| MultiLayerSelected | `z3w` | projectId, layersType |  | `QmE/InterfaceC2793j.java:6283` |
| MyAccountButtonTapped | `OA` |  |  | `QmE/InterfaceC2793j.java:1660` |
| NextStepsButtonTapped | `Mo` |  |  | `QmE/InterfaceC2793j.java:1578` |
| OnboardingCompleted | `HcS` |  | Pico `onboarding_completed` | `QmE/InterfaceC2793j.java:740`; `p366jg/C15256j.java:137` |
| OnboardingSkipped | `VoU` |  | Pico `onboarding_skipped` | `QmE/InterfaceC2793j.java:2610`; `p366jg/C15256j.java:139` |
| OnboardingStarted | `s6u` |  | Pico `onboarding_started` | `QmE/InterfaceC2793j.java:5460`; `p366jg/C15256j.java:141` |
| PasteLayerTapped | `yr` | projectId |  | `QmE/InterfaceC2793j.java:6204` |
| PasteStyleTapped | `eZk` | projectId |  | `QmE/InterfaceC2793j.java:3494` |
| PaywallAlertDismissed | `D` | paywallType | Pico `paywall_alert_dismissed` | `QmE/InterfaceC2793j.java:279`; `p366jg/C15256j.java:143` |
| PaywallAlertShown | `W` | paywallType | Pico `paywall_alert_shown` | `QmE/InterfaceC2793j.java:2633`; `p366jg/C15256j.java:145` |
| PaywallDismissed | `t6` | hook, availableProducts, withAndroidBackButton, paywallType | Pico `paywall_dismissed` | `QmE/InterfaceC2793j.java:5523`; `p366jg/C15256j.java:147` |
| PaywallDismissedWithAd | `U` | hook, availableProducts, paywallType | Pico `paywall_dismissed_with_ad` | `QmE/InterfaceC2793j.java:2307`; `p366jg/C15256j.java:150` |
| PaywallShown | `IE` | hook, availableProducts, paywallType | Pico `paywall_shown`; SpiderSense | `QmE/InterfaceC2793j.java:819`; `p366jg/C15256j.java:153`; `Cs3/C0365j.java:466` |
| PlayfulUnlockFtGameStarted | `zpl` |  | Pico `playful_unlock_ft_game_started` | `QmE/InterfaceC2793j.java:6348`; `p366jg/C15256j.java:156` |
| PlayfulUnlockFtUiShown | `ibE` |  | Pico `playful_unlock_ft_ui_shown` | `QmE/InterfaceC2793j.java:4045`; `p366jg/C15256j.java:158` |
| PlusAddEffectButtonTapped | `DT` | projectId |  | `QmE/InterfaceC2793j.java:387` |
| PopupButtonTapped | `Sw` | hook, ctaId | Pico `popup_button_tapped` | `QmE/InterfaceC2793j.java:2223`; `p366jg/C15256j.java:160` |
| PopupDismissed | `xq` | hook, withAndroidBackButton | Pico `popup_dismissed` | `QmE/InterfaceC2793j.java:6019`; `p366jg/C15256j.java:163` |
| PopupShown | `rfW` | hook | Pico `popup_shown` | `QmE/InterfaceC2793j.java:5300`; `p366jg/C15256j.java:166` |
| PresetApplied | `tmw` | projectId, presetId, layerType |  | `QmE/InterfaceC2793j.java:5767` |
| PresetButtonTapped | `tpM` | projectId, layerType |  | `QmE/InterfaceC2793j.java:5809` |
| PresetEmptyStateCrisperPopupShow | `oJ` |  |  | `QmE/InterfaceC2793j.java:4665` |
| PresetExportButtonTapped | `ys8` | presetIds |  | `QmE/InterfaceC2793j.java:6232` |
| PresetImportCrisperPopupShow | `jL` | projectPackageId |  | `QmE/InterfaceC2793j.java:4169` |
| PresetTapped | `l` | projectId, presetId, layerType, location |  | `QmE/InterfaceC2793j.java:4220` |
| ProjectClosed | `xTb` | projectId | Pico `project_closed` | `QmE/InterfaceC2793j.java:5954`; `p366jg/C15256j.java:168` |
| ProjectCreated | `rrk` | projectId, projectWidth, projectHeight, frameRate, background | Pico `project_created` | `QmE/InterfaceC2793j.java:5333`; `p366jg/C15256j.java:170` |
| ProjectOpened | `m8h` | projectId | Pico `project_opened` | `QmE/InterfaceC2793j.java:4415`; `p366jg/C15256j.java:173` |
| ProjectPackageImported | `ya` | projectId, projectPackageId, projectType |  | `QmE/InterfaceC2793j.java:6088` |
| ProjectPackageImportFailed | `Um` | projectPackageId, errorInfo |  | `QmE/InterfaceC2793j.java:2435` |
| ProjectPackageImportFlowStarted | `a` | projectPackageId, projectPackageAuthorFirebaseId |  | `QmE/InterfaceC2793j.java:2924` |
| ProjectPackageImportPopupDismissed | `C18771Dt` | projectPackageId |  | `QmE/InterfaceC2793j.java:453` |
| ProjectPackageImportPopupShown | `Buf` | projectPackageId, premadeContentItemId |  | `QmE/InterfaceC2793j.java:107` |
| ProjectPackageImportStarted | `MKd` | projectPackageId |  | `QmE/InterfaceC2793j.java:1403` |
| ProjectPackageSaved | `nH` | exportSnapshot |  | `QmE/InterfaceC2793j.java:4524` |
| ProjectPackageShared | `Lc` | exportSnapshot |  | `QmE/InterfaceC2793j.java:1238` |
| ProjectPackageSharedExternalApp | `Kk1` | packageName, error |  | `QmE/InterfaceC2793j.java:1143` |
| RankingEditProfileButtonTapped | `nr` |  |  | `QmE/InterfaceC2793j.java:4588` |
| RankingEditProfileCompleted | `I7` |  |  | `QmE/InterfaceC2793j.java:797` |
| RankingOptOutButtonTapped | `giR` |  |  | `QmE/InterfaceC2793j.java:3837` |
| RankingOptOutCompleted | `FP` |  |  | `QmE/InterfaceC2793j.java:537` |
| RankingTosPPAccepted | `g` |  |  | `QmE/InterfaceC2793j.java:3746` |
| RedoButtonTapped | `H` | projectId |  | `QmE/InterfaceC2793j.java:657` |
| SavePresetButtonTapped | `op` | projectId, layerType |  | `QmE/InterfaceC2793j.java:4730` |
| SeeTheRankingButtonTapped | `g62` |  |  | `QmE/InterfaceC2793j.java:3769` |
| SelectAllLayersTapped | `C18772b` | projectId |  | `QmE/InterfaceC2793j.java:3052` |
| SetDeviceIdUseCaseError | `rd` | description, errorCode | SpiderSense | `QmE/InterfaceC2793j.java:5253`; `Cs3/C0365j.java:477` |
| SettingsButtonTapped | `Il5` |  |  | `QmE/InterfaceC2793j.java:900` |
| SignInButtonTapped | `eh` | signInPosition | Pico `sign_in_button_tapped` | `QmE/InterfaceC2793j.java:3522`; `p366jg/C15256j.java:175` |
| SignInCanceled | `Ji` |  | Pico `sign_in_canceled`; SpiderSense | `QmE/InterfaceC2793j.java:1022`; `p366jg/C15256j.java:177`; `Cs3/C0365j.java:403` |
| SignInCompleted | `iy` | provider | Pico `sign_in_completed`; SpiderSense | `QmE/InterfaceC2793j.java:4086`; `p366jg/C15256j.java:181`; `Cs3/C0365j.java:413` |
| SignInFailed | `J` | provider, exception | Pico `sign_in_failed`; SpiderSense | `QmE/InterfaceC2793j.java:951`; `p366jg/C15256j.java:183`; `Cs3/C0365j.java:427` |
| SignInPopupDismissed | `Z5b` | signInPopupType | Pico `sign_in_popup_dismissed` | `QmE/InterfaceC2793j.java:2798`; `p366jg/C15256j.java:186` |
| SignInPopupShown | `qfL` | signInPopupType | Pico `sign_in_popup_shown` | `QmE/InterfaceC2793j.java:5072`; `p366jg/C15256j.java:188` |
| SignInStarted | `Su` |  | Pico `sign_in_started`; SpiderSense | `QmE/InterfaceC2793j.java:2200`; `p366jg/C15256j.java:179`; `Cs3/C0365j.java:408` |
| SignOutCompleted | `I` |  | SpiderSense | `QmE/InterfaceC2793j.java:763`; `Cs3/C0365j.java:446` |
| SignOutFailed | `dd` | exception | SpiderSense | `QmE/InterfaceC2793j.java:3379`; `Cs3/C0365j.java:451` |
| SingleLayerSelected | `din` | projectId, layerType |  | `QmE/InterfaceC2793j.java:3412` |
| SpeedButtonTapped | `afV` | projectId, layerType |  | `QmE/InterfaceC2793j.java:2992` |
| SpeedKeyframeAdded | `Mje` | projectId, layerType |  | `QmE/InterfaceC2793j.java:1495` |
| SubTabOpened | `bwY` | subTab |  | `QmE/InterfaceC2793j.java:3080` |
| SurveyBackButtonTapped | `fhj` | hook |  | `QmE/InterfaceC2793j.java:3666` |
| SurveyDismissed | `ZhI` | hook |  | `QmE/InterfaceC2793j.java:2868` |
| SurveyQuestionCompleted | `yht` | hook, answerSelected, freeText |  | `QmE/InterfaceC2793j.java:6161` |
| SurveyShown | `Fo` | hook |  | `QmE/InterfaceC2793j.java:629` |
| SurveyTapped | `ZX7` | hook, answerSelected |  | `QmE/InterfaceC2793j.java:2831` |
| TabOpened | `C18775dc` | tab |  | `QmE/InterfaceC2793j.java:3351` |
| TapsOnOtherOptions | `OB3` |  |  | `QmE/InterfaceC2793j.java:1682` |
| TemplateImportClipSelectionEditorClosed | `Ch` | projectPackageId, projectId, projectType, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:232` |
| TemplateImportClipSelectionEditorOpened | `tQj` | projectPackageId, projectId, projectType, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:5636` |
| TemplateImportClosed | `epX` | projectPackageId, projectId, projectType, originalMediaCount, replacedMediaCount, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:3555` |
| TemplateImportEditorOpened | `VY8` | projectPackageId, projectId, projectType, originalMediaCount, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:2522` |
| TemplateImportMediaReplaceButtonTapped | `tZ` | projectPackageId, projectId, projectType, originalMediaType, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:5715` |
| TemplateImportMediaReplaced | `pIF` | projectPackageId, projectId, projectType, originalMediaType, replacedMediaType, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:4845` |
| TemplateImportMediaSelected | `qhS` | projectPackageId, projectId, projectType, originalMediaType, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:5104` |
| TemplateImportTimelineAccessed | `H9` | projectPackageId, projectId, projectType, originalMediaCount, replacedMediaCount, templateEditorTriggerPoint |  | `QmE/InterfaceC2793j.java:685` |
| TemplateSharingToggleOff | `cF` |  |  | `QmE/InterfaceC2793j.java:3181` |
| TemplateSharingToggleOn | `e` |  |  | `QmE/InterfaceC2793j.java:3449` |
| TutorialIconTapped | `wb` |  |  | `QmE/InterfaceC2793j.java:5931` |
| TutorialsYoutubePostOpened | `Iuj` | link |  | `QmE/InterfaceC2793j.java:923` |
| UndoButtonTapped | `zO` | projectId |  | `QmE/InterfaceC2793j.java:6320` |
| UngroupLayerButtonTapped | `qiB` | projectId, layersType |  | `QmE/InterfaceC2793j.java:5156` |
| UnlinkAuthProviderCompleted | `J2L` |  | SpiderSense | `QmE/InterfaceC2793j.java:999`; `Cs3/C0365j.java:456` |
| UnlinkAuthProviderFailed | `tUY` | exception | SpiderSense | `QmE/InterfaceC2793j.java:5683`; `Cs3/C0365j.java:461` |
| UserGuideButtonTapped | `Jr` |  |  | `QmE/InterfaceC2793j.java:1045` |
| WatermarkRemoveButtonTapped | `f` | projectId |  | `QmE/InterfaceC2793j.java:3610` |
| WatermarkTapped | `Vgd` | projectId, watermarkType |  | `QmE/InterfaceC2793j.java:2573` |
| YoutubeChannelButtonTapped | `tB` |  |  | `QmE/InterfaceC2793j.java:5590` |

Top-level `QmE/*.java` classes (outside the interface) form small sealed families. The three screen families implement the marker sub-interface `InterfaceC2793j.QUT` and are routed by a nested `when` in the Pico sink (`p366jg/C15256j.java:193-271`). Several classes share a bare `toString` ("Shown", "Refreshed"), so family membership is fixed by the Pico mapping, not by the name. **Confirmed** (names, Pico mapping) / **Inferred** (family labels for setup/settings families)

| Family | Classes (`toString`) | Pico / SpiderSense | Evidence (class decl; sink branch) |
|---|---|---|---|
| App setup | `C2779Ml` Started, `C2795n` Completed, `C2803w6` Failed(appSetupError) | `app_setup_started/completed/errored`; SpiderSense `setup` | `QmE/C2779Ml.java:5`, `QmE/C2795n.java:5`, `QmE/C2803w6.java:7`; Pico `p366jg/C15256j.java:75-80`; SpiderSense `Cs3/C0365j.java:219,224,233` |
| First-paywall setup | `CN3` Started, `C2784Xo` Completed, `C2790eO` Failed(firstPaywallSetupError) | SpiderSense `setup/first_paywall` | `QmE/CN3.java:4`, `QmE/C2784Xo.java:5`, `QmE/C2790eO.java:7`; `Cs3/C0365j.java:237,380,385` |
| Settings / subscriptions fetch | `C2805z` Started, `I28` Completed(description), `Wre` Failed(reason) | SpiderSense `settings_download_failed`, `subscriptions` | `QmE/C2805z.java:5`, `QmE/I28.java:6`, `QmE/Wre.java:6`; `Cs3/C0365j.java:241,250,394` |
| Export operation | `C2772C` Started, `Dsr` Completed, `fuX` Canceled, `C2787aC` Failed (exportFormat, projectIds[, exception]) | `export_operation_*` (`export_format`); SpiderSense `export/export_operation` | `QmE/C2772C.java:8`, `QmE/Dsr.java:7`, `QmE/fuX.java:7`, `QmE/C2787aC.java:8`; Pico `p366jg/C15256j.java:111-118`; SpiderSense `Cs3/C0365j.java:288,303,365` |
| Save operation | `C2781Pl` Started, `C2796o` Completed, `C2798qz` Failed | SpiderSense `export/save` | `QmE/C2781Pl.java:8`, `QmE/C2796o.java:8`, `QmE/C2798qz.java:8`; `Cs3/C0365j.java:319,334,350` |
| Home screen | `C2797qf` Shown, `C2801u` Refreshed, `afx` CreateNewProjectTapped, `C2785Z`/`C2773Ew`/`nKK` GetStartedWith{Project,Template,Tutorial}Tapped, `DAz` ProjectOpened, `C2775Ln` TemplateCircleTapped(tag), `lej` ViewAllProjectsTapped, `iwV` ViewAllTemplatesTapped | `home_screen_*` | `QmE/C2797qf.java:5`, `QmE/C2801u.java:5`, `QmE/afx.java:4`, `QmE/C2785Z.java:5`, `QmE/C2773Ew.java:5`, `QmE/nKK.java:4`, `QmE/DAz.java:4`, `QmE/C2775Ln.java:9`, `QmE/lej.java:4`, `QmE/iwV.java:4`; Pico `p366jg/C15256j.java:217-236` |
| Templates gallery | `UGc` Shown, `C2788c` Refreshed, `l3D` LoadMoreTapped(page), `C2783QJ` AllTemplatesFilterTapped, `C2800s4` SavedTemplatesFilterTapped, `SPz` TemplateFilterTapped(tag, isEnabled), `C2782Q` TemplateCircleTapped(tag), `C2789ci` TemplateTapped(url), `C2799r` TemplateFavoriteToggled(url,isFavorite), `g9s` ViewYourTemplatesTapped | `templates_gallery_screen_*` | `QmE/UGc.java:4`, `QmE/C2788c.java:5`, `QmE/l3D.java:4`, `QmE/C2783QJ.java:5`, `QmE/C2800s4.java:5`, `QmE/SPz.java:8`, `QmE/C2782Q.java:9`, `QmE/C2789ci.java:7`, `QmE/C2799r.java:7`, `QmE/g9s.java:4`; Pico `p366jg/C15256j.java:195-216` |
| Template stories (reels) | `C2774K` Reels(style) shown, `C2777M` Back, `C2802vd` Next, `C2776Lu` Previous, `psW` SwipedDownToSeeNext, `C2778Md` SwipedUpToSeePrevious, `C2791h` SeeAllSavedTemplatesTapped, `C2786Zs` TemplateFavoriteToggled, `C2780P` UseTemplateTapped(url), `C2794m` VideoDidPlayToEndTime(url), `rv6` DismissedAfterWatchingLastVideo | `templates_stories_screen_*` | `QmE/C2774K.java:9`, `QmE/C2777M.java:5`, `QmE/C2802vd.java:5`, `QmE/C2776Lu.java:5`, `QmE/psW.java:4`, `QmE/C2778Md.java:5`, `QmE/C2791h.java:5`, `QmE/C2786Zs.java:7`, `QmE/C2780P.java:7`, `QmE/C2794m.java:7`, `QmE/rv6.java:4`; Pico `p366jg/C15256j.java:237-271` |

Note: an earlier revision of this table swapped `UGc` and `C2797qf`; the Pico sink maps `UGc` to `templates_gallery_screen_shown` (`p366jg/C15256j.java:203`) and `C2797qf` to `home_screen_shown` (`:229`). **Confirmed**

### 7.3 Pico wire events

Event names and parameter keys exactly as sent (`p366jg/AbstractC15258w6.java`, `p366jg/AbstractC15257n.java`). **Confirmed**

Citation key for the third column: `j$X` is the nested class `QmE/InterfaceC2793j.java` `X` (declaration lines in the §7.2 table); a bare name is the top-level class `QmE/X.java`. The first number is the line of the matching branch in the Pico sink `p366jg/C15256j.java`; `w6:N` is the line in `p366jg/AbstractC15258w6.java` that returns the wire name. Multiple entries are listed in the same order as the wire names in the first column.

| Wire name | Params | QmE event (`C15256j` line; `w6` line) |
|---|---|---|
| `admob_cmp_consent_failed` | `error_code`, `message` | `j$Ml` (:72; w6:13) |
| `admob_cmp_consent_gathered` | | `j$I28` (:69; w6:16) |
| `app_setup_started` / `app_setup_completed` | | `C2779Ml` (:79; w6:25), `C2795n` (:75; w6:19) |
| `app_setup_errored` | `app_setup_error` | `C2803w6` (:77; w6:22) |
| `cloud_download_flow_started`, `cloud_download_requested`, `cloud_download_cancelled`, `cloud_project_deleted`, `cloud_upload_flow_started`, `cloud_upload_main_button_tapped`, `cloud_upload_cancelled` | | `j$Pl` (:85; w6:34), `j$Xo` (:87; w6:37), `j$C18781o` (:81; w6:28), `j$eO` (:89; w6:40), `j$C18773c` (:97; w6:52), `j$s4` (:99; w6:55), `j$C18785z` (:91; w6:43) |
| `cloud_download_completed`, `cloud_upload_completed` | `is_project_overridden` | `j$qz` (:83; w6:31), `j$QJ` (:93; w6:46) |
| `cloud_upload_failed` | `error_kind` | `j$l3D` (:95; w6:49) |
| `cloud_upload_requested` | `request_trigger_point` | `j$UGc` (:101; w6:58) |
| `crisper_link_opened` | `hook`, `link` | `j$Ln` (:103; w6:61) |
| `export_started`, `export_saved`, `export_shared` | export snapshot (below) | `j$YzO` (:109; w6:73), `j$QaP` (:119; w6:67), `j$FKk` (:121; w6:70) |
| `export_completed` | export snapshot + `qr_code_generation_error` | `j$M5` (:106; w6:64) |
| `export_operation_started/completed/cancelled/failed` | `export_format` | `C2772C` (:117; w6:76), `Dsr` (:113; w6:85), `fuX` (:111; w6:79), `C2787aC` (:115; w6:82) |
| `export_ui_close_button_tapped` | | `j$R6` (:123; w6:88) |
| `export_ui_scrolled` | `export_page` | `j$RzR` (:125; w6:91) |
| `monetization_purchase_completed` | `product_id`, `hook`, `number_of_sessions`, `is_first_paywall`, `subscription_tier`, `available_products`, `paywall_type` | `j$C18774dT` (:131; w6:97) |
| `monetization_purchase_canceled`, `monetization_purchase_pending` | `product_id`, `hook` | `j$ozJ` (:127; w6:94), `j$AZy` (:134; w6:100) |
| `onboarding_started`, `onboarding_completed`, `onboarding_skipped` | | `j$s6u` (:141; w6:109), `j$HcS` (:137; w6:103), `j$VoU` (:139; w6:106) |
| `paywall_shown`, `paywall_dismissed_with_ad` | `hook`, `available_products`, `paywall_type` | `j$IE` (:153; w6:124), `j$U` (:150; w6:121) |
| `paywall_dismissed` | `hook`, `available_products`, `with_back_button`, `paywall_type` | `j$t6` (:147; w6:118) |
| `paywall_alert_shown`, `paywall_alert_dismissed` | `paywall_type` | `j$W` (:145; w6:115), `j$D` (:143; w6:112) |
| `playful_unlock_ft_ui_shown`, `playful_unlock_ft_game_started` | | `j$ibE` (:158; w6:130), `j$zpl` (:156; w6:127) |
| `popup_shown` | `hook` | `j$rfW` (:166; w6:163) |
| `popup_button_tapped` | `hook`, `cta_id` | `j$Sw` (:160; w6:166) |
| `popup_dismissed` | `hook`, `with_back_button` | `j$xq` (:163; w6:169) |
| `project_created` | `project_id`, `project_width`, `project_height`, `frame_rate`, `background` | `j$rrk` (:170; w6:136) |
| `project_opened`, `project_closed` | `project_id` | `j$m8h` (:173; w6:139), `j$xTb` (:168; w6:133) |
| `sign_in_button_tapped` | `position` | `j$eh` (:175; w6:142) |
| `sign_in_started`, `sign_in_canceled` | | `j$Su` (:179; w6:148), `j$Ji` (:177; w6:145) |
| `sign_in_completed` | `provider` | `j$iy` (:181; w6:151) |
| `sign_in_failed` | `provider`, `error_info` | `j$J` (:183; w6:154) |
| `sign_in_popup_shown`, `sign_in_popup_dismissed` | `sign_in_popup_type` | `j$qfL` (:188; w6:160), `j$Z5b` (:186; w6:157) |
| `home_screen_shown`, `home_screen_refreshed`, `home_screen_create_new_project_tapped`, `home_screen_get_started_with_{project,template,tutorial}_tapped`, `home_screen_project_opened`, `home_screen_view_all_{projects,templates}_tapped` | | `C2797qf` (:229; w6:220), `C2801u` (:227; w6:217), `afx` (:217; w6:202), `C2785Z` (:219; w6:205), `C2773Ew` (:221; w6:208), `nKK` (:223; w6:211), `DAz` (:225; w6:214), `lej` (:233; w6:226), `iwV` (:235; w6:229) |
| `home_screen_template_circle_tapped` | `tag` | `C2775Ln` (:231; w6:223) |
| `templates_gallery_screen_{shown,refreshed,all_templates_filter_tapped,saved_templates_filter_tapped,view_your_templates_tapped}` | | `UGc` (:203; w6:184), `C2788c` (:199; w6:178), `C2783QJ` (:195; w6:172), `C2800s4` (:201; w6:181), `g9s` (:215; w6:199) |
| `templates_gallery_screen_load_more_tapped` | `page` | `l3D` (:197; w6:175) |
| `templates_gallery_screen_template_circle_tapped` | `tag` | `C2782Q` (:205; w6:187) |
| `templates_gallery_screen_template_filter_tapped` | `tag`, `is_enabled` | `SPz` (:210; w6:193) |
| `templates_gallery_screen_template_tapped` | `url` | `C2789ci` (:213; w6:196) |
| `templates_gallery_screen_template_favorite_toggled` | `url`, `is_favorite` | `C2799r` (:207; w6:190) |
| `templates_stories_screen_shown` | `style`, `tag` | `C2774K` (:252; w6:247) |
| `templates_stories_screen_{back,next,previous}_button_tapped`, `_see_all_saved_templates_tapped`, `_swiped_down_to_see_next`, `_swiped_up_to_see_previous`, `_dismissed_after_watching_last_video` | | `C2777M` (:237; w6:232), `C2802vd` (:241; w6:238), `C2776Lu` (:243; w6:241), `C2791h` (:245; w6:244), `psW` (:258; w6:250), `C2778Md` (:260; w6:253), `rv6` (:239; w6:235) |
| `templates_stories_screen_template_favorite_toggled` | `url`, `is_favorite` | `C2786Zs` (:262; w6:256) |
| `templates_stories_screen_use_template_tapped`, `templates_stories_screen_video_did_play_to_end_time` | `url` | `C2780P` (:265; w6:259), `C2794m` (:268; w6:262) |
| `AdsRevenue` (module-level, not via QmE) | `action_kind`, `action_info` | not a QmE event: `zIC/AbstractC18140qz.java:1039-1042` (also `:1082-1085`, `:1097-1100`, `:1131-1134`) |

**Export snapshot params** (`rWZ/AbstractC16719w6`, from `rWZ/C16716n` ExportSnapshot): `available_storage`, `estimated_file_size`, `file_size`, `export_format`, `export_width`, `export_height`, `export_codec`, `export_image_format`, `export_fps`, `export_quality`, `project_id`, `project_type`, `created_from_project_package`, `created_from_xml`, `project_duration`, `project_width`, `project_height`, `project_fps`, `project_background`, `has_watermark`, `project_package_id`, `project_package_sharing_format`, `layers`, `num_layers`, `num_live_shape`, `num_vector_shape`, `num_text`, `num_drawing`, `num_audio`, `num_camera`, `num_null_object`, `num_group`, `num_photo`, `num_video`, `template_pp_id_list`, `exported_with_template_toggle_on`, `has_speed_keyframes`. **Confirmed**

### 7.4 Firebase Analytics event names (`AnalyticsLog`)

Legacy free-form events built as `InterfaceC2793j.fuX(name, Bundle)` in 39 files and sent through Theirs to Firebase Analytics. Plain-literal names found (call count in brackets). Several other call sites pass mod-encrypted names. **Confirmed**

`add_layer_audio`, `add_layer_drawing`, `add_layer_element`, `add_layer_image`, `add_layer_project`, `add_layer_shape`, `add_layer_text`, `add_layer_vectordrawing`, `add_layer_video`, `add_media`(2), `adjust_z`, `camera_edit_focusblur`, `camera_edit_fog`, `colorpicker_addcolor`, `colorpicker_button_eyedropper`, `colorpicker_button_mini`, `colorpicker_button_palette`, `colorpicker_copypaste`(3), `colorpicker_toggle_alpha`, `device_caps_check_bypass`, `device_caps_check_result`, `device-mismatch`, `download_am_element`, `edit_blending_opacity`, `edit_border_and_shadow`, `edit_color_and_fill`, `edit_drawing`, `edit_effects`, `edit_live_shape`, `edit_move_and_transform`, `edit_volume`, `effect_tag_tap`, `export_begin`(5), `export_complete`(6), `export_fail`(6), `export_uniqueproject_complete`(6), `export_user_cancel`, `feed_cta_click`, `font_favorite`, `iap_click_retry`, `layer_visibility`, `myaccount_click_member_options`, `palette_adjust_hsva`(2), `palette_adjust_rgba`, `palette_edit_action`(2), `palette_edit_add_color`, `preview_zoom`, `preview_zoom_two_finger_double_tap`(2), `review2_popup_cancel`, `review2_popup_enjoy_notreally`, `review2_popup_enjoy_yes`, `review2_popup_rate_cancel`, `review2_popup_rate_no`, `review2_popup_rate_yes`, `review2_popup_show`, `share_projectpkg_begin_upload`(5), `share_projectpkg_start`, `share_projectpkg_upload_complete`(7), `share_projectpkg_upload_fail`, `text_align`, `text_font_change`, `text_font_spinner`, `text_size`, `time_remapping`. Plus `ad_impression` (§2.6).

Bundle params are event-specific; examples: `share_projectpkg_begin_upload{uploadSize, projectCount}`, `share_projectpkg_upload_fail{failReason}` ([08](08-storage-packages-backup.md)). Bundle values are stringified by Theirs before logging.

---

## Rebuild notes

**What must be preserved (only if you keep the existing backend):**
- The callable contracts in §4.1, including `result`/`reason` conventions, field names, and the `{seconds, nanoseconds}` Timestamp encoding. Shared packages and templates depend on `getProjectMetadata`, the download callable, `makeAMProjectPackageId` and `registerAMProjectPackage`.
- The Firestore read model (`account/{uid}`, `client_config/cloud_storage`, `account/{uid}/projects`) and the Storage layout ([08](08-storage-packages-backup.md)).
- Share link format `alightcreative.com/am/share/u/<uid>/p/<id>`.

**Suggested modern approach for a from-scratch rebuild (own backend):**
- One HTTP client (OkHttp or Ktor) with interceptors for auth (bearer token from your identity provider), gzip, request signing (if needed, with keys from a secure server-side exchange, not embedded), and a typed JSON layer (kotlinx.serialization).
- Replace the four BS event pipelines with one analytics abstraction: `Analytics.track(name, params)` plus pluggable sinks (product analytics, crash breadcrumbs, technical telemetry). Keep the typed-event idea (sealed classes), since it makes the catalog auditable, and generate snake_case wire names from one source of truth.
- Consent first: start with every collector disabled (as the manifest does) and enable per tracker after consent.
- Content endpoints (feed, tutorials, recommendations, templates) can be static JSON on a CDN with ETag or a content hash. The `cachedFeedHash` round trip is a hand-made ETag.
- Use Remote Config or your own settings endpoint for feature flags; do not split flags across two systems as the original does (Firebase RC plus Oracle settings).
- Force update: a `minRequiredBuild` / `minSuggestedBuild` pair from the settings endpoint, checked at startup.
- Avoid client-trusted values in requests (for example `acctTestMode`, `sig`, `benefits`); the server should derive entitlement and staff state from the authenticated identity.

## Open questions

- The exact name of the encrypted download callable (`p056Fg/afx.java:2094`) and the alternative Storage bucket (`:2088`). Both are mod-encrypted literals. (Inferred: `requestProjectDownload`, staging bucket.)
- ~~The optional enum field in the `redeemTokens` request.~~ **Resolved** from smali: it is `region`, an Amazon marketplace domain ([22 §10](22-account-iap-monetization.md)).
- Where `large_bg_watermark` and `extra_feed_content` are read (probably PairIP-protected or encrypted call sites).
- Where production Remote Config `fetch` happens.
- The Perf trace name around preview rendering (encrypted).
- Ten `QmE` event classes without `toString` (names in italics in §7.2).
- Whether `FeedActionType.survey` and `newFeaturePopup` route into the Crisper popup system ([22](22-account-iap-monetization.md)).
