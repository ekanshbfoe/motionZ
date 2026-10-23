# 22. Account, IAP, entitlements and monetization

This document explains how Ultra Motion 6.6.6 (stock Alight Motion 5.0.273 build 1028425 with a mod layer) models accounts, licences, entitlements, paywalls, ads and feature gates. It is written to help design the rebuild's own account and monetization layer. It records structure and data contracts only. It gives no instructions for bypassing licence checks, purchase verification or ads. Secrets such as ad-unit IDs, SDK keys and API keys exist in configuration, but their values are not recorded here.

## Scope & sources

| Area | Primary sources (paths relative to `analysis/ultra-motion-6.6.6/`) |
|---|---|
| IAP manager | `jadx/sources/com/alightcreative/account/C7428n.java` (4,223 lines), interface `jadx/sources/kgE/fuX.java` |
| Backend and middleware | `jadx/sources/com/alightcreative/account/IAPBackend.java`, `IAPMiddleware.java` |
| Licence and SKU model | `account/{LicenseInfo,BackendLicenseInfo,LicenseType,LicenseStore,IAPItemType,PurchasePeriod,SKUInfo,CachedSkuInfo,AccountDoc,Campaigns,CreatorProgram,RankingProgram,SocialsData,CloudStorage*,CloudBenefitValues,AbstractC7415C,AbstractC7430qz,C7429o}.java` |
| Entitlement bits | `jadx/sources/kgE/EnumC15408K.java`, `apktool/smali_classes8/kgE/K.smali` (static initialiser) |
| Monopoly (Bending Spoons billing) | `jadx/sources/p230YV/*`, `jadx/sources/cd/g9s.java` |
| Paywalls | `jadx/sources/com/alightcreative/monetization/**`, `jadx/sources/p336f/*` |
| Paywall Compose UI | `jadx/sources/p165R5/*` (state), `p022D/*`, `mb8/*`, `pTd/*`, `pBD/*`, `Zd1/*`, `p344g8/*`, `p400o/*`, `p333eo/*`, `p465wJ/*` (§6.5) |
| Remote settings | `jadx/sources/com/alightcreative/monorepo/settings/*`, `jadx/sources/nYs/*` |
| Crisper decision script | `apktool/assets/crisper/mnt.js` (script version 8.10.0), Java side `jadx/sources/xAo/*` |
| Rewarded unlock and gates | `jadx/sources/p154Q/*`, `jadx/sources/p094JK/*`, `jadx/sources/xhQ/I28.java`, `jadx/sources/fVJ/C14440Ml.java` |
| Ads | `jadx/sources/NuI/*`, `ScC/*`, `aui/fuX.java`, `p404oP/fuX.java`, `com/bendingspoons/adorable/**`, `com/applovin/mediation/adapters/**` |
| Sign-in | `jadx/sources/PJ9/DAz.java`, `p466wQ/AbstractC17607j.java` |

Related docs, linked rather than repeated:

- [03](03-startup-and-di.md): the DI graph, `MonetizationInitializer`, `CrisperInitializer` and `MonorepoInitializer`.
- [04 §8.3–8.5, §8.12](04-onboarding-home-projects.md): the My Account, Manage Account, delete-account, Edit Profile and creator program screens.
- [08](08-storage-packages-backup.md): the account and IAP preferences and the `unlock_feature` Room table.
- [09 §3.4](09-effects-xml-format.md): the 81 member effect IDs and the staff flag.
- [23](23-backend-network-analytics.md): the wire format of every Firebase callable, the Firestore documents, Remote Config and the analytics events.
- [24](24-protection-and-mod.md): the PairIP and mod layers.

---

## 1. Architecture overview

```mermaid
flowchart LR
  subgraph Sources of truth
    FS[(Firestore account/&lt;uid&gt;)]
    CF[(Firestore client_config/cloud_storage)]
    FN[Firebase callables<br/>getIAPSkus · getAccountStatusAndLicenses<br/>verifyPurchase · userSessionBegan]
    GP[Google Play Billing<br/>via BS Monopoly]
    OR[BS Oracle settings<br/>AlightSettings]
  end
  FN --> MW[IAPMiddleware]
  MW --> IAP[IAPManager C7428n]
  FS --> IAP
  CF --> IAP
  GP --> MON[Monopoly p230YV.Wre] --> IAP
  IAP --> PS[PurchaseState C7429o<br/>activeBenefits, activeLicenses, …]
  PS --> OBS[observers kgE.Sis]
  PS --> CR[Crisper context<br/>active_benefits]
  OR --> CR
  CR -->|actions| ACT[paywall · ad · popup · survey · navigate · unlock_pro_features]
  ACT --> PW[PaywallActivity / StackedOffersPaywallActivity]
  ACT --> ADS[AdOrable: AdMob or AppLovin MAX]
  ACT --> UNL[RewardedAdUnlockUseCase → Room unlock_feature]
  PS & UNL --> GATES[Feature gates and export blockers xhQ.I28]
```

**Layers (Confirmed):**

1. **Backend contract.** Four Firebase callables in `IAPBackend` handle SKUs, licences, purchase verification and session start. A Firestore document `account/{uid}` carries the licences the server has granted. **Monopoly**, a Bending Spoons SDK wrapping Google Play Billing, makes purchases and reports purchase state.
2. **IAPMiddleware.** A thin adapter. It builds the request DTOs, tracks server time (`msTime`) and throttles `userSessionBegan`.
3. **IAPManager (`C7428n`, interface `kgE.fuX`).** The single source of entitlement truth. It merges account licences, verified local purchases and Monopoly state into an immutable `PurchaseState` and notifies observers.
4. **Decision engine.** Crisper runs the `mnt.js` script (or a remote override) in V8. For each UI **hook** it decides whether to show a paywall, a popup, an ad or a survey, or nothing at all. Injet is a Bending Spoons web-based alternative, switched on by a setting.
5. **Gates.** UI panels, the effect browser, the export checker and the watermark options read `activeBenefits` plus per-project rewarded unlocks.

---

## 2. Entitlement model

### 2.1 Benefit bits: `Benefit (kgE/EnumC15408K)`

Each value has a wire name, which is the string used in backend licences and SKUs, and a bit value. Values are listed in declaration order (`apktool/smali_classes8/kgE/K.smali:57-213`). **Confirmed**

| # | Enum | Wire name (`m77109J2`) | Bit (`m77110nr`) | Crisper name (`xAo/Wre.m84567n`) | UI label (`res/values/strings.xml`) | Where it is consumed |
|---|---|---|---|---|---|---|
| 0 | RemoveWatermark | `RemoveWatermark` | 1 | `remove_watermark` | "• Remove Watermark" | Watermark options (§7) |
| 1 | PremiumFeatures | `PremiumFeatures` | 2 | (mapped, value not read) | "• Premium Features" | Labels only. Not part of either tier set |
| 2 | MemberEffects | `MemberEffects` | 4 | `member_effects` | "• Membership Effect Pack" | 81 member effects ([09 §3.4](09-effects-xml-format.md)), export blockers |
| 3 | ProjectPackageSharing (obf `f102824g`) | `ProjectPackageSharing` | 8 | `project_package_sharing` | "• Project Package Sharing" | Package share and import (`p056Fg/afx.java:1604`, `UO6/C3218Md.java:371`) |
| 4 | FutureMemberFeatures | `FutureMemberFeatures` | 16 | `future_member_features` | "• Future Members-Only Features" | Labels only |
| 5 | InfiniteProjectSharing | `InfiniteProjectSharing` | 32 | `infinite_project_sharing` | "• Infinite Project Package Sharing" | Labels. Not in the tier sets |
| 6 | AdvancedEasing | `AdvancedEasing` | 64 | `advanced_easing` | "• Advanced Easing" | Easing panel `f0P/C13965P`, export blockers |
| 7 | LayerParenting | `LayerParenting` | 128 | `layer_parenting` | "• Layer Parenting" | `f0P/C14173gn`, export blockers |
| 8 | CameraObjects | `CameraObjects` | 256 | `camera_objects` | "• Camera Objects" | Camera element, export blockers |
| 9 | CloudStorageLow | `CloudStorageLowTier` | 512 | `cloud_storage_low` | "• Cloud storage (%1$s)" | Cloud quota tier 1 |
| 10 | CloudStorageHigh | `CloudStorageHighTier` | 1024 | `cloud_storage_high` | same | Cloud quota tier 2 |

Helpers in `account/AbstractC7415C.java`:

- `m49692O(benefits)` ORs the bits into a `long` mask.
- `m49693n(benefits)` returns the cloud tier: 2 if High, 1 if Low, otherwise 0. **Confirmed**

Benefit strings are parsed by exact name match. Unknown names are dropped silently (`AbstractC7415C.java:186-205`), with one exception: Moshi's `LicenseBenefitAdapter` throws on them. **Confirmed**

### 2.2 Membership tiers

`EnumC15408K` has two companion sets, built in the smali static initialiser (`K.smali:237-263`):

| Set | Members | Meaning |
|---|---|---|
| `STANDARD` (`j.m77111n()`, field `J2`) | RemoveWatermark, MemberEffects, AdvancedEasing, FutureMemberFeatures, ProjectPackageSharing, CameraObjects, LayerParenting, CloudStorageLowTier | "Premium" (Pro) |
| `ULTRA` (`j.m77112rl()`, field `r`) | STANDARD + CloudStorageHighTier | "Premium Ultra" (Pro with high cloud tier) |

The tiers are derived, never stored. In the Pico user properties, `is_premium_user` is true when `activeBenefits ⊇ STANDARD`, and `is_premium_ultra_user` is true when `activeBenefits ⊇ ULTRA` (`td9/C17189vd.java:196-199`). **Confirmed**

Elsewhere the app treats **any** non-empty `activeBenefits` as "has a membership". For example, `mnt.js` routes non-members, members and `cloud_storage_high` holders through different hook trees (§5.4). **Confirmed**

Benefits a licence carries come from the backend per SKU and per licence. The client hard-codes no SKU → benefit mapping. The "Premium Lite" naming on paywall cards is a cosmetic remote setting (`cloud_cards_and_playful_use_premium_lite_names`). **Confirmed / Inferred** (naming)

### 2.3 Staff flag

`IAPManager.isStaffUser()` (`kgE.fuX.mo49881rl`, implemented at `C7428n.java:4195`) returns `f63820Z`:

- The field starts as **true** (`:2948`).
- On each auth change it is reset to `AbstractC17607j.m84199n(auth)`, which checks for a signed-in user with a verified email on an `@alightmotion.com`, `@alightcreative.com` or `@bendingspoons.com` domain (`:4035`, [09 §3.4](09-effects-xml-format.md)).

It does two things:

- **Effect parsing:** it reveals internal and experimental effects.
- **IAPMiddleware:** it enables sending the `acctTestMode` preference (dev "sign-in simulation") instead of the literal `"normal"` (`IAPMiddleware.java:285-288`, `:4036`).

It grants **no** benefits. **Confirmed**

### 2.4 Licence and SKU data contracts

| Type | Fields | Notes |
|---|---|---|
| `LicenseType` | `subscription`, `pass`, `promotional` | Wire ids (`LicenseType.java`) |
| `LicenseStore` | `google_play_store`, `apple_app_store`, `none` | A null store maps to `none` |
| `IAPItemType` | `sub`, `pass`, `consumable`, `item` | `item` → licence type Promotional; `consumable` → no licence (`AbstractC7415C.m49694nr`) |
| `PurchasePeriod(unit, count)` | Unit = Year, Month, Day, Hour, Minute, Week. Constants ONE_WEEK, ONE_MONTH, ONE_YEAR | Parsed from `"<n><U>"`: D/d, W/w, M/m, Y/y, H/h, I/i (minutes) (`AbstractC7415C.m49695rl`) |
| `BackendLicenseInfo` (Firestore/JSON) | valid?, type?, store?, productId?, autoRenewing?, orderNumber?, period? (string), label? (map locale→text), details? (map), expires? (ms), benefits? (string list) | All nullable |
| `LicenseInfo` (client) | valid, type, store, productId, autoRenewing, orderNumber, period?, expires?, benefits:Set | Converted by `AbstractC7415C.m49696t`. An unknown type or store drops the licence |
| `SKUInfo` | type, period, sku, expires (duration ms), benefits | From `getIAPSkus` |
| `CachedSkuInfo` | skus: List<SKUInfo> | JSON in pref `skuList` |
| `AccountDoc` (Firestore `account/{uid}`) | documentFormatVersion (long, must be ≥1), accountCreated (Timestamp), licenses: List<BackendLicenseInfo>, campaigns: Campaigns, cloud: CloudStorageStatus | `AccountDoc.java` |
| `Campaigns` | creatorProgram: CreatorProgram, creatorRankingProgram: RankingProgram | |
| `CreatorProgram` | tokenCount (double), downloadCount (long) | |
| `RankingProgram` | status (string), rank (Integer?), downloads (int), socials: SocialsData | |
| `SocialsData` | tiktok?, instagram?, youtube? | |
| `CloudStorageStatus` | allowedStorage, usedStorage, availableStorage (bytes) | |
| `CloudStorageConfig` (Firestore `client_config/cloud_storage`) | benefitValues: CloudBenefitValues(highTier, lowTier, default) | Quota per tier, shown on licence cards (`activities/VCI.java:317-335`) |

A licence is **active** when `valid && !(expires != null && expires < serverNow) && benefits.isNotEmpty()` (`C7428n.java:2617-2622`). Here `serverNow = max(lastServerMsTime, System.currentTimeMillis())` (`:4107`). Because the client clock is clamped from below, rolling the clock back cannot extend a licence. **Confirmed**

### 2.5 `PurchaseState (account/C7429o)`

`PurchaseState` is an immutable snapshot published to observers (`kgE/Sis.java`; a weak-reference observer list, updated on the main dispatcher only when the value changes):

| Field | Type | Meaning |
|---|---|---|
| activeBenefits | Set<Benefit> | Union of the benefits of all active licences |
| activeLicenses | List<LicenseInfo> | |
| availablePurchases | Map<sku, AvailablePurchase> | `kgE/C15429j`: sku, skuTitle, skuDescription, itemType, trialDays, period, price, priceAmountMicros, priceCurrencyCode, introPeriod?, introPrice?, introPriceAmountMicros? |
| queryState | `kgE/EnumC15421Zs`: None, Busy, Failed, Success | Derived from the task tracker (§3.3) |
| accountSignedIn | bool | |
| accountInfoSource | `kgE/Wre`: None, Cache, Server | |
| accountCreated | Long? | |
| errors | List<Throwable> | Rendered as `"<code>[-E<sub>]: <message>"` with a NoNetwork variant (`kgE/Sis.m77116KN`) |
| pendingPurchases | List<PastPurchase> | `kgE/psW`: sku, store, itemType, period, priceAmountMicros, currency, price |
| isEligibleToFreeTrial | bool | |

`IAPManager` also exposes these flows: account creator program (`mo49872XQ`), ranking program (`nr`), cloud status (`o`), cloud benefit values (`Z`), signed-in (`ck`), eligible-to-free-trial (`WPU`) and uid (`getUid`).

Note: `ck()` is the **signed-in** flag (`C7428n.java:4034`, `f63805Ik ← firebaseUser != null`), not "premium". [02](02-manifest-and-components.md) calls it premium. The link-import path in fact asks for sign-in. **Confirmed**

---

## 3. IAP manager (`IAPManager (account/C7428n)`)

### 3.1 Dependencies

The constructor (`C7428n.java:2914`) takes: IAPMiddleware, Crisper, Monopoly (`p230YV.Wre`), PurchaseBillingManager (`cd/g9s`), SetDeviceIdUseCase (`p435rO/C16701n`), IsEligibleForFreeTrialUseCase (`Zzk/InterfaceC3815j`), GetAlightSettingsUseCase and EventLogger. **Confirmed**

### 3.2 Lifecycle

| Entry (interface method) | Behaviour | Evidence |
|---|---|---|
| `init()` (`n`), called by `MonetizationInitializer` | Main-thread check, run once. Registers a network-state callback (on reconnect: re-run tasks, re-verify if a purchase flow is pending). Calls `refreshPurchaseState` and `fetchSkus` (`mUb`), starts the **Monopoly purchase-state collector** and a second collector (`s4`) | `:4135-4162` |
| `onAuthChanged(auth)` (`O`) | Detaches the Firestore listeners. Sets signedIn, the staff flag, middleware test mode and uid. Re-runs `p0N`. If signed in: `D76(uid)` (`userSessionBegan`), marks the `GetAccountDocument` task busy, and listens to `account/{uid}`. If signed out: pushes `is_creator_program_active=false` to Crisper and clears the creator, ranking and cloud flows. Always listens to `client_config/cloud_storage` | `:4019-4069` |
| `onActivityCreate` / `onActivityResume` | Re-query. On resume, if a subscription was just bought, shows the dialog "Welcome / You are now an Alight Motion member! Please check My Account for details." (`HI`), then clears the flag | `:3969-3976`, `strings.xml:1952-1953` |
| `fetchAvailablePurchases(productIds, type=Subscription)` (`J2`) | Skips SKUs already fetched. Otherwise queries Monopoly for prices and trials (task `FetchAvailablePurchase`) | `:3985-4000` |
| `refreshPurchaseState` (`qie`), `retryAllFailedIAPTasks`, `clearAndRefreshIAPStatus` (`xMQ`), `updatePurchasesFromGooglePlay` (`S`), `mo49882t`, `KN` | Variants of "re-run the pipeline". `xMQ` also resets the middleware session cache | `:4072-4212` |
| `awaitReady` (`r`) | Suspends until the first state is computed. Crisper waits on it before evaluating any hook (`xAo/I28.java:514`) | `:4188` |

### 3.3 Task tracker

`C7428n$Ml` (`:508-686`) is a static registry of named tasks. Each has a state (`w6`: None, Success, Failure), an in-flight counter and errors:

| Task | Initial state | Counts toward "required" |
|---|---|---|
| GetSkuList | Success | no |
| GetAccountDocument | None | yes |
| GetCloudConfig | None | yes |
| VerifyPurchases | Success | no |
| FetchAvailablePurchase | Success | no |

`queryState` (`m49862y`, `:3891-3961`) works as follows:

- **Busy** if any task is in flight, a purchase is being made, or Google Play purchases are being updated.
- Otherwise **Failed** if any task failed.
- Otherwise **None** if any task is not Success.
- Otherwise **Success**.

When signed out, only the required tasks count. **Confirmed**

### 3.4 Computing active licences

JADX failed on all three methods of this pipeline (region overflow, not PairIP). They were re-read from smali (`apktool/smali_classes3/com/alightcreative/account/n.smali`). **Correction:** `m49855uG` is **not** `computeActiveLicenses`. The log lambdas name the methods:

| JADX name | smali | Role (log tag) | Lines |
|---|---|---|---|
| `m49855uG` | `uG` | `computePurchaseStateAndNotifyObservers` | `:3855-4364` |
| `m49821UF` | `UF` | `computeActiveLicenses` | `:2444-2773` |
| `m49793EN` | `EN` | `verifyPurchases` (called from `refreshPurchaseStateInternal` = `Fp`) | `:575-1100`, `Fp` `:1138-1530` |

The rules below are **Confirmed (smali)**. They are given at the level a rebuild needs for its own entitlement model.

**Inputs**

- *Store purchases* (`Fp`, `:1290-1511`): Monopoly's purchase list is split by `purchaseState`. `PENDING` purchases only feed `PurchaseState.pendingPurchases` (field `U`, the SKU ids). All other states (`PURCHASED`, `UNSPECIFIED_STATE`) with a non-null `productId` go into `wTp: Map<productId, Purchase>` (the last one wins per SKU), logged as "validLocalPurchases". Then the flag `s7N` ("first store query done") is set, and `verifyPurchases(wTp.values)` runs.
- *Verification results* (`EN`): for each purchase whose SKU is in the SKU list (`Aum(sku)`; unknown SKUs are skipped), it first tries the local record: if `Persist.verifiedPurchaseExpirationTime[sku] > serverNow` **and** `Persist.verifiedPurchaseUid[sku] == (currentUid ?: "")`, the result is `Verified(expiry)` with no network call (`:812-910`). Otherwise it calls `IAPMiddleware.aYN(purchase, skuInfo)` (server verification, `:931`). `Verified(expiryMs)` is stored in `nY[purchaseToken]`. The "not verified" result (`account/qz$j`) adds the token to the set `nHg` and records an `AppError` on the `VerifyPurchases` task. A thrown error also records an `AppError`. The method returns whether any server call was made.
- *Account licences* (`n7b`, `:3432-3501`): if signed in **and** the account licences were loaded for the current uid (`fD == uid`), it uses `iF`, which comes from the Firestore `account/{uid}` snapshot or from the 15-day licence cache. If signed in for a different uid, the list is empty. If signed out, it uses `g`, the licence list returned by the middleware call `getAccountStatusAndLicenses` (`n$g9s`), or an empty list.

**Local licence construction** (`H`, `:1629-1810`). For each store purchase:

```text
sku = skuList[purchase.productId] ?: return null
type = licenseTypeOf(sku.type) ?: return null            # consumable → no licence; item → Promotional
LicenseInfo(valid = true, type, store = GooglePlayStore, productId = sku.sku,
            autoRenewing = purchase.isAutoRenewing, orderNumber = purchase.orderId,
            period = sku.period, expires = nY[purchase.purchaseToken]?.expiryMs,   # null until verified
            benefits = sku.benefits)
```

**Merge** (`UF`, `computeActiveLicenses`):

```text
local          = wTp.values.mapNotNull(H)                          # "localLicenses"
activeAccount  = n7b().filter(isActive)                            # "activeAccountLicenses"
activeLocal    = local.filter(isActive)                            # "activeLocalLicenses"
dedupedLocal   = activeLocal.filter { l -> activeAccount.none { a -> a.orderNumber != null && a.orderNumber == l.orderNumber } }
return activeAccount + dedupedLocal                                # "allActiveLicenses" (account licences first)
```

`isActive` is the predicate in §2.4 (`account/n$j.t`/`nr`: `valid && !(expires != null && expires < serverNow) && benefits.isNotEmpty()`, with `serverNow = IAPManager.az()`). Precedence: an account licence replaces a local licence **only when both are active and carry the same order number**. A local licence whose order matches an *expired* account licence stays. There is no per-SKU or per-benefit precedence; benefits are a plain union. Expiry handling: account licences use the server's `expires`. Local licences use the server-verified expiry (from the middleware or the uid-bound local record). An unverified local purchase has `expires = null` and so never expires on the client while the store still reports it. The rejection set `nHg` is **not** consulted by the merge. A rebuild should make server verification authoritative instead (Rebuild note 2).

**Publish** (`uG`, `computePurchaseStateAndNotifyObservers`):

1. Re-entrancy guard: if a computation is already running (field `v`), return at once. The call is dropped, not queued. The guard is cleared in `finally`.
2. `licences = computeActiveLicenses()`. `activeBenefits = licences.flatMap { it.benefits }.toSet()`.
3. Only after the first store query (`s7N`): push `active_benefits` to Crisper and analytics (`LPV`), and complete the `awaitReady` deferred (`rV9`).
4. `availablePurchases` = `isEligibleToFreeTrial ? trialOffers + regularOffers : regularOffers` (maps `X` and `e`; trial offers are the base plans with a free-trial phase, `:4600-4745`). With Kotlin `Map.plus`, a regular entry wins on a key clash.
5. `pendingPurchases` = the SKU info of each `PENDING` SKU in `U`. `errors` = the errors of the tasks that count for the current sign-in state (§3.3). Then `PurchaseState(activeBenefits, licences, availablePurchases, queryState, signedIn, accountInfoSource, Persist.accountCreated, errors, pendingPurchases, isEligibleToFreeTrial)` is published through `kgE/Sis.ck`.

The licence cache (`Persist.licenseInfo` JSON) is written by `uQ(licences, uid)` (`n.smali:4366-4414`), which also sets `iF`, `fD` and `accountInfoSource`. It runs when account licences arrive (Firestore snapshot `n$Wre` via `QZ6`), not in these three methods.

**Caches** (preferences, [08](08-storage-packages-backup.md)):

- **Licence cache:** valid when `licenseCacheVersion == 1`, `accountInfoCacheDate` is within **15 days** (1,296,000,000 ms) and `licenseUid` equals the current uid (`:3314`). It feeds `accountInfoSource = Cache` until the server answers.
- **SKU cache:** reused when non-blank, same uid, younger than **1 h** (`f63799D = 3600000`) and the same build code 1028425 (`:885`). It is written at `:980-987`.

**Confirmed**

### 3.5 Account document handling

The `account/{uid}` snapshot is handled by `C7428n$Wre`, `:1188-1483`.

- **Valid** (exists and `documentFormatVersion ≥ 1`):
  1. Deserialise `AccountDoc`. Set the `accountCreated` pref.
  2. Convert the licences and drop the expired ones.
  3. Store them as account licences (`uQ`). Push `is_creator_program_active=true` to Crisper.
  4. Publish `campaigns.creatorProgram`, `campaigns.creatorRankingProgram` (mapped) and `cloud`.
- **Invalid or missing:** call `userSessionBegan(expectedAccountVersion=1)` **once** per process (`f63824eF`). This asks the backend to create or upgrade the document; the listener then fires again.
- **Middleware result codes** map to errors on the GetAccountDocument task (`account/IAPMiddleware$n`):

  | Result | Error |
  |---|---|
  | SUCCESS | none |
  | ERROR | `IAPAccountDocError` |
  | TRANSIENT_ERROR | `IAPAccountDocTransientError` |
  | UNKNOWN or NOT_SIGNED_IN | `IAPAccountDocLogicError` |
  | THROTTLED | `IAPAccountDocThrottled` |

**Confirmed**

### 3.6 IAPMiddleware

| Method | Callable | Request built | Response handling | Evidence |
|---|---|---|---|---|
| `getSkus(apiVersion, iaptest, acctTestMode)` (`gh`) | `getIAPSkus` | `SKUInfoRequest(apiVersion, iaptest, acctTestMode)` | Records `msTime` as server time (pref `latestServerTimeMillis`). Maps each `SkuInfo{type, period, sku, expires, benefits, can_purchase, main_option, show, default_priority}` to `SKUInfo`, dropping unknown types or periods | `IAPMiddleware.java:558-652` |
| `getAccountStatusAndLicenses(acctTestMode)` (`xMQ`) | `getAccountStatusAndLicenses` | `AccountStatusRequest(acctTestMode, platform="android", amVersionCode, amVersionName, amBuildCode=1028425, amBuildName="5.0.273.1028425", appInstance, appDay)` | Records `msTime`. Returns licences plus `accountCreatedMillis` | `:660-718` |
| `verifyPurchase(purchase, sku)` (`aYN`) | `verifyPurchase` | `VerifyPurchaseRequest(productId, token, skuType = "subs" or "inapp", orderId)` | `status:"success"` → store expiry and uid per SKU, return `Verified(expiryTimeMillis)`. `"invalid-token"` → `InvalidToken`. Anything else → `IAPVerifyPurchaseError` | `:382-449` |
| `userSessionBegan(expectedAccountVersion, acctTestMode)` (`ck`) | `userSessionBegan` | `UserSessionBeginRequest(expectedAccountVersion, acctTestMode, platform, versions…, appInstance, appDay)` | Returns NOT_SIGNED_IN without a uid. A non-transient response is cached per uid. Throttle: a call is refused while `now - lastCall < n² s` (n = call count). Result `success`, `error` or `transient-error`, otherwise UNKNOWN | `:458-555` |

The full DTOs, including `VerifyPurchaseResponse{status, source, cached, msTime, startTimeMillis, expiryTimeMillis, autoRenewing, cancelReason, valid, accountLinkStatus, testPurchase}`, are in [23](23-backend-network-analytics.md). The callables come from a pre-warmed pool (log tag `FFuncPool`, `IAPBackend.java:3430-3457`). **Confirmed**

### 3.7 Purchase flow (Monopoly)

```mermaid
sequenceDiagram
  participant UI as Paywall VM (monetization/ui/I28)
  participant PBM as PurchaseBillingManager cd/g9s
  participant MON as Monopoly (p230YV.Wre)
  participant IAP as IAPManager C7428n
  participant BE as verifyPurchase / account doc
  UI->>PBM: purchase(activity, AvailablePurchase, hook, paywallType…)
  alt Subscription
    PBM->>MON: subscribe(activity, sku, replace=DIFFERENT_ID, proration default WITH_TIME_PRORATION)
  else Pass / item
    PBM->>MON: purchase(activity, sku)
  end
  MON-->>PBM: PURCHASED / USER_CANCELLED / PENDING
  PBM-->>UI: analytics (purchase, cancel, pending events)
  MON-->>IAP: purchase-state flow (PURCHASED, USER_CANCELLED, ERROR, UNDEFINED, PENDING)
  IAP->>IAP: subscription bought → set welcome flag, refresh free-trial eligibility
  IAP->>BE: refresh purchase state (verify local purchases, re-read licences)
  BE-->>IAP: licences → PurchaseState
```

Monopoly types:

- `PurchaseResult (p230YV/fuX)`: PURCHASED, USER_CANCELLED, PENDING.
- `MonopolyPurchaseState (p230YV/Dsr)`: PURCHASED, USER_CANCELLED, ERROR, UNDEFINED, PENDING.
- `Purchase (p230YV/C3686o)`: orderId, packageName, productId, purchaseTime, purchaseToken, state (PENDING, PURCHASED, UNSPECIFIED_STATE), isAcknowledged, autoRenewing.
- `ProrationMode (p230YV/EnumC3676Pl)`.
- `RestoreResult (EnumC3681Xo)`: CONNECTION_ERROR, RESTORED, NOTHING_TO_RESTORE.
- `UserInfo (p230YV/C3677QJ)` from Oracle: isFreeUser, activeSubscriptionIds, activeNonConsumableIds, activeBundleSubscriptions (`BundleSubscription{features, expiry, productId, planId}`), availableConsumableCredits, otherActiveSubscriptions (`{id, vendor}`).
- `MonopolyError(code, message)` (`p230YV/CN3`).

The state collector is at `C7428n.java:1611-1846` and the billing manager at `cd/g9s.java:100-200`. **Confirmed**

"Manage subscription" opens `https://play.google.com/store/account/subscriptions?sku=<sku>&package=com.alightcreative.motion` (PaywallActivity). The My Account timed-discount card (`cd/C7347u`, state `DAz`: Gone or Visible(secondsLeft, discountPercent)) is driven by the countdown use cases. **Confirmed**

---

## 4. Sign-in and account screens

| Item | Detail | Evidence |
|---|---|---|
| Provider list | FirebaseUI `AuthUI` with Email (email-link sign-in, `ActionCodeSettings` continue URL on the alightcreative.com domain), Google and Facebook. Credential Manager on. Theme `FirebaseAlightLoginTheme`. Request code 12001 | `PJ9/DAz.java:459-466`, `:478-482` |
| Offline guard | Shows a dialog when there is no network | `PJ9/DAz.java:465-475` |
| Result | `FirebaseAuthUIActivityResultContract` → analytics and `iapManager.onAuthChanged` | `:478-500` |
| Device-id link | `SetDeviceIdUseCase`: Concierge device ID → callable `setAccountProperty{devid}`. Failure events `unable_to_set_device_id` / `unable_to_get_device_id` | `p435rO/C16701n.java:51-65` |
| Screens | My Account (licence cards `activities/VCI`, creator and ranking cards), Manage Account (profile, email change, provider unlink, sign out), delete account (Agree screen, PairIP), Edit Profile | [04 §8.3–8.5](04-onboarding-home-projects.md) |
| Licence card | Per licence: type label (subscription, "Non-Renewing Membership", "Promotional Membership"), period plurals (n-week, n-month … n-hour, n-minute pass), benefits list, cloud quota from `CloudBenefitValues` by tier | `activities/VCI.java:280-340` |
| Linked-elsewhere warning | "You have a membership that is linked to a different Alight Motion account…" (from `verifyPurchase.accountLinkStatus`) | `strings.xml:2566` |

Delete account warns that "Deleting your account will not cancel your subscription". The store subscription and the account are independent. **Confirmed** (strings)

---

## 5. Decision engine: Crisper and `mnt.js`

### 5.1 Runtime contract (Java side)

- **Script source:** Oracle setting `crisper_script_v8`, falling back to asset `crisper/mnt.js` ([03](03-startup-and-di.md) `td9/I28`).
- **Context JSON:** `{platform, is_first_session, session_number, install_date_timestamp, settings:<Oracle settings>}` plus dynamic providers:
  - `server_time_millis`
  - `active_benefits`, `is_creator_program_active` (pushed by IAPManager, §3.4–3.5)
  - `is_eligible_to_free_trial`, `current_project`
- **Script API:** `getAppInfo()` returns context and settings. `Crisper.storage` is a scoped integer key-value store (`setScope`, `intForKey`, `setIntForKey`). The script returns a JS function that is called with `{hook, getAppInfo}`.
- **Hook trigger:** `CrisperManager.trigger(hook, onContinue)` (`xAo/I28.m84561r`, a PairIP stub). The readable coroutine (`xAo/I28.java:504-560`) does the following:
  1. Awaits IAP readiness.
  2. Logs the hook.
  3. Evaluates the script, which yields an action or `null`.
  4. Runs the action, then calls `onContinue` **unless** the final result value is `"block_flow"`.
- **Action parser** `xAo/C17694Ml` dispatches on `__type`:

  | `__type` | Model (`p336f`) | Executor |
  |---|---|---|
  | `paywall` | `C13809C` (`AbstractC13816Pl.m71482O`) | §6 |
  | `ad` | `C13828n` (`AbstractC13815Ml`) | §8 |
  | `survey` | `C13825ci` | `SurveyActivity` ([04 §8.10](04-onboarding-home-projects.md)) |
  | `popup` | `C13834z` (`AbstractC13831r`) | Compose popup with elements and buttons |
  | `navigate` | `p336f.fuX` (`Dsr`) | `my_account`, `v5_carousel` |
  | `unlock_pro_features` | `p336f.nKK` (`AbstractC13812Ew`) | §8.3 |

  Each action's `onFinish(result)` may return a further action. These chain until `null` or `block_flow`. **Confirmed**

- **Crisper initialisation** also pre-loads one rewarded and one interstitial ad (location `crisper_initialization`, `xAo/I28.java:609-720`). **Confirmed**

### 5.2 Hooks

The Java hook objects are in `xAo/*`. Each is a `sqD.CN3` whose value is the hook string. The script's hook enum lists the same values:

| Hook | Java emitter | Notes |
|---|---|---|
| `on_intro_flow_completed` | `C17693M` | First launch and after onboarding |
| `did_tap_create_project` | `C17704eO` | |
| `did_tap_main_editor_present_export_dialog` | `SPz` | Watermark v2 popup |
| `did_tap_project_list_export/<format>` | `afx` (format ∈ `xAo/DAz`: video, image_sequence, project_package, cloud_backup, …) | |
| `did_tap_main_editor_export/<format>` | `C17696Q` | |
| `did_tap_res_alert_on_create/membership_options`, `did_tap_res_alert_on_export/membership_options` | resolution alerts | Premium resolution or fps |
| `did_tap_export_project_membership_options` | `l3D` | |
| `did_tap_project_package_import/alert/membership_options` | `nKK` | |
| `did_tap_watermark/delete` (+ `/membership_options`, `/watch_ad`, `/try`) | `C17684Ew` | |
| `did_tap_premium_effect/<effectId>` (+ `/try/`, `/membership_options/`, `/watch_ad/`) | `g9s(effectName)` | |
| `did_tap_advanced_easing` (+ `/try`, `/membership_options`, `/watch_ad`, `/menu/copy_advanced_easing`) | `C17701aC`, `C17683C` | |
| `did_tap_layer_parenting` (+ the same suffixes) | `UGc` | |
| `did_tap_camera_object` (+ the same suffixes) | `C17708o` | |
| `did_tap_account/membership_options` | `fuX` | |
| `did_tap_account_get_discount` | `CN3` | Timed discount |
| `did_tap_effects_panel/menu/copy_premium_effects` | `C17697QJ` | |
| `did_tap_home_screen_tab/<home, tutorials, projects, templates>` | `C17712s4` | |
| `did_tap_home_screen_plus_button`, `did_tap_open_project`, `did_tap_main_editor_plus_button`, `did_tap_effect_panel_add_button`, `did_tap_add_keyframe_button` | `C17702c`, `C17703ci`, `C17711r`, `C17716z`, `Dsr` | Interstitial opportunities |
| `did_tap_share_page_close` | `C17700Z` | |
| `did_tap_cloud_get_more_space`, `did_tap_cloud_project_upload`, `did_tap_cloud_project_download` | `C17710qz`, `C17699Xo`, `C17695Pl` | |
| `on_export_completed` | `rv6` | Defined, not routed by 8.10.0 |

### 5.3 Action shapes (script → Java)

| Action | Fields |
|---|---|
| paywall | `hook`, `paywallType`. Product IDs `{normal, freeTrial, secondNormal, secondFreeTrial}` × `{base, Upsell, Discounted}`, `defaultSelectionIndex`, `tiers` (int list, order of tier cards), `isDismissedWithRewardedAd` (0/1), `dismissButtonDelaySeconds`, `arrowBeforeDismissible`, `webPagePaywallHtml`. Results: `paywall/purchased`, `paywall/dismissed`, `paywall/dismissedWithAd`, `paywall/error` |
| ad | `hook`, `adType` (`reward` or `interstitial`). Results: `ad/watched`, `ad/dismissed`, `ad/error` |
| unlock_pro_features | `unlockedFeatures: [{project_id, feature_id, duration_hours}]`. Result `unlock_pro_features/success` |
| popup | `hook`, `isDismissible`, `isDismissibleWithBackButton`, `elements: [{type: image\|title\|description, key, default \| resource}]`, `buttons: [{type: primary\|secondary\|tertiary\|quaternary\|tagged, id, key, default, tagKey?, tagDefault?}]`, `localization`. Results: `popup/dismissed`, `popup/buttonTapped/<id>` |
| survey | `hook`, `questions`, `localization`. Results: `survey/completed`, `survey/skipped` |
| navigate | `hook`, `destination` (`my_account`, `v5_carousel`). Result `navigate/success` |

Feature IDs: `advancedEasing`, `layerParenting`, `cameraObject`, `watermarkRemoval`, `premiumEffect/<effectId>`. **Confirmed** (`mnt.js`; `p336f/AbstractC13812Ew.java:183-212`)

### 5.4 Decision logic summary (`mnt.js` 8.10.0)

This is a summary of the script's behaviour, not a copy. `apktool/assets/crisper/mnt.js` is a single minified line of 30,619 bytes, so citations below give the minifier's **function name** and the **byte offset** (`@N`, 0-based, as printed by `grep -bo`) of the deciding expression. Function-name roles are inferred from their bodies:

| Minified fn | Offset | Role |
|---|---|---|
| `scriptVersion` | @0 | Returns `"8.10.0"` |
| `n` | @274 | Rewarded-ad action; on `ad/watched` unlocks the given features for 168 h (24 h for `watermarkRemoval`) (@502) |
| `s` | @712 | Interstitial-ad action |
| `p` / `c` | @1707 / @2847 | Interstitial frequency check / "within N hours of install" grace test |
| `D` | @8432 | `navigate` action |
| `q` | @8510 | Creator-program popup |
| `R` | @10974 | Post-intro popup chooser ("Alight 5" popup, else creator-program popup) |
| `G` | @12547 | `paywall` action builder |
| `J` / `$` | @13530 / @13727 | Price-decrease bucket lookup / session counter |
| `L` | @14669 | Ads-after-paywall rule |
| `Q` | @15380 | Yearly (non-cloud) paywall |
| `X` | @16635 | Cloud tiers paywall (and the fallback to `Q` when cloud backup is off) |
| `Y` / `Z` / `ee` | @18614 / @20020 / @20117 | Timed-discount phase engine / current phase / phase-start bookkeeping |
| `re` | @20581 | Paywall router (playful/checkbox intro, iOS web page, else `Y`) |
| `_e` / `ae` / `oe` | @22030 / @22491 / @23249 | Survey flow (members) / intro flow (free) / survey placement before or after the paywall |
| `pe` / `fe` | @24045 / @24169 | Watch-ad unlock for the current project / pro-feature popup |
| `he` | @25641 | Free-user hook dispatcher |
| entry closure | @30154 | Reads `active_benefits` and `settings`, routes by membership |

**Top-level routing** by `active_benefits` (entry closure, @30154-30619):

| User | Behaviour | Cite |
|---|---|---|
| Has `cloud_storage_high` | Only `on_intro_flow_completed` runs (the survey flow `_e`). Every other hook does nothing | `mnt.js` @30309 |
| Any other benefit (member) | `on_intro_flow_completed` → survey flow. `did_tap_cloud_get_more_space` and `did_tap_account_membership_options` → **upsell** paywall (`re` with the upsell flag). Everything else does nothing | `mnt.js` entry closure, after @30309 |
| No benefits (free) | Full table below (`he`) | `mnt.js` `he` @25641 |

**Free-user hook handling** (all in `he`, @25641-30080):

| Hook(s) | Outcome | Cite |
|---|---|---|
| `on_intro_flow_completed` | (1) Advance the **price-decrease-over-sessions** counter (at most once per 24 h, only when the price bucket would change). (2) Attribution survey (first session, if a descriptor is configured) or user-intent survey (once), placed before or after the paywall per `*_survey_placement`. (3) Intro paywall (below). (4) Then the "Alight 5" popup or the creator-program popup | `he` @25700-26330 (bucket test @26013); `ae` @22491; `oe` @23249; `R` @10974 |
| `did_tap_create_project` | Paywall (dismissable). On dismiss, possibly an interstitial | `he` @26343 |
| `did_tap_main_editor_present_export_dialog` | If `watermark_v2_enabled`: watermark popup ("Want to remove the watermark before exporting?") with "Remove Watermark" (→ paywall; with "Try Free" badge when `is_try_free_badge_enabled` and trial-eligible), "Watch an ad to remove" (Android, when `watermark_v2_popup_with_ads`) and "Continue with watermark" | `he` @26431-27430 (`watermark_v2_enabled` @26514, ads button @27001) |
| `did_tap_project_list_export/*`, `did_tap_main_editor_export/*` | Ends in `project_package` or `cloud_backup` → paywall (blocking). Otherwise a **rewarded ad** (blocking on dismiss) | `he` @27435 |
| Resolution, export, package-import, account and copy-premium-effects membership options | Paywall | `he` @27612, @27745, @28504 |
| `did_tap_watermark/delete` | Android with `ads_experience == "watermark_premium_feature_export"` → pro-feature popup. Otherwise paywall | `he` @27882 (literal @27936) |
| `did_tap_<feature>` (advanced easing, layer parenting, camera object, premium effect) | **Pro-feature popup** v1 or v2 (`monetization_alert_version`): "Start Free Trial" / "Unlock All Pro Features" (optional "Try Free" badge), "Watch an Ad", "Try it first" | `he` @29118 onward; `fe` @24169 (version key @24292) |
| `…/watch_ad` variants | Rewarded ad → unlock that feature for the current project | `he` @28270; `n` @274 |
| `…/try` variants, home tabs, plus buttons, open project, add keyframe, add effect | **Interstitial frequency check** | `he` @28122 (try variants fall through), @28864, @29476; `p` @1707 |
| `did_tap_share_page_close` | Interstitial | `he` @29599; `s` @712 |
| Cloud hooks (`get_more_space`, `project_upload`, `project_download`) | Paywall | `he` @29635 |
| `did_tap_account_get_discount` | Paywall | `he` @29760 |

**Intro paywall selection** (`re`, @20581). On the first session, when the user is eligible for a free trial and `playful_unlock_ft_enabled` or `inverted_checkbox_at_intro_paywall` is set:

- A **playful unlock** paywall (or checkbox, when `inverted_checkbox_at_intro_paywall`), with design `playful_unlock_design` (default `calm_old`) (`re` @20730-21900).
- When `no_trial_before_playful` is set, a no-trial cloud-tiers paywall (`X` with `o=true`) is shown first and the playful paywall follows on finish (`re` @21962).

Otherwise:

- On iOS with `is_web_page_paywall_enabled`, a web-page paywall carrying `web_page_paywall_html` (`re` @20804, @21194).
- Otherwise the **cloud / timed-discount** chain (`Y` @18614 → `X` @16635):
  - If `cloud_backup_enabled` is off: a **yearly** paywall `Q` (@15380) of type `yearly_paywall_type` (default `checkbox`, @15698), with an optional rewarded-ad dismiss on the first-session comparison or options types (`is_rewarded_ad_paywall_enabled` @16155, `comparison_paywall_default_index` @16017).
  - If it is on: a **cloud tiers** paywall. The type depends on the timed-discount phase (`X` @17000-17330):

    | Phase | Paywall type |
    |---|---|
    | 0 | `cloud_cards_tiers` |
    | 1 | `cloud_cards_tiers_cloud_discounted` |
    | 2 | `cloud_countdown_24hrs_paywall` |
    | 3 | `cloud_one_chance` |

    Upsell callers get `cloud_upsell`; `no_trial_before_playful` callers get `cloud_cards_tiers_no_trial`. For `cloud_cards_tiers` with a high-tier price configured, the tier order is `[1,0]` (high tier first) when the hook is cloud-related or it is the first-session intro, else `[0,1]`; the discounted type always uses `[1,0]` (`X` @17560-17900). `arrow_paywall_dismiss` applies only on the first-session intro (@16938); `paywall_dismiss_button_delay_seconds` sets the close delay (@17530).

**Timed discounts** (`timed_discounts_enabled`, `Y` @18614-20019):

- **Phases 0→4 are stored per user** in scope `timed_discount_paywall` (keys `current_phase`, `phase_N_start_session`, `phase_N_start_timestamp`; `te` @20436). A phase advances only when its conditions hold ("phase started" means its start session is recorded):

  | Platform | Phase 0 → 1 | Phase 1 → 2 | Phase 2 → 3 | Phase 3 → 4 |
  |---|---|---|---|---|
  | Android | Always (on the first eligible call) | Phase started, session ≥ 50, ≥ 10 sessions and ≥ 7 days in the phase | Phase started, ≥ 10 sessions and ≥ 7 days in the phase | Phase started |
  | iOS | Phase started, session ≥ 30 and ≥ 5 sessions in the phase | Phase started, ≥ 5 sessions and ≥ 7 days | Phase started, ≥ 5 sessions and ≥ 7 days | Phase started |

  Cite: `Y` @18820-19500. (Correction to the previous revision of this doc, which put the session-50 rule on Android's phase 0 → 1 step; the switch is on the *current* phase and Android's `case 0` returns true.)
- **Display windows** (`Y` @19580-19990):
  - Phase 1 always shows.
  - Phase 2 shows while its first day has not elapsed (or if it has no recorded start).
  - Phase 3 shows only on the intro hook and only when it has no recorded start yet (one chance).
  - When the current phase is not displayable: phase 0 records its start; on iOS with phase > 1 the phase-1 (discounted) tiers paywall is shown instead (@19995); otherwise the undiscounted paywall from `X` is used.
- **Optional limit:** `timed_discounts_only_phase_1` restricts discounts to phase 1 (@19588).
- **Prices:** discounted product IDs come from `timed_discounts_{weekly,yearly}_price.phase_N` (@18008-18300).

**Pricing experiments:**

- **Default weekly product pair:** on Android, a `1w` no-trial SKU and a `1w` free-trial SKU (`alightcreative.motion.1w_crisper_aud` / `…1w_1w_crisper_aud`); other platforms use `…1w_t10_v2` / `…1w_t10_1w_v2` (`Q` @15607; `X` @17036; `re` @21478).
- **Override:** `yearly_paywall_weekly_price` replaces the default pair (@15762).
- **Price decrease:** `price_decrease_pattern` is a list of `{from, until, products}` session buckets, looked up by `J` (@13530) against the counter `$` (@13727); used by `Q` (@15859) and advanced in `he` (@25873).
- **Yearly and high-tier prices:** `yearly_paywall_yearly_price`, `cloud_high_tier_{weekly,yearly}_price` (@17369-17500).

**Interstitials** (`p` @1707, `c` @2847, `L` @14669):

- **Frequency keys:** `interstitial_ads_frequency` (N triggers, @1816), `seconds_between_interstitial_ads` (@1876), `hours_from_install_no_ads` (grace period, @1759) and `interstitial_hook_counter_threshold` (per-hook sub-counters, @1951). A negative or missing frequency or interval disables interstitials.
- **Show rule:** an interstitial shows when triggers ≥ N **and** the time since the last one is greater than the interval. Both counters then reset (`p`, storage scope `interstitial_ads_first_experiment`).
- **After a paywall dismissal:** `ads_after_paywalls` (`all_paywalls_eligible`, `all_paywalls_except_app_launch` or `never`) with `ads_after_paywalls_frequency`: every Nth eligible paywall dismissal (counter `eligible_paywalls_count` in scope `interstitial_ads_second_experiment`) shows an interstitial, outside the install grace period (`L` @14669-15379).

**Popups:**

- **Creator program** (`creator_program_enabled`, not standby, user not already active): at most `creator_program_popup_cap` (default 6) shows, at least 48 h apart (scope `incentive_program_popup`). Three rotating designs with "Join Now" / "Learn More" / "Skip". CTA navigates to `my_account` (`q` @8510-10973; cap @8942; navigate @9295).
- **"Alight Motion 5.0 is here!"** (`alight_five_popup_enabled`): at most 2 shows, at least 48 h apart (scope `alight_five_popup`). CTA navigates to `v5_carousel`. When disabled or capped, falls through to the creator popup (`R` @10974-12546; `v5_carousel` @12399).

**Experiment and storage scopes:** `interstitial_ads_first_experiment`, `interstitial_ads_second_experiment`, `price_decrease_over_sessions`, `yearly_subscriptions`, `intro_flow_survey`, `incentive_program_popup`, `alight_five_popup`, `timed_discount_paywall`. **Confirmed** (`mnt.js` @1225, `const l={…}`)

**Remote keys read by the script** (from Oracle `settings`): `hours_from_install_no_ads`, `interstitial_ads_frequency`, `seconds_between_interstitial_ads`, `interstitial_hook_counter_threshold`, `ads_after_paywalls`, `ads_after_paywalls_frequency`, `yearly_paywall_type`, `yearly_paywall_weekly_price`, `yearly_paywall_yearly_price`, `price_decrease_pattern`, `comparison_paywall_default_index`, `is_rewarded_ad_paywall_enabled`, `paywall_dismiss_button_delay_seconds`, `cloud_backup_enabled`, `arrow_paywall_dismiss`, `cloud_high_tier_weekly_price`, `cloud_high_tier_yearly_price`, `timed_discounts_enabled`, `timed_discounts_only_phase_1`, `timed_discounts_weekly_price`, `timed_discounts_yearly_price`, `playful_unlock_ft_enabled`, `inverted_checkbox_at_intro_paywall`, `playful_unlock_design`, `no_trial_before_playful`, `is_web_page_paywall_enabled`, `web_page_paywall_html`, `attribution_survey_descriptor` / `_localization` / `_placement`, `user_intent_survey_descriptor` / `_localization` / `_placement`, `pro_feature_monetization_localization`, `monetization_alert_version`, `is_try_free_badge_enabled`, `watermark_v2_enabled`, `watermark_v2_localization`, `new_watermark_design`, `watermark_v2_popup_with_ads`, `ads_experience`, `creator_program_enabled`, `creator_program_standby`, `creator_program_popup_cap`, `creator_program_remote_localization`, `alight_five_popup_enabled`, `alight_five_localization`. **Confirmed** (each key occurs as a property read in `mnt.js`; for example @1759, @15698, @16706, @20730, @22693, @24222, @26514, @8942, @11135)

### 5.5 Injet alternative

When AlightSettings `is_injet_enabled` is true, the pro-feature entry points do not trigger Crisper hooks. `ProFeatureGateway (p154Q/C2650Pl)` instead shows `ProFeaturePopup (p154Q/C2659w6)`, with buttons `get_all_pro_features`, `watch_ad` and `try_it_first`, and fires Injet triggers (`p044Eu/I28`: 27 values, for example `DID_TAP_ADVANCED_EASING_SUBSCRIBE`, `…_WATCH_AD`, `DID_TAP_WATERMARK_DELETE`, `ON_INTRO_FLOW_COMPLETED`).

`AlightMonetizationModule (p044Eu/C0794Ml)` is the JS-bridge module Injet's web paywalls call. It replies with `{type:"success"|"error", data}`. **Confirmed** (`p154Q/C2650Pl.java:111-300`)

---

## 6. Paywalls

### 6.1 Launch (`p336f/AbstractC13816Pl`)

1. Increment pref `paywallNumber`.
2. Build an Intent to `PaywallActivity` with the `hook` and the paywall bundle (`AbstractC13816Pl.java:595-600`). The product IDs become extras `product{1,2}{NoTrial,FreeTrial,UpsellNoTrial,UpsellFreeTrial,DiscountedNoTrial,DiscountedFreeTrial}Id`, plus `tiers`, `defaultSelectionIndex`, `canBeDismissedWithAd`, `isCloseButtonDelayed`, `delayMillis` and `paywallType`.
3. If AlightSettings `stacked_intro_offers.isEnabled` is set and the user is eligible for a free trial, launch `StackedOffersPaywallActivity` instead (`:602-640`).
4. Map the activity result to `paywall/purchased`, `paywall/dismissed` or `paywall/dismissedWithAd`, and feed it to the action's `onFinish`.

**Confirmed**

### 6.2 `PaywallType (p336f/EnumC13826eO)`

CHECKBOX, CHECKBOX_COMPARISON, CHECKBOX_OPTIONS, CLOUD_CARDS_TIERS, CLOUD_CARDS_TIERS_NO_TRIAL, CLOUD_UPSELL, CLOUD_CARDS_DISCOUNT, CLOUD_COUNTDOWN, CLOUD_ONE_CHANCE, PLAYFUL_UNLOCK_FT. The script's `web_page` type has no Android enum value; it is used on iOS only. **Confirmed**

### 6.3 `PaywallActivity` and its ViewModel (`monetization/ui/PaywallActivity`, `…/I28`)

| Aspect | Detail |
|---|---|
| ViewModel inputs | 12 product-ID strings, the default selection index, tiers, canBeDismissedWithAd, isCloseButtonDelayed, paywallType, hook, Monopoly, IAPManager, QueryPurchaseStateUseCase, PurchaseBillingManager, AlightSettings, FirebasePaywallTracker, countdown seconds-left and card-discount use cases, EventLogger (`I28.java:660`) |
| UI callbacks | `onSubscriptionClicked(i)`, `onTierSelected(i)`, `onCloseButtonClicked`, `onCloseAttemptConfirmed`, `onCloseAttemptCancelled`, `onCancelButtonClicked`, `onRetryButtonClicked`, `onManageSubscriptionClicked`, `onWatchAnAdClicked`, `onBoxChosen(PlayfulState.InGame.Chosen.ChosenBox)`, `onPhaseEnded` |
| Playful unlock | A "choose a box" mini-game that reveals a free-trial offer. Styles CALM_OLD, CALM, CARDS_HORIZONTAL, CARDS_VERTICAL (`monorepo/settings/PlayfulUnlockStyle`) |
| Errors | "PurchaseQueryState is Failed"; "User closed the paywall before setup completed" (both technical events) |
| Countdown | `countdownPaywallStartTime` and `countdownDiscountPercent` prefs drive the 24 h countdown variant |

### 6.4 `StackedOffersPaywallActivity`

- **Configuration:** `StackedIntroOffersEntity{isEnabled, weeklyProductId, weeklyNoTrialProductId, yearlyProductId, yearlyNoTrialProductId, treatment}` plus `ARG_CAN_BE_DISMISSED_WITH_AD`.
- **State:** `Content(isFreeTrialSelected, treatment, periodicity, price, introOffer, isLoading)`. Effect `ClosePaywall(hasPurchased)`.
- **Callbacks:** `onFreeTrialChanged`, `onPeriodicityChanged`, `onPurchaseClicked`, `onRestorePurchasesClicked`, `onExitClicked`.
- **Pico events:** `paywall_shown`, `paywall_free_trial_selected`, `paywall_dismissed` (with `is_first_paywall`).

**Confirmed** (`monetization/stackedintro/*`)

### 6.5 Paywall UI composition (Compose screens and components)

`PaywallActivity` renders one Compose tree per view-state variant. This section covers UI structure and states only. Composable names come from the Compose source-info strings in each class (`"com.alightcreative.monetization.ui.components.… (File.kt:N)"`); string texts are resolved from `apktool/res/values/strings.xml` through `public.xml`.

#### 6.5.1 View state and effects (`p165R5`)

| Type | Fields / meaning | Cite |
|---|---|---|
| `PaywallViewModelState (p165R5/C2826w6)` | subscriptionState, paywallType, freeTrialChecked, selectedSubscriptionIndex, selectedTierIndex, canBeDismissedWithAd, shouldCloseButtonBeVisible, tiers, storageMap, upsellPaywallShowPriceDifferences, countdownSecondsLeft, isConfirmingClose, playfulState, playfulStyle, paywallCardsUsePremiumLiteNames, playfulUnlockCanCloseInGame, paywallCardsPriceInCards | `jadx/sources/p165R5/C2826w6.java:215` |
| `PaywallViewState (p165R5/AbstractC2823Ml)` → `PurchaseStateLoading` | Spinner overlay | `p165R5/AbstractC2823Ml.java:673-691` |
| → `PurchaseStateError` | Error dialog (§6.5.8) | `p165R5/AbstractC2823Ml.java:649-667` |
| → `Content.SingleTier` (`j.I28`) | subscriptionItems, paywallType, freeTrialChecked, selectedSubscriptionIndex, canBeDismissedWithAd, hasPendingPayments, loading | `p165R5/AbstractC2823Ml.java:22-117` |
| → `Content.PlayfulUnlock` (`j.Ml`) | subscriptionItems, selected subscription/tier index, tiers, hasPendingPayments, loading, isConfirmingClose, playfulState, style, usePremiumLiteNames, canCloseInGame, storageMap, showPriceInCards | `p165R5/AbstractC2823Ml.java:123-272` |
| → `Content.CloudCards` (`j.C18325j`) | subscriptionItems, pastPurchase, paywallType, freeTrialChecked, selected indices, hasPendingPayments, loading, isCloseButtonVisible, tiers, storageMap, showPriceDifferences, usePremiumLiteNames, showPriceInCards | `p165R5/AbstractC2823Ml.java:287-440` |
| → `Content.Countdown` (`j.n`) | subscriptionItems, selectedSubscriptionIndex, hasPendingPayments, loading, cloudStorage (size, default 100 GB), secondsLeft, isConfirmingClose | `p165R5/AbstractC2823Ml.java:454-547` |
| → `Content.OneTime` (`j.w6`) | subscriptionItems, selectedSubscriptionIndex, hasPendingPayments, loading, cloudStorage | `p165R5/AbstractC2823Ml.java:553-628` |
| `SubscriptionItem (p165R5/Wre)` | price, priceAmountMicros, priceCurrencyCode, pricePeriod, discountPrice(+Micros), periodDiscountPercentage, discountPercentage, freeTrialDays, introPriceAmountMicros, introPrice, introPeriod | `p165R5/Wre.java:166` |
| `PlayfulState (p165R5/I28)` | `Start` → `InGame(phase)` {`Presentation`, `Shuffling`, `Chosen(chosenBox ∈ LEFT, MIDDLE, RIGHT)`} → `End` | `p165R5/I28.java:15-204` |
| `PaywallEffect (p165R5/AbstractC2825n)` | `WatchAd`, `ShowPendingPurchaseDialog`, `CancelAndClose`, `OpenSubscriptionManagement(sku)`, `SetResult(benefits)` | `p165R5/AbstractC2825n.java:12-145` |

**PaywallType → view state** (`p165R5/AbstractC2824j.java:127-147`, **Confirmed**): CLOUD_CARDS_TIERS, CLOUD_CARDS_TIERS_NO_TRIAL, CLOUD_CARDS_DISCOUNT, CLOUD_UPSELL → CloudCards; CLOUD_COUNTDOWN → Countdown; CLOUD_ONE_CHANCE → OneTime; PLAYFUL_UNLOCK_FT → PlayfulUnlock; everything else (CHECKBOX family) → SingleTier.

**Activity routing** (`monetization/p289ui/PaywallActivity.java:1736-2102`, **Confirmed**): Loading → `PaywallLoadingOverlay`; Error → `PaywallErrorDialog`; SingleTier → `PaywallContent`; CloudCards → `PaywallCloudCardsContent`; Countdown → `CountdownPaywallContent`; OneTime → `OneTimePaywallContent`; PlayfulUnlock → by `playfulState`: `Start` → `PlayfulStartScreen`, `InGame` → `PlayfulAnimation`, `End` → `PlayfulEndScreen` (`:595-751`).

#### 6.5.2 Single-tier (checkbox) paywall (`p022D`)

| Composable | Role / states | Cite |
|---|---|---|
| `PaywallContent` | Root: scrollable column + modal bottom sheet; inputs windowSizeClass, viewState, callbacks `onSubscriptionClicked`, `onFreeTrialCheckboxClicked`, `onContinueButtonClicked`, `onManageSubscriptionClicked`, `onOtherOptionsClicked`, `onCloseIconClicked`, `onWatchAnAdClicked` | `jadx/sources/p022D/AbstractC0388w6.java:512` |
| `PaywallVisual` | Header art chosen by paywallType: CHECKBOX_COMPARISON → comparison visual; cloud types → none; otherwise `PaywallDefaultVisual`. Also `PaywallPROVisual`, `CountdownPaywallVisual` ("Countdown paywall visual"), `PaywallOneTimeVisual` ("One-time paywall visual") | `p022D/AbstractC0381c.java:50-68, 240, 508, 573, 625-650` |
| `PaywallMainContent` | Title "Get access to all Pro Features", plan rows, "Other options" link | `p022D/fuX.java:304-467` |
| Price helpers | `getPaywallPrice` ("Only %s/week", "%s/week|month|year"), `getPaywallPriceWithIntroductoryPeriod` ("%s for 1 week", "%s free, then %s", dashed strike-through intro), `getPaywallPriceWithoutIntroductoryPeriod` ("%d days free, then %s/week|month|year") | `p022D/fuX.java:126-233, 500-545` |
| `PaywallOtherOptionsSheet` / `PaywallOption` | Bottom sheet "Choose an option" listing every SKU; badge from `getDiscountBadge` ("%d%% OFF") | `p022D/AbstractC0387qz.java:684, 1946, 3864` |
| `PaywallLoadingOverlay` | Full-screen progress overlay | `p022D/I28.java:122` |

#### 6.5.3 Free-trial switches (`mb8`)

| Composable | Role / states | Cite |
|---|---|---|
| `TrialController` | Toggle row with two states: **Enabled** ("Free trial enabled", "Renews automatically. Cancel Anytime.") and **Disabled** ("Not sure yet?" / "Enable free trial"); click → `onTrialControllerClicked` | `jadx/sources/mb8/AbstractC15999Q.java:179-191, 971, 1028-1031, 1082, 1396` |
| `PaywallFreeTrial` (two overloads), `DefaultFreeTrial`, `ComparisonFreeTrial`, `OtherOptionsFreeTrial` | Free-trial checkbox variants chosen by `paywallType` (default, comparison, options) | `mb8/AbstractC16000QJ.java:74-325` |
| `LargeComparisonSwitch` / `SmallComparisonSwitch` | Side-by-side plan comparison; `ComparisonItem` with title from `getTitle` (Yearly / Monthly / Weekly) and price from `getPrice` ("**%s** / year|month|week"); `SelectedCheckboxCover` overlays the chosen item | `mb8/fuX.java:810-1188` |

#### 6.5.4 Cloud cards paywall (`pTd`)

| Composable | Role / states | Cite |
|---|---|---|
| `PaywallCloudCardsContent` | Root: windowSizeClass, scrollState, card `LazyListState`, callbacks `onTierSelected`, `onCardSnapped`, `onFreeTrialCheckboxClicked`, `onSubscriptionClicked`, `onContinueButtonClicked`, `onManageSubscriptionClicked`, `onCloseIconClicked` | `jadx/sources/pTd/AbstractC16395o.java:294` |
| `CloudCardsMainContent` / `CloudBackupMainContentColumn` | Heading "Enjoy the Cloud!" or "Choose a plan", then the card row | `pTd/AbstractC16389Pl.java:96`; `pTd/AbstractC16388Ml.java:183-187` |
| `CloudCardRow` | Horizontally snapping row of tier cards (`cloudBackupRowLazyListState`); snap selects the tier | `pTd/Dsr.java:270` |
| `CloudCard` | One tier card; optional "SPECIAL OFFER %d%% OFF!" ribbon for discounted types | `pTd/Wre.java:125, 231` |
| `CardTextContent` | Tier name: "Lite"/"Premium" when `cloud_cards_and_playful_use_premium_lite_names`, else "Alight Motion PRO"/"Alight Motion PRO + Cloud"; bullets "All pro features", "Up to **%s** of Cloud Storage"; subtitle "Remove ads and enjoy all Pro Features …(and Cloud Backup)" | `pTd/AbstractC16394n.java:83-141` |
| `getCloudPaywallPrice`, `getPaywallUpgradePrice`, `getPaywallUpgradePriceDifference` | Upsell copy "Switch to %s/week|year" and, with `upsell_paywall_show_price_differences`, "Upgrade with %s/week|year" | `pTd/AbstractC16391Xo.java:48-122` |

#### 6.5.5 Timed-discount screens (`pBD`)

| Composable | Role / states | Cite |
|---|---|---|
| `CountdownPaywallContent` | Root for CLOUD_COUNTDOWN. When `isConfirmingClose`, shows an alert "Are you sure you want to skip this offer?" / "Find the countdown in your My Account page." with "Skip" (`onCloseAttemptConfirmed`) and "Get discount" (`onCloseAttemptCancelled`) | `jadx/sources/pBD/AbstractC16294Ml.java:211-229, 305-330`; `pBD/C16305j.java:53-85` |
| `CountdownPaywallMainContent` / `LimitedTimeOfferCard` | "LIMITED TIME OFFER" card with the discounted SKU | `pBD/Dsr.java:68-149` |
| `DiscountedPaywallHeader` | "PRO Plan + 100GB of Cloud with %d%% off!" | `pBD/AbstractC16300Xo.java:43-45` |
| `DiscountTimerBox` / `TimeCard` / `Separator` | "This offer will expire in:" + HH : MM : SS cards, driven by `secondsLeft` | `pBD/AbstractC16308qz.java:58-235` |
| `OneTimePaywallContent` / `OneTimePaywallMainContent` / `OneTimeChanceCard` | Root for CLOUD_ONE_CHANCE: "ONE-TIME OFFER", "%d%% OFF" card, "Give up offer forever" link | `pBD/UGc.java:261`; `pBD/AbstractC16303ci.java:75-376` |
| `OneTimePaywallBottomSheet` | Confirmation "Sure you want to give up on this one-time offer forever?" with "Yes, don't show me again" (`onDoNotShowAgainClicked`) and "Wait, get me %d%% OFF!" (`onGetMeDiscountClicked`) | `pBD/AbstractC16302c.java:71-122` |
| `MyAccountActivityTimedDiscountCard` | My Account card "Create without limits with a %d%% discount!" + "Get discount", with `TimeLeftCard` ("ENDS IN %s:%s:%s") | `pBD/AbstractC16297QJ.java:177-221`; `pBD/afx.java:55-86` |

The countdown start time and percent persist in the prefs listed in §6.3; the ViewModel starts the countdown on first show of CLOUD_COUNTDOWN (`monetization/p289ui/I28.java:981-983`) and requires close confirmation only for that type (`:835-850`). **Confirmed**

#### 6.5.6 Playful unlock (`Zd1`)

| Composable | Role / states | Cite |
|---|---|---|
| `PlayfulStartScreen` / `PlayfulStartScreenMainContent` / `PlayfulStartVisual` / `PresentBox` / `Glow` | `Start` state: present-box art, "Try your luck! Play to win a %d-day free trial", "Unlock all premium features of Alight Motion for free, for %d days", "Play now" (`onPlayNowClicked`) | `jadx/sources/Zd1/AbstractC3773M.java:157-412`; `Zd1/C3784j.java:75-82` |
| `PlayfulAnimation` / `PlayfulLottie` / `GiftHitbox` | `InGame` state: headings "Play to win!" / "Find the star and unlock free access to Alight Motion PRO!", button "Shuffle the boxes"; three hit boxes report `onBoxChosen(LEFT/MIDDLE/RIGHT)`; `onPhaseEnded` advances Presentation → Shuffling → Chosen; close icon visible only when `canCloseInGame` (**Inferred** from the `PlayfulUnlock.canCloseInGame` field) | `Zd1/AbstractC3789o.java:109-695` |
| `PlayfulEndScreen` / `PlayfulEndVisual` | `End` state inside a modal bottom sheet; visual chosen by `PlayfulUnlockStyle` | `Zd1/AbstractC3779Z.java:540-745` |
| `PlayfulEndScreenMainContent` | "Congrats! You won %d days free!", plan, Continue, "Other options" | `Zd1/nKK.java:185-520` |
| `PlayfulCardRow` / `PlayfulCardColumn` / `PlayfulCard` | Tier cards laid out horizontally (CARDS_HORIZONTAL) or vertically (CARDS_VERTICAL), snapping with `onCardSnapped` | `Zd1/AbstractC3792r.java:203`; `Zd1/l3D.java:253`; `Zd1/AbstractC3793s4.java:88` |

#### 6.5.7 Stacked intro offers (`p344g8`)

| Composable | Role / states | Cite |
|---|---|---|
| `PaywallHeader` | Close button and "Already purchased?" restore link (`onRestorePurchasesClicked`, `onExitClicked`) | `jadx/sources/p344g8/AbstractC14472Pl.java:78-110` |
| `PaywallTitle` / `getPaywallTitleText` / `getPriceDescriptionText` | "Edit with no limits!" / "Alight Motion PRO - edit with no limits"; price description per treatment, periodicity and trial ("Free for 7 days, then %s for a week. Renews at %s/year.", etc.) | `p344g8/AbstractC14478c.java:74-292` |
| `PaywallTimeline` / `TimelineMarker` / `TimelineText` | Vertical timeline "1st week" / "2nd week" / "After 1st|2nd week" with prices and "7 days free" or "Enable Free Trial" / "Retrieve 7 days free" when the trial is off | `p344g8/AbstractC14474QJ.java:183-576` |
| `PeriodicitySwitch` / `ToggleText` | Weekly / Yearly toggle (`Periodicity (p344g8/EnumC14487s4)` = Weekly, Yearly) | `p344g8/g9s.java:80-250`; `p344g8/EnumC14487s4.java:8-10` |
| `EnableFreeAccess` | "Free access enabled!" vs "Not sure yet? Enable free access" toggle | `p344g8/fuX.java:104-156` |
| `CheckableCard`, `PaywallBackground` | Selectable card and background art | `p344g8/AbstractC14488w6.java:206`; `p344g8/AbstractC14484o.java:91` |

#### 6.5.8 Shared buttons, texts and dialogs (`p400o`, `p333eo`, `p465wJ`)

| Composable | Role / states | Cite |
|---|---|---|
| `PaywallContinueButton` | Label "Continue" / "Continue with free trial"; "Payment in progress" while `hasPendingPayments` | `jadx/sources/p400o/AbstractC16134o.java:91-96` |
| `PaywallCloseIcon`, `PaywallRightArrowIcon` | Close (X) and arrow dismiss (`arrow_paywall_dismiss`) icons; hidden until the dismiss delay expires (**Inferred** from `isCloseButtonDelayed`/`shouldCloseButtonBeVisible`) | `p400o/CN3.java:137`; `p400o/AbstractC16130Xo.java:138` |
| `PaywallCloseWithAdButton` | "Watch an ad to export" (when `canBeDismissedWithAd`) | `p400o/Dsr.java:55`; `p400o/C16132j.java:71` |
| `ManageSubscriptionText` | "Manage Subscription" link (`OpenSubscriptionManagement`) | `p400o/AbstractC16128Ml.java:55` |
| `PriceText`, `tierText`, `UnderlinedText`, `TextWithCheckmark` | Rich text with `{small}`, `{bold}`, `{line_through}`, `{dashed}`, `{green}`, `{yellow}` span tags; tier names Lite / Premium / PRO / PRO + Cloud | `p333eo/AbstractC13785w6.java:198`; `p333eo/Wre.java:38-72`; `p333eo/AbstractC13779C.java:180`; `p333eo/I28.java:53` |
| `PaywallDialog` / `PaywallDialogContent` | Generic title + message dialog with Retry / Cancel (`onRetryButtonClicked`, `onCancelButtonClicked`) | `p465wJ/Dsr.java:194-688` |
| `PaywallErrorDialog` | "Membership status unavailable" / "Alight Motion was unable to check your membership status…" | `p465wJ/AbstractC17591C.java:50-79` |
| `FreeTrialAlertDialog` | "Are you sure you want to skip the free trial?" / "Claim your free trial … No payment now!" with "Skip" and "Start Free Trial" | `p465wJ/Wre.java:117-195`; `p465wJ/C17597j.java:53-85` |

**Confirmed** for names, strings and parameters; the exact layout geometry is not recorded here.


---

## 7. Watermark rules

- **Options:** `WatermarkOptions (cBL/C7276j)` holds `shouldHide` and `newDesign`.
- **Producer:** `GetWatermarkOptionsUseCase (fVJ/C14440Ml)`.
  - **Preview / editor** (`mo73285n(projectId)`): `shouldHide = hasRemoveWatermark(projectId) || settings.watermark_v2_enabled`. `newDesign = settings.new_watermark_design`.
  - **Export** (`mo73286rl(projectId)`): `shouldHide = hasRemoveWatermark(projectId)`. `newDesign` as above.
- **`hasRemoveWatermark` (stock, Inferred):** returns `activeBenefits ∋ RemoveWatermark` or a live rewarded `Watermark removal` unlock for the project. The use case receives `RewardedAdUnlockUseCase` for this purpose.
- **Unlock routes:**
  - **Remove Watermark** paywall (`did_tap_watermark/delete`).
  - **v2 export popup** offering "Watch an ad to remove" (24 h unlock, §8.3).
- **Persistence:** export metadata records `watermark` ([08](08-storage-packages-backup.md) `ExportMetadata`).
- **Settings:** the user-facing preference `watermark` ("Show Watermark on Projects") exists in `preferences.xml`, but this build removes it from the UI ([04 §8.1](04-onboarding-home-projects.md)).

---

## 8. Ads and rewarded unlocks

### 8.1 Ad stack

| Layer | Detail | Evidence |
|---|---|---|
| Mediation choice | AlightSettings `ad_mediation_provider`: `"admob"` → ADMOB, otherwise **MAX** (the default) | `nYs/AbstractC16092n.java:294-298` |
| Ad units | `admob_{interstitial,rewarded}_ad_unit_id`, `max_{interstitial,rewarded}_ad_unit_id` come from remote settings. The MAX SDK key is a constructor input. Values not recorded | `AlightSettingsEntity.java:68`, `p404oP/fuX.java` |
| AdOrable | Bending Spoons ad abstraction. Factories `aui/fuX` (AdMob) and `p404oP/fuX` (AppLovin MAX) receive config, Legal (consent), SecretMenu (debuggers), `trackEvent` and `trackAdRevenueEvent`. Internal `HardcodedAdActivity` | `com/bendingspoons/adorable/**` |
| Selectors | `GetAdOrable (NuI/C2429n)`, `GetInterstitialLauncher (NuI/Wre)` and `GetRewardedLauncher (NuI/fuX)` pick AdMob or MAX per setting. `GetAdUnitId (NuI/C2420Ml)` | `NuI/*` |
| Launch locations | `ScC/InterfaceC3023n.n(location, additionalInfo)` (interstitial) and `ScC/InterfaceC3024w6.n(location, hook, additionalInfo)` (rewarded) | `ScC/*` |
| MAX adapters bundled | AppLovin, Facebook (Meta Audience Network), Google (AdMob), Google Ad Manager, Inneractive (DT Exchange / Fyber), Vungle (Liftoff) | `com/applovin/mediation/adapters/` |
| Consent | AdMob CMP popup when `admob_cmp_enabled` (`showAdMobCMPPopupIfNeededUseCase`) | [04](04-onboarding-home-projects.md) |
| Ad type enum | `p154Q/EnumC2655j`: INTERSTITIAL, REWARDED | |

Most ad SDK manifest components were stripped (roadblock in [99](99-roadblocks.md)).

### 8.2 Unlockable features

| `UnlockableFeature (p094JK/AbstractC1523w6)` | Room `featureId` label | Crisper feature ID | Benefit it substitutes for |
|---|---|---|---|
| `I28(projectId)` WatermarkRemoval | "Watermark removal" | `watermarkRemoval` | RemoveWatermark |
| `Ml(projectId, effectId)` PremiumEffect | "Premiun effect : <effectId>" (sic) | `premiumEffect/<effectId>` | MemberEffects (one effect) |
| `j(projectId)` AdvancedEasing | "Advanced easing" | `advancedEasing` | AdvancedEasing |
| `n(projectId)` CameraObject | "Camera object" | `cameraObject` | CameraObjects |
| `w6(projectId)` LayerParenting | "Layer parenting" | `layerParenting` | LayerParenting |

Unlocks are always **per project**. Storage is the `unlock_feature` table (`projectId`, `featureId`, `expirationMillis`); see [08](08-storage-packages-backup.md).

### 8.3 Rewarded-unlock flow

```mermaid
sequenceDiagram
  participant UI as Editor panel / export
  participant GW as ProFeatureGateway p154Q/C2650Pl
  participant CM as CrisperManager xAo/I28
  participant JS as mnt.js
  participant AD as Rewarded launcher (AdOrable)
  participant RU as RewardedAdUnlockUseCase p154Q/C2653eO
  participant DB as Room unlock_feature
  UI->>GW: e.g. advancedEasing(activity, onUnlock)
  GW->>CM: trigger("did_tap_advanced_easing")
  CM->>JS: evaluate hook
  JS-->>CM: popup (Unlock all / Watch an ad / Try it first)
  CM-->>JS: popup/buttonTapped/button_watch_an_ad
  JS-->>CM: ad{adType:reward}
  CM->>AD: show rewarded ad
  AD-->>CM: ad/watched
  CM-->>JS: onFinish(ad/watched)
  JS-->>CM: unlock_pro_features[{project_id, feature_id, duration_hours:168 or 24}]
  CM->>RU: unlock(feature, hours×3,600,000 ms)
  RU->>DB: INSERT OR REPLACE (projectId, featureId, now+duration)
  CM-->>UI: onContinue / onUnlock
```

**Durations:**

- **Crisper path:** 168 h (7 days) for every feature, but **24 h for `watermarkRemoval`** (`mnt.js` function `n`; Java multiplies `duration_hours × 3600000`, `p336f/AbstractC13812Ew.java:155-157`).
- **Export "watch N ads" path:** `ExportProFeatureAdsFlow (xAo/C17709qf)` unlocks every blocker for **604,800,000 ms (7 days)** (`:150`).
- **Room migration 1→2:** also used 7 days for old rows ([08](08-storage-packages-backup.md)).

**`RewardedAdUnlockUseCase (p154Q/C2653eO)`** is constructed from `UnlockFeatureRepository` and IAPManager (`IvA/AbstractC1497qz.java:1685`). All 8 methods are **PairIP stubs** (`C2653eO.java:36-50`). Reconstruction from callers (**Inferred**):

| Method | Meaning (caller) |
|---|---|
| `O(feature, durationMs)` suspend | Insert an unlock expiring at `iap.serverNow() + durationMs` |
| `rl(feature)` | Is this feature unlocked for its project? (export blocker filter `xhQ/I28.java:274,295`) |
| `KN(projectId)` | Advanced easing unlocked (`p154Q/C2650Pl.java:169`, used by `f0P/C13965P:667`) |
| `J2(projectId)` | Camera object unlocked (`C2650Pl.java:179`) |
| `t(projectId)` | Layer parenting unlocked (`C2650Pl.java:189`, `f0P/C14173gn:851,931`) |
| `nr(projectId, effectId)` | Premium effect unlocked (`C2650Pl.java:291`) |
| `Uo(projectId)` | Export may proceed: watermark unlocked or all blockers unlocked (`xAo/C17709qf.java:279`) |
| `n()` suspend | Load or purge the cache (repository purges expired rows on read using the IAP clock, [08](08-storage-packages-backup.md)) |

**Export "watch N ads" flow (`xAo/C17709qf`):**

1. Per-project counter `adsWatchedForProject[projectId]` (pref).
2. Ads required: `min(#blockers, settings.share_eligibility_watch_ads_cap)`.
3. While the count is below that, open the editor's trial dialog (`com.alightcreative.app.motion.action.OPEN_TRIAL_DIALOG` with `adsEnabled`, `numAdsWatched`, `numAdsToWatch`).
4. When complete, unlock all blockers for 7 days, reset the counter and open the export page (`…action.OPEN_EXPORT_PAGE`).
5. The rewarded location is `did_tap_export_pro_feature_watch_ad` / `export_pro_feature`.

**Confirmed** (except the step-3 UI)

---

## 9. Feature gates and export blockers

### 9.1 Gate list

| Gate | Benefit | Free-user behaviour ("try it first") | Hooks | Evidence |
|---|---|---|---|---|
| Premium effects (81 IDs) | MemberEffects | Can be added and edited. Badge in browser and list. Blocks export | `did_tap_premium_effect/<id>` | `kgE/AbstractC15412Md`, `p226Y/C3607iF:108`, `f0P/C13991SF:115,195` |
| Advanced easing (`EasingKt.getAdvanced(easing)`) | AdvancedEasing | Editable; blocks export. Copy-easing menu hook | `did_tap_advanced_easing*` | `f0P/C13965P:379,474,670,807-816,1095` |
| Layer parenting (`element.parent != null`) | LayerParenting | Editable; blocks export | `did_tap_layer_parenting*` | `f0P/C14173gn:727,930` |
| Camera object (`type == Camera`) | CameraObjects | Editable; blocks export | `did_tap_camera_object*` | `xhQ/I28.java:197` |
| Watermark | RemoveWatermark | Watermark drawn | `did_tap_watermark/delete*` | §7 |
| Project package share / import | ProjectPackageSharing | Paywall. Free users may download packages only up to the `getProjectPackageFreeUserMaxDownloadSize` limit ("An Alight Motion membership is required to download packages larger than %s"). An "alternate version … using placeholder media" is offered | `did_tap_*export*/project_package`, `…package_import/alert/membership_options` | `p056Fg/afx.java:1604`, `UO6/C3218Md:371`, `strings.xml:2573,2990` |
| Cloud backup quota | CloudStorageLow / High | Default quota (`CloudBenefitValues.default`) | `did_tap_cloud_*` | `VCI.java:317-335` |
| Resolution / fps above the free cap | (licence-driven, badges) | Alert, then membership options | `did_tap_res_alert_on_{create,export}/membership_options` | [04 §7](04-onboarding-home-projects.md) |
| Staff-only effects | staff flag | Hidden | — | §2.3 |

The product policy shown to users is: "You are welcome to try it in your project first, but a membership will be required if you want to export or share the project" (`strings.xml:2559`, also `:636`, `:638`). **Confirmed**

### 9.2 Export blocker computation (`ExportProFeatureChecker (xhQ/I28)`)

For each scene, including nested scenes (labels joined with " ▸ "), it collects blockers (`m84735nr`, `:155-220`):

- `C17769n(effectId, label, MemberEffects, PremiumEffect unlock)` for every effect whose ID is in the member list.
- `C17768j(easing, label, AdvancedEasing, AdvancedEasing unlock)` for keyframes with advanced easing.
- `C17774w6(icon, label, LayerParenting | CameraObjects, unlock)` for parented layers and camera elements.

The result is the blockers whose benefit is **not** in `activeBenefits` **and** whose unlock is not live in Room (`:260-300`). Each blocker shows in the export pro-feature dialog with "watch N ads" or paywall options. **Confirmed**

---

## 10. Creator program, ranking, tokens and gifts

| Item | Detail | Evidence |
|---|---|---|
| Enrolment | Callable `setAccountProperty{campaign:"ccip_2023"}` (creator program); `{campaign:"iar_2023", data:{accepted, socials}}` (ranking) | [04 §8.3–8.5](04-onboarding-home-projects.md), `Jfs/CN3.java:273-337` |
| Status | Firestore `account/{uid}.campaigns.creatorProgram{tokenCount, downloadCount}` and `.creatorRankingProgram{status, rank, downloads, socials}`, exposed as IAPManager flows | §3.5 |
| Crisper flag | `is_creator_program_active` (true when an account document exists) suppresses the creator popup | `C7428n.java:3589` |
| Reward prices | `FetchRewardPricesInitializer (td9/C17183o)` calls `fetchGifts{campaign, platform:"android"}`. Result `success` → `gifts` map (giftId → token price, as long); `campaign-not-found` → error. Stored by `RewardPricesRepository (cg/C7363qz)` | `td9/C17183o.java:155-191` |
| Reward list | AlightSettings `creator_program_reward_list` (gift IDs). Screen `CreatorRewardListActivity` | [04 §8.12](04-onboarding-home-projects.md) |
| Redeem | `redeemTokens{campaign, gift ∈ AMP2W, AMP1M, AMP3M, AMP6M, AMZ10, AMZ50, TOK10, TOK50, platform:"android", email, region?, phone?}`. AMP* gifts grant Alight Motion Pro time, presumably as a backend `promotional` licence (Inferred). **`region` (Confirmed, smali):** JADX shows an empty `if (region != null) {}`, but the bytecode does `put("region", region.rl())` (`apktool/smali_classes3/com/alightcreative/app/motion/activities/creatorprogram/redeem/fuX.smali:306-320`). The value is the `cg/j` enum's Amazon marketplace domain (`apktool/smali_classes2/cg/j.smali:63-316`): `amazon.com.au`, `amazon.at`, `amazon.ca`, `amazon.com.br`, `amazon.cn`, CZECH_REPUBLIC (domain string is obfuscated), `amazon.eg`, `amazon.fr`, `amazon.de`, `amazon.in`, `amazon.it`, `amazon.co.jp`, `amazon.com.mx`, `amazon.nl`, `amazon.pl`, `amazon.com.sg`, `amazon.es`, `amazon.ae`, `amazon.co.uk`, `amazon.com`. So it selects the marketplace for the Amazon gift-card rewards (AMZ*). `phone` is added only when non-null. | `activities/creatorprogram/redeem/fuX.java` |
| Ranking | `getRanking{campaign:"iar_2023"}` | `Jfs/C1597n.java` |
| Gates | AlightSettings `creatorProgramEnabled/Standby`, `creatorRankingEnabled/Standby` | `nYs/AbstractC16092n` |

The full DTOs are in [23](23-backend-network-analytics.md).

---

## 11. Remote monetization settings (`AlightSettingsEntity`)

These are Oracle settings (`monorepo/settings/AlightSettingsEntity.java:68`), mapped to `AlightSettings (nYs/C16091j)` with defaults from `nYs/AbstractC16092n.java:120-300`. Only the monetization-relevant keys are listed:

| JSON key | Default | Use |
|---|---|---|
| `crisper_script_v8` | null (use the asset) | Decision script |
| `is_try_it_first_available` | false | Shows "Try it first" |
| `ads_experience` | `"control"` | Script variants such as `watermark_premium_feature_export` |
| `sign_in_disabled_pp_import` | false | Package import without sign-in |
| `share_eligibility_watch_ads_enabled` / `_cap` | false / 0 | Export "watch N ads" |
| `template_export_toggle_enabled` | true | |
| `exported_video_attachment` | NONE (`qr_code_intro` / `qr_code_outro`) | Branding attachment |
| `new_watermark_design`, `watermark_v2_enabled` | false, false | §7 |
| `creator_program_enabled`, `_standby`, `_reward_list`, `creator_ranking_enabled`, `_standby` | false / empty | §10 |
| `upsell_paywall_show_price_differences`, `cloud_cards_and_playful_use_premium_lite_names`, `cloud_cards_and_playful_price_in_cards` | false | Paywall copy |
| `playful_unlock_design` | CALM (`calm_old`, `calm`, `cards_horizontal`, `cards_vertical`) | |
| `playful_unlock_can_dismiss_early` | false | |
| `should_hide_homepage_until_first_paywall_is_shown` | false | |
| `special_event_licenses_enabled` | false | |
| `admob_cmp_enabled` | false | Consent |
| `stacked_intro_offers` | null | §6.4 |
| `ad_mediation_provider` | MAX | §8.1 |
| `admob_*_ad_unit_id`, `max_*_ad_unit_id` | null | Ad units (values not recorded) |
| `is_injet_enabled`, `injet_versioning_file_url` | false / null | §5.5 |
| `technical_events`, `profiling_events`, `analytics_logs_enabled` | empty / false | Analytics filtering ([23](23-backend-network-analytics.md)) |

Other keys (onboarding, landing tab, export menu items, templates, Korean onboarding) are listed in §11.2 and described functionally in [04](04-onboarding-home-projects.md) and [23](23-backend-network-analytics.md). **Confirmed**

### 11.1 Loading pipeline (`nYs`)

| Step | Detail | Cite |
|---|---|---|
| Contract | `AlightSettingsProvider (nYs/InterfaceC16090Ml)`: `invoke()` returns the current `AlightSettings`; `n(OracleResponse)` ingests a response; `rl()` exposes the `StateFlow`; `t()` returns the raw `settings` JSON object | `jadx/sources/nYs/InterfaceC16090Ml.java:5-21` |
| Implementation | `AlightSettingsProviderImpl (nYs/I28)` wraps the Oracle app-settings source and a `MutableStateFlow` (initially null) | `nYs/I28.java:58-68` |
| Ingest | On each Oracle response: keep `rawBody.settings` as a `JSONObject` (failures swallowed), await the typed `AlightSettingsEntity` from the Oracle settings source, map it with `AlightSettingsMapper.toDomain (nYs/AbstractC16092n.m78541nr)` and publish | `nYs/I28.java:74-118`; `nYs/AbstractC16092n.java:146-286` |
| Domain object | `AlightSettings (nYs/C16091j)`: 49 fields (see `toString`) | `nYs/C16091j.java:441` |
| Helper | `isLandingTabProjects (nYs/AbstractC16093w6.m78544n)`: true only when `landingTab == PROJECTS` | `nYs/AbstractC16093w6.java:24-26` |

### 11.2 Enum-valued and UI settings (`monorepo/settings/*`)

All enums are `@Keep` Kotlin enums in `jadx/sources/com/alightcreative/monorepo/settings/`. Parsing is lenient: unknown strings fall back to a default rather than failing.

| JSON key | Enum (values) | Wire strings → value | Default | Cite |
|---|---|---|---|---|
| `landing_tab` | `LandingTab` (PROJECTS, HOME) | `"landing_tab_projects"` → PROJECTS; anything else → HOME | HOME | `LandingTab.java:12-13`; `nYs/AbstractC16092n.java:95-96, 165-168` |
| `navigation_bar` | `NavigationBarStyle` (RESKIN only) | Any string → RESKIN | RESKIN | `NavigationBarStyle.java:12`; `nYs/AbstractC16092n.java:169-172, 301-302` |
| `export_menu_items` | `ExportUIMenuItem` (VIDEO, TEMPLATE, PRESET, PROJECT_PACKAGE, CLOUD_BACKUP, PNG, IMAGE_SEQUENCE, GIF, XML, UNDEFINED) | `video`, `template`, `preset`, `project_package`, `cloud_upload` (→ CLOUD_BACKUP), `png`, `image_sequence`, `gif`, `xml`; other → UNDEFINED | [VIDEO, CLOUD_BACKUP, PROJECT_PACKAGE, PNG, IMAGE_SEQUENCE, GIF, XML] | `ExportUIMenuItem.java:12-21`; `nYs/AbstractC16092n.java:30-38, 43-91, 173-183` |
| `export_menu_items_multishare` | `ExportUIMenuItem` | Same parser | [PROJECT_PACKAGE, XML] | `nYs/AbstractC16092n.java:38, 184-193` |
| `features_with_new_badge` | `ExportFeature` (TEMPLATE, UNDEFINED) | `"template"` → TEMPLATE; other → UNDEFINED | empty list | `ExportFeature.java:12-13`; `nYs/AbstractC16092n.java:100-101, 194-203` |
| `ad_mediation_provider` | `AdMediator` (ADMOB, MAX) | `"admob"` → ADMOB; `"max"` or anything else → MAX | MAX | `AdMediator.java:12-13`; `nYs/AbstractC16092n.java:274, 294-298` |
| `exported_video_attachment` | `ExportedVideoAttachment` (QR_CODE_INTRO, QR_CODE_OUTRO, NONE) | `qr_code_intro`, `qr_code_outro`; other → NONE | NONE | `ExportedVideoAttachment.java:12-14`; `nYs/AbstractC16092n.java:105-109` |
| `playful_unlock_design` | `PlayfulUnlockStyle` (CALM_OLD, CALM, CARDS_HORIZONTAL, CARDS_VERTICAL) | `calm_old`, `calm`, `cards_horizontal`, `cards_vertical` | CALM | `PlayfulUnlockStyle.java:12-15`; `nYs/AbstractC16092n.java:113-135` |

The `ExportFeature` parser compares against a string constant `"template"` that the obfuscator pooled into an unrelated SDK class (`com/safedk/…/C13339c.java:318`); the value is just `"template"`.

**Consumers.** `AdMediator` is switched on by the four ad loaders in `NuI/` (`NuI/C2429n.java:40-44`, `NuI/fuX.java:40-44`, `NuI/Wre.java:39-43`, `NuI/C2420Ml.java:35-39`). No readable caller was found for the `landingTab`, `exportUIMenuItems`, `exportUIMenuItemsMultishare` or `featuresWithNewBadge` getters (`C16091j.m78530r`, `m78518az`, `m78534ty`, `m78519ck`), and `navigationBarStyle` has no getter; their consumers are presumably inside PairIP-stubbed `MainActivity` / export-sheet methods (**Inferred**, see [04](04-onboarding-home-projects.md) §3).

**Remaining non-monetization keys** (defaults from `nYs/AbstractC16092n.java:146-286`):

| JSON key | Default | Use |
|---|---|---|
| `onboarding_show_cards` → `isOnboardingEnabled` | false | Onboarding cards ([04](04-onboarding-home-projects.md) §2) |
| `onboarding_show_skip_button` → `isOnboardingSkipVisible` | false | Onboarding skip |
| `default_resolution_project_creation` | 1080 | New-project default resolution |
| `template_revamped_import_flow_enabled` | false | Template import flow |
| `xml_import_enabled` | false | XML import |
| `preset_save_preview_apply_export_enabled` | false | Preset save/preview/apply/export |
| `mdt_content_library_enabled`, `mdt_content_library_randomized` | false, false | Content library |
| `is_new_templates_experience_enabled` | false | New templates experience |
| `is_korean_style_onboarding` → `isKoreanOnboardingFlowEnabled` | null/false | Korean onboarding flow |


---

## 12. What the mod changed (descriptive)

These observations explain why the decompiled behaviour differs from stock. They are not a recipe.

- **UI gate checks neutralised.** In 15 places the benefit test `iapManager.activeBenefits.contains(X)` is still evaluated, but its result is discarded. In stock it decided whether to show a lock, a badge or a hook. Affected:
  - Effect browser and effect list: MemberEffects (`p226Y/C3607iF:108`, `C3577K:91`, `C3599Zs:96`, `f0P/C13991SF:115,195`).
  - Easing panel: AdvancedEasing (`f0P/C13965P:379,474,670,1095`).
  - Layer and parenting panel: LayerParenting and MemberEffects (`f0P/C14173gn:727,846,930`).
  - Package sharing and import (`p056Fg/afx:1604`, `UO6/C3218Md:371`).
  - Watermark (`fVJ/C14440Ml:47`, whose helper now always reports "hide").

  These sites sit next to the mod's string decryptor calls (`p438s/C187xx`). The rebuild should implement these gates as real conditions.
- **Branding and settings:** the About and drawer branding, and the removed watermark preference ([04](04-onboarding-home-projects.md)).
- **Pre-application layer:** a signature killer and PairIP shim run before the app ([24](24-protection-and-mod.md)).
- **Unchanged:** the IAP manager, middleware, backend contract, Crisper script and export blocker computation are unmodified in this build. **Inferred** (no mod markers found in those classes).

---

## 13. PairIP stubs and decompilation gaps in this area

| Location | Stubs / gap | Reconstruction |
|---|---|---|
| `p154Q/C2653eO` RewardedAdUnlockUseCase | 8 `native` | §8.3 table (**Inferred**) |
| `xAo/I28` CrisperManager | `m84559HI(String)` (log or set the current project), `m84560Ik(activity)` (attach), `m84561r(hook, onContinue)` (trigger), `m84562ty()` (init) | §5.1 (**Inferred**) |
| `MyAccountActivity` (58), `AgreeDeleteAccountActivity` (30) | PairIP | [04](04-onboarding-home-projects.md) |
| `C7428n.m49855uG` (computePurchaseStateAndNotifyObservers), `m49793EN` (verifyPurchases), `m49821UF` (computeActiveLicenses) | JADX region overflow (not PairIP) | **Resolved from smali**, §3.4 |
| `p336f/AbstractC13812Ew$j.invokeSuspend` | JADX region overflow (not PairIP) | Not covered in this pass |

---

## Rebuild notes

1. **Keep one entitlement authority.** An `EntitlementService` should merge three sources: server licences (authoritative), store purchases pending server verification, and short-lived per-project grants. Expose an immutable `EntitlementState{benefits, licences, queryState, errors, source}` as a `StateFlow`. Keep the benefit bitset model. It is compact, makes tiers easy to express as supersets, and serialises cleanly.
2. **Server-verified purchases only.** Verify store tokens server-side, issue licences (type, store, period, expiry, benefits) from the server, and treat client caches as display hints with a TTL. The original uses 15 days for licences and 1 h for SKUs. Clamp time with the server's `msTime` as the original does.
3. **Keep the SKU-to-benefit mapping on the server.** Return it with the SKU list (`benefits`, `can_purchase`, `main_option`, `show`, `default_priority`) so tiers and pricing change without an app release.
4. **Gates as data.** Store the premium effect list, feature-to-benefit mapping and unlock durations as remote config. The checks are: the editor allows "try it first", while export and share are blocked by a computed blocker list (§9.2). This makes the policy consistent across the UI and export.
5. **Per-project rewarded grants.** Use a table keyed by `(projectId, featureId)` with an `expiresAt` set from server time, and purge expired rows on read. Durations should be config, not script constants.
6. **Decision engine.** Replace the V8 script with a declarative rules engine, or a sandboxed JS engine with a typed action schema (`paywall`, `ad`, `popup`, `survey`, `navigate`, `grant`) and explicit `block_flow` semantics. Keep hooks as stable string IDs. Persist frequency-cap counters per scope.
7. **Ads optional.** Keep the ad layer behind an interface (`AdsProvider.showRewarded(location) → watched|dismissed|error`) so a build without ads, or with a different mediator, is a configuration choice.
8. **Accounts.** Use an auth provider with email link, Google and Facebook (or equivalents). Create the server account document lazily (`userSessionBegan` with `expectedAccountVersion`) and throttle with backoff. Make clear in the UI that account deletion does not cancel store subscriptions.
9. **Do not reproduce the mod** (§12) or Bending Spoons-internal SDKs (Monopoly, Oracle, Injet, AdOrable). Use the platform billing library directly, or a vendor-neutral wrapper.

## Open questions

- ~~Merge order and conflict rules in `computeActiveLicenses`~~ **Resolved (smali)**, §3.4: account licences come first, and a local licence is dropped only when an active account licence has the same order number. Still open: does `PremiumFeatures` or `InfiniteProjectSharing` ever reach a client? That is server data.
- The bodies of `RewardedAdUnlockUseCase`, especially `Uo(projectId)`: does it mean "watermark unlocked" or "all export blockers unlocked"?
- The SKU catalogue (`getIAPSkus`) and which SKUs grant `CloudStorageHighTier`. These are server data and are not in the APK.
- How redeemed `AMP*` gifts appear: as a `promotional` licence in `account/{uid}.licenses` (Inferred), or through another path.
- Whether the playful-unlock game outcome affects price or only the presentation.
- The trigger point and filtering of `on_export_completed`. Script 8.10.0 has no branch for it.
