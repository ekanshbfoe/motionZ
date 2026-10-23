# 04. Onboarding, home, projects and secondary screens

## Scope & sources

This document covers everything the user sees before the editor:

- onboarding;
- `MainActivity` and its tabs (Home, Tutorials/Ranking, Projects, Templates), the bottom bar, the side drawer and the main bottom sheet;
- the home feed and tutorials;
- the project list and how it is loaded;
- the create-new-project flow (aspect, resolution, fps, background);
- opening a project;
- the secondary screens (Settings and DevSettings with every preference key, About, My Account, Manage Account and account deletion, Edit Profile, Font Browser, Color Picker, Save To Storage, Device Mismatch, Tutorial, Survey, New Feature Pager, the creator program and ranking, the Bending Spoons secret menu);
- deep-link and import routing into these screens.

The startup chain up to `MainActivity.onCreate` and the AppSetup and privacy fragments are covered in [03-startup-and-di.md](03-startup-and-di.md) §6–7. The editor is covered in [11-editor-architecture.md](11-editor-architecture.md). The data model is in [05-scene-model.md](05-scene-model.md).

Paths are relative to `analysis/ultra-motion-6.6.6/`, and Java paths are under `jadx/sources/`.

Main sources:

| Area | Sources |
|---|---|
| Onboarding | `com/alightcreative/onboarding/p290ui/*`, `p178T/AbstractC3084n` |
| MainActivity | `com/alightcreative/app/motion/activities/main/*`. `MainActivity.java` is 2,909 lines with **326 PairIP natives**; the native region starts at line 2086 |
| Main-screen fragments and composables | `p103KC/*` (CreateProjectFragment, MainActivityContent, MainTabsRow, BottomSelectionNavbar, Getting-Started cards, rating dialog) |
| Compose home | `D3C/*` (HomeFragment, HomeViewModel, HomeScreenContent), `p389mA/*` (GetStartedCard, HomeScreenSection) |
| Project list | `p120M/Sis` (MainTabProjectListFragment, 91 natives), `p120M/kO4` (ProjectListViewModel), `p491zT/*`, `KA9/*`, `six/*`, `com/alightcreative/app/motion/project/*` |
| Templates | `f52/*`, `p012BQ/*`, `p146PB/*`, `Pjo/*` (Stories), `p066GW/*` (Reels), `nz/*`, `com/alightcreative/app/motion/templates/*`, `p120M/C2128S` |
| Feed and tutorials | `p120M/C2184qf` (MainTabHomeFeedFragment), `p120M/xTb`, `com/alightcreative/app/motion/feed/*`, `com/alightcreative/app/motion/tutorial/*` |
| Design system | `Dj7/*` (`com.alightcreative.common.compose.components` and `.theme`); token values in [10 §8](10-other-assets.md#8-design-system-tokens) |
| Premade content | `zRY/*` (PremadeContentScreen and items), `p447tN/*` (models) |
| Creator program and ranking UI | `p397nN/*`, `p007Ax/*`, `SNU/*`, `p123MO/*`, `p045F/*` |
| Privacy and legal screens | `jEU/*` (privacy banner and settings), `p057Fl/*` (PP/TOS) |
| Secret-menu debug screens | `pFG/*` (experiments), `iyp/*` and `p112LD/C1968w6` (timed discounts, free-trial switch) |
| Secondary activities | `com/alightcreative/app/motion/activities/**` and the account, ranking and importer packages listed per section |
| Preferences | `apktool/res/xml/preferences.xml`, `apktool/res/xml/dev_preferences.xml`, `com/alightcreative/app/motion/persist/C7987j.java` |

Two forms of obfuscation matter for this document:

- **Layout names.** Layout files are stripped (`APKTOOL_RENAMED_0x7f0d….xml`). View ids keep their names, and the generated `SJ0/*` ViewBindings give the field → id mapping.
- **Strings.** String resources resolve through `public.xml`. Mod-encrypted literals in `short[]` pools are a plain XOR and can be decoded (see [11](11-editor-architecture.md#scope--sources)). Literals passed to `C18716.m88076(...)` cannot.

---

## 1. Navigation map

```mermaid
flowchart TB
    L[Launcher / deep link] --> MA[MainActivity]
    MA -->|first session, no setup yet| SETUP["AppSetupFragment + privacy fragments (doc 03)"]
    MA -->|LaunchOnboarding effect| OB[OnboardingActivity]
    MA -->|UnsatisfiedLinkError| DM[DeviceMismatchNoticeActivity]
    MA --> TABS{{"Bottom tabs: Home · Tutorials or Creators · Projects · Templates<br/>+ centre Create button"}}
    TABS --> HOME[HomeFragment D3C]
    TABS --> TUT["Tutorials tab (p120M/xTb)"]
    TABS --> RANK["Creators ranking tab (p120M/Ogx)"]
    TABS --> PROJ["Projects tab (p120M/Sis): Projects · Elements · Your Templates · Cloud"]
    TABS --> TPL["Templates tab (f52)"]
    HOME -->|tag| STORIES[StoriesFragment Pjo]
    TPL --> REELS[ReelsFragment GW] & STORIES
    TABS -->|Create| CP[CreateProjectFragment p103KC/C1726Q]
    CP --> EA[EditActivity]
    PROJ -->|tap project| EA
    MA -->|drawer| SET[SettingsActivity] & ABOUT[AboutActivity] & ACC[MyAccountActivity] & TUTA[TutorialActivity] & DEV[DevSettingsActivity]
    ACC --> MAN[ManageAccountActivity] --> DEL[AgreeDeleteAccountActivity]
    ACC --> QAS[QAsActivity] & RWL[CreatorRewardListActivity] --> RED[RedeemTokensActivity]
    ACC & RANK --> EP[EditProfileActivity]
    FEED["Home feed card actions (C2184qf)"] --> NF[NewFeaturePagerActivity] & SUR[SurveyActivity] & ACC
    IMP[ImportActivity: .amproj / xml / zip] -.->|toast only| IMP
```

---

## 2. Onboarding (`OnboardingActivity`)

**Classes** (**Confirmed**):

| Class | Role |
|---|---|
| `onboarding/p290ui/OnboardingActivity` | Activity (Hilt base `AbstractActivityC8318j`). Pure Compose: `setContent { OnboardingActivityContent(viewModel) }`. Edge-to-edge, status-bar colour set in `onCreate` (`OnboardingActivity.java:367-375`) |
| `onboarding/p290ui/C8320w6` | ViewModel. Injected `eventLogger`, `getAlightSettingsUseCase`, `getUriFromResource` (`WK.C3430n`) (`C8320w6.java:33-45`) |
| `p178T/AbstractC3084n` | Page list |
| `JqP.fuX.m6048nr(pagerState, flag, windowSizeClass, onNext, onGotIt, onSkip, getUri)` | Composable |

**Pages.** Five pages, each `(raw video, title, subtitle)` (`p178T/AbstractC3084n.java`):

| # | Video (`res/raw`) | Title | Subtitle |
|---|---|---|---|
| 1 | `onboarding_transitions_v01` | Make extra catchy content | Super cool transitions for any video style |
| 2 | `onboarding_effects_v01` | Impress your audience | 160+ awesome effects to customize and combine |
| 3 | `onboarding_motion_v01` | Mesmerize with motion | Vector graphics, keyframe animations, and more |
| 4 | `onboarding_focus_v01` | Produce next-level videos | Full control with advanced editing features |
| 5 | `onboarding_users_light_v01` | Join the community | A world of incredible creators is waiting for you |

**State and actions:**

- **State:** `I28.C8312j(flag)`. The flag comes from AlightSettings `m78506M7()` (**Unknown** meaning: probably a layout or variant switch).
- **"Next":** the composable scrolls the `PagerState` to the next page in a coroutine (`eWT`).
- **"Got it"** (`onGotItButtonClicked`) and **"Skip"** (`onSkipButtonClicked`): log an event, set `C7987j.onboardingCompletedOrSkipped = true`, and emit `AbstractC8319n.j`. The activity then calls `setResult(RESULT_OK)` and `finish()` (`OnboardingActivity.java:240-247`, `C8320w6.java:52-78`).
- **Videos:** `getUri(resId)` turns a raw resource into a playable Uri.

**Entry.** MainActivity's ViewModel emits `Wre.LaunchOnboarding`. MainActivity starts the activity through its `onboardingLauncher`, an `ActivityResultRegistry` observer (`main/xTb` registered in the constructor, `MainActivity.java:2053-2056`). The decision happens in the ViewModel's stub (**Inferred**: the first session with `onboardingCompletedOrSkipped == false`). After the result, Injet is triggered with `p044Eu.I28.ONBOARDING` (first session) or `ON_INTRO_FLOW_COMPLETED` (coroutine `C7817qz`, `MainActivity.java:1213-1240`). Separately, if AlightSettings `m78516Xw()` is false, Crisper shows experience `C17693M`.

---

## 3. `MainActivity`

### 3.1 Responsibilities

The reconstruction uses readable fields, lambdas and native signatures. It extends [03 §7](03-startup-and-di.md#7-mainactivityoncreate-restored-readable). The class implements:

- `p120M.InterfaceC2143V1` (`te(tab)` = select tab, `fD(tab)`);
- `p120M.InterfaceC2141Um` (sub-tab: `n()`, `s7N`, `wTp`);
- `p202Vi.CN3` (project actions);
- `p202Vi.Wre` (`KN(linkUri)` = import link, `e()`);
- `rrk`, `p373ka.fuX` (ranking), `PJ9.I28` (sign-in launcher), `UO6.C3238qf.n` (export settings callback) (`MainActivity.java:172`).

| Field | Meaning (**Confirmed** name) |
|---|---|
| `selectedTab: MutableState<p120M.CN3>` | Current bottom tab, initially `Home` (`:307`) |
| `selectedSubTab: MutableState<six.CN3>` | Projects sub-tab, initially `SCENE` (`:310`) |
| `tabs: Map` | Tab → fragment |
| `onResumeSelectTab`, `onResumeSelectSubTab` | Deferred tab switch (set by `main_tab_ordinal`) |
| `allLocalProjects: MutableState<List>` | Project list (§5) |
| `_selectedProjects: MutableState<List>` | Multi-selection in the Projects tab |
| `projectTitles: Set`, `scenes`, `snapshots` | Caches for duplicate-name checks and share snapshots |
| `projectListRefresher` | `AbstractC7992j.m51717gh(this) { xVH(list) }` (§5.1) |
| `thumbnailMaker` (512²) / `shareThumbnailMaker` (1200²) | `SceneThumbnailMaker` instances for project tiles and share images |
| `viewModel` (`main/C7838ci`), `cloudBackupViewModel` (`p379l.CN3`), `bottomSheetViewModel` (`main/C7859r`) | ViewModels |
| `onElementLibraryLoaded` | Element-library recommendations loaded (`main/AbstractC7822Ml`, §6.4) |
| `secretMenu`, `installSecretMenuUseCase` | BS secret menu (§8.13) |
| `purchaseStateObserver`, `iapManager`, `featureUnlockManager`, `rewardedAdUnlockUseCase`, `exportProFeatureManager`, `getWatermarkOptionsUseCase`, `templateToggleExportSnapshot` | Monetization and export (docs 20, 22) |
| `newFeatureManager` (`p208WK.I28`) | "New" badge tracking (for example `EnumC3428Ml.CloudTab`) |
| `crisperManager`, `injet`, `pico`, `theirs`, `eventLogger`, `getAlightSettingsUseCase`, `getMonorepoLibUseCase`, `forceUpdater`, `showAdMobCMPPopupIfNeededUseCase`, `getTrialListItemsUseCase`, `premadeContentViewModelFactory`, `signInLauncher` | Injected services |
| `binding: SJ0.UGc`, `isPaused`, `codecCheckComplete` (CompletableDeferred) | UI and lifecycle |

`Companion.m51241n(context, tab)` starts `MainActivity` with extra `main_tab_ordinal = tab.ordinal` and flags `0x04020000`, which is `FLAG_ACTIVITY_CLEAR_TOP | FLAG_ACTIVITY_REORDER_TO_FRONT` (`:1028-1035`). It is used by EditProfile ("See the Ranking") and the ranking card.

`f65262n1` maps durations in ms (1000…60000) to labels. The labels are mod-encrypted. **Inferred**: these are the options of the drawer's "Default Layer Duration" spinner.

### 3.2 Tabs and bottom bar (**Confirmed**)

`p120M.CN3` lists the tabs as `(route, label, icon, selectedIcon)`:

| Tab | Route | Label |
|---|---|---|
| `Home` | `home` | "Home" |
| `Tutorial` | `tutorials` | "Tutorials" |
| `Ranking` | `ranking` | "Creators" |
| `Projects` | `projects` | "Projects" |
| `Templates` | `templates` | "Templates" |

The visible set is `[Home, Tutorial, Projects, Templates]`. When AlightSettings `xMQ()` is true (Inferred: `creatorRankingEnabled`), Tutorial is replaced by Ranking (`MainActivity.java:1742`).

Composition (`MainActivity.C7820w6`, `:1730-2023`):

1. **`MainContent`** (`p103KC/z3w.m6419rl`, MainActivityContent.kt). Parameters: `tabs`, `selectedProjects`, `selectedTab`, `createIcon`, `cloudNewTag`, `onTabClicked`, `onCreateProjectClicked`, `onCancelClicked`, `onExportClicked`, `onDuplicateClicked`, `onDeleteClicked`.
   - When nothing is selected, it shows **`NavBar`** (`p103KC/AbstractC1699DT`, MainTabsRow.kt: tab items plus a centre **Create** button).
   - Otherwise it shows **`BottomSelectionNavbar`** (`p103KC/AbstractC1700Dt`) with **Export**, **Duplicate** and **Delete**. Duplicate is hidden on the Templates tab (`z3w.java:129-142`).
   - The Create icon is `0x7f080529` when the Projects tab is on the **Cloud** sub-tab and at least one non-template local project exists, else `0x7f080392` (Inferred: cloud-upload vs "+").
2. **Tab click** → Crisper `C17712s4(tab)` hook → `mo7588te(tab)` (select).
3. **Create click** (`m51258nY`):
   - On Cloud with uploadable projects: opens the bottom sheet `BrowsingProjectsToUpload(non-template projects, thumbnail cache "projectThumbnailCache", thumbnailMaker)`.
   - Otherwise: `waP()` → `m51226pE()`, which shows CreateProjectFragment (§7).
4. **Selection actions:**

   | Action | Calls |
   |---|---|
   | Cancel | `mo12270T()` (clear selection) |
   | Export | `mo12268N()` |
   | Duplicate | `duplicateSelectedProjects(type of first)` → `mo12273rl(SceneType, project?)` |
   | Delete | `deleteSelectedProjects(six.Dsr.m81789n(type, templateLink))` → `mo12272r(six.fuX, project?)` |

   `six.fuX` is `{SCENE, ELEMENT, TEMPLATE, PRESET, <5th>}`.
5. **`MainBottomSheet`** (`main/AbstractC7860s4`) is driven by `main/C7859r` (§3.4).
6. **Cloud-backup progress overlay** (`p476y.fuX`): shown when the cloud ViewModel is in `AbstractC15867Xo.n(status, progress)`. Cancel → `cloudBackupViewModel.cancel(uid)`.

### 3.3 Stubs grouped by responsibility (**Inferred** from signatures)

| Responsibility | Natives |
|---|---|
| Lifecycle and intents | `onCreate`, `onStart`, `onResume`, `onPause`, `onStop`, `onDestroy`, `onNewIntent`, `onActivityResult`, `onBackPressed`, `Qg8(Intent)` (dispatch the launch intent), `m51181iu(Intent)` / `m51189l(Intent)` (email links and `main_tab_ordinal`) |
| Tabs | `F6W(tab)`, `mo7587fD`, `mo7588te`, `sFO()`/`XUb()` (current tab), `s7N`/`wTp`/`mo7586n()` (sub-tab), tab fragment factories `m51174g7`, `m51215x8`, `m51216xJ`, `m51218zB`, `rqO`, `JVN`, `m51142Qu`, `a63`, `fcU`, `m51198o9` |
| Projects | `mo12271nr(ProjectInfo)` (open), `yUZ(numberOfMedia, projectPackageId, projectId, sceneType, showTemplateEditor, origin)` (start the editor or template editor, §7.4), `qva(id)`, `m51112A(projectId)`, `m51207rT(projectInfo)` (rename), `f11(project)`, `ENe`/`lvn`/`m51220Ai(Set)` (selection), `mo12267Ik()` (selected projects), `mo12279g()` (all projects), `mo12275v()`, `mo12272r` / `mo12273rl` (delete / duplicate), `mo12274ty(project)` |
| Import | `m51151UR(linkUri, onImportComplete)`, `mo12280KN(linkUri)`, `m51201pS(uri, cb)`, `Mfw(DAz format, completion)`, `WPU`/`tdZ(projectPackageId, ProjectImportResult)` (import-complete → open the imported project), `onImportComplete` |
| Cloud | `R3E(projectInfo, triggerPoint, overwritePrevious)` (upload), `xSy(projectInfo, triggerPoint)`, cloud dialogs (`m51130HV`, `NUo`, `p0N`, `m51188kW`) |
| Export from the list | `mo11925E2(id, exportInfo, isTemplateToggledOn, onSuccess, onFailure)`, `m51166d(Scene, Int)` / `m51195n1` (share text) |
| Drawer | `m51141Q(MKd)` (bind), the click lambdas listed in §8.1.4, `DtL`/`m51146Rl`/`eF0` (switch toggles) |
| Auth | `m51214w(FirebaseAuth)` (auth state listener), `t1J`/`QgZ(C12981j, Task)` (Remote Config fetch), `GH3`/`Toy(Task)` |
| Ranking | `mo51222O(isBlacklisted)` (join), `aYN()` (opt out), `u2n(C2569Ml)` |
| Misc | `m51170ex(actionId)` / `I9f` / `fwz(MenuItem)` (side-menu items), `m51208s()` (`onInitialized`, doc 03), `VK2`, `GHt`, `eOa`, `stS`, `yAc`, `m51177hu`, `m51179i7`, `m51191lH`, `m51116Co`, `m51126GN`, `m51131Hq`, `m51139Om`, `m51156WT`, `m51168eo` |

### 3.4 Main bottom sheet (`main/C7859r` + `main/SPz`, readable, **Confirmed**)

Injected: `eventLogger`, `setCreatorRankingDataUseCase` (`Jfs.CN3`), `getProjectListSortOrderUseCase`.

**States:**

| State | Shown when |
|---|---|
| `Hidden` | Initial |
| `RankingOptIn` | — |
| `RankingOptOut(isLoading)` | — |
| `BrowsingPremadeContent` | Event `IG` |
| `BrowsingProjectsToUpload(projectList, selectedSortOption, thumbnailCache, thumbnailMaker)` | Event `s4` |

**Actions** (`InterfaceC7837c`), handled in `MainActivity.C7820w6.m51249S` (`:1607-1626`):

| Action | Handling |
|---|---|
| `Import(linkUri)` | `m51201pS` → import, then `onImportComplete` + close |
| `Close` | Animate the sheet hidden |
| `OpenLink(link)` | Open the URL (`YgZ/C3699Ml`) |
| `OpenEditProfile` | `EditProfileActivity` |

**Callbacks:**

| Callback | Behaviour |
|---|---|
| `onRankingAcceptButtonClick` | Log, then OpenEditProfile + Close |
| `onRankingTosLinkClick` / `onRankingPPLinkClick` | `https://www.alightcreative.com/ranking_program_tos.pdf` / `…_pp.pdf` |
| `onRankingOptOutButtonClick` | Loading, then `setCreatorRankingDataUseCase.xMQ()` (accepted=false), then Close |
| `onRankingStayButtonClick` / `onCloseButtonClick` / `onBackPressed` | Close |
| `onPremadeItemClick(item)` | Log, then `Import(item.uri)` |

---

## 4. Home tab (Compose, `D3C`)

`D3C/C0398Ml` **HomeFragment**:

- Hosts a `ComposeView` with `HomeScreenContent`.
- Has a `BitmapLruCache("projectThumbnailCache")` and an injected `imageLoader`.
- The project list comes from the activity (`p202Vi.CN3.mo12279g()`), filtered to non-template, non-preset `SCENE` projects and truncated to **5** (`C0398Ml.java:681-699`).

`D3C/C0401QJ` **HomeViewModel**:

- Dependencies: `templatesRepository` (`p416pP.Wre`) and `eventLogger`.
- State `l3D` → view state `AbstractC0400Q`. It holds:
  - `templates: Either<Err, List<Template>>`, keeping only templates with a non-empty `videoUrl` (`AbstractC8193Ml.xMQ` = ordering);
  - `seen tag set` from `templatesRepository.Uo()`;
  - `isRefreshing`.
- On init it collects the tags flow and loads page 0. `refresh()` reloads with `forceRefresh=true` after a 50 ms delay (`C0401QJ.java:84-127, 281-302`).

Sections of `HomeScreenContent` (`D3C/AbstractC0399Pl`, `p389mA/*`):

| Section | Content | Callback → effect (`InterfaceC0407n`) → navigation |
|---|---|---|
| `GetStartedSection` | Three `GetStartedCard`s: Projects, Templates, Tutorials | `onGetStartedProjectsCardClicked` → `NavigateToProjectsTab` → `te(Projects)`. `onGetStartedTemplatesCardClicked` → `NavigateToTemplatesTab` → `te(Templates)`. `onGetStartedTutorialsCardClicked` → `OpenTutorialVideo` → opens `https://www.youtube.com/watch?v=yLTEp_GEJqI` |
| `LatestProjectsSection` ("Latest projects", "View all") | Up to 5 recent projects with thumbnails | `onProjectClicked(p)` → `NavigateToProject(p)` → `mo12271nr(p)` (open, §7.4). "View all" → Projects tab |
| `NewTemplatesSection` ("Explore Templates", "View all") | `TemplatesTagCarousel` (tag circles) plus a template preview grid | `onTagClicked(tag)` → `NavigateToTemplateTag(tag)` → push `StoriesFragment(tag)` on `android.R.id.content` (tag `"StoriesFragment"`, `C0398Ml.java:651-658`). "View all" → Templates tab |
| Create (FAB or empty state) | — | `onCreateProjectClicked` → `CreateProject` → `MainActivity.m51226pE()` |
| Pull-to-refresh | — | `refresh` |

The **design system** is `Dj7`, `com.alightcreative.common.compose`:

- **Theme:** `AlightTheme`, `AlightTheme3`.
- **Components:** `AlightButton`, `AlightButtonWithContent`, `AlightCard`, `AlightTag`, `AlightTaggedButton`, `AlightTextButton`, `AnnotatedText`, `AutoResizeNonScaledText`, `NonScaledText`, `ExpandableText`, `BottomSheetHandle`, `BottomSheetHeader`, `OpenBottomSheet`, `Popup`, `PopupButtons`, `PopupDismissButton`, `PopupElements`, `ProgressBar`, `ProgressDialog`, `LoadingOverlay`, `LottieAnimation`, `KeepScreenOn`, `Selector`, `SelectorText`, `SelectorTextField`, `SelectorWrapper`, `OpenFieldSelector`, `ShadowOverlay`, `TabButtonItem`, `TabButtonsRow`, `Tag`.

These names are taken from Compose source-location strings. **Confirmed**

Colour, typography, shape and spacing values for both the Compose theme and the XML `AppTheme` are in [10 §8 Design system tokens](10-other-assets.md#8-design-system-tokens).

---

## 5. Projects tab and the project list

### 5.1 Loading local projects (`project/AbstractC7992j`, readable, **Confirmed**)

`projectListRefresher(activity, onRefresh)` builds an `HI0.l4Z` loader on a single-thread executor. It delivers `List<ProjectInfo.Local>` on the main thread (`:187-221`).

The worker (`qie`, `:224-399`):

1. Read `cacheDir/pcache.json` with Moshi. It holds `ProjectInfoCache(appver, projects: Map<id, Local>)`. A failed parse is ignored.
2. List `filesDir/projects/` (regular files only). Group the files:
   - all `*.xml`;
   - plus orphan `*.xmlbak` whose `.xml` is missing;
   - plus orphan `*.xmltmp` with neither `.xml` nor `.xmlbak`.
3. For each id, reuse the cached entry when `allDependencyMediaSize != -1` and `lastModified` matches the file. Otherwise parse the first readable file of `.xml`, `.xmlbak`, `.xmltmp`, `.xml.bak` with `unserializeScene(text, …)` and build a `ProjectInfo.Local`:

   | Field | Source |
   |---|---|
   | title, width, height | scene |
   | duration | `totalTime` |
   | fphs | `framesPerHundredSeconds` |
   | lastModified, fileSize | file |
   | type | scene |
   | allDependencyMediaSize | Σ `mediaInfo.size` |
   | ffVer | `formatVersion` |
   | templateLink | scene |

   On `MalformedSceneException` it logs "Error loading project"; if every candidate fails, it adds a placeholder titled **"ERROR"**.
4. Sort by `C7987j.projectSortOrder` (`qz`):
   - `NAME`: case-insensitive, `Locale.ROOT`;
   - `MODIFIED_ASC`;
   - `MODIFIED_DESC`.
5. Rewrite `pcache.json` with `appver = 1028425`.
6. Garbage-collect `cacheDir/project_thumbs/`. Keep only `<id>_<lastModified>.jpg`, or `.png` for elements. Delete other jpg, webp and png files.

`ProjectInfo` (`project/ProjectInfo.java`):

| Variant | Fields |
|---|---|
| `Local` (`C7991n`) | id, title, width, height, duration, fphs, lastModified, fileSize, type, allDependencyMediaSize, ffVer, templateLink |
| `Cloud` (`C7990j`) | id, title, width, height, duration, fphs, lastModified, fileSize, type, ffVer, thumbnailUrl |

Derived properties:

- `isTemplate` = Local, `templateLink != null`, and `type != PRESET`.
- `isXml` = isTemplate and `templateLink` is not a share link (`p056Fg.afx.m3338p5(link) == null`). These are templates imported from XML.

`six.CN3` (list filter) is `SCENE | TEMPLATE | ELEMENT | CLOUD`. It is derived from a `ProjectInfo` as follows: Cloud → CLOUD; template → TEMPLATE; otherwise by `SceneType` (SCENE → SCENE, ELEMENT → ELEMENT; PRESET is unsupported).

### 5.2 Projects tab UI

| Piece | Class | Detail |
|---|---|---|
| Fragment | `p120M/Sis` (MainTabProjectListFragment, 91 natives) | `xmlImporter` (ActivityResultLauncher), `cloudBackupViewModel`, `thumbnailCache`, binding `SJ0/C2990ya` |
| ViewModel | `p120M/kO4` (all natives) | Dependencies: `linkLocalAndCloudProjectUseCase`, `getProjectListSortOrderUseCase` / `setProjectListSortOrderUseCase`, `cleanUpFailedUploadsUseCase`, `importTemplateUseCase`, `getAlightSettingsUseCase`, `eventLogger`, `iapManager`, `getCurrentCloudStorageStatusUseCase`, `newFeatureManager`. Methods: `onFilterSelected(six.CN3)` (`m7625E2`), `onUploadXmlClicked()` (`m7626T`), `importXml(uri, type)` (`aYN`), `onSortSelected(NAME/DATE)` (`m7628e`), `refresh()` (`m7629fD`), `handleImportResult(id, successAndFailCount)` (`ViF`), progress `m7619iF(value)` |
| State | `p120M/qYU` | `MainTabProjectListViewModelState(selectedSortOption, showCloudNewTag, shouldShowCloudTab, shouldShowTemplatesTab, shouldShowXmlImportBanner, usedStorage, totalStorage, storageFillLevel, canUpgradeStorage, syncStatusMap, progressDialogValue)` (`qYU.java:150`) |
| Effects | `p120M/rv6` | `HandleXMLImportError(isSingleImport)`, `HandleXMLImportSuccess(id, importSuccessAndFailCount)`, `OpenFilePicker` |
| Tabs row | `KA9/AbstractC1660Md` SceneTypeButtonsRow | **Projects** (SCENE), **Elements**, **Your Templates** (when `shouldShowTemplatesTab`), **Cloud** (when `shouldShowCloudTab`, with a "new" tag) |
| List | `p491zT/AbstractC18204z` ProjectListTab, `p491zT/AbstractC18184Ln` TemplateList, `KA9/AbstractC1682o` ProjectItemList, `KA9/UGc` ProjectItemRow (title or "(No Title)"), `KA9/I28` ProjectItemInfo (resolution, duration, fps, size), `KA9/AbstractC1681n` ProjectItemDateRow, `KA9/AbstractC1683p` YourProjectsRow ("Your projects / elements / templates / presets") | Cloud items are sorted by modified date descending or by name (`Sis.java:327-404`) |
| Sort | `KA9/AbstractC1677iF` SortChoices | "Sort by Date" / "Sort by Name" (`KA9.EnumC1689u {NAME, DATE}`) |
| Item menu | `KA9/AbstractC1690vd` ProjectMenuChoices + `KA9/AbstractC1658Lu` | **Select**, **Rename**, **Duplicate**, **Export**, **Upload to Cloud**, **Download project**, **Delete**, **Delete from device**, **Delete from cloud** (shown per item kind) |
| Empty state | `KA9/DAz` | "No projects... yet!" / "No elements... yet!" with "Unleash your imagination, create a project / an element". Cloud: "There are no projects uploaded into the cloud" / "Start creating your first project to upload it to the cloud" |
| XML import | `KA9/Sis` XmlPromotionCard, `KA9/AbstractC1680mz` XmlUploadProgressDialog ("Uploading XML") | The file picker imports template XMLs (§9). A non-XML scene file is loaded and handed to `MainActivity.yUZ(mediaCount, "xml", id, type, showTemplateEditor=true, origin)` (`Sis.java:549-605`) |
| Tab state | `six/Wre` | `rememberProjectListTabState` / `rememberSimpleListTabState` |

`p120M/C2128S` MainTabTemplateFragment is the "Your Templates" sub-tab:

- State `p120M/HcS` / `eZk`: `Content(selectedSortOption, xmlImportEnabled, premadeContentEnabled, premadeContentItems, progressDialogValue)`.
- Effects `oXP`: `CloseWithError`, `CloseWithSuccess`, `OpenFilePicker`.
- Upload results: "Upload Complete" ("All your %1$d files were successfully uploaded!"), "Upload Incomplete", "Upload Failed".
- Shared links go to `MainActivity.KN(uri)` (`C2128S.java:550`).

### 5.3 Project actions (**Inferred**, MainActivity stubs)

| Action | Behaviour |
|---|---|
| **Open** | `mo12271nr(ProjectInfo)` (§7.4) |
| **Rename** | `m51207rT` → dialog → `scene.copy(title)` written back to the xml |
| **Duplicate** | Copies the xml under a new UUID (titles de-duplicated with `projectTitles`) |
| **Delete** | Removes the `.xml`, `.xmlbak` and `.xmltmp` files and the thumbnails. Cloud: backend delete (doc 08) |
| **Export / share** | Package or xml export (docs 08, 20) |
| **Upload / Download** | `R3E` / cloud backup |

After any change, `projectListRefresher` runs again.

---

## 6. Templates, feed and tutorials

### 6.1 Templates tab (`f52`, `p012BQ`, `p146PB`)

`f52/I28` TemplatesFragment hosts `TemplatesScreenContent` (`f52/AbstractC14355C`).

- **Layout:** a staggered grid with `TemplatesTabHeader`, `TemplateFiltersRow` (`p012BQ`; model `main/maintabs/templates/models/TemplateFiltersItem`), `TemplatesTagCarousel` / `TemplatesTagCircle` / `PulsingView` (`p146PB`), and `TemplatesGridCell`. The footer shows "Tap to load more".
- **ViewModel** `f52/l3D`. Callbacks: `onFilterClicked`, `onLoadMoreClicked`, `onTagCircleClicked`, `onTemplatePreviewClicked`, `onTemplateSaveButtonClicked`, `onYourTemplatesClicked`, `refresh`, and player `acquirePlayer` / `releasePlayer`.
- **State** `TemplatesViewModelState` → `Loading` / `Content` / `Error`.
- **Effects:**

  | Effect | Navigation |
  |---|---|
  | `NavigateToReelView` | `p066GW` ReelsFragment / ReelsScreen: vertical pager of template videos (`TemplatePreviewVideo`) |
  | `NavigateToStoryView` | `Pjo` StoriesFragment / StoriesScreen: tag stories with tap-left/right halves |
  | `NavigateToYourTemplates` | Projects tab → Your Templates |
- **Preview screens** (`nz/*`): `HeaderSection`, `FooterSection` (`SwipeHint`), `ProgressSteps`, `ControlsOverlay`.
  - Callbacks: `onBackClicked`, `onSaveClicked`, `onSeeAllSavedClicked`, `onUseTemplateClicked`, `onCurrentTemplateChanged`, `onLeft/RightScreenHalfClicked`.
  - Effects: `ImportTemplate(...)` → `MainActivity.KN(uri)` (`Pjo/Wre.java:281`, `p066GW/fuX.java:396`), `NavigateToSavedTemplates`, `Close`.
- **Template model** (`templates/Template`, Moshi):

  | Field | JSON key |
  |---|---|
  | `firebaseUserId` | `firebase_user_id` |
  | `templateId` | `template_id` |
  | `createdAt` | `created_at` |
  | `originalTemplateId` | `original_template_id` |
  | `videoUrl` | `video_url` |
  | `thumbnailUrl` | `thumbnail_url` |
  | `downloadsCount` | — |
  | `trackingValue` | — |
  | `tags` | `List<Tag(value)>` |

  Built-in tags:
  - Effect tags (`EnumC8199j`): 3D Perspective, Bounce, Color Shift, Flash, Glitch, Glow, Motion Blur, RGB Split, Rotate, Shake, Spin, Zoom In, Zoom Out.
  - Style tags (`EnumC8200n`): Animal, Car, Chibi, Cityscapes, Classic Anime, Comic, Cyberpunk Anime, Family, Fantasy, Ghibli Style, Love, Mythology, Romantic Anime, Space, Sports, ….
  - Ordering strategy `InterfaceC8201w6.UnseenFirst(seenTemplatesIDs, minTemplates)`.
- **Repository** `p416pP.Wre`: `O(page, forceRefresh)`, `Uo()` (seen-tags flow). The backend is in doc 23.

### 6.2 Home feed (`p120M/C2184qf`, MainTabHomeFeedFragment, readable)

This is a legacy news-feed fragment. Which tab hosts it in this version is **Unknown**: the tab factories are stubs, and Home is now the Compose `HomeFragment`.

- **Fetch:** Firebase Callable `getFeedContent` with a `FeedContentRequest` (`:1289-1340`). Fields:
  - `platform`, `package`, `versionName`, `versionCode`;
  - `deviceProduct`, `deviceModel`, `deviceCategory`, `language`, `osver`;
  - `appday`, `benefits`, `abTestTags` (Remote Config `feed_ab_tags`);
  - `debugMode` (`"normal"`, or `"ignorePublishDate"` for internal devs);
  - `installDate`, `projectCount`, `exportCount`, `elementCount`;
  - `cachedFeedHash`, `sig`.
- **Response:** `FeedContentResponse(result, serverTimestamp, feed, feedHash)`. An unchanged `feedHash` means "use the cache" (`lastSerializedFeed`, `lastFeedHash` prefs).
- **Feed:** `Feed(cards, notices)`.

  | Model | Fields |
  |---|---|
  | `FeedCard` | id, layout, publishDate, category (`news`/`updates`), lang, title, subtitle, textHtml[], phoneImage/tabletImage, buttons, effects[] |
  | `FeedCardImage` | src, width, height, crop, gravity, action, overlay (`none`/`play`) |
  | `FeedCardButton` | label, icon (`none`/`link`), action |
  | `FeedNotice` | id, icon (twitter/youtube/instagram/custom), customIconUrl, action, text, appDay |
  | `FeedAction` | id, type, target |
- **CTA dispatch** (`handleCtaClick`, `:1480-1617`). Every click logs `feed_cta_click{card, cta, type, target}`.

  | `FeedActionType` | Behaviour |
  |---|---|
  | `View` | `ACTION_VIEW target` |
  | `Email` | `target = "addr;subject"` → compose email |
  | `YouTube` | `https://www.youtube.com/watch?v=<t>` |
  | `Instagram` | Intent from `QhI.m6350n(ctx, t)` |
  | `Twitter` | `https://twitter.com/<t>` |
  | `SaveElement` | Must be a `*.link` host or an `/am/share/u/` path → project-package import (`Fg.afx.m3328eF`) |
  | `youtubePlaylist` | `https://www.youtube.com/playlist?list=<t>` |
  | `youtubeChannelById` | `/channel/<t>` |
  | `youtubeChannelByName` | `/c/<t>` |
  | `survey` | Launches the survey through Crisper |
  | `newFeaturePopup` | `target` "4.0"/"5.0" → `NewFeaturePagerActivity` with `NEW_FEATURE_INFO_LIST_KEY` |
  | `InAppNavigation` | `target` `creator-program` → `MyAccountActivity`; otherwise `m7659G7(target)` |
  | `none` | Log only |
- **Errors:** "Server Connection Failed", "Something went wrong", "Connect to the internet for the latest Alight Motion news…".

### 6.3 Tutorials tab (`p120M/xTb`) and `TutorialActivity`

- **Data:** Volley GET `https://alightcreative.com/appdata/am/tutorial-data/android.json`, or `https://alight-creative-staging.firebaseapp.com/…` when `stagingFeed` is on.
  - Shape: `{tutorials:[{image, desc{lang}, youtube, pos, title{lang}}], tips:[…], sampleProjects:[{projectLink, image, textColor, pos, title}]}`.
- **Actions:**
  - `onTutorialPlayClick(id)` opens YouTube.
  - `downloadSampleProject(link)`: share links are imported as packages. Otherwise the scene is downloaded and saved "to My Elements". Toasts: "Saving to My Elements…", "Saved to My Elements".
- **Static links:** YouTube channel `UCjObfxm37TU7zwqmuNXuamg`, `https://alightcreative.com/amsampleprojects`, `/amuserguide`, `/amhelpcenter`.
- **TutorialActivity** (`tutorial/TutorialActivity`, 0 natives, binding `SJ0/g9s`) shows the same data in RecyclerViews (`Gu.SPz` tutorials, `KC.C1750g` tips, `KC.C1702FP` the first 4 samples), plus two card fragments:

  | Fragment | Card | Video |
  |---|---|---|
  | `KC.nKK` "1-2-3" | Add | `t_add_720` |
  | | Adjust | `t_adjust_720` |
  | | Animate | `t_animation_720` |
  | | Export & Share | `t_export_720` |
  | `KC.ys8` (next steps) | Easing Curve | `t_next_easingcurve_720_2` |
  | | Effects | `t_next_effect_720_2` |
  | | Blending | `t_next_blending_720` |
  | | Elements | `t_next_element_720` |
  | | Masking Group | `t_next_masking_720` |

  The launcher is native. **Inferred**: the drawer item `action_tutorial`.

### 6.4 Element library recommendations (`main/AbstractC7822Ml`, `main/C7861w6`)

- **Fetch:** Volley GET `https://alightcreative.com/appdata/am/elements/recommendations.json`, or the staging URL.
- **Model:** `ElementLibrary(recommendations: [Recommendation(title, thumbnail, download, id, new, newTimestamp)], newestRecommendation)`.
- **Use:** drives the "new elements" badge (`elementTabVisitTimestamp`, `seenElementDownloads`) and `ElementDownloadActivity`, a WebView of `https://alightcreative.com/elements?embed=true` that intercepts `/am/share/u/` links. **Confirmed**

### 6.5 Rating dialog (`p103KC/AbstractC1764nr`)

1. "Enjoying Alight Motion?" with **Yes** / **Not Really**.
2. After Yes: "Thank you!" — "By the way, you can reach us any time at support-android@alightmotion.com. Would you consider rating Alight Motion?" with **Ok, Rate now** / **No Thanks**.

It reads the counters `export_count`, `share_count` and `create_count`. **Inferred**: the trigger thresholds are in natives. The response is stored in `reviewPopupResponse`.

### 6.6 Premade content screen (`zRY/*`, package `com.alightcreative.app.motion.premade.ui`)

"Premade content" is the curated catalogue of ready-made templates and presets. One Compose screen and one horizontal teaser list are reused in four places. **Confirmed** unless stated.

**Hosts:**

| Host | What it shows | Evidence |
|---|---|---|
| Projects tab, Templates list | `PremadeContentHorizontalList` with the header "Discover Templates & Presets" and "View all" | `p491zT/AbstractC18184Ln.java:439` (TemplateList.kt) |
| Main bottom sheet, state `BrowsingPremadeContent` (§3.4) | Full `PremadeContentScreen` | `p103KC/eZk.java` |
| Editor add sheet (`EditBottomSheet`) | Full screen, filtered to the sheet's collection | `p482yc/AbstractC18007t.java`; see [13 §6.3](13-property-panels-and-tools.md#63-add-template--project-picker-sheet-p188ub-p450u-vm-p089igc1408ml) |
| Preset bottom sheet | Full screen, PRESET filter | `Vil/Dsr.java`; see [13 §6.1.1](13-property-panels-and-tools.md#611-preset-rename-and-delete-flows-vilfkk-vilabstractc3333c-vm-p288uifux) |

The ViewModel is created by an assisted factory that takes the initial type filters: `MainActivity`, `EditActivity` and the preset preview each get one injected (`IvA/AbstractC1497qz.java:1935-1941`, `activities/AbstractC7618TP.java:58`).

**Model** (`p447tN/*`):

| Class | Fields |
|---|---|
| `PremadeContentCategory (p447tN/C17144w6)` → localized `LocalizedPremadeContentCategory (p447tN/C17142j)` | `id`, `text`, `items` (`C17144w6.java:60`, `C17142j.java:59`) |
| `PremadeContentItem (p447tN/I28)` → `LocalizedPremadeContentItem (p447tN/C17143n)` | `id`, `text`, `linkUri`, `thumbnailUri`, `types: Set<Type>`, `tags` (`I28.java:90`, `C17143n.java:90`). Localization maps `text` through a translations table (`p447tN/Wre.java`) |
| `PremadeContentType (p447tN/CN3)` | `TEMPLATE`, `PRESET` |
| `PremadeContentTypeFilter (p447tN/fuX)` | `type`, `enabled` (`fuX.java:68`) |

**ViewModel** `PremadeContentViewModel (zRY/g9s)`:

- State `PremadeContentViewModelState(categories, selectedCategoryId, typeFilters)` (`zRY/C18165Z.java:81`).
- On start it calls `getPremadeCategoriesUseCase`. On success it stores the list and selects the first category (`g9s.java`, `C18172w6.invokeSuspend`). A failure leaves the state empty.
- `onCategorySelected(id)` logs the analytics event `InterfaceC2793j.Pmq(categoryId)` and updates the selection (`g9s.m85938Ik`).
- `onTypeFilterSelected(filter)` toggles that filter. If it was the only enabled filter, turning it off turns all the other filters on, so at least one type is always shown (`g9s.m85940r`).

**View state** (mapper `zRY/afx.m85921n`, sealed `zRY/InterfaceC18151Ew`):

- `Empty` when no category survives filtering.
- `Content(items, categories, selectedCategoryId, typeFilters)` otherwise. Category filtering: the category with id `category_transitions` is shown only while an enabled non-PRESET filter exists (**Inferred** from the decompiled loop). The selected category falls back to the first one. Items are those whose `types` intersect the enabled filters.

**Composables:**

| Composable | Source | Layout |
|---|---|---|
| `PremadeContentScreen` | `zRY/AbstractC18167c.java:159` (PremadeContentScreen.kt:39) | Header with a close button (drawable `0x7f080373`) and a title: "Templates", "Presets" or "Templates & Presets" (strings `0x7f140c5d`, `0x7f140ac1`, `0x7f140c5c`; which one is shown depends on the type filters, **Inferred**). Parameters: `viewModel`, `onItemClicked`, `onCloseButtonClicked` |
| `PremadeContentList` | `AbstractC18167c.java:506` (:106) | Category tabs, then the type-filter row, then the item grid |
| `PremadeContentTypeRow` / `PremadeContentTypeItem` | `zRY/SPz.java:233`, `:292` | One chip per filter: "Template" (`0x7f140761`) or "Preset" (`0x7f140760`) with an icon (`0x7f080494`/`0x7f080495`) and a selected state |
| `PremadeContentItemGrid` | `zRY/AbstractC18157Pl.java:279` | `LazyVerticalGrid` with 2 fixed columns (`:322`). While loading it shows a 159 dp box with a 25 dp spinner (`:95`, `:352`) |
| `PremadeContentItemCard` | `zRY/Dsr.java:272` | Thumbnail loaded through the injected image loader, 12 dp corners and padding, title, and the tag row. Tapping calls `onItemClicked(item)` |
| `PremadeContentItemTagRow` | `zRY/AbstractC18169eO.java:82` | Type icon and tag labels |
| `PremadeContentHorizontalList` / `HeaderRow` | `zRY/I28.java:265`, `:368` | `LazyRow` with 16 dp side padding; items 150 × 158 dp; header "Discover Templates & Presets" (`0x7f140c5a`) with a see-all action (`onSeeAllClicked`) |
| `PremadeViewAllItem` | `zRY/AbstractC18179u.java:76` | Last tile of the row, "View all" (`0x7f140cc9`), 84 dp wide |

Tapping an item imports its `linkUri`: the main bottom sheet maps `onPremadeItemClick(item)` to `Import(item.uri)` (§3.4). The editor sheet adds it as an element or a preset (doc 13 §6.3).

---

## 7. Create a new project (`p103KC/C1726Q`, CreateProjectFragment, 65 natives)

### 7.1 UI (binding `SJ0/C2968mz`, layout `APKTOOL_RENAMED_0x7f0d006c`, **Confirmed** ids and strings)

| Id | Widget | Role |
|---|---|---|
| `sceneTypeButton_Project` / `sceneTypeButton_Element` | Button | "Project" / "Element". Sets `sceneType` to `SCENE` or `ELEMENT` |
| `projectName` | EditText (hint "Project title") | Title. Defaults are `defaultProjectName` / `defaultElementName` (Inferred: numbered "Project N" / "Element N", built by natives `m6316HV(str,i)` / `m6317Jk`) |
| `clearProjectNameButton` | ImageButton | Clear the title |
| `aspectRatiosHolder` | LinearLayout | Holds the aspect buttons below |
| `aspect16x9`, `aspect9x16`, `aspect4x5`, `aspect1x1`, `aspect4x3`, `aspectCustom` | ImageButton | Aspect presets |
| `aspect*d0` / `d1` | View | Dividers between aspect buttons |
| `resolutionLabel` "Resolution", `resolutionHolder` + `resolutionSpinner` (`ResolutionDropdown`) | — | Short-side resolution |
| `compositionLabel` "Composition Size", `compositionSizeInfoLabel` | — | Shows `W × H` |
| `customResolutionHolder` (invisible unless Custom) | — | `widthField`, `heightField` (number) and `buttonSizeLink` (aspect lock) |
| `frameRateLabel` "Frame Rate", `frameRateSpinner` (`FpsDropdown`, items `"<n> fps"`) | — | Frame rate |
| `bgColorLabel` "Background", `bgColorSpinner` (`ColorDropdown`, items with a 60×60 swatch) | — | Background colour |
| `buttonCreateProject` "Create Project" | Button | Create |
| `buttonCancel` | ImageButton | Close the fragment |

All three dropdowns extend `activities/kO4`, an abstract dropdown view. It uses binding `SJ0/gnv` and popup `widget.xuv`, and exposes `items`, `selectedIndex`, `onItemSelected` and `defaultText`.

### 7.2 Options and defaults (**Confirmed** unless stated)

| Option | Values | Default and persistence |
|---|---|---|
| Aspect | 16:9, 9:16, 4:5, 1:1, 4:3, Custom | `C7987j.newProjectAspect` (string; the default literal is mod-encrypted, **Unknown**) |
| Resolution (short side) | Built by `p103KC/AbstractC1772r.m6397rl()` from the device-supported set `p358j.C15138Pl.m76212n()` (doc 03 §8) over `kPg/EnumC15340aC`, sorted high → low. Labels are `"<n>p (<tag>)"`; an item may carry a premium badge (`ResolutionUIModel.badge`) | `newProjectRes` = `min(1080, deviceCaps.maxRes)`, or 540 if unknown (`persist/C7987j.java:424-429`) |
| Custom W / H | Integers > 0. With the link on, editing one recomputes the other through `newProjectCustomWidthRatio` (`round(h·ratio)` / `round(w/ratio)`) (`C1726Q.java:109-171`) | `newProjectCustomHeight` = `min(1080, maxRes)` (or 540). `newProjectCustomWidth` = `(that) · 16/9`. `newProjectCustomSizeLink` = true |
| Frame rate | `SceneKt.STANDARD_FRAME_RATES` = 12, 15, 18, 20, 24, 25, 30, 48, 50, 60, 120, 240, 480, 960, 1920 ([05 §2.1](05-scene-model.md#21-scene-helpers-in-scenekt-pairip)); **Inferred** that the list is filtered for free users and the device | `newProjectFps` = 30 |
| Background | `C7987j.n` mapped by `persist/AbstractC7988n` | `newProjectBg` = `LIGHT_GREY` |

`kPg/EnumC15340aC` resolutions:

| Value | Short side | Tag |
|---|---|---|
| `RES_2160` | 2160 | 4k |
| `RES_1440` | 1440 | QHD |
| `RES_1080` | 1080 | FHD |
| `RES_720` | 720 | HD |
| `RES_540` | 540 | SD |
| `RES_360` | 360 | — |
| `RES_270` | 270 | — |
| `RES_180` | 180 | — |

`C7987j.n` background values:

| Value | Label | Colour |
|---|---|---|
| `BLACK` | "Black" | `SolidColor.BLACK` |
| `WHITE` | "White" | `WHITE` |
| `LIGHT_GREY` | "Light Grey" | `LIGHT_GRAY` = (0.85, 0.85, 0.85) |
| `GREEN` | "Green" | `CHROMA_KEY_GREEN` = `0xFF00B140` |
| `BLUE` | "Blue" | `CHROMA_KEY_BLUE` = `0xFF0047BB` |
| `TRANSPARENT` | "Transparent" | (0, 0, 0, 0) |

**Size computation** (**Inferred**, natives `dR0(shortDim)`, `Nxk(w,h)`): `short = resolution`, `long = round(short × aspect)`. The orientation follows the aspect button (9:16 and 4:5 are portrait). `Nxk(width, height)` validates the result against the device and licence limits:

- `maxRes` and the `maxLayers*` prefs;
- `IapManager` benefits (`currentBenefits`, `currentLicenses`) — higher resolutions and fps are premium (badge).

For an **Element**, the same size widgets apply. The type is persisted only in the new scene.

### 7.3 Create flow

```mermaid
sequenceDiagram
    participant U as User
    participant F as CreateProjectFragment
    participant I as Injet
    participant M as MainActivity
    participant E as EditActivity
    U->>F: tap Create Project
    F->>I: Injet hook DID_TAP_CREATE_PROJECT (coroutine w6, C1726Q.java:254-290)
    I-->>F: Right(allowed)
    F->>F: wasCreationHookTriggered = true; if allowed → p5(ctx, w, h, title)
    F->>F: Nxk(w,h) validate / paywall (purchaseStateObserver)
    F->>E: FX(ctx, w, h, title) → startActivity(EditActivity, extras)
```

The extras are those that `ProjectHolder` reads ([11 §7.1](11-editor-architecture.md#71-projectholder-p113lmwrejava-readable-strings-confirmed-decoded)):

| Extra | Value |
|---|---|
| `projectID` | New UUID |
| `projectTitle` | Title |
| `projectType` | `SCENE` / `ELEMENT` |
| `projectWidth` / `projectHeight` | Size |
| `projectFPHS` | fps × 100 |
| `projectBGColor` | ARGB |

The editor then creates the `Scene` with width and height clamped to [16, 4096] and fphs clamped to [1200, 192000]. The project file appears on the first autosave. `projectsCreated` is incremented (Inferred).

### 7.4 Opening an existing project (**Inferred**, stubs)

`MainActivity.mo12271nr(ProjectInfo)`:

- **Local scene or element:** start `EditActivity` with `projectID` and `projectType`.
- **Template** (`isTemplate`): `yUZ(numberOfMedia, projectPackageId, projectId, sceneType, showTemplateEditor = media>0, origin)` opens the template editor to replace media. Otherwise it opens like a normal project.
- **Cloud:** download it first, then open.

On return, `onResume` refreshes the project list and the thumbnails.

---

## 8. Secondary screens

### 8.1 Settings and Developer Settings

#### 8.1.1 Activities (**Confirmed**)

| Screen | Activity | Fragment | Content |
|---|---|---|---|
| Settings | `activities/SettingsActivity` (base `Lzz`, binding `SJ0/C2951ci`, title "Alight Motion Settings", `backButton` → `finish`) | `qHw/C16506Md` (SettingsFragment, a `PreferenceFragmentCompat`) | Inflates `R.xml.preferences`. It **removes the watermark preference** (the key comes from the pairip string pool). "Clear Export Cache" has the summary `"(Currently <size>)"`, the size of `cache/export` + `cache/share`; clicking it deletes both (`p160Qk/AbstractC2767r.java:217-263`) |
| Developer Settings | `activities/DevSettingsActivity` (base `XBq`, binding `SJ0/C2920Ml`, title "Developer Settings") | `qHw/C16526vd` (injected `eventLogger`, `iapManager`) | `dev_preferences.xml`. It removes `acDevMode` |

Entry points are native: the drawer row `devHolder` and the hidden side-menu item `action_acdev`.

**Internal-developer gate.** `iapManager.rl()` returns `C7428n.f63820Z`. It is true when the user is signed in, the email is verified, and the email ends with `@alightmotion.com`, `@alightcreative.com` or `@bendingspoons.com` (`p466wQ/AbstractC17607j.java:12-22`).

**Storage.** Each key is stored in the default SharedPreferences as `"com.alightcreative.motion."+prop` through the delegate `persist/C7985Ml` (`C7985Ml.java:56,121`). Enums are stored by `name()`; string lists are joined with `\u001f`. Other delegates:

- `persist/CN3`: encrypted values (`.ex` keys, `com.alightcreative.motion.vdat`).
- `persist/I28`: maps in separate files `com.alightcreative.motion.smap.<name>`.

All 326 getters and setters of `C7987j` are PairIP natives, but the defaults are visible in `<clinit>` (`:396-633`).

#### 8.1.2 `preferences.xml`

Every key below has the prefix `com.alightcreative.motion.`.

| Key | Type | Title / summary | Default | Consumer |
|---|---|---|---|---|
| `watermark` | Switch | "Show Watermark on Projects" | true | Removed from the UI. No Java reader (U) |
| `lowQualityPreview` | Switch | "Low Quality Preview": "Improves editing performance by reducing the quality of the real-time preview… (export quality is unaffected)" | false | Preview render size ÷2 (`p177Si/fuX.java:1730`, `WzY/SPz.java:544`). Also the drawer switch |
| `controlpadAccel` | Switch | "Enhanced Controlpad Precision" | false | `widget/ControlPad.java:203`: slow movement maps to smaller distances |
| `thumbBounds` | List | "Timeline Thumbnail Bounds": "Entire Project" = `comp` / "Layer Only" = `element` | `element` | Timeline thumbnails (`p482yc/C17890Ch.java:185`, `widget/C8409V1.java:246`) |
| `recentMediaSize` | List | "Show recently used media in Mini Browser?": 0, 1, 3, 5, 10 | "0" | Mini media browser (`p482yc/C17947Y5.java:660`) |
| `grayTheme` | Switch | "Desaturated UI Theme (Experimental)" | false | No Java reader (U) |
| `prefbutton.clearExportCache` | Button | "Clear Export Cache" | — | Deletes `cache/export` and `cache/share` |

#### 8.1.3 `dev_preferences.xml`

Prefixes: `com.alightcreative.motion.` is written as `…`. Several action keys are misspelled `com.alightcretive.motion.` in the source; they are buttons, not stored values.

**General**

| Key | Type / title | Default | Behaviour |
|---|---|---|---|
| `…acDevMode` | Switch "Developer Testing Override" | false | Removed from the UI |
| `…demoMode` | Switch "Demo Mode" | false | For internal devs, the media browser hides the media and buckets in `demoModeMediaAndBuckets` (`D5a/AbstractC0426O.java:71,92`) |
| `…experimentalEffects` | Switch | false | Shows `experimental` effects (`p226Y/qYU.java:158`) |
| `…experimentalFeatures` | Switch | false | Extra text-layer action (`f0P/C14173gn.java:646`) |
| `…simulateUpload` | Switch | false | Cloud backup bypasses the network (`backup/…/C8217Ml.java`, `gIX/AbstractC14533QJ.java:2279`) |

**Home feed, tutorials and element download**

| Key | Type / title | Default | Behaviour |
|---|---|---|---|
| `…stagingFeed` | Switch "Use Staging Server" | false | Swaps `alightcreative.com/appdata/am/…` for `alight-creative-staging.firebaseapp.com/…` in tutorials, feed, appdata, recommendations and the element web view. On change it reloads recommendations and resets `elementTabVisitTimestamp` |
| `…feedIgnorePubDate` | Switch "Ignore Publishing Date" | false | Feed `debugMode` = "ignorePublishDate" (internal devs only) |

**IAP**

| Key | Type / title | Default | Behaviour |
|---|---|---|---|
| `…acctTestMode` | List "Sign-in Simulation": normal, none, acct20180715, acct20180815, acct20180915, acct_no_wm, acct_premium, acct_all | normal | Sent as `acctTestMode` in account, package and link requests (`account/IAPBackend.java:88-145`); dev only. On change it resets the account cache and SKUs and refreshes IAP |
| `…iaptest` | Switch "Pass Testing" | false | IAP request flag; SKU refresh |
| `…iapSimulateBadToken` | Switch | false | SKU refresh; no reader |
| `…iapPromptTest` | Switch | false | Orphan key |
| `…iapPromptDelay` | List DEFAULT / TEN_MIN / IMMEDIATE | DEFAULT | No reader |
| `…iapPrompt` | List DEFAULT / NONE / IAP / A–F | DEFAULT | No reader |
| `…iapPromptContentTest` | List DEFAULT / NONE / BASIC / ALL | DEFAULT | No reader |
| `…useTestAds` | Switch | **true** | No reader |
| `…useInterstitialVideoTestAds` | Switch | false | No reader |

**Device information**

| Key | Type / title | Behaviour |
|---|---|---|
| `com.alightcretive.motion.showDiagnosticInfo` | Button | "Device Info" dialog from the `z8.Dsr` map; buttons "Copy Text" / "Copy CSV" |

**Testing**

| Key | Type / title | Default | Behaviour |
|---|---|---|---|
| `…action.resetPrivacyAgree` | Button | — | `agreedPrivacy = false` |
| `…action.resetReview` | Button | — | Resets the lag notice and `reviewPopupResponse` |
| `…action.resetElementNew` | Button | — | Clears `seenElementDownloads` and `elementTabVisitTimestamp` |
| `…action.resetOneTimePopups` | Button | — | Resets `showed36EffectBrowserPopup`, `showBookmarkTooltip`, `showNewFeaturePopup`, `showMBTooltip` and `turnedOnCameraView` |
| `…action.resetAppData` | Button | — | `ActivityManager.clearApplicationUserData()` |
| `…action.reloadRemoteConfig` | Button | — | Fetch (10 s), then activate; toast |
| `…action.firebaseIID` | Button | — | Shows and copies the Firebase IID |
| `…disableRenderPerformanceTrace` | Switch | false | Turns off the Firebase Perf trace in the preview renderer (`p177Si/fuX.java:1711`) |
| `…testEEA` | Switch | false | No reader |
| `…useFirebaseEmulator` + `…firebaseEmulatorAddress` (EditText) | Switch + text | false, "" | Signs out, then `System.exit(0)` after 400 ms. At init, Firestore :8080, Functions :5001, Storage :9199 and Auth :9099 point at the address (`td9/l3D.java:88-100`) |
| `…action.addInstall3_5` / `addInstall3_10_3` / `clearInstallHistory` | Buttons | — | Edit `installedAppVersions` (used by the version migration `td9/C17190w6`) |

**Audio**

| Key | Type / title | Default | Behaviour |
|---|---|---|---|
| `…audioResamplerType` | List Neighbor / Linear / SincLow / SincMid / SincHigh | SincLow | Audio graph (`p029Di/C0530vd.java:306`) |

**Utility**

| Key | Type / title | Behaviour |
|---|---|---|
| `…exportEffectDocTemplates` | Button | Zips effect documentation templates to `cache/debug/edoc_<ts>/` and shares them |

#### 8.1.4 Drawer settings panel (`SJ0/MKd`, layout `0x7f0d0193`, bound by `MainActivity.m51141Q`)

| Control | Setting / action |
|---|---|
| `lowQualitySwitch` | `lowQualityPreview` |
| `demoModeSwitch` | `userDemoMode` |
| `layerDurationSpinner` "Default Layer Duration" | `defaultLayerDuration`, default 2000 ms |
| `audioResamplerLow` / `High` / `Ultra` | Neighbor / SincLow / SincMid (refreshed in `onResume`, `MainActivity.java:922-931`) |
| `aboutHolder` | About |
| `privacySettingsHolder` | Privacy Settings |
| `openSourceLicensesHolder` | Open Source Libraries |
| `helpCenterHolder` | Get Support |
| `snsHolder` / `followUs` | The mod relabels these "☬ ULTRA MOTION ☬" / Website / Telegram / YouTube / TikTok |
| `endFirebaseEmulation`, `restartMessage` | Firebase emulator controls |
| `devHolder` | Developer Settings |

Side-menu XML `menu/project_list_sidemenu.xml`: `action_settings`, `action_about`, `action_open_source_licenses`, `action_my_account`, `action_tutorial`, `action_sign_in` / `action_sign_out`, `action_privacy_policy`, `action_tos`, `action_acdev` (hidden).

All handlers are MainActivity natives (`m51133K`, `VwL`, `Zmq`, `n7b`, `lLA`, `sYH`, `taU`, `NQ2`, `m51161aJ`, `m51115CU`, `D76`/`m51163c2`, `v0j`).

### 8.2 About (`activities/AboutActivity`, 71 natives)

- **Injected:** `eventLogger`, `concierge` (Bending Spoons persistent IDs), `iapManager`. Binding `SJ0/C2963j`.
- **Views:**
  - Header with `overflow` (handler native `Zn(itemId)`).
  - `applogo` (mod: "Ultra Motion") and `webSiteLink` (mod: "ultramotionofficial.com").
  - Label/value rows: version, build, device, chipset, OS, memory, storage, encoder, decoder, language, CS info.
  - Links: ToS, privacy policy, copyright.
- **Persistent-IDs dialog** (`AboutActivity.java:157-250`, **Confirmed**): "AC User ID" (Firebase uid or "(none)"), "AC Instance ID" (`appInstance`), "BSP User ID", "BSP Backend ID". Buttons "Copy to Clipboard" (clip label "Persistent IDs") and "Close".

### 8.3 My Account (`activities/MyAccountActivity`, 58 natives)

- **Injected:** `acceptCreatorProgramUseCase`, `crisperManager`, `signInLauncher`, `eventLogger`, `injet`, `getAlightSettingsUseCase`, `iapManager`, Firestore `listenerRegistration`.
- **Card ViewModels:**

  | ViewModel | Card | States |
  |---|---|---|
  | `k9D/C15297n` | Bottom sheets | — |
  | `cd/C7347u` | Timed discount | — |
  | `nN/C16069Ml` | Creator program | Status(downloads, tokens) / SignedOut / Hidden / OptedOut / ProgramSuspended |
  | `Ax/C0060Pl` | Ranking | Status / Hidden / OptedOut(isBlacklisted) / SignedOut |
- **Views** (binding `SJ0/SPz`):
  - Header "My Account".
  - Sign-in block: profile image, display name, email, "Not signed in" / "Showing only purchases from this device".
  - `manageAccountButton`.
  - `subscriptionInfo`, `licenseCardList`.
  - Compose hosts for the cards.
  - Offline and failure views: "Unable to Retrieve Membership Status", retry.
- **Actions** (**Confirmed** targets):

  | Action | Target |
  |---|---|
  | Sign in | FirebaseUI: email link, Google, Facebook (`PJ9/DAz.java:460-502`) |
  | Manage account | `ManageAccountActivity` |
  | Creator program: join | Terms sheet → `setAccountProperty{campaign:"ccip_2023"}`. ToS / PP PDFs at `www.alightcreative.com/creator_program_{tos,pp}.pdf` |
  | Creator program: rewards | `CreatorRewardListActivity` |
  | Creator program: how-it-works / FAQ | `QAsActivity` |
  | Ranking: join | Opt-in sheet → EditProfile |
  | Ranking: see | `MainActivity` Ranking tab |
  | Ranking: menu | Edit profile / FAQ / Opt out (`setAccountProperty{campaign:"iar_2023", data:{accepted:false}}`) |
  | Membership options | Injet `DID_TAP_ACCOUNT_MEMBERSHIP_OPTIONS` |
- **Launched from:** Crisper navigate "my_account", feed `InAppNavigation creator-program`, EditProfile "Go to My Account", and the drawer.

### 8.4 Manage Account and account deletion

**`ManageAccountActivity`** (0 natives, binding `SJ0/C2929Q`):

| Feature | Behaviour |
|---|---|
| Username | `userNameEditText` (hint `"User_"+uid[0:7]`) |
| Profile photo | Change: `OPEN_DOCUMENT image/*`, scaled to ≤512 px JPEG q90, uploaded to Firebase Storage `user/p/{uid}/photo/{ts}.jpg`, then `updateProfile`, then old photos are deleted. Remove photo |
| Save | `saveProfileButton` |
| Change email | Re-authenticate, then `verifyBeforeUpdateEmail` (continue URL `actions=changeEmail&email=…`) |
| Sign-in providers | List with unlink (requires a verified email) |
| Sign out | — |
| Overflow "Delete Account" | Re-authenticate, then `AgreeDeleteAccountActivity` |
| Unsaved-change guard | Dialog |
| Back | Blocked while uploading |

Re-authentication order: Google, then Facebook, then email link (`https://alightcreative.com?actions=<action>`). The action enum `activities/rv6` is `changeEmail / deleteAccount / signIn / unverifiedEmail`.

**`AgreeDeleteAccountActivity`** (30 natives, the whole body):

- **Views:** title; "IMPORTANT INFORMATION…" description; two checkboxes ("…Deleting your account will not cancel your subscription", projects will be deleted); "I understand and still wish to delete my account."; Delete / Cancel; progress.
- **Behaviour (Inferred):** the checkboxes enable Delete. Delete runs a Firebase task. Result dialogs: "Your account has been deleted." / "Account Deletion Failed".
- **Also reachable** through the email-link path `actions=deleteAccount` (request code 4000, `PJ9/DAz.java:89-113`).

### 8.5 Edit Profile (`ranking/p284ui/editprofile/EditProfileActivity`, Compose, 0 natives)

- **ViewModel** `editprofile/Wre`. State: `isNewUser`, `isLoading`, `isSuccessPopupShown`, and TikTok / Instagram / YouTube values with their errors.
- **Text:**
  - Title "Top Creators Ranking".
  - Subtitle: "Promote your Social Media profiles in the ranking" (new user) or "Edit your social media links displayed in the ranking."
  - Button: "Join the Ranking" or "Save Edits".
  - Success popup "Congrats", with "See the Ranking" and "Go to My Account".
- **Validation:** TikTok `^[a-zA-Z0-9_.]{0,24}$`, Instagram `^[a-zA-Z0-9_.]{0,30}$`, YouTube `^.{0,60}$`.
- **Save:** `setAccountProperty{campaign:"iar_2023", data:{accepted:true, socials:{…}}}` (`Jfs/CN3.java:273-337`). **Confirmed**

### 8.6 Font Browser (`activities/FontBrowserActivity`, 0 natives)

- **Layout:** a DrawerLayout (binding `SJ0/s4`) with filter checkboxes serif / sans_serif / display / handwriting / monospace / imported (when any exist) / favorite. They are bound to `fontFilter*`, plus `langDropdown` (`fontLanguageFilter`) and `sortDropdown` Popular / Alphabetical (`fontSorting`).
- **Search:** `buttonSearch` / `searchText`.
- **Title:** "All Fonts", "<Lang> Fonts", "<Category> Fonts" or "Fonts (Filtered)".
- **Grid:** 2 columns, adapter `activities/C7977zP` (sample text "Abcdefg", or a script sample for RTL fonts). Thumbnails come from `asset:///fontthumb/<name>.webp`, or `https://alight-fonts.firebaseapp.com/appdata/fontthumbs/20180905A/webp/<name>.webp`. Favourites; imported-font info and delete dialogs ("Delete Imported Font?").
- **Import:** `OPEN_DOCUMENT */*` (multiple) → copied to the fonts dir, validated with `Typeface.createFromFile`, logs `font_install`.
- **Result:** `RESULT_OK` with extra `selectedFont = amTypeface.toString()`.
- **Opened from** the text panel `f0P/mAi` (request code 3).

### 8.7 Color Picker (`activities/ColorPickerActivity`, 0 natives)

| Item | Detail |
|---|---|
| In | `CURRENT_COLOR`, `COLOR_LENS`, `ALLOW_ALPHA` |
| Out (always `RESULT_OK`) | `NEW_COLOR`, `OLD_COLOR`, `CHANGED_COLOR`, `COLOR_LENS`. Applied by the editor helper `HW.AbstractC1305C.s7N` ([11 §2.1](11-editor-architecture.md#21-class-shape-confirmed)) |
| Tabs | `color_wheel` / `color_rgb`, persisted in `colorTab` |
| HSV | Hue ring plus saturation, brightness and alpha sliders |
| RGBA | Sliders |
| Swatches | Old/new swatches with hex values |
| Palette | 7-column grid with add, move and trash. Persisted in `colorSelector` (comma list) |
| Analytics | `palette_*` events |

### 8.8 Save To Storage (`activities/SaveToStorageActivity`, transparent, 0 natives)

- **Purpose:** copies an exported file to shared storage, after a storage-permission flow.
- **Extras:**
  - In: `mimeType` (required), `indexMedia`, `saveCompleteMessage` (default "Saved to storage"), `internalPath`, `targetPath`, `exportFormat`, `projectIds`.
  - Out: `targetUri`.
- **API ≥ 29:** MediaStore with `relative_path` `Movies/Alight Motion` or `Pictures/Alight Motion` and `is_pending`.
- **API < 29:** copy, then MediaScanner.
- **ENOSPC:** dialog.
- **Callers:** ExportPreviewActivity, the share chooser, cloud.

### 8.9 Device Mismatch (`activities/DeviceMismatchNoticeActivity`, 0 natives)

- **Trigger:** started by `MainActivity.onCreate` on `UnsatisfiedLinkError` ([03 §7](03-startup-and-di.md#7-mainactivityoncreate-restored-readable)).
- **Content:**
  - Title "INCOMPATIBLE VERSION". It becomes "TAMPERING DETECTED" when a reversed signing-cert SHA1 prefix equals `E773DE16`.
  - Support email.
  - Details: version and code (with "(Compat)" if `emulatingGLSLMinMaxClamp`), build date, git hash `2d5c0f8`, cert SHA1 prefixes, OS, device, chipset, RAM, ABIs.
- **Google Play button:** `market://details?id=<pkg>`, falling back to https.
- **Analytics:** `device-mismatch{sigs,abis,lp}`.

### 8.10 Survey (`activities/survey/SurveyActivity`, Compose, 0 natives)

- **Extras** (all required, else `finish`): `survey` (JSON), `localization` (JSON), `hook`.
- **Launched by** a Crisper experience with `__type:"survey"`, through `startActivityForResult`.
- **Screen:** `SurveyScreen`, `QuestionAndAnswers`, `SurveyQuestionIndicator`, `Footer`. CTA "Continue" or "Submit"; open-text fields.
- **Results:** completed → `setResult(-1)`; dismissed → 0.
- **Events:** SurveyShown, SurveyTapped, SurveyQuestionCompleted, SurveyBackButtonTapped, SurveyDismissed.

### 8.11 New Feature Pager (`activities/main/newfeature/NewFeaturePagerActivity`, 0 natives)

- **Extra:** `NEW_FEATURE_INFO_LIST_KEY` = `ArrayList<NewFeatureInfo(title, desc, resourceId raw video)>`.
- **UI:** ViewPager2 of pages (title, description, looping `VideoView`) with dots and a close button.
- **Content** (`p182TX/AbstractC3156Ml`):
  - "4.0": Camera Object, Layer Parenting, View Options.
  - "5.0": Time Remapping, Template Editor, Preset, Creator Program (only if `creatorProgramEnabled`), "…and much more".
- **Launched from:** feed `newFeaturePopup`, Crisper navigate `v5_carousel`.

### 8.12 Creator program and ranking

| Screen | Detail |
|---|---|
| `QAsActivity` (`creatorprogram/qas/p283ui`) | Extra `qa-type-extra` = `CREATOR_FAQS` / `RANKING_FAQS` / `HOW_IT_WORKS`. The Q&A list comes from AlightSettings keys `creator_program_faq_list`, `creator_ranking_faq_list`, `creator_program_how_it_works_list`, plus remote localization |
| `CreatorRewardListActivity` | Shows "You currently have %1$d reward tokens", "Available rewards", "From %1$d tokens". Tapping a reward opens Redeem |
| `RedeemTokensActivity` | Extra `reward-type-extra` = `ALIGHT_MOTION_PRO_SUBSCRIPTION` / `AMAZON_GIFT_CARD` / `TOKOPEDIA_GIFT_CARD`. Form: email; region for Amazon; Indonesian phone for Tokopedia. Firebase Callable `redeemTokens{campaign:"ccip_2023", gift: AMP2W\|AMP1M\|AMP3M\|AMP6M\|AMZ10\|AMZ50\|TOK10\|TOK50, platform:"android", email, region?, phone?}`. Errors: campaign-not-found, gift-not-found, insufficient-tokens, unauthenticated |
| Ranking tab (`p120M/Ogx`, ViewModel `ka/C15383aC`) | Callable `getRanking{campaign:"iar_2023"}` returns a ranking with downloads and socials. Actions: sign in, join (`MainActivity.mo51222O(isBlacklisted)`), opt out (native `aYN`), edit profile, FAQ, social link |
| Opt-in components (`p397nN/*`) | `CreatorOptInBottomSheet`, `CreatorOptInCard`, `CreatorStatusCard`, `CreatorSuspendedCard`, `CreatorCard` |

AlightSettings flags: `creatorProgramEnabled`, `creatorProgramStandby`, `creatorRankingEnabled`, `creatorRankingStandby`, `creatorProgramRewardList`.

#### 8.12.1 Creator program Compose screens and cards

All of these are Compose. Names come from the Compose source-location strings. The two cards are hosted in `MyAccountActivity` (§8.3). **Confirmed** unless stated.

**Creator Program card** (`p397nN/*`, package `activities.creatorprogram.optin`):

| Item | Source | Content |
|---|---|---|
| `CreatorProgramCardViewModel (p397nN/C16069Ml)` | `C16069Ml.java:183-198` | On start: `creatorProgramEnabled` false → `Hidden`; `creatorProgramStandby` true → `ProgramSuspended`; otherwise it combines a signed-in flow from the injected account/IAP manager (`ck()`, **Inferred** meaning) with `getCreatorProgramDataUseCase`: signed out → `SignedOut`; signed in with data → `Status(downloadCount, tokenCount)`; signed in without data → `OptedOut` (`:66-73`). Hilt key `"nN.Ml"` (`p397nN/CN3.java`, `p397nN/Wre.java`) |
| Card state (`p397nN/fuX`) | `fuX.java:6-137` | `Status(downloadCount, tokenCount)`, `SignedOut`, `Hidden`, `OptedOut`, `ProgramSuspended` |
| `CreatorCard` | `p397nN/AbstractC16083w6.java:52` | Dispatches on the state to one of the three cards below; `Hidden` draws nothing |
| `CreatorOptInCard` + `Bullet` | `p397nN/AbstractC16082qz.java:913`, `:983` | "Creator Program" with a "BETA" badge; bullets "Share your templates", "Earn tokens with each import", "Get shopping vouchers and more!"; primary button "Start Earning Tokens" (signed in) or "Sign In to Join" (signed out); link "How does it work?" (`:633-776`) |
| `CreatorStatusCard` + `StatusItem` | `p397nN/AbstractC16074eO.java:1010`, `:321` | "Creator Program" + "BETA", "Share your creativity and earn rewards with Alight Motion!", two stat items "Your template downloads" and "Your tokens", button "Claim your reward" (opens `CreatorRewardListActivity`), link "Frequently Asked Questions" (`:142-187`) |
| `CreatorSuspendedCard` | `p397nN/AbstractC16071QJ.java:27`, text in `p397nN/C16079j.java:112-136` | "The Creator Program has been temporarily suspended. Thanks for your patience." |
| `CreatorOptInBottomSheetContent` | `p397nN/AbstractC16073aC.java:69` | Title "Creator Program", legal text "By tapping “Accept and Continue” you accept the {tos}Additional Terms for the Creator Program{/tos} and acknowledge receipt of our {pp}Privacy Policy{/pp}", button "Accept and Continue" (`:98-109`) |

**Creator Ranking card** (`p007Ax/*`, package `ranking.ui.card`):

| Item | Source | Content |
|---|---|---|
| ViewModel `p007Ax/C0060Pl` | `C0060Pl.java:28` | Injected `getAlightSettingsUseCase`, `getCurrentCreatorRankingDataUseCase`, `iapManager` |
| State (`p007Ax/InterfaceC0062QJ`) | `:11-116` | `Status(creatorRankingData)`, `Hidden`, `OptedOut(isBlacklisted)`, `SignedOut` |
| `CreatorRankingCard` | `p007Ax/AbstractC0074w6.java:69` | Dispatcher; callbacks `onJoinButtonClick`, `onRankingButtonClick`, `onFaqButtonClick`, `onMenuClick` |
| `CreatorRankingOptInCard` | `p007Ax/AbstractC0066c.java:207` | "Top Creators Ranking" + "BETA", "Boost your social media visibility and become a Top Creator!", button "Join the Ranking" or "Sign In to Join", "See the Ranking", "Frequently Asked Questions" (`:146-174`) |
| `CreatorRankingStatusCard` / `CreatorRankingStatusSection` | `p007Ax/SPz.java:236`, `:279` | "Top Creators Ranking" + "BETA", "Create and share stunning templates to climb the monthly ranking!", "%1$d template downloads", "See the Ranking", FAQ (`:166-401`) |
| `CreatorRankingCardMenu` | `p007Ax/AbstractC0070o.java:411` | Overflow popup anchored at the card's vertical position (`CreatorRankingCardMenuState(creatorRankingData, cardVerticalPositionInWindow)`, `p007Ax/C0071qz.java:48`); actions `onEditClicked` (Edit Profile, §8.5), `onFaqClicked`, `onOptOutClicked`, `onDismiss` |

**Reward list** (`SNU/*`): Hilt glue for `CreatorRewardListActivity` (injector `SNU/InterfaceC3008n`, ViewModel key `rewardlist.I28` in `SNU/Dsr.java` and `SNU/AbstractC3006aC.java`) and the `ComposableSingletons` of `CreatorRewardListScreen` (`SNU/C3007j.java`). The screen itself is in the `activities/creatorprogram/rewardlist` package (§8.12 table). **Confirmed** (glue only).

**`RedeemTokensScreen`** (`p123MO/Wre.java:964`, RedeemTokensScreen.kt:94):

- View state `RedeemTokensViewState(rewards, selectedReward, emailError, confirmEmailError, phoneNumberError, confirmPhoneNumberError, isLoading, isRedeemEnabled)` (`p123MO/C2216eO.java:151`).
- Header per reward type: "Alight Motion PRO", "Amazon Gift Card" or "Tokopedia Gift Card" (`:766-772`).
- Option selector: "Duration of the PRO subscription" with "2 weeks / 1 month / 3 months / 6 months — %1$d tokens", or "Gift Card amount" with "$10 / $50 — %1$d tokens" (Amazon) or "Rp 130.000 / Rp 730.000 — %1$d tokens" (Tokopedia) (`:789-847`).
- Fields: "Your email" / "Email" and "Confirm email" (`:605-641`); Amazon adds "Amazon website" ("Please specify the website from which you would like to receive the gift card", `:509`); Tokopedia adds "Phone" ("Make sure your phone number is connected to a Tokopedia and a GoPay account.") and "Confirm phone" (`:533-569`).
- Button "Redeem" (`:694`), enabled by `isRedeemEnabled`; a loading overlay while `isLoading`.
- Validation errors (`RedeemFormError (p123MO/EnumC2222z)`, `:10-16`): `EMAIL_IS_EMPTY` "Email is empty", `CONFIRM_EMAIL_NOT_MATCHING`, `CONFIRM_PHONE_NUMBER_NOT_MATCHING`, `INVALID_PHONE_NUMBER` "Please insert an Indonesian phone number", and `INVALID_TIKTOK_USERNAME` / `INVALID_INSTAGRAM_USERNAME` / `INVALID_YOUTUBE_USERNAME` (shared with Edit Profile).

**`EditProfileScreen`** (`p045F/AbstractC0799C.java:654`, EditProfileScreen.kt:57) and `EditProfileContent` (`:763`): view state `EditProfileViewState(isNewUser, isLoading, isSuccessPopupShown, currentTiktokUsername, tiktokUsernameError, currentInstagramUsername, instagramUsernameError, currentYoutubeUsername, youtubeUsernameError…)` (`p045F/C0802Xo.java:162`). Three "username" fields labelled TikTok, Instagram and YouTube (`:271-330`); the texts and validation are in §8.5.

### 8.13 Bending Spoons secret menu

- **Wiring:** `MainActivity.secretMenu` (`p270bH.CN3`, implementation `p270bH/C7158aC`), installed by `installSecretMenuUseCase` (`LD/C1968w6`).
- **Gesture:** hold **4 fingers for 2 s**, or 3 fingers for 1 s on developer devices (`p270bH/CN3.java:82-96`). It opens `com.bendingspoons.secretmenu.ui.SecretMenuActivity` in a new task.
- **Public items:** app and device info, Redeem Gift Code, IDs, Send a Privacy Request, analytics opt-out.
- **Developer items** (when Oracle reports `is_spooner_device`): pin the menu, clear / crash / quit the app, Force Free Trial Eligibility, timed-discount testing, Oracle overrides and experiments, force premium, legal resets, Injet testing, AdMob / AppLovin debuggers, SpiderSense. **Confirmed**

#### 8.13.1 Experiments screen (`pFG/*`, BS library `com.bendingspoons.experiments.secretmenu`)

Registered under the developer group as the folder **"Oracle: experiments" 🧪** with three entries: **"Set experiments" 🔬** (opens this screen), **"Exclude from experiments segmentation"** and **"Reset experiments segmentation"** (both one-shot actions on the Oracle service) (`p213Wc/AbstractC3453j.java:199`). The screen gets `experimentsUseCase` and `favouriteExperimentRepository`. **Confirmed.**

| Part | Source | Detail |
|---|---|---|
| `ExperimentsScreen` | `pFG/afx.java:228` (ExperimentsScreen.kt:36) | Gets its ViewModel from the local `ViewModelStoreOwner` (`:234`). States (`pFG/AbstractC16325Z`): Loading ("Loading experiments...", `afx.java:606`), `Content(experiments, showAllSegments, showActiveExperiments, searchText)` (`AbstractC16325Z.java:73`), `Error(message)` (`:108`) |
| `ExperimentsErrorScreen` | `pFG/afx.java:451` | Shows the error message |
| `ExperimentsScreenContent` | `pFG/AbstractC16320Pl.java:467` | Search field "Search Experiments" and button "Save and Exit" (`pFG/C16332j.java:57`, `:122`); toggles "Show All Experiments" and "Show active experiments only" (`AbstractC16320Pl.java:199`, `:240`); the experiment list |
| `Experiment` row | `pFG/Wre.java:160` | `ExperimentUIState(name, segment, subtitle, allSegments, state, isCompatible, isFavourite)` (`pFG/CN3.java:101`). State labels "Draft 📜", "Running ⚙️", "Observing 👀", "Completed ☑️"; "Compatible: ✅/❌" (`pFG/Wre.java:78-101`). Favourites are persisted by the favourite repository |
| `SetSegmentDialog` | `pFG/lej.java:563` | Dialog state `Show(experiment)` / hidden (`pFG/AbstractC16345w6.java:53`). Text "Select the new segment below" (`lej.java:346`), buttons "Set segment", "Cancel", "De-segment from experiment" (`pFG/C16337n.java:55-120`) |
| Effects (`pFG/DAz`) | `DAz.java:36-42` | `ForceSegmentsFailed(error)` and a success effect that shows the toast "Experiment segments successfully updated." (`afx.java:130`; success mapping **Inferred**) |

#### 8.13.2 Timed discounts testing and free-trial switch (`iyp/*`, `p112LD/C1968w6`)

The app adds two developer entries itself (`p112LD/C1968w6.java:99`): **"Force Free Trial Eligibility" 🆓** and **"Timed discounts testing" ⏲️**. **Confirmed.**

- **Force Free Trial Eligibility** (`FTEligibilitySwitch`, `iyp/AbstractC15012w6.java:50`): a switch that writes `Persist.forceFreeTrialEligibility`, refreshes the IAP state and shows the toast "Forced / Disabled free trial eligibility" (`C1968w6.java:43-47`).
- **`TimedDiscountsTestingScreen`** (`iyp/AbstractC15007C.java:266`): two `TimedDiscountsTestingItem` rows (`:139`), each a value with − and + buttons for several step sizes; decrements clamp at 0 (`AbstractC15007C.gh`, `.qie`):

  | Row | Backing value | Steps | Display |
  |---|---|---|---|
  | "Session number" | `Persist.sessionNumber` (read `:272`, written `:106`) | 1, 10, 100 | the number |
  | "Time offset" | `Persist.timeOffsetSeconds` (read `:280`, written `:56`) | 60 s, 3600 s, 86400 s | "D days, H hours, M min." (`:329`) |

  Footer: "Don't forget to restart the app after modifying these values" (`:345`). These two values feed the timed-discount phase rules described in [22 §5.4](22-account-iap-monetization.md).

### 8.14 Media player failure

`MediaPlayerCreateFailed` is **not a screen**. It is an exception thrown when `MediaPlayer.create` returns null in the audio mini browser. It leads to the dialog "The format of this audio file is not supported by your device".

### 8.15 Privacy banner, privacy settings and legal screens

Three fragments, all Compose inside a `ComposeView`, are shown on top of `MainActivity` by the intro flow. The ordering, the fragment tags and the fragment-result listeners are in [03 §6](03-startup-and-di.md) (`p103KC/s6u.java:42-200`). The consent back end (BS Legal, Pico, AdOrable vendors) is in [23 §5.4](23-backend-network-analytics.md#54-legal-privacy-policy-and-terms-of-service) and §6.5. Each fragment paints the navigation bar with Bl1 black (`0x7f060011`). **Confirmed** unless stated.

**1. PP/TOS screen** (`PPTOSFragment (p057Fl/Wre)`, tag `PPTOS_fragment`):

| Item | Detail | Evidence |
|---|---|---|
| ViewModel `PPTOSViewModel (p057Fl/C1004z)` | Injected `getPPTOSTypeUseCase`, `recordAgreedPPTOSVersionUseCase`, `getMonorepoLibUseCase`. On creation it loads the PP/TOS type and emits `ShowPPTOS(type)` | `C1004z.java:130-138`; state `p057Fl/AbstractC1002s4.java:41` |
| Type (`p057Fl/AbstractC0997eO`) | `NewInstall`, or `Update(updateMessage)` (the legal-update text from BS Legal) | `AbstractC0997eO.java:30`, `:67` |
| Korean flow | Argument `keyIsKoreanFlow` | `Wre.java:209`, `:439-442` |
| Text: Korean flow | "By clicking Get Started, you accept our Terms of Service and agree to essential processing." + button "Get Started" | `Wre.java:309-312` |
| Text: new install | "By continuing, you accept our Terms of Service and acknowledge receipt of our Privacy Policy." + "Get Started" | `Wre.java:318-321` |
| Text: update | The remote `updateMessage` with `{tos}`/`{pp}` rewritten to link tags and `%s` filled with 2022-08-01 in the long locale date format. If the message is null, the bundled text "We're updating our Terms of Service and Privacy Policy. The new Terms of Service are effective as of %s…" is used. Button "Accept" | `Wre.java:327-345` |
| Links | `{tos_link}` → `https://alightcreative.com/tos/`, `{privacy_link}` → `https://alightcreative.com/privacy/`, opened in the browser through the ViewModel | `Wre.java:74`, `:428`; `C1004z.java:153` |
| Layout | `PPTOSContent` (`p057Fl/AbstractC0988Pl.java:628`): a full-bleed background built from two cropped images (`CroppedScaleImage`, `:584`, drawables `0x7f0805b2`/`0x7f0805b3`), the app logo (`0x7f08033a`), `PPTOSText` (`:681`, clickable link spans) and `AcceptButton` (`:328`). `PPTOSFragmentContent` shows nothing until the state is `ShowPPTOS` | `p057Fl/Wre.java:289-295` |
| Accept | `onAcceptClicked` → ViewModel `r()`: asks the monorepo legal module to accept the pending update (`InterfaceC1639n.t()`, **Inferred** meaning), then records agreed version **4** and emits `SetFragmentResult` | `C1004z.java:105-118`, `:142-145`, `:160`; effect `p057Fl/CN3.java:28` |
| Result | `setFragmentResult("requestPPTOS", {resultPPTOSKey: true})` | `Wre.java:419` |

**2. Privacy banner** (`AlightPrivacyBannerFragment (jEU/C15180n)`, tag `AlightPrivacyBanner_fragment`). It subclasses the BS Legal `PrivacyBannerFragment (FXi/fuX)`; the app supplies only the style, analytics and the result. The banner copy and the accept/refuse/customize logic come from the library.

| Item | Detail | Evidence |
|---|---|---|
| Style (`PrivacyBannerStyle (FXi/l3D)`, fields from `toString` at `FXi/l3D.java:376`) | Header image `0x7f0805c4`; title SG_B28; body SG_R16; links SG_M16 underlined; accept-all button PRIMARY style with its text style, centred; customize button TERTIARY with SG_M12 underlined, centred; no refuse button style (null); background White; close-icon tint = the text colour at 50 %; content padding 20 / 10 / 20 / 0 dp | `jEU/C15180n.java:145-170` |
| Analytics | `trackEvent(actionKind, info)` forwards to Pico through `jgV/Wre.m76646n` | `C15180n.java:129-134`, `:182-188` |
| "Customize" | Sets `shouldOpenSettings = true` and closes | `:175-178` |
| Result | `setFragmentResult("requestPrivacyBanner", {resultPrivacyBannerKeyOpenSettings: shouldOpenSettings})`. `MainActivity` opens the settings screen when the flag is true | `:202`; doc 03 §6 |

**3. Privacy settings** (`AlightPrivacySettingsFragment (jEU/Dsr)`, tag `AlightPrivacySettings_fragment`). It subclasses the BS Legal settings fragment `SFf/AbstractC2884o`.

| Item | Detail | Evidence |
|---|---|---|
| Arguments | `keyIsFromIntroFlow` (the factory in the companion) | `jEU/Dsr.java:126-140` (`m76339n`, `:135`), `:849` |
| Korean flow | `isKoreanFlow = isFromIntroFlow && AlightSettings.isKoreanOnboardingFlowEnabled` | `:851` |
| Callbacks | `onAcceptAllClicked`, `onDeclineAllClicked`, `onCategoryToggled(TrackingCategory, Boolean)`, `onTrackerToggled(TrackerListItem, Boolean)`, `onPrivacyPolicyLinkClicked`, `onThirdPartyPPLinkClicked(url)`, `close(didSaveChanges)` | `:152-300` |
| Korean content | `KoreanFlowContent` (`:644`) with `KoreanPreamble` (`:686`): "To provide services, we collect and use your personal information as follows:", then the category list, then "For more information, please see our Privacy Policy." | strings `0x7f1408fb`, `0x7f1408fa` |
| Style | `getStyle` builds the library style from `AlightTypography` and the shared palette | `:769` |
| Result | `setFragmentResult("requestPrivacySettings", {resultPrivacySettingsKeyDidSaveChanges, resultPrivacySettingsKeyIsFromIntroFlow})`, then pops the back stack | `:840-841` |
| Entry points | Intro flow (from the banner's "Customize"), the drawer "Privacy Settings" row (§8.1.4) and the effect `ShowPrivacySettings` / `ClosedSideMenuPrivacySettings` (doc 03 §6) | |

Hilt: `jEU/InterfaceC15183w6` injects the banner, `jEU/InterfaceC15171C` injects the settings fragment, and `jEU/AbstractC15181o` sets its `getAlightSettingsUseCase`. **Confirmed.**

---

## 9. Deep-link and import routing

**Manifest filters** (`apktool/AndroidManifest.xml`; see also [02](02-manifest-and-components.md)):

- `MainActivity`:
  - LAUNCHER;
  - https `alight.to`, `alightcreative.page.link`, `alight.page.link`;
  - `alightcreative.com/am/share/u/…`;
  - `alight-creative(-staging).firebaseapp.com/__/auth/links` (email-link auth).
- `ImportActivity`:
  - `alightmotion://`;
  - SEND of zip / xml;
  - SEND / VIEW of `*.amproj`.

```mermaid
flowchart LR
    I[Intent] -->|LAUNCHER / main_tab_ordinal| MA[MainActivity.Qg8/iu/l]
    I -->|alight.to, *.page.link, /am/share/u/| MA -->|"resolveDynamicLink (wQ/AbstractC17611w6)"| PKG["Fg.afx.m3328eF: /am/share/u/{uid}/p/{packageId}"]
    PKG -->|"sign-in unless premium or signInDisabledPPImport"| DL["download to cache/shared_link/import_<ts>.tmp → unpack (p113LM/qYU)"]
    DL --> DONE["onImportComplete → tdZ(packageId, result) → open in editor / template editor"]
    I -->|"/__/auth/links"| AUTH["PJ9.DAz email link: signIn / deleteAccount / changeEmail"]
    I -->|.amproj, xml, zip, alightmotion://| IMP["ImportActivity → vm.import(uri, type) (r53/C16659C)"]
    IMP -->|"xml → importXML; zip → importXMLsInZip; else 'Unsupported file type'"| TOAST[Toast + finish]
```

**Link resolver** (`p466wQ/AbstractC17611w6.java:549-678`, **Confirmed**):

1. Read `?source=`.
2. Rewrite `alight.link` to `alight.page.link`.
3. Log `AppOpenedFromLink`.
4. A path that is already `/am/share/u/` is used directly. Anything else goes through Firebase Callable `resolveDynamicLink`; the result must start with `/am/share/u/`, otherwise the user sees "Invalid project package link".

**Import errors:** "No Network Connection", "Link Verification Failed", "Import Failed", resolution too high, Missing Media.

**`ImportActivity`** never opens the editor. It shows a toast and finishes (**Confirmed** at `importer/xml/p287ui/ImportActivity.java:173-190`).

**Other import entry points:** feed `SaveElement`, tutorial samples, ElementDownloadActivity, Templates (`MainActivity.KN(uri)`) and the main bottom sheet `Import(uri)`.

---

## Rebuild notes

1. **The project list is a cache over the file system.** The source of truth is `filesDir/projects/<uuid>.xml` (+ bak / tmp). Keep a metadata cache (`pcache.json`) keyed by id + mtime, so the list does not parse every XML on launch. Recover from orphan bak and tmp files. Thumbnail names should embed `lastModified` so stale files are garbage-collected automatically.
2. **Sort and filter options:** NAME (case-insensitive) / MODIFIED_ASC / MODIFIED_DESC. Sub-tabs are derived from `SceneType` and `templateLink` (Projects, Elements, Your Templates, Cloud). Presets are hidden.
3. **New-project defaults:**

   | Option | Default |
   |---|---|
   | Resolution | `min(1080, deviceMaxRes)` short side, or 540 if unknown |
   | Frame rate | 30 fps |
   | Background | light grey (0.85) |
   | Aspect lock | on, custom W:H 16:9 |

   Offer resolutions 2160…180, filtered by device capability. Offer frame rates from `STANDARD_FRAME_RATES`. Hand the editor `(id, title, type, w, h, fphs, bgColor)` and let it create and clamp the scene; the file appears on the first autosave.
4. **Home is a thin aggregator:** five recent scene projects, a template carousel, and three get-started cards. Use a unidirectional state + effects ViewModel, as the original does (`state: StateFlow`, `effects: Channel`).
5. **Navigation:** use a single-activity host with bottom tabs and a centre Create button. When projects are selected, the bar switches to Export / Duplicate / Delete. Deep links resolve to `/am/share/u/{uid}/p/{id}` before import.
6. **Preferences:** keep the `com.alightcreative.motion.<prop>` key scheme if the rebuild must read existing installs. Many dev keys are dead; drop them. The mod hides the watermark preference.
7. **Design system:** a small set of Compose primitives (button, card, tag, bottom sheet, popup, selector, tab row, progress) covers all home screens. Token values are in [10 §8](10-other-assets.md#8-design-system-tokens).
8. **Mod differences to drop:** About branding, drawer social labels, and the removed watermark toggle.
9. **Premade content:** one reusable catalogue screen (§6.6) parameterised by type filters (TEMPLATE / PRESET) serves four hosts; keep the "at least one filter on" toggle rule and the `category_transitions` special case.
10. **Legal and privacy:** keep the three-step order PP/TOS → banner → optional settings, the fragment-result contract (§8.15, doc 03 §6), the agreed-version number (4) and the Korean onboarding variant behind `isKoreanOnboardingFlowEnabled`. The banner and settings UI can come from any consent library that exposes per-category and per-tracker toggles.

## Open questions

- Which `AppThemeSubtle` / `grayTheme` code path applies the desaturated theme (no readable caller; doc 10 §8.1).
- The exact `InterfaceC1639n.t()` legal call made when accepting PP/TOS (`p057Fl/C1004z.java:113`) is inside the BS Legal library and was not traced.
- Which fragment each tab uses (the factories are PairIP), and whether `MainTabHomeFeedFragment` is still reachable.
- `newProjectAspect` default string (mod-encrypted), the exact aspect-to-size math, and the premium limits applied by `Nxk(w,h)`.
- Default project and element name format (`m6316HV` / `m6317Jk`).
- The onboarding trigger condition, and the meaning of the onboarding flag `m78506M7()`.
- The rating-dialog trigger thresholds (counts of exports, shares and creations).
- Consumers of `grayTheme`, `watermark`, `useTestAds`, `testEEA` and `iapPrompt*` (no Java readers).
- What account deletion calls exactly (`AgreeDeleteAccountActivity`, fully native).
