# 21. Share and links

How Ultra Motion 6.6.6 gets projects and exports out of the app and back in through links: the share helper and chooser-result receiver, FileProvider Uris, sharing exported media, sharing projects as plain XML, alight.link project packages (upload, result screen, QR codes), template sharing with the QR intro/outro card, the public-templates backend, Firebase dynamic-link resolution, and deep-link handling into the importer.

The `.amproj` format, the package upload internals (`makeAMProjectPackageId`, Storage layout, `meta.json` = `SharedProjectPackageInfo`, thumbnails) and the download DTOs are specified in [08-storage-packages-backup.md §6.3 and §7](08-storage-packages-backup.md) and are **not repeated** here. Manifest intent filters and FileProvider paths are in [02-manifest-and-components.md §5–6](02-manifest-and-components.md). The export that produces shared media is in [20-export-pipeline.md](20-export-pipeline.md). Callable transport, auth and analytics transport are in [23](23-backend-network-analytics.md).

## Scope & sources

Paths are relative to `analysis/ultra-motion-6.6.6/`.

| Area | Sources |
|---|---|
| Share helper | `jadx/sources/com/alightcreative/share/{AbstractC8322j,AbstractC8323n,ChooserResultReceiver}.java` (`ShareHelper.kt`), `Ken/EnumC1869n.java` |
| Export media share | `jadx/sources/com/alightcreative/export/preview/ExportPreviewActivity.java`, `Y48/AbstractC3635eO.java` |
| XML share | `jadx/sources/p384lK/AbstractC15891n.java` |
| Package share UI | `jadx/sources/gIX/{Dsr,C14529M,C14524C,C14535Z,nKK,rv6,afx,AbstractC14533QJ}.java` |
| Templates | `jadx/sources/gIX/{afx,nKK}.java`, `v5Z/C17507j.java`, `com/alightcreative/app/motion/templates/Template.java`, `com/alightcreative/monorepo/settings/{ExportedVideoAttachment,AlightSettingsEntity}.java` |
| Dynamic links | `jadx/sources/p466wQ/AbstractC17611w6.java`, `com/alightcreative/firebase/{DynamicLinkRequest,DynamicLinkResult}.java` |
| Link import | `jadx/sources/p056Fg/afx.java` (2,599 lines), `com/alightcreative/importer/projectpackage/*.java`, `com/alightcreative/importer/xml/p287ui/*.java` |
| Manifest | `apktool/AndroidManifest.xml:85-212`, `apktool/res/xml/file_paths.xml`, `apktool/res/values/strings.xml:2322-2323` |

Strings marked **Confirmed (decoded)** were recovered from the mod's XOR string arrays (`p438s/C18709…C18715`, `char = arr[off+i] ^ key`), as described in [11](11-editor-architecture.md).

---

## 1. What can leave the app

| What | Trigger | Transport | Format / MIME | Section |
|---|---|---|---|---|
| Exported video/GIF/PNG/ZIP | preview screen "Share" | `ACTION_SEND` + `EXTRA_STREAM` (content Uri) | `video/mp4`, `image/gif`, `image/png`, `application/zip` | §3 |
| Exported media to gallery | preview screen "Save" | `SaveToStorageActivity` → `MediaStore` | same | [20 §7.2](20-export-pipeline.md) |
| Project XML | export menu `EXPORT_XML` | `ACTION_SEND` + stream | `text/xml` (one) / `application/zip` (many) | §4 |
| Project package link | export menu `SHARE_PROJECT` | upload to Firebase, share link text | `text/plain` `"Import Alight Motion Project: <link>"` | §5 |
| QR code of a link | package result screen | share or save JPEG | `image/jpg` | §5.3 |
| Template | export menu `SHARE_TEMPLATE` / template toggle | package upload + MP4 with QR card + link/QR images | `video/mp4` + `image/jpeg` | §6 |
| Cloud backup | `CLOUD_BACKUP` | Firebase Storage | `.amproj` | [08 §8](08-storage-packages-backup.md) |

---

## 2. Share helper (`ShareHelper com/alightcreative/share/AbstractC8322j`)

### 2.1 API (Confirmed, parameter names from `checkNotNullParameter`, decoded)

| Method | Line | Signature | Intent built |
|---|---|---|---|
| `N` | `:122` | `(activity, data: File, mimeType, chooseDialogTitle, eventLogger, shareEventLogType, logOnFirebase)` | `ACTION_SEND`, `EXTRA_STREAM = FileProvider Uri(data)`, `type = mimeType` |
| `T` | `:189` | `(activity, data: File, saveToStorageTarget: File?, indexMedia, saveCompleteMsg, ?, mimeType, chooseDialogTitle, eventLogger, type, callback)` | as `N`, plus `EXTRA_INITIAL_INTENTS = [LabeledIntent(SaveToStorageActivity{internalPath, targetPath, mimeType, saveCompleteMessage, indexMedia})]` when a target exists (`U`, `:248-260`) |
| `aYN` | `:362` | `(activity, text, chooseDialogTitle, eventLogger, type, callback)` | `ACTION_SEND`, `EXTRA_TEXT = "Import Alight Motion Project: " + text`, `type = "text/plain"` |
| `iF` / `fD` | `:437` | `(activity, contentUri, mimeType, chooseDlgMsg, eventLogger, type, callback)` | `ACTION_SEND`, `EXTRA_STREAM = contentUri` |
| `nHg` | `:469` | `(activity, data: String, mimeType, filename, title, …)` | `s7N(data.toByteArray(UTF-8))` |
| `s7N` | `:497` | `(activity, data: ByteArray, mimeType, filename, title, …)` | writes `cacheDir/share/t<millis>/<filename>` (`filename` must be non-empty and contain no `/`, else `"'filename' must be not be empty and may not contain slashes: '<f>'"`), then shares it as a stream |

FileProvider authority: `com.alightcreative.app.motion.fileprovider` (decoded). Its paths are `cache-path` `share/`, `export/` and `debug/` (`res/xml/file_paths.xml`; [02 §6](02-manifest-and-components.md)). **Confirmed**

### 2.2 Chooser and result (`Z`, `:332-360`)

```text
receiver = Intent(activity, ChooserResultReceiver)
flags    = API ≥ 31 ? FLAG_MUTABLE (0x02000000) : FLAG_UPDATE_CURRENT (0x08000000)
intent.addFlags(FLAG_GRANT_READ_URI_PERMISSION)
chooser  = Intent.createChooser(intent, title, PendingIntent.getBroadcast(activity, 0, receiver, flags).intentSender)
startActivity(customize(chooser))         # customize adds the "Save" LabeledIntent when needed
pendingCallback = WeakReference(result -> log + callback)   # static AbstractC8322j.f73131n
pendingMime     = mimeType                                    # static f73132rl
```

A failure to start the chooser is logged as an error result (`ShareResult.Error`, below; error events per §2.3). **Confirmed**

`ChooserResultReceiver` (`BroadcastReceiver`, registered in the manifest, not exported) (`:40-109`, Confirmed):
1. A null context, intent or extras → error `"Malformed intent or missing context"`.
2. It scans every extra for a `ComponentName` (that is `Intent.EXTRA_CHOSEN_COMPONENT`).
3. It resolves the app's **English** label: `getApplicationInfo(pkg, GET_META_DATA)`, then `getResourcesForApplication`, then `updateConfiguration(locale = ENGLISH)`, then `getString(labelRes)` (empty on failure).
4. It logs `"Selected Application Name : packageName=… nonLocalizedLabel=… componentName=…"` and delivers `ShareResult.Success(packageName, nonLocalizedLabel, componentName.flattenToShortString(), mimeType)` to the weak callback. **Confirmed (smali)**: after `share/j.o()` returns the `WeakReference` and `get()` is non-null, it builds `share/n$n(packageName, label, flatComponent, share/j.r())` (the static `pendingMime`) and calls `Function1.invoke` on it (`apktool/smali_classes5/com/alightcreative/share/ChooserResultReceiver.smali:340-366`). The JADX output dropped this `invoke`; the smali proves the callback is delivered. If the reference is null or cleared, nothing is delivered and nothing is logged as an error. The label lookup (`getApplicationInfo(pkg, 0x80)`, English `Configuration`, `getString(applicationInfo.labelRes)`) runs inside `runCatching`; any failure, including `labelRes == 0`, gives `""` (`:244-333`).
5. No component found → `"Could not resolve the app component name"`. Both error messages go through the private helper `rl(message)`, which also really invokes the callback with `ShareResult.Error(message)` (`share/n$j`) when the weak reference is alive (`ChooserResultReceiver.smali:72-100`); JADX dropped that `invoke` too. **Confirmed (smali)**
6. The scan takes the **first** extra whose value is a `ComponentName`, in `Bundle.keySet()` order (`:163-226`). It does not look up `Intent.EXTRA_CHOSEN_COMPONENT` by name. **Confirmed (smali)**

`ShareResult (com/alightcreative/share/AbstractC8323n)`: `Success(packageName, nonLocalizedLabel, componentName, mimeType)` or `Error(message)`. **Confirmed**

### 2.3 Share log types (`ShareEventLogType Ken/EnumC1869n`)

| Value | Success event | Error event |
|---|---|---|
| `PROJECT_PACKAGE_SHARED` | `ProjectPackageSharedExternalApp(packageName, error=null)` (`QmE/InterfaceC2793j.Kk1`) | same with `packageName=null, error=message` |
| `EXPORT_SHARED` | `ExportSharedExternalApp(packageName, null)` (`InterfaceC2793j.Fl`) | same with error |
| `NONE` | — | — |

`AbstractC8322j.WPU` (`:262-297`). **Confirmed**

---

## 3. Sharing exported media

`ExportPreviewActivity` receives the export result ([20 §7.1](20-export-pipeline.md)). It builds a FileProvider Uri for `DATA_FILE` and shares it with the helper (`EXPORT_SHARED`), adding the "Save to storage" initial intent. On `ShareResult.Success` it increments `Persist.projectsShared` and logs `share_exportedmedia {format = mimeType, duration_seconds, width, height, target = nonLocalizedLabel}` (`m52150y`, `:1436-1460`). A save logs the same event with `target = "save"` (`:603-614`). In template mode, the link and QR JPEGs are shared as extra items (`a63`, `:767-776`, MIME `image/jpeg`), and "copy link" puts `TEMPLATE_LINK` on the clipboard under the label `"Alight Motion Project Link"` (`:1067`). **Confirmed (decoded)**

---

## 4. Sharing projects as XML (`XmlShare p384lK/AbstractC15891n`)

`rl(activity, selectedProjects, eventLogger, scenes, snapshots)` (`:110-160`). Flow details are in [08 §6.3](08-storage-packages-backup.md); the decoded names are:

- Logs `Started(exportFormat = 0x7f0a0080 /* action_export_xml */, [id])` per project. On success it logs `Completed` per snapshot; on failure, `Failed(…, IllegalStateException(message))` and rethrows (`:120-158`). **Confirmed**
- **One project:** the scene is serialized pretty with the header comment. Each snapshot's `fileSize` is set to the UTF-8 byte length. It is shared through `nHg` as `<title or id>.xml`, MIME `text/xml` (`:163-186`). **Confirmed (decoded)**
- **Several projects:** the raw `projects/<id>.xml` files are zipped into `cacheDir/share/t<millis>/alight_motion_xml_<yyyyMMdd_HHmmss>.zip`. The entry name comes from `RunnableC16915.m81427(info, file)`. `"Temporary path for export file already exists."` guards collisions. Shared as `application/zip` (`:51-100`, `:189-200`). **Confirmed (decoded)**
- The XML is imported back by `ImportActivity` (`text/xml`, `application/xml`, `application/zip`; [02 §5.2](02-manifest-and-components.md), [08 §6](08-storage-packages-backup.md)).

---

## 5. Project packages (alight.link)

### 5.1 Share launcher (`ProjectPackageShareLauncher gIX/Dsr`)

`J2(activity, selectedProjects, eventLogger, iapManager, snapshots)` (`:305-350`): it loads each `projects/<id>.xml`, builds `ProjectInfo`s, and shows a confirmation dialog ("Share N projects", a plurals res). On confirm it calls `xMQ`.

`xMQ(activity, projects, eventLogger, iapManager, scenes, snapshots, thumbnailMaker?, flag)` (`:395-439`, Confirmed):
- `isPreset = all projects are PRESET`.
- **Signed in** (`FirebaseAuth.uid != null`): run `C14525j` → `ProjectPackageShare.mUb` ([08 §7.1](08-storage-packages-backup.md)), then show the result list.
- **Not signed in**: log `qfL(PRESET_EXPORT|EXPORT)` and show a sign-in prompt. Cancel → `Z5b(...)` and `share_projectpkg_logincancel`. Sign in → `eh(PRESET_EXPORT|PROJECT_PACKAGE_EXPORT)`, `share_projectpkg_login`, then `PJ9.DAz.fD(activity) { retry xMQ }` (sign-in flow, [22](22-account-iap-monetization.md)). **Confirmed (decoded)**

Upload result `BuildAndUploadProjectPackageResult (gIX/C14524C)`: `link`, `largePackage`, `litePackageAvailable`, `uploadSize`, `projectPackageId`, `bitmaps` (large, medium, small, tiny thumbnails; `gIX/C14528Lu`, `C14536aC`). **Confirmed**

### 5.2 Link forms

| Form | Example | Produced by | Conf. |
|---|---|---|---|
| Long link | `https://alightcreative.com/am/share/u/<uid>/p/<packageId>` | `AbstractC14533QJ:3400-3406`; `Template.getDownloadURI` | Confirmed |
| Short link | `https://alight.link/<code>` (from server `shortLink`; `alight.link/sample` in sample mode) | server | Confirmed |
| Firebase domain | `alight.page.link`, `alightcreative.page.link`, `alight.to` | manifest filters on `MainActivity` | Confirmed |
| Tracking | `?source=link`, `?source=qr`, `?source=videoqr` appended to the link (`gIX/afx.rl`) | template flow | Confirmed |

### 5.3 Result screen and QR codes

`ProjectPackageShareResultAdapter (gIX/C14529M)` lists `ProjectPackageSaveItem (gIX/C14535Z){link, bitmap, filename, type}` rows. **Confirmed (decoded)**
- **Share QR code:** write the QR JPEG and share it as `image/jpg` through `iF` with chooser title `"Share QR Code"` and type `PROJECT_PACKAGE_SHARED`. On failure: `"Export Failed"` / `"Something went wrong while trying to create a JPEG file for sharing."`.
- **Save QR code:** log `nH(snapshot with sharing format QRCODE)`, then start `SaveToStorageActivity` with `targetPath = Pictures/Alight Motion/<title> [v<…>].jpg`, `mimeType = image/jpg`.
- **Share link:** `aYN` text share (`"Import Alight Motion Project: " + link`).
- **Copy link:** clipboard label `"Alight Motion Project Link"`.

QR generation (`gIX/nKK.HI(text, margin?)`, `:116-146`): a bundled ZXing-style encoder (`QrMultiFormatWriter (p210WS/C3436w6).n(text, QR_CODE, 500, 500, hints{MARGIN})`, `jadx/sources/p210WS/C3436w6.java:29-34`, which accepts only `QR_CODE` and delegates to `QRCodeWriter (p218X5/C3523j)`; call site `gIX/nKK.java:133`) produces a 500×500 bitmap, black `0xFF000000` on white `0xFFFFFFFF`. `QrCodeStyle (gIX/rv6)` variants: `QrCodeDark`, `QrCodeLight`, `ThumbDark`, `ThumbLight`, `Custom(width, …)`; each has a `bgRect` and corner radius. The link image composes the project thumbnail with the QR and the title (`nKK.gh`, `:443-468`). Error dialog: `"<title>"`, `"<message>\n\nReason: <throwable>\n\nVersion: 5.0.273.1028425(1028425)"` (`nKK.aYN`, `:369-380`). **Confirmed (decoded)**

---

## 6. Templates

### 6.1 Template toggle export (`TemplateExportFlow gIX/afx.t`, `:360-386`)

Inputs: `scene`, `projectID`, `params` (MP4), `eventLogger`, `iapManager`, `watermarkOptions`, `exportSnapshot`, `templateToggleExportSnapshot`, `thumbnailMaker`, `exportedVideoAttachment`. **Confirmed**

```mermaid
sequenceDiagram
  autonumber
  participant ED as EditActivity
  participant TF as TemplateExportFlow (gIX/afx)
  participant PK as ProjectPackageShare (gIX/AbstractC14533QJ)
  participant QR as QR/Link composer (gIX/nKK)
  participant EX as ExportFlow (p160Qk) — doc 20
  participant PV as ExportPreviewActivity
  ED->>TF: t(scene, params, attachment, …)
  TF->>PK: mUb(uid, [projectInfo], scenes, snapshots, thumbMaker)
  PK-->>TF: BuildAndUploadProjectPackageResult(link?)
  TF->>QR: link image (link?source=link, thumbnail)
  TF->>QR: QR bitmap (link?source=qr)
  TF->>QR: in-video QR (link?source=videoqr, margin 0) → JPEG
  TF->>QR: rl(scene, params, attachment, qrFile, style) → (scene', params')
  TF->>EX: xMQ(scene', params', "mp4", "video/mp4", …, qrCodeGenerationError)
  EX-->>TF: ExportFlowResult
  TF->>PV: launch with TEMPLATE_LINK, TEMPLATE_TITLE, TEMPLATE_LINK_DATA, TEMPLATE_QR_DATA
```

Attachment composition (`gIX/nKK.rl`, `:528-583`, Confirmed):
- `ExportedVideoAttachment` (remote `exported_video_attachment`): `QR_CODE_INTRO` → (3000 ms, 0), `QR_CODE_OUTRO` → (0, 3000 ms), `NONE` → (0, 0). With no QR file or `NONE`, the scene is unchanged.
- Intro: trim every element's start and shift it by 3,000 ms.
- For each non-zero card (at 0 or at the old `totalTime`): add a default camera element, a full-scene rectangle `ShapeElement` with a solid colour fill (`R.color` background), and a centred rectangle `ShapeElement` with `FillType.MEDIA` = `Uri.fromFile(qrJpeg)`, sized by the style (`AbstractC13580j.Uo`). Set `startOfNoWatermarkPeriod = cardStart` and `durationOfNoWatermarkPeriod = 3000`.
- `params.endFrame = frameNumberFromTime(root.totalTime, fphs) − 1` (`C18713.f114255 ^ 464` = −1 with the initial key value; **Inferred**, because the key field is not `final`).

Failures while creating the images show `"Template Export Failed"` with `"Something went wrong while trying to create a link image."` or `"… a QR code image."`; the export continues without that image. **Confirmed**

Remote flags: `template_export_toggle_enabled`, `exported_video_attachment`, `template_revamped_import_flow_enabled`, `is_new_templates_experience_enabled` (`AlightSettingsEntity.java:68`). **Confirmed**

### 6.2 Public templates backend (`PublicTemplatesRepository v5Z/C17507j`)

| Call | Method | URL | Notes |
|---|---|---|---|
| list page | GET (Volley `C3018j` typed request) | `https://alight-motion.bendingspoons.com/v1/templates/public-templates?limit=200&offset=<page·200>` | page cache in memory (`Map<Int, List<Template>>`, synchronized) |
| download count | POST (`StringRequest(1, …)`) | `…/v1/templates/public-templates/<templateId>/increment-downloads-count` | blank id → `"Template ID must not be blank"` |

Local DataStore keys: `seenTemplateIdsKey`, `savedTemplateIdsKey` (string sets), `hasEverSwipedReelsVerticallyKey` (bool) (`:766-777`). **Confirmed**

`Template` DTO (`templates/Template.java`, Moshi, Parcelable, Confirmed):

| JSON | Field | Notes |
|---|---|---|
| `firebase_user_id` | `firebaseUserId` | |
| `template_id` | `templateId` | the package id |
| `created_at` | `createdAt` | |
| `original_template_id` | `originalTemplateId` | |
| `video_url` | `videoUrl` | `getSmallVideoUrl()` replaces `video-preview.mp4` with `video-preview-small.mp4` |
| `thumbnail_url` | `thumbnailUrl` | |
| `downloads_count` | `downloadsCount` (int, default 0) | |
| `tags` | `_tags` → `List<Tag>` | `Tag` is a value class; default tag `"For You"` |
| — | `downloadURI` | `https://alightcreative.com/am/share/u/<uid>/p/<templateId>` (null if either part is empty) |
| — | `trackingValue` | `downloadURI.toString()`, or `"<uid>/<templateId>"` |

Opening a template uses `downloadURI`, which goes through the same alight.link importer (§7.3).

---

## 7. Incoming links

### 7.1 Entry points (manifest, Confirmed)

| Component | Filter | Notes |
|---|---|---|
| `MainActivity` | `https` and `http` hosts `alight.to`, `alightcreative.page.link`, `alight.page.link` (`@string/importing_firebase_dynamic_link`), `alightcreative.com` with `pathPrefix /am/share/u/` (all `autoVerify`) | dynamic links and long share links |
| `MainActivity` | `https://alight-creative(-staging).firebaseapp.com/__/auth/links` | email-link sign-in ([22](22-account-iap-monetization.md)) |
| `ImportActivity` | `VIEW alightmotion:` scheme; `SEND` `application/zip`, `application/xml`, `text/xml`; `SEND`/`VIEW` `*.amproj` (`file`, `content`) | XML import; see [02 §5.2](02-manifest-and-components.md) for the MIME dispatch (an `.amproj` with an unsupported MIME ends in "Unsupported file type") |
| `ElementDownloadActivity` | internal | WebView element store; intercepts `/am/share/u/` URLs ([08 §7.3](08-storage-packages-backup.md)) |

### 7.2 Dynamic link resolution (`DynamicLinkResolver p466wQ/AbstractC17611w6`)

`nr(activity, intent, eventLogger, logResolved, cont)` (`:600-680`, Confirmed):
1. `source = intent.data.getQueryParameter("source")`.
2. Rewrite `//alight.link/` to `//alight.page.link/` in the data string (missing → `"No link to resolve"`).
3. Log `AppOpenedFromLink(link, source)` (`InterfaceC2793j.Dsr`).
4. If the path already starts with `/am/share/u/` → return it.
5. Otherwise call the Firebase callable **`resolveDynamicLink`** (`Uo`, `:549-597`), wrapped in the `typedCall` helper (Moshi, log tag `"FFunc"`):
   - request `DynamicLinkRequest { "short_link": <link> }`;
   - response `DynamicLinkResult { "long_link": String?, "result": String?, "reason": String? }`;
   - events: `Started` before the call; `Completed(description = reason)` (`QmE/I28`) when `long_link != null`; otherwise `Failed(reason)` (`QmE/Wre`) and log `"resolveDynamicLink: failed: <result>"`.
6. A null long link → `"Failed to resolve dynamic link"`. If `logResolved`, log `AppOpenedFromLink` again with the resolved link.
7. The resolved path must start with `/am/share/u/`, else `"Invalid project package link:\n<uri>"`.

`O(activity, url, logger, flag)` wraps a string in `Intent(ACTION_VIEW, Uri.parse(url))` and calls `nr`. **Confirmed**

### 7.3 Package link import (`AlightLinkImporter p056Fg/afx`)

```mermaid
sequenceDiagram
  autonumber
  participant OS as Android
  participant MA as MainActivity
  participant LI as AlightLinkImporter (p056Fg/afx)
  participant DL as DynamicLinkResolver (p466wQ)
  participant FF as Firebase Functions
  participant ST as Firebase Storage
  participant IM as Package importer (p113LM/qYU)
  OS->>MA: VIEW https://alight.link/xyz?source=qr
  MA->>LI: handle(uri) with progress dialog
  LI->>DL: O(activity, uri) — rewrite host, resolveDynamicLink
  DL-->>LI: https://alightcreative.com/am/share/u/UID/p/PID
  LI->>LI: parse segments [am,share,u,UID,p,PID]
  LI->>LI: event alink_launch {uid, projectId, sp}
  LI->>FF: getProjectMetadata(AlightLinkMetadataRequest)
  FF-->>LI: AlightLinkMetadataResponse{result, info, download, liteVersionAvailable, freeUserMaxDownloadSize, …}
  alt result != success
    LI->>OS: error dialog ("no-permission" → "No Permission", "admin_unavailable", else message) + alink_verifyfail
  else unavailableNotice set
    LI->>OS: notice dialog
  else needs newer app or unsupported type
    LI->>OS: alink_unsupported; "Check for Update" / Cancel
  else
    LI->>OS: popup: thumbnail, project list "• title", "Total: size" + alink_popup {…, allowed}
    alt download == "allowed"
      LI->>FF: requestProjectDownload(RequestProjectDownloadRequest{liteVersion})
      FF-->>LI: downloadUri
      LI->>ST: download to cache/share/import_<ms>.tmp
      LI->>IM: import(file, templateLink = share path) — alink_import_begin / alink_import_complete
    else "sub-required-size" / "sub-required-other"
      LI->>OS: paywall (lite version offered if liteVersionAvailable)
    else "not-allowed"
      LI->>OS: message
    end
  end
```

Details (`p056Fg/afx.java`, **Confirmed (decoded)** unless noted):
- Path parse `M7(uri)` (`:2222-2239`): drop 2 segments, then require `u`, `<uid>`, `p`, `<pid>`; anything else → "invalid link" dialog.
- Callable names: `getProjectMetadata` and `requestProjectDownload` (`:2090-2093`; decoded, which confirms the name 08 marked as Inferred). Request fields: `uid`, `pid`, `platform = "android"`, `appBuild = 1028425`, `acctTestMode = Persist.acctTestMode` in test mode else `"normal"` (`:2095`, `:1263`).
- Debug/staging: a staging link uses Storage bucket `gs://alight-creative-staging.appspot.com` (`:2088`). A mismatch shows "Staging/Production Mismatch" when the package is too large for a free download (`:1606`).
- Compatibility (`:1390-1440`): the package is **supported** if `maxFFVer ≤ SceneKt.MAX_SUPPORTED_PROJECT_FORMAT_VERSION` and every `requiredEffects` id resolves (`VisualEffectKt.visualEffectById`), or if the sharer's `amVersionCode ≤ 1028425`. A package with an unknown format or effects from a newer app version → `alink_unsupported` with "Check for Update". Packages whose project `type` is not allowed in this context (element vs project) are also rejected. **Inferred** (the type constant is only partly decoded: `"preset"`, `"element"`).
- Popup bundle (`alink_popup`): `size`, `projectCount`, `amVerCode`, `amVerName`, `shareDate`, `sp` (`Persist.updateSp`), `allowed`.
- `download` gate values: `"allowed"`, `"sub-required-size"` (shows `freeUserMaxDownloadSize` formatted; offers the lite version if `liteVersionAvailable`), `"sub-required-other"`, `"not-allowed"`.
- Import events: `alink_import_begin {uid, projectId, size, projectCount, amVerCode, amVerName, shareDate, sp}`; `alink_import_complete {…, missingMediaCount, audioCount, videoCount, imageCount, otherCount}` (`:1164-1179`, `:1248-1259`); a missing-media dialog titled `"Missing Media"`.
- Error results: `alink_verifyfail {sp, projectId, uid, success}`; `errorCode "no-permission"` → `"No Permission"`, `"admin_unavailable"`, else `"Unknown"`; the dialog adds `"Error: …\nLink: …"`.
- Download target and import: `cacheDir/share/import_<millis>.tmp` → `qYU.m7157Xw(activity, file, onFail, templateLink)`; the templateLink marks the project as coming from a share ([08 §7.3](08-storage-packages-backup.md)).

### 7.4 Element downloads

`ElementDownloadActivity` hosts the element store WebView. It intercepts `…/am/share/u/…` navigations and feeds them into the same importer with the element context; see [08 §7.3](08-storage-packages-backup.md). **Confirmed**

---

## 8. Analytics summary

| Event | Params | Where |
|---|---|---|
| `share_exportedmedia` | `format`, `duration_seconds`, `width`, `height`, `target` | §3 |
| `ExportSharedExternalApp` / `ProjectPackageSharedExternalApp` | `packageName`, `error` | §2.3 |
| `share_projectpkg_start`, `_begin_upload` {`uploadSize`, `projectCount`}, `_upload_complete`, `_upload_fail` {`failReason`} | | [08 §7.1](08-storage-packages-backup.md) |
| `share_projectpkg_login`, `share_projectpkg_logincancel` | — | §5.1 |
| `AppOpenedFromLink` | `link`, `source` | §7.2 |
| resolveDynamicLink `Started` / `Completed(description)` / `Failed(reason)` | | §7.2 |
| `alink_launch`, `alink_popup`, `alink_unsupported`, `alink_verifyfail`, `alink_import_begin`, `alink_import_complete` | see §7.3 | §7.3 |
| `Started`/`Completed`/`Failed` with `exportFormat = 0x7f0a0080` | | XML share §4 |

---

## Rebuild notes

- **One share helper**: `ACTION_SEND` via `createChooser` with an `IntentSender` callback (to learn the chosen app), `FLAG_GRANT_READ_URI_PERMISSION`, and FileProvider Uris under `cache/share` and `cache/export`. Resolve the chosen app's English label for analytics. Keep the optional "Save to storage" `LabeledIntent` in `EXTRA_INITIAL_INTENTS`.
- **Link scheme to preserve**: canonical long links `https://alightcreative.com/am/share/u/<uid>/p/<packageId>`; short links on `alight.link`, rewritten to `alight.page.link` before resolution; resolution through a server function (`resolveDynamicLink {short_link} → {long_link, result, reason}`). Firebase Dynamic Links is shut down, so a rebuild needs its own short-link service with the same request and response shape, and must keep accepting the long form directly.
- **Import gate**: fetch metadata first (title, size, required effects, max format version), show a confirmation popup, enforce version and effect compatibility before download, then download with a server-issued URL (`requestProjectDownload`) to a temp file and import with the share path as provenance.
- **Templates**: the template is a shared package plus a preview video. Keep `downloadURI` derivation from `(firebase_user_id, template_id)` and the `?source=` tracking (`link`, `qr`, `videoqr`). The QR card is a scene transform applied before export: shift by the card length for an intro, append for an outro, and suppress the watermark during the card.
- **QR**: 500×500, black on white, configurable margin; any ZXing-compatible encoder.

## Open questions

1. ~~`ChooserResultReceiver` callback delivery~~ **Resolved (smali)**: both the success and the error paths invoke the weak callback (§2.2, steps 4-5).
2. The exact project-type rule in the link popup (`p056Fg/afx:1410-1440`): which types are refused in normal vs element context.
3. How the public templates list is filtered or tagged server-side (only `tags` and paging are visible).
4. Whether `SHARE_TEMPLATE` without the toggle also uploads a `video-preview.mp4` for the public catalogue (no client upload of that file was found; probably generated server-side).
5. `.amproj` files opened from a file manager reach `ImportActivity`, whose ViewModel accepts only XML/zip MIME types. Which path, if any, imports a raw `.amproj` from a `VIEW` intent? `MainActivity` (PairIP) may handle it.
