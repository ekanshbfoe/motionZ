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

| Array | Item fields (`tutorial/entities/*`) |
|---|---|
| `tutorials` | `image: String`, `youtube: String`, `pos: Int`, `title: Map<lang,String>`, `desc: Map<lang,String>` |
| `tips` | `image`, `pos`, `title: Map`, `desc: Map`, `textColor` |
| `sampleProjects` | `image`, `pos`, `title: Map`, `projectLink` |

Localized maps are keyed by language code; the UI picks the device language and falls back (Inferred: to `en`).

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
| `redeemTokens` | `{campaign, gift: <giftId>, platform:"android", email, phone?, <one optional enum field lost in decompilation>}` | `{result:"success"}` or `{result:"error", reason ∈ {unauthenticated, insufficient-tokens, gift-not-found, campaign-not-found}}` | `activities/creatorprogram/redeem/fuX.java:95-143` | Confirmed (one field Unknown) |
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

| Event (logical) | `QmE.j$` class | Params | Forwarded to |
|---|---|---|---|
| *(CreatorProgramRewardRedeemed, I)* | `DAz` | reward, email, phone?, 2 longs |  |
| *(AdMobCMPConsentGathered, I)* | `I28` |  | Pico `admob_cmp_consent_gathered` |
| *(CrisperLinkOpened, I)* | `Ln` | hook, link | Pico `crisper_link_opened` |
| *(RankingSocialLinkOpened, I)* | `QhI` | socialMedia |  |
| *(CreatorProgramRewardSelected, I)* | `ci` | rewardType |  |
| *(CrisperAppInfo, I)* | `iwV` | appInfo (JSON) | Crashlytics log `crisper_app_info:` |
| *(CrisperScriptLoaded, I)* | `lej` | script | Crashlytics log `crisper_script:` (first 1000 chars) |
| *(QA/secret-menu action, I)* | `nKK` | qaType |  |
| *(CrisperEvaluate, I)* | `qf` | hook | Crashlytics log `crisper_evaluate:` |
| *(unnamed, U)* | `C18784u` | 3 booleans |  |
| AcceptCreatorProgramUseCaseError | `C18778j` | description, errorCode |  |
| AccountDeletionCompleted | `C18780n` |  | SpiderSense |
| AccountDeletionFailed | `w6` | exception | SpiderSense |
| AddLayerButtonTapped | `Wre` | projectId |  |
| AddLayerMenuTemplateTabOpened | `CN3` | projectId |  |
| AdMobCMPConsentFailed | `Ml` | errorCode, message | Pico `admob_cmp_consent_failed` |
| AnalyticsLog | `fuX` | name, bundle | Theirs→Firebase Analytics (`name`) |
| AppOpenedFromLink | `Dsr` | link, source |  |
| BlendingAndOpacityButtonTapped | `aC` | projectId |  |
| BorderAndShadowButtonTapped | `C` | projectId |  |
| CloudDownloadCancelled | `C18781o` |  | Pico `cloud_download_cancelled` |
| CloudDownloadCompleted | `qz` | isProjectOverridden | Pico `cloud_download_completed` |
| CloudDownloadFlowStarted | `Pl` |  | Pico `cloud_download_flow_started` |
| CloudDownloadRequested | `Xo` |  | Pico `cloud_download_requested` |
| CloudProjectDeleted | `eO` |  | Pico `cloud_project_deleted` |
| CloudUploadCancelled | `C18785z` |  | Pico `cloud_upload_cancelled` |
| CloudUploadCompleted | `QJ` | isProjectOverridden | Pico `cloud_upload_completed` |
| CloudUploadFailed | `l3D` | errorKind | Pico `cloud_upload_failed` |
| CloudUploadFlowStarted | `C18773c` |  | Pico `cloud_upload_flow_started` |
| CloudUploadMainButtonTapped | `s4` |  | Pico `cloud_upload_main_button_tapped` |
| CloudUploadRequested | `UGc` | requestTriggerPoint | Pico `cloud_upload_requested` |
| ColorAndFillButtonTapped | `Q` | projectId |  |
| CopyLayerTapped | `r` | projectId |  |
| Countdown24HrsPaywallMyAccountCtaTriggered | `SPz` |  |  |
| CreatorProgramClaimButtonTapped | `g9s` |  |  |
| CreatorProgramInsufficientTokensAlertShown | `afx` |  |  |
| CreatorProgramJoinButtonTapped | `Z` |  |  |
| CreatorProgramJoined | `Ew` |  |  |
| DuplicateLayerTapped | `M` | projectId |  |
| EditDrawingButtonTapped | `rv6` | projectId |  |
| EditGroupButtonTapped | `vd` | projectId |  |
| EditPointsButtonTapped | `Lu` | projectId |  |
| EditShapeButtonTapped | `C18776h` | projectId |  |
| EditTextButtonTapped | `K` | projectId |  |
| EffectAdded | `psW` | projectId, effectName, isPremiumEffect, layerType, isStandard |  |
| EffectGuideButtonTapped | `Md` | projectId, effectName |  |
| Effects3dButtonTapped | `P` | projectId |  |
| EffectsBlurButtonTapped | `C18779m` | projectId |  |
| EffectsButtonTapped | `iF` | projectId |  |
| EffectsColorAndLightButtonTapped | `yg` | projectId |  |
| EffectsDistortionWarpButtonTapped | `pO` | projectId |  |
| EffectsDrawingAndEdgeButtonTapped | `Sis` | projectId |  |
| EffectSearchButtonTapped | `Zs` | projectId |  |
| EffectsMatteMaskKeyButtonTapped | `l4Z` | projectId |  |
| EffectsMoveTransformButtonTapped | `mz` | projectId |  |
| EffectsOpacityVisibilityButtonTapped | `OU` | projectId |  |
| EffectsOtherButtonTapped | `C18782p` | projectId |  |
| EffectsProceduralButtonTapped | `O` | projectId |  |
| EffectsRepeatButtonTapped | `LEl` | projectId |  |
| EffectsTextButtonTapped | `gnv` | projectId |  |
| ElementClosed | `fg` | projectId |  |
| ElementCreated | `KH` | projectId, projectWidth, projectHeight, frameRate |  |
| ElementOpened | `Mf` | projectId |  |
| ElementPropertiesButtonTapped | `o7q` | projectId |  |
| ErrorOccurred | `xZD` | error | SpiderSense; Crashlytics recordException |
| ExportFlowCompleted | `M5` | exportSnapshot, qrCodeGenerationError | Pico `export_completed` |
| ExportFlowStarted | `YzO` | exportSnapshot | Pico `export_started` |
| ExportSaved | `QaP` | exportSnapshot | Pico `export_saved` |
| ExportShared | `FKk` | exportSnapshot | Pico `export_shared` |
| ExportSharedExternalApp | `Fl` | packageName, error |  |
| ExportUiCloseButtonTapped | `R6` |  | Pico `export_ui_close_button_tapped` |
| ExportUiScrolled | `RzR` | exportPage | Pico `export_ui_scrolled` |
| ExternalStorageAuthorizationResponseGiven | `pq` | externalStorageAuthorization, authorizationType, location, projectIds |  |
| FAQRankingButtonClicked | `kO4` |  |  |
| GetSubscriptionFailed | `hQ` | sku |  |
| GettingStartedButtonTapped | `qYU` |  |  |
| GroupLayerButtonTapped | `RGN` | projectId, layersType |  |
| HelpCenterButtonTapped | `B` |  |  |
| HomeCreateProjectPlusButtonTapped | `xuv` |  |  |
| HomeFeedPostOpened | `c7r` | link |  |
| ImportXmlCompleted | `C18783t` | numberImportsAttempted, numberImportsCompleted, importSource |  |
| ImportXmlFailed | `cA` |  |  |
| ImportXmlStarted | `g9` |  |  |
| ImportXmlTapped | `L0y` |  |  |
| JoinRankingButtonTapped | `CM` | joinRankingSource |  |
| KeyframeAdded | `crp` | projectId, layerType |  |
| KeyframeCurveAdded | `Ogx` | projectId, layerType, curveType |  |
| KeyframeCurveEdited | `DC` | projectId, layerType, curveType |  |
| LayerAdded | `T` | projectId, layerType |  |
| LayerMenuButtonTapped | `V1` | projectId |  |
| LayerParentingAdded | `oXP` | projectId, parentLayerType, childLayerType |  |
| LayerParentingButtonTapped | `U4` | projectId, layerType |  |
| ManageSubscriptionButtonTapped | `h6y` |  |  |
| MaximumQuotaAlertShown | `tI` |  |  |
| MaxResolutionCheckCompleted | `lS` | maxResolution, maxResolutionNoVideo |  |
| MdtContentLibraryCategoryItemTapped | `Pmq` | categoryId |  |
| MdtContentLibraryClosed | `mrQ` |  |  |
| MdtContentLibraryContentItemTapped | `C18777i` | contentItemId, location |  |
| MdtContentLibraryMainEditorEntryPointTapped | `Pp` | projectId |  |
| MdtContentLibraryMainEditorPresetEntryPointTapped | `N` | projectId |  |
| MdtContentLibraryTemplateTabEntryPointTapped | `IG` |  |  |
| MediaTabTapped | `FPL` | projectId |  |
| MembershipOptionsButtonTapped | `Y5` |  |  |
| MissingMediaAlertShown | `nSC` |  |  |
| MonetizationPurchaseCanceled | `ozJ` | productId, hook | Pico `monetization_purchase_canceled` |
| MonetizationPurchaseCompleted | `C18774dT` | productId, hook, numberOfSessions, isFirstPaywall, subscriptionTier, paywallType | Pico `monetization_purchase_completed` |
| MonetizationPurchasePending | `AZy` | productId, hook | Pico `monetization_purchase_pending` |
| MonetizationSubscriptionStarted | `S` |  | Theirs `subscription_started` |
| MoreSampleProjectsButtonTapped | `V` |  |  |
| MoveAndTransformButtonTapped | `Qik` | projectId |  |
| MultiLayerSelected | `z3w` | projectId, layersType |  |
| MyAccountButtonTapped | `OA` |  |  |
| NextStepsButtonTapped | `Mo` |  |  |
| OnboardingCompleted | `HcS` |  | Pico `onboarding_completed` |
| OnboardingSkipped | `VoU` |  | Pico `onboarding_skipped` |
| OnboardingStarted | `s6u` |  | Pico `onboarding_started` |
| PasteLayerTapped | `yr` | projectId |  |
| PasteStyleTapped | `eZk` | projectId |  |
| PaywallAlertDismissed | `D` | paywallType | Pico `paywall_alert_dismissed` |
| PaywallAlertShown | `W` | paywallType | Pico `paywall_alert_shown` |
| PaywallDismissed | `t6` | hook, availableProducts, withAndroidBackButton, paywallType | Pico `paywall_dismissed` |
| PaywallDismissedWithAd | `U` | hook, availableProducts, paywallType | Pico `paywall_dismissed_with_ad` |
| PaywallShown | `IE` | hook, availableProducts, paywallType | Pico `paywall_shown` |
| PlayfulUnlockFtGameStarted | `zpl` |  | Pico `playful_unlock_ft_game_started` |
| PlayfulUnlockFtUiShown | `ibE` |  | Pico `playful_unlock_ft_ui_shown` |
| PlusAddEffectButtonTapped | `DT` | projectId |  |
| PopupButtonTapped | `Sw` | hook, ctaId | Pico `popup_button_tapped` |
| PopupDismissed | `xq` | hook, withAndroidBackButton | Pico `popup_dismissed` |
| PopupShown | `rfW` | hook | Pico `popup_shown` |
| PresetApplied | `tmw` | projectId, presetId, layerType |  |
| PresetButtonTapped | `tpM` | projectId, layerType |  |
| PresetEmptyStateCrisperPopupShow | `oJ` |  |  |
| PresetExportButtonTapped | `ys8` | presetIds |  |
| PresetImportCrisperPopupShow | `jL` | projectPackageId |  |
| PresetTapped | `l` | projectId, presetId, layerType, location |  |
| ProjectClosed | `xTb` | projectId | Pico `project_closed` |
| ProjectCreated | `rrk` | projectId, projectWidth, projectHeight, frameRate, background | Pico `project_created` |
| ProjectOpened | `m8h` | projectId | Pico `project_opened` |
| ProjectPackageImported | `ya` | projectId, projectPackageId, projectType |  |
| ProjectPackageImportFailed | `Um` | projectPackageId, errorInfo |  |
| ProjectPackageImportFlowStarted | `a` | projectPackageId, projectPackageAuthorFirebaseId |  |
| ProjectPackageImportPopupDismissed | `C18771Dt` | projectPackageId |  |
| ProjectPackageImportPopupShown | `Buf` | projectPackageId, premadeContentItemId |  |
| ProjectPackageImportStarted | `MKd` | projectPackageId |  |
| ProjectPackageSaved | `nH` | exportSnapshot |  |
| ProjectPackageShared | `Lc` | exportSnapshot |  |
| ProjectPackageSharedExternalApp | `Kk1` | packageName, error |  |
| RankingEditProfileButtonTapped | `nr` |  |  |
| RankingEditProfileCompleted | `I7` |  |  |
| RankingOptOutButtonTapped | `giR` |  |  |
| RankingOptOutCompleted | `FP` |  |  |
| RankingTosPPAccepted | `g` |  |  |
| RedoButtonTapped | `H` | projectId |  |
| SavePresetButtonTapped | `op` | projectId, layerType |  |
| SeeTheRankingButtonTapped | `g62` |  |  |
| SelectAllLayersTapped | `C18772b` | projectId |  |
| SetDeviceIdUseCaseError | `rd` | description, errorCode |  |
| SettingsButtonTapped | `Il5` |  |  |
| SignInButtonTapped | `eh` | signInPosition | Pico `sign_in_button_tapped` |
| SignInCanceled | `Ji` |  | Pico `sign_in_canceled`; SpiderSense |
| SignInCompleted | `iy` | provider | Pico `sign_in_completed`; SpiderSense |
| SignInFailed | `J` | provider, exception | Pico `sign_in_failed`; SpiderSense |
| SignInPopupDismissed | `Z5b` | signInPopupType | Pico `sign_in_popup_dismissed` |
| SignInPopupShown | `qfL` | signInPopupType | Pico `sign_in_popup_shown` |
| SignInStarted | `Su` |  | Pico `sign_in_started`; SpiderSense |
| SignOutCompleted | `I` |  | SpiderSense |
| SignOutFailed | `dd` | exception | SpiderSense |
| SingleLayerSelected | `din` | projectId, layerType |  |
| SpeedButtonTapped | `afV` | projectId, layerType |  |
| SpeedKeyframeAdded | `Mje` | projectId, layerType |  |
| SubTabOpened | `bwY` | subTab |  |
| SurveyBackButtonTapped | `fhj` | hook |  |
| SurveyDismissed | `ZhI` | hook |  |
| SurveyQuestionCompleted | `yht` | hook, answerSelected, freeText |  |
| SurveyShown | `Fo` | hook |  |
| SurveyTapped | `ZX7` | hook, answerSelected |  |
| TabOpened | `C18775dc` | tab |  |
| TapsOnOtherOptions | `OB3` |  |  |
| TemplateImportClipSelectionEditorClosed | `Ch` | projectPackageId, projectId, projectType, templateEditorTriggerPoint |  |
| TemplateImportClipSelectionEditorOpened | `tQj` | projectPackageId, projectId, projectType, templateEditorTriggerPoint |  |
| TemplateImportClosed | `epX` | projectPackageId, projectId, projectType, originalMediaCount, replacedMediaCount, templateEditorTriggerPoint |  |
| TemplateImportEditorOpened | `VY8` | projectPackageId, projectId, projectType, originalMediaCount, templateEditorTriggerPoint |  |
| TemplateImportMediaReplaceButtonTapped | `tZ` | projectPackageId, projectId, projectType, originalMediaType, templateEditorTriggerPoint |  |
| TemplateImportMediaReplaced | `pIF` | projectPackageId, projectId, projectType, originalMediaType, replacedMediaType, templateEditorTriggerPoint |  |
| TemplateImportMediaSelected | `qhS` | projectPackageId, projectId, projectType, originalMediaType, templateEditorTriggerPoint |  |
| TemplateImportTimelineAccessed | `H9` | projectPackageId, projectId, projectType, originalMediaCount, replacedMediaCount, templateEditorTriggerPoint |  |
| TemplateSharingToggleOff | `cF` |  |  |
| TemplateSharingToggleOn | `e` |  |  |
| TutorialIconTapped | `wb` |  |  |
| TutorialsYoutubePostOpened | `Iuj` | link |  |
| UndoButtonTapped | `zO` | projectId |  |
| UngroupLayerButtonTapped | `qiB` | projectId, layersType |  |
| UnlinkAuthProviderCompleted | `J2L` |  | SpiderSense |
| UnlinkAuthProviderFailed | `tUY` | exception | SpiderSense |
| UserGuideButtonTapped | `Jr` |  |  |
| WatermarkRemoveButtonTapped | `f` | projectId |  |
| WatermarkTapped | `Vgd` | projectId, watermarkType |  |
| YoutubeChannelButtonTapped | `tB` |  |  |

Top-level `QmE/*.java` classes (outside the interface) form small sealed families. **Confirmed** (names) / **Inferred** (family grouping)

| Family | Classes (`toString`) | Pico / SpiderSense |
|---|---|---|
| App setup | `C2779Ml` Started, `C2795n` Completed, `C2803w6` Failed(appSetupError) | `app_setup_started/completed/errored`; SpiderSense `setup` |
| First-paywall setup | `CN3` Started, `C2784Xo` Completed, `C2790eO` Failed(firstPaywallSetupError) | SpiderSense `setup/first_paywall` |
| Settings / subscriptions fetch | `C2805z` Started, `I28` Completed(description), `Wre` Failed(reason) | SpiderSense `settings_download_failed`, `subscriptions` |
| Export operation | `C2772C` Started, `Dsr` Completed, `fuX` Canceled, `C2787aC` Failed (exportFormat, projectIds[, exception]) | `export_operation_*` (`export_format`); SpiderSense `export/export_operation` |
| Save operation | `C2781Pl` Started, `C2796o` Completed, `C2798qz` Failed | SpiderSense `export/save` |
| Home screen | `UGc` Shown, `C2801u` Refreshed, `afx` CreateNewProjectTapped, `C2785Z`/`C2773Ew`/`nKK` GetStartedWith{Project,Template,Tutorial}Tapped, `DAz` ProjectOpened, `C2775Ln` TemplateCircleTapped(tag), `lej` ViewAllProjectsTapped, `iwV` ViewAllTemplatesTapped | `home_screen_*` |
| Templates gallery | `C2797qf` Shown, `C2788c` Refreshed, `l3D` LoadMoreTapped(page), `C2783QJ` AllTemplatesFilterTapped, `C2800s4` SavedTemplatesFilterTapped, `SPz` TemplateFilterTapped(tag), `C2782Q` TemplateCircleTapped(tag), `C2789ci` TemplateTapped(url), `C2799r` TemplateFavoriteToggled(url,isFavorite), `g9s` ViewYourTemplatesTapped | `templates_gallery_screen_*` |
| Template stories (reels) | `C2774K` Reels(style) shown, `C2777M` Back, `C2802vd` Next, `C2776Lu` Previous, `psW` SwipedDownToSeeNext, `C2778Md` SwipedUpToSeePrevious, `C2791h` SeeAllSavedTemplatesTapped, `C2786Zs` TemplateFavoriteToggled, `C2780P` UseTemplateTapped(url), `C2794m` VideoDidPlayToEndTime(url), `rv6` DismissedAfterWatchingLastVideo | `templates_stories_screen_*` |

### 7.3 Pico wire events

Event names and parameter keys exactly as sent (`p366jg/AbstractC15258w6.java`, `p366jg/AbstractC15257n.java`). **Confirmed**

| Wire name | Params |
|---|---|
| `admob_cmp_consent_failed` | `error_code`, `message` |
| `admob_cmp_consent_gathered` | |
| `app_setup_started` / `app_setup_completed` | |
| `app_setup_errored` | `app_setup_error` |
| `cloud_download_flow_started`, `cloud_download_requested`, `cloud_download_cancelled`, `cloud_project_deleted`, `cloud_upload_flow_started`, `cloud_upload_main_button_tapped`, `cloud_upload_cancelled` | |
| `cloud_download_completed`, `cloud_upload_completed` | `is_project_overridden` |
| `cloud_upload_failed` | `error_kind` |
| `cloud_upload_requested` | `request_trigger_point` |
| `crisper_link_opened` | `hook`, `link` |
| `export_started`, `export_saved`, `export_shared` | export snapshot (below) |
| `export_completed` | export snapshot + `qr_code_generation_error` |
| `export_operation_started/completed/cancelled/failed` | `export_format` |
| `export_ui_close_button_tapped` | |
| `export_ui_scrolled` | `export_page` |
| `monetization_purchase_completed` | `product_id`, `hook`, `number_of_sessions`, `is_first_paywall`, `subscription_tier`, `available_products`, `paywall_type` |
| `monetization_purchase_canceled`, `monetization_purchase_pending` | `product_id`, `hook` |
| `onboarding_started`, `onboarding_completed`, `onboarding_skipped` | |
| `paywall_shown`, `paywall_dismissed_with_ad` | `hook`, `available_products`, `paywall_type` |
| `paywall_dismissed` | `hook`, `available_products`, `with_back_button`, `paywall_type` |
| `paywall_alert_shown`, `paywall_alert_dismissed` | `paywall_type` |
| `playful_unlock_ft_ui_shown`, `playful_unlock_ft_game_started` | |
| `popup_shown` | `hook` |
| `popup_button_tapped` | `hook`, `cta_id` |
| `popup_dismissed` | `hook`, `with_back_button` |
| `project_created` | `project_id`, `project_width`, `project_height`, `frame_rate`, `background` |
| `project_opened`, `project_closed` | `project_id` |
| `sign_in_button_tapped` | `position` |
| `sign_in_started`, `sign_in_canceled` | |
| `sign_in_completed` | `provider` |
| `sign_in_failed` | `provider`, `error_info` |
| `sign_in_popup_shown`, `sign_in_popup_dismissed` | `sign_in_popup_type` |
| `home_screen_shown`, `home_screen_refreshed`, `home_screen_create_new_project_tapped`, `home_screen_get_started_with_{project,template,tutorial}_tapped`, `home_screen_project_opened`, `home_screen_view_all_{projects,templates}_tapped` | |
| `home_screen_template_circle_tapped` | `tag` |
| `templates_gallery_screen_{shown,refreshed,all_templates_filter_tapped,saved_templates_filter_tapped,view_your_templates_tapped}` | |
| `templates_gallery_screen_load_more_tapped` | `page` |
| `templates_gallery_screen_template_circle_tapped` | `tag` |
| `templates_gallery_screen_template_filter_tapped` | `tag`, `is_enabled` |
| `templates_gallery_screen_template_tapped` | `url` |
| `templates_gallery_screen_template_favorite_toggled` | `url`, `is_favorite` |
| `templates_stories_screen_shown` | `style`, `tag` |
| `templates_stories_screen_{back,next,previous}_button_tapped`, `_see_all_saved_templates_tapped`, `_swiped_down_to_see_next`, `_swiped_up_to_see_previous`, `_dismissed_after_watching_last_video` | |
| `templates_stories_screen_template_favorite_toggled` | `url`, `is_favorite` |
| `templates_stories_screen_use_template_tapped`, `templates_stories_screen_video_did_play_to_end_time` | `url` |
| `AdsRevenue` (module-level, not via QmE) | `action_kind`, `action_info` |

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
- The optional enum field in the `redeemTokens` request; decompilation emptied the `if` body (`redeem/fuX.java:140`).
- Where `large_bg_watermark` and `extra_feed_content` are read (probably PairIP-protected or encrypted call sites).
- Where production Remote Config `fetch` happens.
- The Perf trace name around preview rendering (encrypted).
- Ten `QmE` event classes without `toString` (names in italics in §7.2).
- Whether `FeedActionType.survey` and `newFeaturePopup` route into the Crisper popup system ([22](22-account-iap-monetization.md)).
