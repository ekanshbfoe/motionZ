# 08 · Storage, packages and backup

How Ultra Motion 6.6.6 keeps state on the device and moves projects off it: the private file layout, project files and their crash-safe save, the project-list cache, preferences, the `.amproj` package format, XML import and validation, shared project packages (alight.link), cloud backup, the local export cache, and the Room database.

## Scope & sources

All paths are relative to `analysis/ultra-motion-6.6.6/`. Java is under `jadx/sources/`.

| Area | Main sources |
|---|---|
| Directory helpers | `HI0/afx.java` (FileUtils), `HI0/C1272Q.java` (ContentResolver wrapper) |
| Project list | `com/alightcreative/app/motion/project/{ProjectInfo,ProjectInfoCache,AbstractC7992j}.java`, `six/AbstractC17059w6.java` |
| Project save | `p113LM/Wre.java` (ProjectDocument), `GWY/AbstractC1193j.java`, `Ko8/*.java`, `LdY/*.java` |
| Preferences | `com/alightcreative/app/motion/persist/*.java` |
| `.amproj` | `p113LM/{iwV,qYU,psW,Dsr,C1994Md,C2009aC,C2018j,C2021n}.java` |
| XML import | `com/alightcreative/importer/**`, `r53/*.java`, `Ko8/UGc.java`, `p384lK/AbstractC15891n.java` |
| Shared packages | `gIX/{AbstractC14533QJ,AbstractC14541h,Dsr}.java`, `com/alightcreative/export/projectpackage/*.java`, `p466wQ/AbstractC17606eO.java`, `p056Fg/afx.java` |
| Cloud backup | `com/alightcreative/backup/domain/usecases/internal/*.java`, `okd/EnumC16242n.java` |
| Export cache | `p160Qk/{AbstractC2763j,AbstractC2767r,Dsr}.java` |
| Room | `com/alightcreative/room/*.java`, `p337f2/*.java`, `p054Fb/C0913j.java`, `fgG/C14451j.java`, `p094JK/*.java` |

The project XML schema itself is in [07](07-project-xml-format.md). This doc only covers how XML files are stored, packed and moved.

Notes on evidence:
- Many string constants in mod-touched classes go through the mod's string decryptor (`p438s/C18709`…`C18716`, all `native`). Their values cannot be read statically. Where this doc gives a value for one, it is tagged **Inferred** and the reasoning is stated.
- Some integers are hidden as XORs with public static fields of the mod's `s.*` classes. Their initial values are `C18709.f114251=-611`, `C18710.f114252=317`, `C18711.f114253=-884`, `C18712.f114254=664`, `C18713.f114255=-465`, `C18714.f114256=843` and `C18715.f114257=-940` (`p438s/*.java`). Values decoded with these are **Inferred**, because the fields are not `final`.

---

## 1. On-disk layout

```mermaid
graph TD
  subgraph filesDir["filesDir (/data/data/com.alightcreative.motion/files)"]
    P["projects/<br/>UUID.xml · .xmlbak · .xmltmp · (.xml.bak legacy)"]
    M["media/<br/>imported package media, named HASH.ext"]
    UF["userfonts/"]
    DF["dlfonts/"]
    UN["undo/<br/>TAG_UUID_present|past_N|future_N.state"]
  end
  subgraph cacheDir["cacheDir"]
    PC["pcache.json"]
    PT["project_thumbs/ ID_LASTMOD.jpg|png"]
    VT["videothumbs/"]
    TMP["temp/ import_packaged_project_media.tmp"]
    SH["share/ tMILLIS/*.amproj, import_MILLIS.tmp"]
    CL["cloud/ tMILLIS/*.amproj, import_MILLIS.tmp"]
    EX["export/ SHA1/ title.ext + meta.json"]
    IC["image_cache/ (Coil)"]
    DBG["debug/edoc_MILLIS/"]
  end
  subgraph prefs["shared_prefs/"]
    DP["default prefs: com.alightcreative.motion.* keys"]
    SM["com.alightcreative.motion.smap.PROPERTY (one file per map pref)"]
  end
  DB["databases/alight_motion_database.db (Room)"]
```

### 1.1 `FileUtils (HI0/afx)`: every helper

Each helper calls `mkdirs()` on its directory, so a missing directory is created on first access. **Confirmed**

| Method | Returns | Line | Callers (purpose) | Conf. |
|---|---|---|---|---|
| `m4464az(ctx)` *projectsDir* | `filesDir/projects` | `HI0/afx.java:132` | project refresher `project/AbstractC7992j:251`; `p113LM/psW:213` (unused-media scan); `p113LM/Wre:298` (diagnostic listing) | Confirmed |
| `m4472o(ctx, String id)` *projectXml* | `projects/<id>.xml` | `:290` | Readers and writers everywhere: `GWY/AbstractC1193j` (duplicate, delete), `Ko8/I28` (delete), `p113LM/iwV:212` and `qYU:374` (package/restore), backup `UGc`/`C8217Ml`/`C8223eO` (sync mtime), `gIX/*` (share), `p160Qk/AbstractC2767r:324` (export-cache validity), `p384lK/AbstractC15891n:76` (XML share), `xhQ/I28:100`, `p120M/{C2128S,Sis}` (open from feed), `p482yc/C17928Pl:321` (list item), `six/AbstractC17059w6:96` (thumbnail), `p493zd/AbstractC18209w6:265`, preset preview `presetpreview/p288ui/fuX:699` | Confirmed |
| `m4463Z(ctx, UUID)` | `projects/<uuid>.xml` | `:119` | New-file writers: `GWY/AbstractC1193j:27` (duplicate), `Ko8/UGc:69,92` (import/save), `Ko8/C1922QJ:53` (read), `qYU:656` (package import), `r53/C16669w6:45`, `p120M/xTb:358` (save element), `p098Je/CN3:74` (save element from layer), `TutorialActivity:498`, `EditActivity` helper `activities/C7627VS:371`, `f0P/C14173gn:663` (linked-scene existence check), `gIX/afx:258`, `p113LM/Wre:388` (working file) | Confirmed |
| `m4462XQ(ctx, String)` | `projects/<id>.xmlbak` | `:112` | Refresher fallback; delete in `GWY/AbstractC1193j:78`, `Ko8/I28:37` | Confirmed |
| `m4460S(ctx, UUID)` | `projects/<uuid>.xmlbak` | `:81` | `p113LM/Wre:145` (save rotation) | Confirmed |
| `WPU(ctx, String)` | `projects/<id>.xmltmp` | `:105` | Refresher fallback; delete in `GWY:79`, `Ko8/I28:38` | Confirmed |
| `aYN(ctx, UUID)` | `projects/<uuid>.xmltmp` | `:125` | `p113LM/Wre:140` (save staging) | Confirmed |
| `m4456Ik(ctx, String)` | `projects/<id>.xml.bak` | `:50` | Refresher 4th fallback only (`AbstractC7992j:317`) | Confirmed |
| `m4473r(ctx, UUID)` | `projects/<uuid>.xml.bak` | `:304` | `p113LM/Wre:271` (4th restore candidate) | Confirmed |
| `m4467gh(ctx)` *mediaDir* | `filesDir/media` | `:154` | `HI0/C1272Q:90,124` (`am:` URI resolution), `qYU:135,274,423` (media extraction), `psW:219` (cleanup), `p108Kp/AbstractC1946n:138`, `p493zd/AbstractC18209w6:283` (`am:` to absolute path) | Confirmed |
| `m4477ty(ctx)` | `cacheDir/temp` | `:337` | `qYU:136,275` (temp copy of a video for metadata probing) | Confirmed |
| `xMQ(ctx)` | `filesDir/userfonts` | `:344` | `fonts/CN3`, `activities/C7977zP`, `FontBrowserActivity` (user-imported fonts) | Confirmed |
| `m4458KN(ctx)` | `filesDir/dlfonts` | `:65` | `fonts/CN3` (downloaded fonts) | Confirmed |
| `m4455HI(ctx)` | `cacheDir/videothumbs` | `:42` | `scene/rendering/SceneRenderingKt`, `widget/nSC` (timeline video thumbnails) | Confirmed |

No code writes `.xml.bak` (grep for `"xml.bak"` only hits `afx`). It is a legacy read-only fallback. **Inferred**

### 1.2 Other storage locations

| Location | Owner | Content | Conf. |
|---|---|---|---|
| `cacheDir/pcache.json` | `project/AbstractC7992j:231`, `backup/.../UGc:54` | Moshi JSON `ProjectInfoCache` (§3.2) | Confirmed |
| `cacheDir/project_thumbs/<id>_<lastModified>.(jpg\|png)` | `six/AbstractC17059w6:157,72` | Home-list thumbnail cache. JPEG q70 for SCENE/PRESET, PNG q80 for ELEMENT (keeps alpha). Cloud entries are fetched from `medThumbUrl`. | Confirmed |
| `filesDir/undo/` | `LdY/AbstractC2065Ml:181` | Undo snapshots `<tag>_<uuid>_present.state`, `_past_<n>.state`, `_future_<n>.state`. Each is project XML from `serializeScene` with all defaults (the call passes `false` values but mask 62 discards them), raw-Deflate compressed (`LdY/C2066j:28`, `HI0/AbstractC1295s4`). Files older than 3 h (10,800,000 ms) that are not in use are deleted (`:192`). Bundle keys are `undomgr.<tag>.instancetag`, `.pastcount` and `.futurecount`. Details in [11](11-editor-architecture.md). | Confirmed |
| `cacheDir/export/<sha1>/` | `p160Qk/AbstractC2763j:1044` | Exported file plus `meta.json` (§10) | Confirmed |
| `cacheDir/share/t<millis>/<title> <yyyyMMdd_HHmmss>.amproj` | `gIX/AbstractC14533QJ:2314` | Package built for a share link | Confirmed |
| `cacheDir/share/import_<millis>.tmp` | `p056Fg/afx:2429` | Downloaded shared package before import | Confirmed |
| `cacheDir/cloud/t<millis>/<title> <ts>.amproj` | `backup/.../C8217Ml:3400` | Package built for cloud backup (deleted after upload) | Confirmed |
| `cacheDir/cloud/import_<millis>.tmp` | `backup/.../C8223eO:597` | Downloaded `projectfiles.zip` before restore | Confirmed |
| `cacheDir/<enc>/<enc><millis>…` | `p384lK/AbstractC15891n:61`, `gIX/nKK:157` | XML-share zip and QR/link images. The path segments are encrypted. | Inferred |
| `cacheDir/image_cache` | `p163R/C2814w6:33` | Coil disk cache, 2% of disk | Confirmed |
| `cacheDir/debug/edoc_<millis>` | `qHw/C16526vd:335` | Debug dumps | Confirmed |
| `shared_prefs/<pkg>_preferences.xml` | `persist/C7985Ml:47` | Main preferences (§4) | Confirmed |
| `shared_prefs/com.alightcreative.motion.smap.<prop>.xml` | `persist/I28:40` | Map-valued preferences (§4.1) | Confirmed |
| `databases/alight_motion_database.db` | `fgG/C14451j:27` | Room (§10) | Confirmed |

Cache cleanup helpers in `ExportCacheCleaner (p160Qk/AbstractC2767r)`: `WPU` wipes `cache/export` (`:217`), `aYN` wipes `cache/share` (`:240`), `m9947r` deletes `cache/share` files older than a threshold (`:365`), and `m9942gh` prunes export dirs by `meta.json` (§10). **Confirmed**

---

## 2. Project files and the save path

A project is one UTF-8 XML file `projects/<UUID>.xml` (schema in [07](07-project-xml-format.md)). The file name is the project ID, and IDs are random UUIDs. Media is referenced by URI (`content:`, `file:`, `am:` and so on) and is **not** copied into `projects/`. Only package import copies media, into `files/media`. **Confirmed**

### 2.1 `ProjectDocument (p113LM/Wre)`: crash-safe autosave

The editor (`EditActivity`, PairIP stubs, see [99-roadblocks R1](99-roadblocks.md)) and the template-import preview (`template/importpreview/p291ui/*`, built through `IvA/AbstractC1497qz:1928`) own one `p113LM.Wre`. It holds a `SceneHolder`, the project UUID, a main-thread `Handler`, and a single-thread executor (`Wre.java:82-119`). **Confirmed**

| Member | Behavior | Conf. |
|---|---|---|
| `m7073nr()` | `projects/<uuid>.xml` (working file) | Confirmed |
| `m7059J2()` / `m7060O()` | `.xmltmp` / `.xmlbak` for the same UUID | Confirmed |
| `qie(force)` | Schedules a save: removes the pending runnable, then `postDelayed(saveRunnable, 776 ^ C18712.f114254)`, which is **400 ms**. With `force=true` it first clears the last-saved snapshot, so the save always writes. (`:391-396`) | Confirmed (delay value Inferred) |
| saveRunnable | Hops to the executor and calls `m7071az(false)` (`:158-164`) | Confirmed |
| `m7071az(writeIfMissing)` | See the algorithm below (`:215-235`) | Confirmed |
| `m7072gh(bundle, isFinishing)` | onSaveInstanceState: saves with `m7071az(!isFinishing)`, then puts the UUID, `editingNestedSceneIds` (long[]) and `templateLink` into the Bundle. The key names are encrypted. (`:241-247`) | Confirmed (keys Unknown) |
| `mUb(bundle, intent)` | Open or restore (see below) (`:255-383`) | Confirmed |
| `xMQ()` | Re-reads `.xml` into the holder (revert) (`:402-405`) | Confirmed |

Save algorithm (`m7071az`), under a global lock `C2005n`:

```mermaid
sequenceDiagram
  participant E as Editor
  participant W as ProjectDocument (LM.Wre)
  participant FS as projects/
  E->>W: qie() (on every change)
  W-->>W: debounce 400 ms, then executor
  W->>W: root = holder.rootScene
  alt root !== lastSaved OR (!xml.exists && writeIfMissing)
    W->>W: xml = serializeScene(root, pretty=false, updateModifiedTime=true, includeExternalMedia=true)
    W->>FS: write UUID.xmltmp (FileOutputStream, flush, fd.sync())
    W->>FS: read back .xmltmp, must equal xml, else throw IllegalStateException
    W->>FS: delete UUID.xmlbak
    W->>FS: rename UUID.xml to UUID.xmlbak
    W->>FS: rename UUID.xmltmp to UUID.xml
    W->>W: lastSaved = root
  end
```

The change test compares object identity (`!=`) on the immutable `Scene`. A rebuild needs an equivalent "dirty" token. **Confirmed** (`:219`)

Open or restore (`mUb`):
1. With a saved-instance Bundle: read the UUID from it, then try, in order, `.xml`, `.xmlbak`, `.xmltmp` and `.xml.bak`. Use the first that parses. Push all its `MediaUriInfo` into the media cache, end any nested-scene editing, and re-enter the saved nested-scene IDs. A `FileNotFoundException` is logged with a listing of `projects/` and sent to Crashlytics. (`:263-321`) **Confirmed**
2. Otherwise read Intent extras (names encrypted): project UUID, nested-scene IDs, title, scene type (uppercased into `SceneType`, default `SCENE`), width, height, fphs, background color and templateLink. If `.xml` exists it is loaded. If not, a new `Scene` is built: title (default is an encrypted string), width and height `coerceIn(16, 4096)` with defaults 1280×720, fphs `coerceIn(1200, 192000)` with default 3000 (30 fps), background from the int extra, and the given type and templateLink. (`:325-377`; the numbers are XOR-decoded) **Confirmed** (numeric values Inferred)
3. With neither Bundle nor Intent: `EMPTY_SCENE`.

### 2.2 Other writers of project XML

`serializeScene(scene, pretty, uriInfoMap, updateModifiedTime, includeExternalMedia, templateLink)` defaults to `pretty=false`, `uriInfoMap={}`, `updateModifiedTime=true`, `includeExternalMedia=true` and `templateLink=scene.templateLink` (`SceneSerializerKt.java:816-834`). It refuses scenes whose IDs are not unique (`:787`). In the `$default` bridge, a bit set in the mask means "use the default" even when the call site passes a literal. Read the mask, not the literals. **Confirmed**

| Caller | What it writes | serialize args (non-default) | Conf. |
|---|---|---|---|
| `p113LM/Wre:226` | Autosave `.xmltmp` | none | Confirmed |
| `GWY/AbstractC1193j.m4248O:27` *duplicateProject* | New `<newUUID>.xml` from a copy of the scene. If the source templateLink is in `importedXmlIds`, the new ID is added too. | none | Confirmed |
| `GWY/AbstractC1193j.m4252t:73` *deleteProject* | Removes the `projectEditTime[id]` entry, then deletes `.xml`, `.xmlbak` and `.xmltmp` (not `.xml.bak`) | n/a | Confirmed |
| `Ko8/I28.m6911t:34` | Same delete (use-case layer) | n/a | Confirmed |
| `Ko8/UGc.m6920O:65` *ImportProjectWriter* | `<newUUID>.xml` for an imported scene, with `templateLink = source Uri`. It appends the URI string to `importedXmlIds` (XML) or `importedProjectIds` (PROJECT_PACKAGE). | `templateLink=uri` (via `p215X/C3507j`) | Confirmed |
| `Ko8/UGc.m6921Uo:86` | Saves a scene to a given or new UUID | none | Confirmed |
| `r53/C16669w6:42` | Copies an imported scene to a new UUID. If `importedXmlIds` contains the link, the new ID is added. | none | Confirmed |
| `p120M/xTb:358`, `p098Je/CN3:74`, `TutorialActivity:498` | "Save as element": a new `<UUID>.xml` with `type=ELEMENT` | none | Confirmed |
| `qYU.m7157Xw:666` | Each scene from a package, to a new UUID | `templateLink=<package link>` | Confirmed |
| `qYU.m7155X:374` | Cloud restore into a given project ID (may append " [1]" to the title) | none (mask 62 makes every argument after `scene` take its default) | Confirmed |
| `p113LM/iwV:793` | XML **inside** an `.amproj` (not on disk) | `pretty=true`, `uriInfoMap=remapped` | Confirmed |
| `p384lK/AbstractC15891n:172` | Shared plain XML (pretty, with the "Created by Alight Motion" comment) | `pretty=true`, `uriInfoMap={}` | Confirmed |
| `LdY/C2066j:28` | Undo snapshots (then Deflate) | none (mask 62) | Confirmed |

---

## 3. Project list

### 3.1 `ProjectInfo` (sealed)

`com/alightcreative/app/motion/project/ProjectInfo.java`. The abstract getters are `id`, `title`, `width`, `height`, `duration`, `fphs`, `lastModified`, `fileSize`, `type` and `ffVer` (`:288-306`). **Confirmed**

| Field | `Local (ProjectInfo$n = C7991n)` | `Cloud (ProjectInfo$j = C7990j)` |
|---|---|---|
| `id` | file stem (UUID) | Firestore doc ID |
| `title` | `Scene.title` | `projects[0].title` |
| `width` / `height` | scene size | package width/height |
| `duration` | `Scene.totalTime` (ms) | package duration |
| `fphs` | `framesPerHundredSeconds` | package fphs |
| `lastModified` | `File.lastModified()` | `shareDate` in ms |
| `fileSize` | XML byte length | package `size` |
| `type` | `SceneType` | `SceneType.valueOf(projects[0].type.upper())` |
| `ffVer` | `Scene.formatVersion` | `maxFFVer` |
| extra | `allDependencyMediaSize: Long` (sum of `MediaUriInfo.size`; `-1` forces a refresh), `templateLink: String?` | `thumbnailUrl` (= `medThumbUrl`) |

The names come from `toString()` (`ProjectInfo.java:277`, `:… "Cloud(…"`). Derived properties:
- `isTemplate` = Local, templateLink ≠ null and type ≠ PRESET.
- `isXml` = isTemplate and templateLink is **not** a share link. A share link is a templateLink whose segments after the host match `u/<uid>/p/<pid>` (`p056Fg/afx.m3338p5:2552-2565`).

So "XML-imported" projects keep their source URI as templateLink, while package-imported ones keep an alight.link path. (`ProjectInfo.java:308-321`) **Confirmed**

### 3.2 `pcache.json`: `ProjectInfoCache`

`data class ProjectInfoCache(appver: Int, projects: Map<String, ProjectInfo.Local>)`. It is serialized with the app-wide Moshi `AppMoshi (HI0/AbstractC1262Lu)`, which has `LicenseBenefitAdapter`, `TimestampAdapter` and `KotlinJsonAdapterFactory` (`HI0/AbstractC1262Lu.java:19-24`). With the reflective Kotlin adapter, JSON keys are the Kotlin property names. **Inferred** shape:

```json
{"appver":1028425,
 "projects":{"<uuid>":{"id":"<uuid>","title":"…","width":1920,"height":1080,"duration":5000,
   "fphs":3000,"lastModified":1700000000000,"fileSize":12345,"type":"SCENE",
   "allDependencyMediaSize":0,"ffVer":…,"templateLink":null}}}
```

### 3.3 `ProjectListRefresher (project/AbstractC7992j)`

`m51717gh(activity, onRefresh)` returns an `l4Z` task on a dedicated single-thread executor. The worker is `qie(activity)` (`:224-399`), and the result is delivered on the UI thread. **Confirmed**

```mermaid
flowchart TD
  A[read cache/pcache.json via Moshi<br/>JsonDataException or IOException means no cache] --> B[list files in projects/]
  B --> C[ids = stems of *.xml<br/>+ *.xmlbak whose stem has no .xml<br/>+ *.xmltmp whose stem has neither]
  C --> D{cache hit for id and<br/>allDependencyMediaSize != -1 and<br/>lastModified == file.lastModified?}
  D -- yes --> G[use cached Local]
  D -- no --> E[try in order: id.xml or the chosen file, id.xmlbak, id.xmltmp, id.xml.bak<br/>unserializeScene(text, isPackage=false, noUpgrade=true)]
  E -- all fail --> F["Local(id, title='ERROR', 0,0,0,0, file.lastModified, file.length, SCENE, 0, 0, null)"]
  E -- ok --> G
  G --> H[sort by Persist.projectSortOrder]
  H --> I["write pcache.json = ProjectInfoCache(1028425, LinkedHashMap in sorted order)"]
  I --> J[if cache/project_thumbs exists: delete *.jpg/*.webp/*.png not matching id_lastModified.jpg or .png for ELEMENT]
```

- The parse uses `unserializeScene$default(text, false, true, false)`, so `noUpgrade=true` and the scene is not upgraded just to list it (`:115`). A `MalformedSceneException` logs "Error loading project…" with the XML. An `IOException` logs "Error reading project file: …". **Confirmed**
- `allDependencyMediaSize` is the sum of `MediaUriInfo.size` over `scene.mediaInfo` (`:126-129`). **Confirmed**
- Sort orders `Persist.qz`: `NAME` (case-insensitive title, ascending, `Locale.ROOT`), `MODIFIED_ASC`, and `MODIFIED_DESC` (the default) (`:337-347`, `persist/C7987j:367`). **Confirmed**

---

## 4. Preferences: `Persist (persist/C7987j)`

All 326 methods of `C7987j` are PairIP `native` stubs (getters, setters, `isFirstSession`, `isFirstPaywall`, `isFirstMediaAccessRequest`, `getNewInstall`, plus two `$annotations`). See [99-roadblocks R1](99-roadblocks.md). The static initializer, the delegate field types and the readable delegate classes are intact, so storage is fully recoverable. Each stub almost certainly just forwards to `<delegate>.getValue/setValue(this, $$delegatedProperties[i])`, as in the standard Kotlin `by` pattern. **Inferred**

### 4.1 Delegate types and key derivation

| Delegate | Backing store | Key | Value encoding | Conf. |
|---|---|---|---|---|
| `PrefDelegate (persist/C7985Ml)(default, cache, writeDefault)` | Default SharedPreferences (`PreferenceManager.getDefaultSharedPreferences`) | `"com.alightcreative.motion." + property.name` (`C7985Ml.java:56,121`) | Enum stored by `name()`. String, Boolean, Int, Float, Long and `Set<String>` stored natively. `RecentStrings` stored as items joined with U+001F (`:99,154`). With `cache=true` the value is memoized in memory. With `writeDefault=true` the default is written on first read if absent (`:110-112`). An unknown enum name throws `NoSuchElementException`. | Confirmed |
| `SignedPrefDelegate (persist/CN3)(default)` | Default SharedPreferences | value key `"AC" + SHA1hex("com.alightcreative.motion."+name)[0:20] + "X"`; every write also stores `com.alightcreative.motion.vdat = sig("")` and `com.alightcreative.motion.<SHA1hex(name)[0:16]>.ex = sig(name)` (`CN3.java:31-58,97-104`) | On read, if `vdat` or `.ex` do not match a fresh signature, the **default** is returned (tamper check). Hex is uppercase (`HI0/gnv:27`). | Confirmed |
| `PrefMapDelegate (persist/I28)(default, cache)` | Separate file `com.alightcreative.motion.smap.<property>` (`I28.java:40`) | Map key = entry key | Returns `SharedPrefsMap (persist/Wre)`, a `MutableMap<String,T>` backed by that file. Same type encoding. `size` is not implemented (throws). | Confirmed |
| `RecentStrings (persist/C7989w6)(limit, data)` | n/a | n/a | MRU list. `AbstractC7988n.m51691J2` puts an item at the front, removes duplicates and truncates to `limit`. | Confirmed |

Signature `sig(x)` (`PersistSig (persist/AbstractC7988n).m51695rl:104-114`): `SHA1hex(FirebaseInstanceId + "@" + PRODUCT/BOARD/MODEL + "@" + vsalt + "@" + x + "@AT21Q#RC283cr#*R")`. `vsalt` is set to a random UUID on first use. Signed values therefore do not survive a reinstall or a device change (they fall back to defaults). **Confirmed**

Property names: the `$$delegatedProperties` names are encrypted (`C7987j.java:195`). Each encrypted literal is exactly 4 characters longer than the delegate field name: 330 literals = 165 (name, signature) pairs, and for example `emulatingGLSLMinMaxClamp` is 24 characters against 28 encrypted. So `property.name` equals the field name without `$delegate`. **Inferred (high confidence)**

### 4.2 Enums in `Persist`

| Enum | Values | Used by |
|---|---|---|
| `qz` ProjectSortOrder | NAME, MODIFIED_ASC, MODIFIED_DESC | projectSortOrder |
| `n` NewProjectBg | BLACK, WHITE, LIGHT_GREY, GREEN, BLUE, TRANSPARENT (mapped to `SolidColor` in `AbstractC7988n.m51692O`) | newProjectBg |
| `Dsr` MediaBrowserMode | ALBUMS, TIMELINE | mediaBrowserMode |
| `j` AudioBrowserMode | SONGS, ALBUMS, ARTISTS, GENRES, FOLDERS | audioBrowserMode |
| `o` SceneBrowserMode | Elements, Projects | sceneBrowserMode |
| `w6` FontSorting | ALPHA, POPULAR | fontSorting |
| `aC` DrawingPreview | NORMAL, NO_EFFECTS, MIXED | drawingPreview |
| `C` ReviewPopupResponse | NONE, LATER, RATE, FEEDBACK, ENJOY, ENJOY_NORATE, NEG, NEG_NOFEEDBACK | reviewPopupResponse |
| `CN3` IapPromptDelay | DEFAULT, TEN_MIN, IMMEDIATE | iapPromptDelay |
| `I28` IapPrompt | DEFAULT, NONE, IAP, A, B, C, D, E, F | iapPrompt |
| `Wre` IapPromptContentTest | DEFAULT, NONE, BASIC, ALL | iapPromptContentTest |
| `Xo` WatermarkPosition | Top, Bottom | wmPosition |
| `Ml` | LOW, REDUCED, FULL | export info (quality) |
| `Pl` | H264AVC, H265HEVC, NONE | export info (codec) |
| `fuX` | PNG, JPEG, NONE | image-sequence export info (`UO6/*`) |

(`C7987j.java:200-390`) **Confirmed**

### 4.3 Every preference key

There are 166 delegates. The stored key is `com.alightcreative.motion.<name>` unless the Kind column says otherwise. Kind **P** = `C7985Ml`, **S** = signed `CN3` (obfuscated key, §4.1), **M** = map file `…smap.<name>`. "c" marks an explicit in-memory cache flag. Defaults are from `C7987j.<clinit>` (`:389-671`). Purposes are **Inferred** from names and the cited callers, except where a citation is given.

**Project and new-project defaults**

| Name | Kind | Type | Default | Purpose / evidence |
|---|---|---|---|---|
| projectSortOrder | P | qz | MODIFIED_DESC (`persist/C7987j.java:461`) | list sort (`project/AbstractC7992j:337`, `p186U/C3189Ml:15`) |
| projectPresetRes / projectPresetFps | P | int | min(1080, deviceMax) else 540 / 30 (`persist/C7987j.java:421,423`) | preset dialog |
| newProjectAspect | P | String | encrypted, 4 chars (probably "16:9") (`persist/C7987j.java:424`) | new-project dialog |
| newProjectRes | P | int | min(1080, deviceMax) else 540 (`persist/C7987j.java:429`) | |
| newProjectCustomWidth / Height | P | int | res×16/9 / res (`persist/C7987j.java:434,437`) | |
| newProjectCustomSizeLink | P | bool | true (`persist/C7987j.java:443`) | lock aspect |
| newProjectFps | P | int | 30 (`persist/C7987j.java:439`) | |
| newProjectBg | P | n | LIGHT_GREY (`persist/C7987j.java:440`) | |
| defaultLayerDuration | P | int | 2000 (ms) (`persist/C7987j.java:478`) | |
| projectsCreated / projectsExported / projectsShared | P | int | 0 (`persist/C7987j.java:454,455,456`) | counters |
| lastSeenProjectCount / lastSeenElementCount | P | int | 0 (`persist/C7987j.java:609,610`) | badge logic |
| projectEditTime | M | Long | -1 (`persist/C7987j.java:593`) | per-project edit-time accumulator; removed on delete (`GWY:76`, `Ko8/I28:35`) |
| trackProjectEditTime | M | Boolean | false (`persist/C7987j.java:594`) | |
| importedProjectIds | P c | Set | {} (`persist/C7987j.java:547`) | package-imported IDs/URIs (`Ko8/UGc:79`, `ElementDownloadActivity:144`) |
| importedXmlIds | P c | Set | {} (`persist/C7987j.java:548`) | XML-imported IDs/URIs (`Ko8/UGc:73`, `r53/C16669w6:47`) |
| exportedProjectIds | P | Set | {} (`persist/C7987j.java:596`) | projects exported at least once (`p160Qk/AbstractC2763j:1304`) |
| adsWatchedForProject | M | Int | 0 (`persist/C7987j.java:646`) | rewarded ads per project (`xAo/C17709qf:154`) |
| unlockedFeatures | P | Set | {} (`persist/C7987j.java:638`) | legacy unlock list (Room supersedes it, §10) |
| projectPackageFreeUserMaxDownloadSize | P | Long | 0 (`persist/C7987j.java:599`) | server limit for free users (`gIX/AbstractC14533QJ:2801`, `td9/SPz:82`) |

**Cloud backup**

| Name | Kind | Type | Default | Purpose |
|---|---|---|---|---|
| cloudToLocalIdMap | M c | String | "" (`persist/C7987j.java:657`) | `cloudId → "<uid>?<localId>"` (`backup/.../UGc:124`) |
| cloudSyncTimeMillis | M c | Long | 0 (`persist/C7987j.java:659`) | `localId → xml.lastModified` at last sync (`UGc:125`, `okd/EnumC16242n:38`) |
| unfinishedCloudUploadTimestamps | M c | Long | 0 (`persist/C7987j.java:658`) | `"<uid>?<projectId>" → epochSeconds` of an upload in progress (`backup/.../fuX:133,249`) |
| simulateUpload | P | bool | false (`persist/C7987j.java:573`) | debug: skip the real upload |

**Editor UI and tools**

| Name | Kind | Type | Default |
|---|---|---|---|
| emulatingGLSLMinMaxClamp, controlpadAccel, grayTheme, loopingPlay, easingOvershoot | P | bool | false (`persist/C7987j.java:397,409,410,462,613`) |
| lowQualityPreview | P c | bool | false (`persist/C7987j.java:550`) |
| colorSelector | P | String | encrypted: 13 strings of 9 chars joined by a 1-char separator (likely 13 `#AARRGGBB` swatches) (`persist/C7987j.java:399`) |
| colorTab | P | String | encrypted, 5 chars (`persist/C7987j.java:530`) |
| miniColorPickerExpandAlpha | P | bool | true (`persist/C7987j.java:600`) |
| drawingTool | P | String | encrypted, 3 chars (`persist/C7987j.java:401`) |
| drawingColor | P | String | `colorToString(<encrypted int>)` (`persist/C7987j.java:403`) |
| drawingStrokeWidth | P | float | 5.0 (`persist/C7987j.java:404`) |
| drawingPreview | P | aC | NORMAL (`persist/C7987j.java:569`) |
| liveShapeSizeFromCenter, liveShapeLockAspect | P | bool | true (`persist/C7987j.java:579,580`) |
| thumbBounds | P | String | encrypted, 7 chars; compared to `"element"` (`p482yc/C17890Ch:185`) (`persist/C7987j.java:466`) |
| audioResamplerType | P | `Mgn.EnumC2242j` | SincLow (`persist/C7987j.java:621`) |
| effectRecentFavSelectedPos | P | int | 0 (`persist/C7987j.java:625`) |
| recentlyUsedEffects / recentlyUsedEffectTags | P c | RecentStrings | limit 20 (`persist/C7987j.java:542,545`) |
| recentlyUsedFonts | P | RecentStrings | limit 20 (`persist/C7987j.java:568`) |
| recentlyUsedMedia | P | RecentStrings | limit 10 (`persist/C7987j.java:534`) |
| recentlyUsedAudios | P | RecentStrings | limit 5 (`persist/C7987j.java:533`) |
| recentMediaSize | P | String | encrypted, 1 char (`persist/C7987j.java:535`) |
| favoriteEffects | P c | Set | {} (`persist/C7987j.java:546`) |
| favoriteFonts | P | Set | {} (`persist/C7987j.java:567`) |
| fontFilterSerif, …SansSerif, …Display, …Handwriting, …Monospace, …Imported, …Favorite | P | bool | false (`persist/C7987j.java:553,554,555,556,557,558,559`) |
| fontLanguageFilter | P | int | 0 (`persist/C7987j.java:560`) |
| fontSorting | P | w6 | POPULAR (`persist/C7987j.java:564`) |
| mediaBrowserMode / audioBrowserMode / sceneBrowserMode | P | Dsr / j / o | TIMELINE / SONGS / Elements (`persist/C7987j.java:412,414,415`) |
| miniMediaBrowserAudioMode | P | bool | false (deprecated per annotation) (`persist/C7987j.java:448`) |
| mediaBucketID / mediaBucketName | P | String | "" (`persist/C7987j.java:630,631`) |
| turnedOnCameraView, showBookmarkTooltip, showMBTooltip, showNewFeaturePopup, showed36EffectBrowserPopup, showedLagNotice | P | bool | false (`persist/C7987j.java:587,626,634,635,636,637`) |
| showNewTagForTemplates, …AddTemplateElement, …PresetsSubTab, …PresetEditButton | P | bool | true (`persist/C7987j.java:651,652,653,654`) |
| usedNewFeatures | P c | Set | {} (`persist/C7987j.java:639`) |
| showedLagNoticeDate, oomCount, elementTabVisitTimestamp | P | long | 0 (`persist/C7987j.java:588,592,597`) |
| seenElementDownloads | M c | Long | 0 (`activities/main/AbstractC7822Ml:123`) (`persist/C7987j.java:595`) |
| watermark | P | bool | true (`persist/C7987j.java:449`) |
| wmPosition | P | Xo | Top (`persist/C7987j.java:618`) |
| videoExportInfo, gifExportInfo, imgSeExportInfo | P | String | "" (last export settings, serialized) (`persist/C7987j.java:584,585,586`) |

**Device capabilities** (see [10](10-other-assets.md))

| Name | Kind | Type | Default |
|---|---|---|---|
| deviceCapsCheckProd, deviceCapsCheckSource | P | String | "" (`persist/C7987j.java:496,518`) |
| deviceCapsCheckVer, deviceCapsCheckAttempts | P | int | 0 (`persist/C7987j.java:499,511`) |
| deviceCapsCheckBypassed, deviceCapsCheckSuccess, deviceCapsAvailableInDb | P | bool | false (`persist/C7987j.java:512,513,519`) |
| maxLayers720 / 1080 / 1440 / 2160 | P | int | -2 (`persist/C7987j.java:500,502,503,504`) |
| maxRes / maxResWithVideo | P | int | -1. `maxResWithVideo` gates package import (`qYU:185`). (`persist/C7987j.java:506,510`) |

**Account, IAP and licensing** (see [22](22-account-iap-monetization.md))

| Name | Kind | Type | Default |
|---|---|---|---|
| skulist (deprecated), skuList, skuListUid, licenseInfo, licenseUid | S | String | "" (`persist/C7987j.java:479,480,483,488,489`) |
| skuListFetched, accountInfoCacheDate, licenseCacheVersion, accountCreated, latestServerTimeMillis | S | long | 0 (`persist/C7987j.java:481,485,487,490,491`) |
| skuListNeedsRefresh | S | bool | false (`persist/C7987j.java:482`) |
| skuListBuildVersionCode | S | int | 0 (`persist/C7987j.java:484`) |
| lastApkValidation, lastApkValidationAttempt, firstAppExec | S | long | 0 (`persist/C7987j.java:522,523,524`) |
| apkInvalid, updateSp | S | bool | false (`persist/C7987j.java:525,526`) |
| mandatoryUpdateVer | S | int | 0 (`persist/C7987j.java:527`) |
| verifiedPurchaseExpirationTime | M c | Long | 0 (`persist/C7987j.java:667`) |
| verifiedPurchaseUid | M c | String | encrypted, 1 char (`persist/C7987j.java:668`) |
| iaptest, iapSimulateBadToken, forceFreeTrialEligibility | P | bool | false (`persist/C7987j.java:470,521,656`) |
| iapPopupCheckInfo | P | String | "" (`persist/C7987j.java:601`) |
| iapPrompt / iapPromptDelay / iapPromptContentTest | P | I28 / CN3 / Wre | DEFAULT (`persist/C7987j.java:602,603,604`) |
| paywallNumber, sessionNumber, mediaAccessRequestNumber, appDay, countdownDiscountPercent (c), timeOffsetSeconds (c) | P | int | 0 (`persist/C7987j.java:615,644,645,655,665,666`) |
| countdownPaywallStartTime, lastAppExecution, installDateTimestamp | P | long | 0 (`persist/C7987j.java:598,614,660`) |
| acctTestMode | P | String | encrypted, 6 chars (sent as `acctTestMode`; the server-side default is "normal", per `backup/.../C8217Ml:966`) (`persist/C7987j.java:474`) |
| `LICENSE_CACHE_VERSION` | const | long | 1 (not a pref) (`persist/C7987j.java:486`) |

**App, privacy and debug**

| Name | Kind | Type | Default |
|---|---|---|---|
| agreedPrivacy, onboardingCompletedOrSkipped, sendDeviceIDWithCrashes | P | bool | false (`persist/C7987j.java:463,465,467`) |
| agreedPrivacyPolicyVersion | P | int | 0 (`persist/C7987j.java:464`) |
| deviceID, vsalt, specialEventPopupShown, firebaseEmulatorAddress | P | String | "" (`persist/C7987j.java:468,469,581,632`) |
| appInstance | P | String | random UUID generated at class init (a fresh default each process, so it is persisted only once set) (`persist/C7987j.java:624`) |
| installedAppVersions, demoModeMediaAndBuckets | P | Set | {} (`persist/C7987j.java:549,570`) |
| demoMode, userDemoMode, stagingFeed, feedIgnorePubDate, acDevMode, profilingHud, disableRenderPerformanceTrace, experimentalEffects, experimentalFeatures, testEEA, useFirebaseEmulator, useInterstitialVideoTestAds | P | bool | false (`persist/C7987j.java:471,472,520,529,536,537,538,539,571,572,627,633`) |
| useTestAds | P | bool | true (`persist/C7987j.java:528`) |
| reviewPopupResponse | P | C | NONE (`persist/C7987j.java:574`) |
| lastSerializedFeed, lastFeedHash | P c | String | "" (`persist/C7987j.java:669,670`) |

Derived (no delegate): `isFirstSession` (sessionNumber == 0?), `isFirstPaywall`, `isFirstMediaAccessRequest` and `getNewInstall`. **Inferred**

---

## 5. `.amproj` project package

### 5.1 Container format

A plain ZIP (`java.util.zip.ZipOutputStream`, default DEFLATE) with no directories. **Confirmed** (`p113LM/iwV.java:601-835`)

| Entry | Content |
|---|---|
| `<unique media filename>` (one per referenced external media) | Raw original bytes, copied from the `ContentResolver` stream without re-encoding |
| `<projectId>.xml` (one per project; the name is the project file's name) | Pretty-printed project XML with media URIs rewritten to `amproj:<entry name>` |
| `manifest.txt` (written last) | One line per media entry: `<SHA1-uppercase-hex>:<entry filename>`, joined by `\n` |

Reader-side manifest grammar (`qYU.m7163e:805-809`, `m7165fD:819-856`): lines without `:` are skipped, and each line is split on `:` into at most 3 parts.
- 3 parts → `hash:proxyHash:filename`
- 2 parts → `hash:filename`, with `proxyHash = hash`

The map is keyed by filename. A missing `manifest.txt` throws `MalformedSceneException("Project package missing manifest")`. **Confirmed**

### 5.2 Writer: `ProjectPackager (p113LM/iwV)`

`iwV(context, projectIds)` builds a list of `ProjectToPackage (C1994Md)(id, projects/<id>.xml)` (`:205-215`).

**Dependency collection `m7105r(resolver, usedNames)`** (`:366-466`):
1. Parse each project and update the media cache with its `mediaInfo`. Take the union of `SceneKt.externalMediaSequence(scene)` URIs.
2. For each URI, use the `MediaUriInfo` cache or probe it (`p449tu/AbstractC17290r.m82672te`). A failed probe gives an empty info.
3. Base name = `filename` ?: `title` ?: `uri.lastPathSegment` ?: `uri.schemeSpecificPart`.
4. The extension comes from the name (`File(name).extension`). If it is blank, it comes from the MIME type: `image/jpeg`→`.jpg`, `image/webp`→`.webp`, `image/bmp`→`.bmp`, `image/gif`→`.gif`, `image/png`→`.png`, `audio/mp3`/`audio/mpeg`→`.mp3`, `video/mp4`→`.mp4`; any other or null MIME → `""` (`apktool/smali_classes5/LM/iwV.smali:995-1148`). The stem is `File(name).nameWithoutExtension` (`:1150`). **Quirk (Confirmed, smali):** the MIME branch includes the dot and the generator always inserts another, so a blank extension yields `name..jpg`, and an unknown MIME yields `name.` (trailing dot).
5. Unique name: `psW.KN(stem, ext)` returns `sequence { yield("$stem.$ext"); for (i in 1..Int.MAX_VALUE) yield("${stem}_$i.$ext") }` (`apktool/smali_classes8/LM/psW.smali:44-58`; generator body `apktool/smali_classes8/LM/psW$j.smali:146-245`, loop bound `0x7fffffff` at `:234`). The caller takes the first candidate not in `usedNames`, adds it to `usedNames`, and records `uri → ProjectDependency(info, name)`. If the sequence ran out it would throw `NoSuchElementException("Sequence contains no element matching the predicate.")` (`iwV.smali:1154-1218`). **Confirmed (smali)**
6. The result maps each URI to `ProjectDependency (C2021n)(info, filename)`.

**Write `WPU(resolver, targetFile, sizeCb, progressCb)`** (`:489-846`):
1. `targetFile` must not exist (`check`). Parent dirs are created.
2. Parse every project with `noDowngrade=true`, track `maxFormatVersion`, and collect `SceneKt.effectIdsSequence` (the required effects).
3. Progress total = Σ max(1, size/2048). Estimated "lite" size: JPEG, PNG and WebP images are decoded, scaled to fit 1080×1080 (`AbstractC1278c.m4482nr`) and compressed to WEBP q80 only to **measure** the size; other media count at full size (`:559-597`). **Confirmed** (that this is the "lite package" estimate is **Inferred**)
4. For each dependency, `putNextEntry(filename)` and stream the bytes through `copyWithSha1 (psW.m7130r)`, 32 KiB buffer. Record `uri → SHA1hex`, and write `sig` back into the media cache. Progress is posted on the main thread. The size callback fires each time `max(75% of total, current zip length)` grows by more than 512 KiB.
5. For each project, `remapMediaUris` maps each URI to `amproj:<filename>`, and the original `MediaUriInfo` is copied with `uri = amproj:…` into a fresh `uriInfoMap`. Then `serializeScene(pretty=true, uriInfoMap)`. Defaults apply, so `includeExternalMedia=true` and `<media>` entries carry `sig` (`:786-803`).
6. Write `manifest.txt`. Lines are `sha1:filename` for every hashed URI that has a dependency (`:806-835`).
7. Return `Pair(requiredEffectIds: Set<String>, maxFormatVersion: Int)`. These feed `requiredEffects` and `maxFFVer` in the share and cloud metadata.

**Package content signature `m7110S`** (`:136-201`, "ASP hashes"): concatenate `"/" + max(1,size) + "/" + SHA1(media)` for each dependency sorted by filename, then `"/P/" + SceneKt.getSha1(scene)` for each project sorted by id. Take the SHA1 hex of that. It is used as `packageContentSig` in the share flow (`gIX/AbstractC14533QJ:2243`). **Confirmed** (purpose Inferred: dedupe or cache key)

### 5.3 Reader: `ProjectPackageImporter (p113LM/qYU)`

Extension classes (`:56-62`): video `{mp4, mov, mpg, mpeg, 3gp, 3gpp}`, image `{jpg, jpeg, png, gif, webp, heic}`, audio `{m4a, aac, wav, mp3}`. (`mp4` is the first video entry, a constant in `C13402n.f93747d`.) **Inferred**

**Pre-check `m7141I`** (`:131-201`): for every manifest-listed video entry, probe width and height (`MediaMetadataRetriever` keys 18 and 19). The probe uses `files/media/<proxyHash>.<ext>` if it already exists, otherwise a temp copy `cache/temp/import_packaged_project_media.tmp`. If `max(w,h) > maxResWithVideo×16/9` or `min(w,h) > maxResWithVideo`, it throws `VideoResolutionTooHighException(w, h, max)`. A zero size is reported to Crashlytics. **Confirmed**

**`m7157Xw(ctx, file, onImportFailed, templateLink)` → `ProjectImportResult (C2009aC)`** (packages from links and files, `:400-733`):

1. Read the manifest and run the pre-check.
2. Stream the zip:
   - Manifest-listed entries are classified as video, audio, image or other by extension, then extracted to `files/media/<proxyHash>.<ext lower>`. The decompiled condition is `exists || length < size`, which is likely meant as `!exists || …`. Each one records `sigFilenameMap[hash] = "<proxyHash>.<ext>"`.
   - `*.xml` entries are read as text. `manifest.txt` is skipped. Anything else increments an "other" counter.
3. For each XML, `unserializeAndRemapScene (m7139GR)` does `unserializeScene(xml, isPackage=true)` and then `remapMediaUris` (`m7158Y:746-782`):
   - scheme `amproj` or `am-docs`: look up `scene.mediaInfo[uri].sig` in `sigFilenameMap`. A miss increments `missingMediaCount`. The new URI is `am:<proxyHash>.<ext>`, and the media cache is updated with a copy of the info carrying the new URI.
   - scheme `sample`: increments `sampleMediaCount` and the URI is kept.
   - anything else is unchanged.
4. Write each scene to a **new** UUID with `serializeScene(templateLink=templateLink)`, and bucket the ID by `SceneType` (SCENE, ELEMENT or PRESET). Exceptions call `onImportFailed(message)` and increment `importFailCount`.

`ProjectImportResult` fields: importFailCount, importedSceneIds, importedElementIds, importedPresetIds, missingMediaCount, sampleMediaCount, audioCount, videoCount, imageCount, otherCount. `total() = missing + sample + image + video` (`C2009aC.java`). **Confirmed**

**`m7155X(ctx, file, projectId, appendCopySuffix)`** (cloud restore, `:269-382`): the same extraction, but the one XML is written to `projects/<projectId>.xml`. With the flag set, the title gets `" [1]"` (`bzg:795`, through `p464w9/Wre.m84054n`, a conditional transform). **Confirmed**

### 5.4 Media URI schemes

| Scheme | Meaning | Resolver | Conf. |
|---|---|---|---|
| `content:` / `file:` | Device media | `ContentResolver` (`HI0/C1272Q:82`) | Confirmed |
| `file:///android_asset/…` | Bundled assets (through the mod hook `C18708.m88045` for streams) | `C1272Q:66-75,109-116` | Confirmed |
| `am:<name>` | App-private imported media at `files/media/<name>` | `C1272Q:81-97,119-131`; `p493zd/AbstractC18209w6:278`; `p108Kp/AbstractC1946n:137` | Confirmed |
| `amproj:<entry>` | Inside a package; only valid in package XML | `qYU.m7158Y` | Confirmed |
| `am-docs:` | Treated like `amproj` on import | `qYU:754` | Confirmed |
| `sample:` | Built-in sample media (`kPg/fuX:32`); must not be opened through `C1272Q` (throws) | `C1272Q:78` | Confirmed |
| `am-internal:///<SHA1>.<ext>` | Used only in bundled preset XMLs (`apktool/assets/effects/presets/*.xml`, 38 occurrences). `sig` is the same SHA1, and `filename` is usually `<SHA1>.<ext>` but sometimes the original name (for example `pexels-pixabay-163100.jpg`). **No readable code handles this scheme.** | Unknown (possibly resolved through encrypted strings, or such media simply shows as missing) | Unknown |

`isPackage` (`SceneSerializerKt.unserializeScene(xml, isPackage, noUpgrade, noDowngrade)`, `:836-877`) is passed to every element, keyable and user-parameter reader. The one readable effect: easing strings that start with the token `local` lose that token when `isPackage=true` (`easing/EasingUtilsKt.java:22`). `UserParameter.Spinner` handling also branches on it (`userparam/UserParameterKt:1081`). `noUpgrade` or `noDowngrade` skip `SceneUpgraderKt.upgradeIfNeeded`, and `noDowngrade` also keeps the raw `ffver` (`SceneSerializerKt:273,852`). **Confirmed**

### 5.5 Media housekeeping

- `cleanUnusedInternalMedia (psW.m7126gh:210-263)`: parse every `projects/*.xml`, collect the scheme-specific part of each `am:` URI, and delete every file in `files/media` not referenced. It is called at startup (`td9/C17167Ml:74`). **Confirmed**
- `MissingMediaResolver (p113LM/Dsr)`: `O(holder, ctx)` runs `nr(holder.rootScene, ctx)` on the IO dispatcher (`LM/Dsr$I28`), then `holder.setRootScene(result)` on `Dispatchers.Main.immediate` (`LM/Dsr$w6`) (`apktool/smali_classes2/LM/Dsr.smali:54-184`). Callers: `EditActivity$l3D`, `$s4`, `$c` and `TemplateImportPreviewActivity$Wre`. JADX failed on `nr`; the smali (`Dsr.smali:236-2983`) gives this algorithm. **Confirmed (smali)**

  ```text
  resolve(scene, ctx):
    if !hasPermission(ctx, ReadVisualMedia): return scene          # XoT/fuX.ck → CHm.j$Ml.KN (:645-651)
    status = {}  (Uri → UGc, memoised per call); updated = []; stack = []
    visit(element, path):                                            # path = list of ancestor elements, outermost first
      for kind in [VIDEO (type.hasFillVideo, fillVideo, MediaStore.Video), IMAGE (type.hasFillImage, fillImage, MediaStore.Images)]:
        if element.type.hasFill<kind> && element.fillType == MEDIA && uri != null:
          st = status.getOrPut(uri) { HI0/r.n(resolver, uri) }       # "sample:" scheme → Exist; IO error → Error
          if st == NotExist:
            id = query(<kind>.EXTERNAL_CONTENT_URI, ["_id"], "_display_name=?", [element.label]).firstOrNull()?.getLong(0)
            log("Scene/fill<Video|Image> Not found: <uri> (<label>) replacementId=<id>")
            if id != null:
              e2 = element.copy(fill<kind> = <kind>.EXTERNAL_CONTENT_URI/<id>)
              # rebuild ancestors from the inside out (reduceRight over path + e2)
              top = (path + e2).reduceRight { parent, acc -> parent.copy(nestedScene = parent.nestedScene.copyUpdatingElement(acc)) }
              updated += top
          break after the VIDEO branch matched (an element is checked for video OR image, video first)
      if element.type.hasNestedScene: stack.push(path + element, element.nestedScene)
    for e in scene.elements: visit(e, [])
    while (p = stack.removeLast()) != null: for e in p.scene.elements: visit(e, p.path)
    return scene.copyUpdatingElements(updated)
  ```

  Notes (smali facts, consequences **Inferred**): the replacement is matched by the element **label** against MediaStore `_display_name`, first row only; `Exist` and `Error` leave the element untouched. `path` holds the *original* ancestor elements, so if two media inside the same group are both repaired, two different rebuilt copies of the same top-level element are added to `updated`, and `copyUpdatingElements` keeps only one of them (the last). A rebuild should apply repairs cumulatively.

---

## 6. XML import, validation and XML share

### 6.1 Entry point

`ImportActivity (importer/xml/p287ui/ImportActivity)` takes `ACTION_SEND`/`VIEW` with `android.intent.extra.STREAM`. Its ViewModel `C8250w6` dispatches on MIME type: `text/xml` or `application/xml` → single XML, `application/zip` → zip of XMLs, anything else → "Unsupported file type" (`C8250w6:200-243`). The result is `CloseWithSuccess(id, isSingleImport, …)` or `CloseWithError(message)` (`AbstractC8249n`). **Confirmed**

### 6.2 Pipeline

```mermaid
flowchart LR
  X[XML text] --> V["XmlValidator (r53/C16663Xo)<br/>callable validateProjectPackageXML({xmlString}) → {xmlIsSafe}"]
  V -- false --> R[count failure]
  V -- true --> P["XmlSceneParser (r53/CN3)<br/>unserializeScene · reject PRESET · strip unknown effects · media-peak ≤ 1000"]
  P --> W["ImportProjectWriter (Ko8/UGc)<br/>new UUID.xml, templateLink = source Uri,<br/>importedXmlIds += uri"]
  W --> Q{type == PRESET?}
  Q -- no --> D["r53/InterfaceC16665j post-step (C16669w6)"]
  Q -- yes --> done
```

- `XmlValidationBackend` (`importer/xml/data/XmlValidationBackend.java:44-47,575-580`): a lazily built typed Firebase HTTPS callable named `validateProjectPackageXML`. Request `ValidateXmlRequest{xmlString}`, response `ValidateXmlResponse{xmlIsSafe:Boolean}`. Every import is validated server-side **before** parsing. **Confirmed**
- `r53/CN3.m80369J2` (`:84-207`): parse with `ISceneSerializer (p215X/C3507j)`. Throw `MalformedXMLException("Contains scene of illegal type.")` if `type==PRESET`. Drop every `visualEffects` entry whose ID is not in the effect registry, recursively through nested scenes. Throw `MalformedSceneException("Exceeds maximum peak media usage.")` if `SceneKt.makeMediaComp(...)` reports more than 1000 in either dimension. **Confirmed**
- Zip import `r53/C16659C`: one entry at a time, with progress `((done+failed)*5+step)*100/(total*5)` at steps 1 to 4. **Confirmed**

### 6.3 XML share (export as plain XML)

`p384lK/AbstractC15891n.m77613t` (`:163-202`):
- **One** project: `serializeScene(pretty=true)` (with the header comment from `SceneSerializerKt:797-806`), shared as `<title or id><suffix>`. The suffix is encrypted, 4 chars, presumably `.xml`.
- **Several**: zip the raw `projects/<id>.xml` files into `cache/<enc>/<enc><millis>/<prefix><date><suffix>`, with entry names from `RunnableC16915.m81427(info, file)`.

**Confirmed** (names Inferred)

---

## 7. Shared project packages (alight.link)

### 7.1 Upload flow: `ProjectPackageShare (gIX/AbstractC14533QJ)`

```mermaid
sequenceDiagram
  participant U as UI (gIX/Dsr)
  participant S as gIX/AbstractC14533QJ
  participant F as Firebase Functions
  participant ST as Firebase Storage
  U->>S: share(projects, iapManager, thumbnailMaker…)
  S->>S: name = sanitize(title or "project") + " " + yyyyMMdd_HHmmss + ".amproj"
  S->>S: ProjectPackager(ids).WPU → cache/share/tMILLIS/name, plus content sig
  S->>S: thumbnails (gIX/AbstractC14541h): 1200 / 512 / 256 / 128 JPEG
  S->>F: makeAMProjectPackageId({packageSize, acctTestMode}) → {result, packageId, errorCode, errorMessage, freeUserMaxDownloadSize}
  S->>ST: share/u/UID/p/PID/{projectfiles.zip, meta.json, thumb-large.jpg, thumb-med.jpg, thumb-small.jpg, thumb-tiny.jpg}
  S->>F: registerAMProjectPackage({packageInfo, packageId, acctTestMode}) → {result}
  S->>F: getProjectMetadata(AlightLinkMetadataRequest) to read back link and lite info
  S-->>U: BuildAndUploadProjectPackageResult(link, largePackage, litePackageAvailable, uploadSize, projectPackageId, bitmaps)
```

Details (all in `gIX/AbstractC14533QJ.java`):
- File-name sanitizing (`:2292-2311`) keeps characters above a threshold `C13342l.f92514f` (non-ASCII), `A–Z`, `a–z`, `0–9` and `_-.+, `. If more than one project is selected, or the result is null, the name is `project`. **Confirmed**
- Callables are built from `FirebaseFunctions.getHttpsCallable(name)` wrapped in `C17603QJ` "typedCall" with Moshi JSON (`:2737-2738`, `:3458`). **Confirmed**
- Storage ref: `FirebaseStorage.reference.child("share")` (`AppLovinEventTypes.USER_SHARED_LINK = "share"`), then `.child("u").child(uid).child("p").child(packageId)` (`p466wQ/AbstractC17606eO.m84173Ik:272-279`). Files are listed at `:2950-2969`. The zip goes up as `projectfiles.zip`. **Confirmed**
- Long link: `"https://" + "alightcreative.com" + "/am/share/u/" + uid + "/p/" + packageId` (`:3400-3406`). `shortLink` (alight.link) comes from the server metadata. Debug and sample mode returns `alight.link/sample` (`:3562`). **Confirmed**
- Analytics: `share_projectpkg_start`, `share_projectpkg_begin_upload` (bundle `uploadSize`, `projectCount`), `share_projectpkg_upload_complete`, `share_projectpkg_upload_fail` (`failReason`). **Confirmed**
- Free-user gate: the response's `freeUserMaxDownloadSize` is stored in `Persist.projectPackageFreeUserMaxDownloadSize` and compared against the package size to decide `largePackage` (`:2801`, `:3492`). **Confirmed** (exact comparison Inferred)

**Thumbnails `ShareThumbnailComposer (gIX/AbstractC14541h.m73725n)`** (`:37-248`): a 1200×1200 ARGB canvas filled with `#FF1F233A`. Projects are tiled by count: 1→[1], 2→[2], 3→[1,2], 4→[2,2], 5→[2,3], 6→[3,3], 7→[2,2,3], 8→[2,3,3], 9→[3,3,3] (row sizes). Each cell gets a center-cropped thumbnail; ELEMENT thumbnails are scaled to fit first. Outputs: large 1200 JPEG q80, med 512 q80, small 256 q90, tiny 128 q90. **Confirmed**

### 7.2 Metadata (`meta.json`) = `SharedProjectPackageInfo`

`export/projectpackage/SharedProjectPackageInfo.java`, built at `gIX/AbstractC14533QJ:3281`:

| Field | Type | Value written | Conf. |
|---|---|---|---|
| amVersionCode | int | 1028425 | Confirmed |
| amVersionString | String | "5.0.273.1028425" | Confirmed |
| amPackageVersion | String | `"<str> (<int>)"`. Inputs not traced; likely the content sig or format plus project count. | Inferred |
| amPlatform | String | "android" | Confirmed |
| requiredEffects | List<String> | effect IDs from the packager | Confirmed |
| maxFFVer | Int? | max scene formatVersion | Confirmed |
| title | String | first title, plus `" (+N)"` if N more | Confirmed |
| largeThumbUrl / medThumbUrl / smallThumbUrl / tinyThumbUrl | String | download URLs of the 4 thumbs | Confirmed |
| amPackageId | String | **`context.packageName`** (an app ID, not the package ID) | Confirmed |
| shortLink | String? | null at upload (filled by the server) | Confirmed |
| shareDate | Timestamp | now | Confirmed |
| size | long | upload size | Confirmed |
| unavailableNotice | String? | null | Confirmed |
| projects | List<SharedProjectInfo{title, size(fileSize), type(lowercase SceneType)}> | | Confirmed |

The JSON is written by the Moshi `TimestampAdapter`. **Confirmed** (exact Timestamp JSON shape: see [23](23-backend-network-analytics.md))

### 7.3 Download and import of shared packages

- `AlightLinkMetadataRequest{uid, pid, platform:"android", appBuild:1028425, acctTestMode}` → `AlightLinkMetadataResponse{result, info:SharedProjectPackageInfo, download, liteVersionAvailable, freeUserMaxDownloadSize, message, errorCode, errorMessage}` via callable `getProjectMetadata`. **Confirmed**
- `RequestProjectDownloadRequest{uid, pid, platform, appBuild = 1029073^664 = 1028425, liteVersion, acctTestMode}` → `{result, downloadUri}` (`p056Fg/afx:1263`). The callable name is encrypted, probably `requestProjectDownload`. **Inferred**
- The file is downloaded to `cache/share/import_<millis>.tmp` and imported through `qYU.m7157Xw(activity, file, onFail, templateLink)` (`p056Fg/afx:2429,2591`). The templateLink is the share path, which is what makes `ProjectInfo.isXml` false.
- `ElementDownloadActivity` is a WebView on `https://alightcreative.com/elements?embed=true` (staging: `https://alight-creative-staging.firebaseapp.com/elements?embed=true`). It intercepts URLs containing `/am/share/u/`, rebuilds `http://alightcreative.com/am/share/u/<…>` (cut at `;`), logs `download_am_element`, imports, and adds the imported element IDs to `importedProjectIds` (`:139-176,316-323`). **Confirmed**

---

## 8. Cloud backup (`com/alightcreative/backup/domain/usecases/internal`)

### 8.1 Storage and Firestore layout

| Item | Path | Source | Conf. |
|---|---|---|---|
| Storage root | `cloud/u/<uid>/p/<cloudProjectId>/` | `C8217Ml:1374`, `C8212C:212`, `C8223eO:416` | Confirmed |
| Files | `projectfiles.zip` (an `.amproj` of a single project), `meta.json` (`CloudProjectPackage`), `thumb-med.jpg` (512 px, q80) | `C8217Ml:1441,1591`, thumb via `AbstractC14541h` (`C8217Ml:179`) | Confirmed |
| Index | Firestore collection `account/<uid>/projects`, one doc per cloud project (`FirestoreCloudProjectPackage`), with a live snapshot listener | `l3D:105` | Confirmed |
| ID allocation | callable `makeCloudProjectPackageId(ProjectPackageIDRequest{packageSize, acctTestMode = Persist.acctTestMode if test else "normal"})` | `C8217Ml:965-993` | Confirmed |

Writing the Firestore doc is not visible in the client. The server presumably mirrors `meta.json` into Firestore. **Inferred**

`CloudProjectPackage` / `FirestoreCloudProjectPackage` fields: amVersionCode, amVersionString, amPackageVersion, amPlatform, requiredEffects, maxFFVer:int, title, medThumbUrl, amPackageId (= packageName), shareDate, size, projects (`List<{title,size,type}>`, a single element), fphs, duration, width, height (`C8217Ml:1589`). **Confirmed**

### 8.2 Use cases

| Class (role) | Behavior | Conf. |
|---|---|---|
| `UploadToCloud (C8217Ml)` | Name: `sanitize(title) + " " + yyyyMMdd_HHmmss + ".amproj"` in `cache/cloud/t<millis>/` (`:3388-3400`). Steps: thumbnail → `iwV.WPU` (skipped when `simulateUpload`) → size check `hasEnoughStorageLeft` (else `CloudStorageLimitReached`) → reuse the linked cloud ID or call `makeCloudProjectPackageId` → upload zip, thumb and `meta.json` → `link(uid, localId, cloudId)`. Errors map to `network_error`, `full_storage_<allowedMB or 0MB>` and `generic_error` (`:879-896`). Messages containing "permission" map to `AbstractC8221aC.j` (`:937`). The temp file is deleted afterwards. | Confirmed |
| `DownloadFromCloud (C8223eO)` | Downloads `projectfiles.zip` to `cache/cloud/import_<ms>.tmp` (`:597`). Target ID: with overwrite and an existing link → that local ID; otherwise a new UUID (old link dropped), with `" [1]"` added when a link existed. Runs `qYU.m7155X` (`:108`), then `link(...)` and `cloudSyncTimeMillis[localId] = xml.lastModified` (`:459-460`). Errors: `VideoResolutionTooHighError(w,h,maxRes)`, `DeserializationError` (malformed), `MissingCloudProjectError`, `InternetConnectionError`, `CloudStorageLimitReached` and `Error(throwable)` (`Dsr.java`). | Confirmed |
| `DeleteFromCloud (C8212C)` | Deletes `thumb-med.jpg`, `meta.json` and `projectfiles.zip` in parallel, unlinks, and returns whether the zip delete succeeded (`:212-232`) | Confirmed |
| `LinkLocalAndCloud (UGc)` | Keeps `cloudToLocalIdMap[cloudId] = "<uid>?<localId>"` and `cloudSyncTimeMillis`. `status(uid)` builds `localId → {SYNCED, OUT_OF_SYNC}` for linked projects (sync means `xml.lastModified == cloudSyncTimeMillis[id]`, `okd/EnumC16242n:38`), `NOT_UPLOADED` for local-only and `NOT_DOWNLOADED` for cloud-only. Stale links are pruned on lookup. Local IDs are read from `pcache.json` (`:44-175`). | Confirmed |
| `CloudUploadInterruptions (fuX)` | Interface `wtO/n` has only two methods. `rl(uid, pid)` (register) logs `"registerUploadInterrupted: <pid>"` and stores `unfinishedCloudUploadTimestamps["uid?pid"] = Timestamp.now().seconds` (`apktool/smali_classes8/com/alightcreative/backup/domain/usecases/internal/fuX.smali:688-743`). `UploadToCloud (Ml)` calls it from its `finally` block whenever its in-flight project-id field `Ml.xMQ` is still non-null, then clears the field (`internal/Ml.smali:3465-3560`). There is **no public unregister**. Removal happens only inside the cleanup pass. `n(uid, delayMs)` (cleanUp): returns at once if `uid == null` or there is no active network (`XoT/fuX.Ik` → `ConnectivityManager.activeNetworkInfo.isConnectedOrConnecting`). Otherwise it runs pass `J2(uid, keys)` over a snapshot of the map's key set, and when `delayMs != null` it `delay(delayMs)`s and runs a second pass over the same key snapshot (`fuX.smali:468-686`; the only caller, `l/CN3$w6`, passes 1000 ms). Pass `J2` (the method JADX failed on): for each key split on `"?"`, skip if `key[0] != uid`; call `DeleteFromCloud(uid, pid)`; on `Success(true)` remove the entry (log `"unregisterUploadInterrupted: <pid>"`); on `Success(false)` remove it only if `now − storedSeconds > 60`; on `Failure` keep the entry, but rethrow if the error is a `CancellationException` (`fuX.smali:41-358`). | Confirmed (smali) |
| `GetCloudProjects (l3D)` | Firestore listener → `List<ProjectInfo.Cloud>`. Docs with empty `projects` are skipped (`:44-111`). | Confirmed |
| `C8230s4`, `C8222c`, `C8232z` | Allowed-storage and IAP-gated quota helpers. `C8232z` holds one encrypted constant. | Inferred |

---

## 9. Local `meta.json`: export cache (`p160Qk`)

`ExportMetadata (p160Qk/Dsr)`: projectID, projectHash, exportHash, params:`ExportParams`, exportDate, shareDates:List<Long>, appBuild, exportElapsedMs, exportSize, watermark. **Confirmed**

- Directory key: `cache/export/<SHA1hex(SceneKt.getSha1(scene) + exportParams.toString() + variant)>/` (`p160Qk/AbstractC2763j.qie:2928-2931`). It holds `<trimmed title, '/'→'-'>.<ext>` and `meta.json` (`:1036-1046`). The public destination folder is Pictures, Movies or Music by format (`:1047-1060`). A re-share of a cached export appends `now` to `shareDates` and rewrites `meta.json` (`:1090`). **Confirmed**
- Pruning `m9942gh` (`p160Qk/AbstractC2767r:279-345`): for each export dir, read `meta.json`. It is kept only if the project still exists and `now − max(shareDates or exportDate) < 86,400,000 × min(14, shareDates.size + 5)`, which gives a 5 to 14 day lifetime that grows with each share. As decompiled, the "keep" branch only logs and execution falls through to delete. A `continue` was probably lost in decompilation. **Inferred**

---

## 10. Room: `AlightDatabase`

| Item | Value | Source |
|---|---|---|
| File | `alight_motion_database.db` | `fgG/C14451j:27` |
| Version | 2. Identity hash `cc648343467204e619631475f92312c8`, legacy hash `e4c6bbdb7e528337d49b6aa0def3828e`. | `room/AlightDatabase_Impl:66,85` |
| Entity | `UnlockFeatureRoomEntity (p094JK/C1520Ml)` in table `unlock_feature` | `AlightDatabase_Impl:58` |
| DDL | `CREATE TABLE unlock_feature (projectId TEXT NOT NULL, featureId TEXT NOT NULL, expirationMillis INTEGER NOT NULL, PRIMARY KEY(projectId, featureId))` | `:64` |
| DAO `UnlockFeatureDao (p337f2/InterfaceC14352j → I28)` | `INSERT OR REPLACE INTO unlock_feature …` (`:52`); `SELECT * FROM unlock_feature` (`:69`); `DELETE FROM unlock_feature WHERE expirationMillis < ?` (`:96`) | `p337f2/I28.java` |
| Migration 1→2 `p054Fb/C0913j` | create `_new_unlock_feature`, then `INSERT … SELECT projectId, featureId, uplockedAtMillis + 604800000` (7 days; v1 column was misspelled `uplockedAtMillis`), drop the old table, rename | `p054Fb/C0913j:18-21` |

All rows are **Confirmed**.

`featureId` is a human-readable label from `UnlockableFeature (p094JK/AbstractC1523w6)`: `"Watermark removal"`, `"Premiun effect : <effectId>"` (sic), `"Advanced easing"`, `"Camera object"` and `"Layer parenting"`, each scoped to a projectId. `UnlockFeatureRepository (p094JK/C1522n)` inserts `(feature, expiration)` and, on read, purges expired rows (using the IAP manager's clock) before `SELECT *`. See [22](22-account-iap-monetization.md). **Confirmed**

---

## Rebuild notes

- **Project storage**: keep one XML document per project, named by UUID, under app-private storage. Preserve the atomic save exactly: write `.tmp`, fsync, verify by read-back, rotate `.xml` to `.bak`, rename `.tmp` to `.xml`. Preserve the restore order `.xml` → `.xmlbak` → `.xmltmp` → `.xml.bak`, and the 400 ms debounce with an object-identity dirty check. On a modern stack use `AtomicFile` or `Files.move(ATOMIC_MOVE)`, but keep the 3-file fallback so old crash states still restore.
- **Delete** must remove `.xml`, `.xmlbak` and `.xmltmp`, plus the per-project map prefs (`projectEditTime`). Cloud links clean themselves lazily.
- **Project list cache**: a JSON index keyed by ID, invalidated by `lastModified`, with `allDependencyMediaSize == -1` meaning stale. List IDs from `.xml`, plus `.xmlbak`/`.xmltmp` orphans. An unreadable project still shows up as "ERROR" rather than vanishing.
- **Preferences**: keys must be `com.alightcreative.motion.<name>` in default prefs to read existing installs. Map prefs live in their own files. The signed prefs (`AC…X` plus `vdat`/`.ex`) are an anti-tamper layer and do not need to be compatible; a rebuild can use DataStore and treat them as plain keys.
- **`.amproj`**: a ZIP of media entries named by original file name (deduplicated with `_N`), one pretty XML per project with `amproj:<entry>` URIs and `<media sig=SHA1>`, and `manifest.txt` with `SHA1:filename` lines. For compatibility, also accept 3-part `hash:proxyHash:filename` manifests and the `am-docs:` scheme. On import, extract media to `files/media/<proxyHash>.<ext>`, rewrite URIs to `am:<file>`, check video resolution, assign new UUIDs, and stamp templateLink. Media identity is the uppercase SHA1 of the bytes.
- **Package media GC** (`am:` files not referenced by any project) must run with no editor open, or it will race with an active import.
- **Server contracts** to reimplement or stub: `validateProjectPackageXML`, `makeAMProjectPackageId`, `registerAMProjectPackage`, `getProjectMetadata`, the encrypted download callable, `makeCloudProjectPackageId`, `getProjectPackageFreeUserMaxDownloadSize`. Storage layout `share|cloud/u/<uid>/p/<id>/…` and Firestore `account/<uid>/projects`.
- **XML import safety**: keep both the server validation and the local checks (no PRESET type, strip unknown effects, media-peak ≤ 1000 cap) to guard against malicious XML.
- **Room**: one table. A rebuild can keep it as is or fold it into a key-value store with expiry.

## Open questions

1. How do `am-internal:///<SHA1>.<ext>` URIs in bundled presets resolve? No readable code handles the scheme. Is it inside the encrypted strings or native code, or does that media just show as missing?
2. What are the Intent extra and Bundle key names in `p113LM/Wre`, the new-project default title, and the XML-share file names? All are encrypted.
3. What are the exact defaults of `newProjectAspect` (4 chars), `drawingTool` (3), `thumbBounds` (7), `colorTab` (5), `acctTestMode` (6), `recentMediaSize` (1), `verifiedPurchaseUid` (1), the 13 `colorSelector` swatches, and the `drawingColor` int? Only the lengths are known; recover them at runtime.
4. `amPackageVersion` inputs (`str21`, `i32` in `gIX/AbstractC14533QJ:3249-3281`) are not traced, so the exact format is unknown.
5. Does the export-cache pruner really delete "kept" entries, or was a `continue` lost in decompilation (§9)?
6. ~~`MissingMediaResolver (p113LM/Dsr.m7052nr)` and `CloudUploadInterruptions.m52104J2`~~ **Resolved (smali)**: see §5.5 (missing-media resolver), §5.2 (unique-name generator) and §8.2 (`CloudUploadInterruptions`).
7. Which `Persist` delegates have the in-memory cache flag set? Many pass compiler-generated locals whose values are not certain from JADX. Only the explicit `true` ones are listed.
