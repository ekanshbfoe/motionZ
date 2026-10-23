# 11. Editor architecture

## Scope & sources

This document covers the editor shell: `EditActivity`, the editor-state holder (`SceneHolder` / `SceneHolderImpl` / `SceneHolderState` / `SceneSelection`), edit modes and edit categories, nested-scene editing, the undo/redo manager, copy/duplicate/paste-style, the editor layout, and the open → edit → save → close lifecycle. It does **not** repeat:

- the data model (`Scene`, `SceneElement`, value types): see [05-scene-model.md](05-scene-model.md);
- time units, keyframes, nested-scene retiming: see [06-keyframes-easing-animators.md](06-keyframes-easing-animators.md);
- the project XML format: see [07-project-xml-format.md](07-project-xml-format.md);
- timeline, playback and `ScenePlayer` internals (doc 12), property panels and tools (doc 13).

Paths are relative to `analysis/ultra-motion-6.6.6/`. Main sources:

| Source | Role |
|---|---|
| `jadx/sources/com/alightcreative/app/motion/activities/EditActivity.java` (4,882 lines, **619 `native` PairIP stubs**, lines 3305–4881) | Editor activity |
| `jadx/sources/com/alightcreative/app/motion/activities/prm.java` | Hilt base class of `EditActivity` (`Hilt_EditActivity`) |
| `jadx/sources/com/alightcreative/app/motion/scene/SceneHolder*.java`, `SceneSelection.java`, `EditCategory.java`, `AssociatedEditKt.java` | Editor state |
| `jadx/sources/p113LM/Wre.java` | ProjectHolder (load and autosave) |
| `jadx/sources/p113LM/Dsr.java` | Missing-media relinker run after load |
| `jadx/sources/LdY/AbstractC2065Ml.java`, `LdY/C2066j.java` | UndoManager |
| `jadx/sources/p076HW/*.java` | Editor-host interfaces and fragment helper extensions |
| `jadx/sources/p089IG/*.java` | `EditViewModel` (source `com/alightcreative/maineditor/EditViewModel.kt`) |
| `jadx/sources/com/alightcreative/app/motion/activities/C7627VS.java` | EditAddDelegate (adds layers) |
| `jadx/sources/com/alightcreative/app/motion/activities/nSC.java` | EditActionDelegate (handles `action_*` ids) |
| `jadx/sources/p098Je/C1581Ml.java`, `com/alightcreative/widget/EnumC8407U4.java`, `com/alightcreative/widget/xuv.java` | Paste-style |
| `apktool/res/layout/*`, `apktool/res/menu/*`, `jadx/sources/SJ0/CN3.java` | Editor layout and ViewBinding |

Mod obfuscation affects two things in this area:

- **Strings.** `p113LM/Wre.java` hides its strings in a `short[]` array. They are decoded by `p438s.C18709…C18715` methods with the signature `(short[] arr, int offset, int length, int key)` (for example `C18711.m88059`, `C18715.m88073`). These decoders are `native`, but the scheme is a plain XOR: each output character is `arr[offset+i] ^ key`. The `length` argument is itself obfuscated as `C187xx.fNNN ^ const`; the static keys are C18709 = −611, C18710 = 317, C18711 = −884, C18712 = 664, C18713 = −465, C18714 = 843, C18715 = −940. The strings recovered this way are marked **Confirmed (decoded)** below. Strings passed to `C18716.m88076(String)` use a different, unrecovered scheme.
- **Resource ids.** Many resource ids are written as `R.x.name ^ C187xx.fNNN`, so the name that appears in the source is not the real resource. Ids quoted in this document were checked against `apktool/res/values/public.xml`.

---

## 1. Architecture at a glance

```mermaid
flowchart TB
    subgraph Activity["EditActivity (PairIP stubs)"]
      EA[EditActivity]
      VM["EditViewModel<br/>p089IG/C1408Ml"]
      ADD["EditAddDelegate<br/>activities/C7627VS"]
      ACT["EditActionDelegate<br/>activities/nSC"]
      UM["UndoManager<br/>LdY/C2066j"]
      GEST["gesture detectors<br/>p061GK/C1141j x2"]
    end
    PH["ProjectHolder<br/>p113LM/Wre"] -->|owns| SH["SceneHolderImpl"]
    EA -->|constructs| PH
    EA --> ADD & ACT
    SH -->|subscribe(SceneHolderState)| EA
    SH -->|subscribe| PL["ScenePlayer<br/>p177Si/fuX"]
    SH -->|subscribe| TL["Timeline adapter<br/>p482yc/C17986mz"]
    FR["f0P property-panel fragments"] -->|"via p076HW/AbstractC1305C helpers"| EA
    FR -->|update(element)| SH
    UM -->|"applyNewState(Scene) -> setRootScene"| SH
    SH -->|"rootScene changes -> registerDocState"| UM
    PH -->|"debounced 400 ms<br/>atomic xmltmp → xml"| DISK[(files/projects/&lt;uuid&gt;.xml)]
```

The key design points (all **Confirmed** unless stated):

1. **Immutable document, mutable holder.** `Scene` and `SceneElement` are immutable data classes. Every edit builds a new `Scene` and calls `SceneHolder.setScene` (or `update` / `add` / `remove…`, which call `setScene`). `SceneHolderImpl` then pushes one `SceneHolderState` snapshot to every subscriber (`SceneHolderImpl.java:104-110`).
2. **Root scene versus editing scene.** The holder keeps the whole project (`rootScene`) and the scene that is being edited (`scene`), which is a nested scene while the user is inside a group or element. Edits to the nested scene are written back into the root (`SceneHolderImpl.java:396-420`).
3. **Fragments never own state.** Each property panel finds its host through the `p076HW.I28` interface (`getSelection`, `getCurrentTime`, `mo4639J2()` = sceneHolder, `mo4641ck()` = current undo batch) and writes with `sceneHolder.update(...)` (`p076HW/AbstractC1305C.java:54-63, 118-128`).
4. **Undo is whole-document snapshots.** Undo stores complete `Scene` objects. To survive process death it serializes them as deflated project XML (`LdY/C2066j.java`).
5. **Saving is debounced and atomic.** It writes `.xmltmp`, verifies it, rotates the old file to `.xmlbak`, then renames (`p113LM/Wre.java:215-238`).

---

## 2. `EditActivity`

### 2.1 Class shape (**Confirmed**)

`public final class EditActivity extends prm implements p482yc.InterfaceC17941Um, p076HW.I28, UO6.C3238qf.n, p076HW.InterfaceC1309n, p482yc.Qik, p202Vi.Dsr, Vil.Wre, PJ9.I28` (`EditActivity.java:209`).

| Interface | Role | Methods |
|---|---|---|
| `p076HW.I28` **EditorHost** | Lets fragments and views reach editor state | `mo4639J2(): SceneHolder`, `mo4640Uo(): String` (project id), `mo4641ck(): UndoBatch`, `getCurrentTime(): Int`, `getSelection(): SceneSelection`, `mo4642iF(time)` (seek), `mUb(String)` (show a hint/toast), `nHg(): Float` (preview scale), `mo4643nY()` (Inferred: refresh/close panel), `qie()` (Inferred: request save or refresh watermark; called after the watermark position changes, `EditActivity.java:2560`), `xMQ(): InfoBar` |
| `p076HW.InterfaceC1309n` | Fragment lookup | `mo4651HI(Class): Fragment` |
| `p482yc.InterfaceC17941Um` **ActionTarget** | Executes an editor action id | `rV9(int actionId)` (`R.id.action_*`) |
| `p482yc.Qik` **ElementAddedListener** | Called after a layer is added | `mo50319X(SceneElement, select=true)` (`p482yc/Qik.java`) |
| `UO6.C3238qf.n` | Export-settings callback | `mo11925E2(id, exportInfo, isTemplateToggledOn, onSuccess, onFailure)` |
| `p202Vi.Dsr` | Project-list provider | `mo12278az()`, `mo12279g(): List` |
| `Vil.Wre` | Custom toast maker provider | `mo12342gh(): Vil.I28` |
| `PJ9.I28` | Sign-in launcher provider | `ViF(): C2569Ml` |

The extension helpers in `p076HW/AbstractC1305C.java` give every fragment the same API (**Confirmed**):

| Helper | Meaning |
|---|---|
| `m4621e(Fragment)` / `m4623fD(Activity)` / `m4599E2(View)` | sceneHolder of the host |
| `nHg(Fragment)` / `m4612T(Activity)` / `m4608N(View)` | the directly selected element (`selection.directSelection` resolved with `SceneKt.elementById`) |
| `m4597D(Fragment, (Scene, El) -> El)` / `m4603J(Activity, …)` | "update selected element" (`sceneHolder.update(updater(scene, el))`) |
| `xMQ(Fragment)` / `m4604J2(Activity)` / `m4614Uo(Context)` | the current undo batch, or the no-op batch |
| `m4631o`, `m4602Ik`, `m4637ty`, `m4619az`, `qie`, `m4625gh` | current time rounded to frame start or end. Near the end of the scene (within half a frame) the helpers step one frame forward, so new layers added at the end are not zero-length (`:304-313, 480-496, 558-567`) |
| `m4601HI` / `m4620ck` | current frame number (`TimeKt.frameNumberFromTime`, default 30 fphs when no scene) |
| `aYN(Fragment)` | fractional time inside the selected element |
| `s7N(Activity, resultCode, intent, keyframed)` | applies a colour returned by `ColorPickerActivity`: extras `NEW_COLOR`, `OLD_COLOR`, `COLOR_LENS`. With `keyframed=true` it writes a keyframe at the current time through the lens, otherwise it sets the static value (`:518-546`) |
| `m4598E(View)` / `m4627jB(I28)` | registry of back-press-aware views (weak refs). `onBackPressed` asks each visible attached view first (`:67-78, 402-420`) |
| `mUb(Fragment, actionId)` | forwards an action id to `ActionTarget.rV9` (`:422-431`) |

### 2.2 Fields (state that survives across stubs, **Confirmed** names)

| Group | Fields (`EditActivity.java:212-560`) |
|---|---|
| Core state | `projectHolder: p113LM.Wre`, `sceneHolder: SceneHolder` (= `projectHolder.m7069KN()`), `undoManager: AbstractC2065Ml`, `undoBatch`, `projectNameUndoBatch`, `scenePlayer: p177Si.InterfaceC3029Xo`, `viewModel: EditViewModel (p089IG/C1408Ml)`, `cloudBackupViewModel: p379l.CN3`, `binding: SJ0.CN3`, `onSceneUpdate: (SceneHolderState) -> Unit`, `initialSceneHash`, `prevEditMode` |
| Delegates | `editAddDelegate: C7627VS`, `editActionDelegate: Lazy<nSC>`, `adapter: p482yc.C17986mz` (timeline/layer adapter), `customToastMaker: Vil.I28`, `infoBar: p076HW.InterfaceC1310o` (defaults to the no-op `C1306Ml`) |
| Preview surfaces | `previewSurface`, `previewSurfaceWidth/Height`, `fullScreenPreviewSurface`, `fullScreenPreviewMode`, `zoomViewShownOnPreview`, two `SurfaceHolder.Callback`s (`QJ` normal and `z` full-screen, `:1498-1557, 3081-3140`) |
| Gestures | `previewTouchGestureDetector`, `multiSelectScaleGestureDetector` (both `p061GK.C1141j` scale detectors), `previewPanZoomHandler`, `gestureHandler`, `inGesture`, `inDragGesture`, `inScaleGesture`, `twoFingerGesture`, `multiSelectDragInProgress`, `multiSelectScaleInProgress`, `initialTouchX/Y`, `originalTouchX/Y`, `prevTouchX/Y`, `prevFocusX/Y`, `touchSlop`, `longPressTime` (= `ViewConfiguration.getLongPressTimeout()`), `pendingLongPress`, `pendingLongPressId`, `didLongPressSelect`, `lastTapTime`, `delayedClosePending`, `delayedCloseAfterDoubleTapRunnable` |
| Playback / perf | `playing`, `playPending`, `lagFrames` (starts at −30), `lagNoticePending`, `lagNoticeRunnable`, `lagFeedbackConfig` (Remote Config long, key mod-encrypted), `lastFPSCheckTime`, `lastFPSCheckCount`, `lastEstimatedFPS`, `pauseEditTimer`, `projectEditStartTime` |
| Audio meter | `levelMeterUpdater` (`RunnableC7496qz`), `audioPeak`, `audioPeakTime`, `audioPreviewPlayer: MediaPlayer`, `audioPreviewQueuedUri` |
| Add menu | `addTabs`, `selectedAddPopupTab: EnumC7492j`, `isAddPopupCloseAnimating`, `shapeList`, `addShapeListener`, `templatesList`, `projectsList`, `presetsList`, `allLocalProjects`, `compListLoader` (project-list refresher), `mediaListLoader`, `mediaBucketId/Name` (from prefs) |
| Thumbnails | `elementThumbnailMaker`, `trackThumbnailMaker`, `shareThumbnailMaker` (`SceneThumbnailMaker`), `elementThumbnailCache` (`BitmapLruCache`) |
| Export | `exportSnapshot`, `templateToggleExportSnapshot` (`rWZ.C16716n`), `exportSerial` |
| Launchers | `templateEditorLauncher`, `presetPreviewLauncher` (`StartActivityForResult`) |
| Misc | `handler` (main looper), `attachedFragments`, `onBackStackChangedListener`, `selectionHintRunnable`, `spoidOnClickListener`, `curGuideAnim`, `lastMediaCoordToastTime`, `lastMediaCoordPopupTime`, `purchaseState`, `purchaseStateObserver` |
| Injected (Hilt) | `eventLogger`, `iapManager`, `injet`, `pico`, `theirs`, `crisperManager`, `featureUnlockManager`, `exportProFeatureManager`, `newFeatureManager`, `getAlightSettingsUseCase`, `getWatermarkOptionsUseCase`, `getTrialListItemsUseCase`, `rewardedAdUnlockUseCase`, `premadeContentViewModelFactory`, `signInLauncher` |

### 2.3 Constructor (readable, `EditActivity.java:3143-3300`)

1. `projectHolder = new p113LM.Wre(this)`. This creates a fresh `SceneHolderImpl(EMPTY_SCENE)` and a random UUID. Then `sceneHolder = projectHolder.m7069KN()`.
2. `editAddDelegate = new C7627VS(this)`. `editActionDelegate` is lazy.
3. `handler`, `lagFrames = -30`, `lagFeedbackConfig` from Firebase Remote Config.
4. Lazy `multiTrimButtons`, `multiRightExtendButtons`, `multiLeftExtendButtons` (multi-select toolbar views).
5. Registers `templateEditorLauncher` and `presetPreviewLauncher`.
6. Builds `shapeList`. It holds all non-deprecated live shapes (`LiveShapeKt.getLiveShapes()`, each wrapped as `C7465E3(outline, liveShape, id)`) plus the static SVG shapes of `p482yc.lej.m85333n()` (`cubicBSplineFromSVGAuto`).
7. `compListLoader = projectListRefresher(this) { … }` feeds the add-sheet project list. It uses the same refresher as the home screen; see [04](04-onboarding-home-projects.md#5-projects-tab-and-the-project-list).
8. `undoBatch` = the no-op batch. `pauseEditTimer = true`. `onSceneUpdate` = lambda `m50155Yq(SceneHolderState)`.

### 2.4 Readable inner classes (**Confirmed**)

| Inner class | Lines | Role |
|---|---|---|
| `CN3` | 574-688 | Switch maps that reveal the enums the stubs branch on: `EnumC16094j.CodecInitFail`, add-popup tab `EnumC7492j`, layer display mode `p482yc.EnumC17994op {NORMAL, SOLO, REDUCED_OPACITY}`, guide duration `Wre {SHORT, MEDIUM, LONG}`, the element types `Shape/Scene/Text/Drawing/Audio/Camera`, media kinds `EnumC17274Ew {IMAGE, VIDEO, AUDIO, BUCKET}`, `SceneType {SCENE, ELEMENT}` |
| `I28` (FragmentPagerAdapter) + `C7474Ml` | 785-855, 1276-1330 | Paged grid of add-shape buttons. Each page is a 3-column `NoScrollGridLayoutManager` showing `obf().subList(fromIndex, toIndex)`. Arguments: `fromIndex`, `toIndex`, `decorationMargin`, `showObjectList`. RTL reverses page order |
| `C7470Ln` (`InfoBar` impl) | 878-1125 | Drives the info bar overlay (`binding.f12901S`): six label/value pairs, a status text, two icons, and an ICON/TEXT mode (`p076HW.EnumC1312w6`). `dismiss()` hides it and shows the normal top toolbar again (`binding.f12914iF`) |
| `Dsr`, `C7472M`, `C7477Q`, `C7475P`, `C7485Zs` | various | Animation listeners: closing the add popup, hiding the guide overlay, and restarting the animated-vector play icon |
| `C7473Md` | 1200-1270 | Injet hook before export: `DID_TAP_MAIN_EDITOR_EXPORT` or `DID_TAP_MAIN_EDITOR_EXPORT_PROJECT_PACKAGE` (when the format is `xAo.DAz.ProjectPackage`). It then continues with `completion(activity, allowed)` |
| `C7476Pl` | 1369-1476 | Scale gesture for **multi-select**. Begin: opens an undo batch (`undoManager.m7288J2()`), sets edit mode `editmode_hidden_selection`, records the focus point. Scale: maps focus from view to scene coordinates (`p482yc.AbstractC17934RP.m85153nr(sceneHolder, x, y, previewView)`). Each selected element is scaled about the focus; a camera scales its `fov` instead. End: closes the batch |
| `C7499u` | 2964-3058 | The same for a **single** selected element: scale plus translate. For non-camera layers it scales the location about the focus point |
| `SurfaceHolderCallbackC7478QJ` / `SurfaceHolderCallbackC7502z` | 1498, 3081 | Store the preview or full-screen `Surface` and call `cKA()` (Inferred: rebinds the player output surface) |
| `ViewOnLayoutChangeListenerC7489eO` | 2345-2398 | On the first preview layout: `cKA()`, then show the `SurfaceView` after 150 ms |
| `UGc` (TextWatcher) | 2110-2138 | Project title field. On the first keystroke it opens `projectNameUndoBatch`, then `setScene(scene.copy(title=text))` |
| `lej` (TextWatcher) | 2647-2672 | Enables a dialog's positive button only when the text is not blank (rename or save-preset dialogs) |
| `RunnableC7496qz` | 2792-2858 | Audio level meter. Reads `scenePlayer.mo11044Uo(frame)` (level), keeps a peak that decays as `(1 - clamp((t-200ms)/800ms))^0.3`, colours the peak by thresholds 0.5/0.75/0.9/0.99, and reposts on animation |
| `iwV` (`p480yU.LEl`) | 2517-2577 | Watermark options: `REMOVE` (logs, then `m50153Xt` = remove flow, Inferred: paywall/rewarded), `BOTTOM` / `TOP` set `C7987j.wmPosition` and call `qie()` |
| `SPz` (Compose) | 1561-2107 | The editor's **Add / Premade bottom sheet** host (see §2.6) |
| `C7468Ew`, `C7487c`, `l3D`, `nKK`, `C7497r`, `C7498s4`, `fuX` | various | Coroutines. `C7487c` and `l3D` call `p113LM.Dsr.m7049O(sceneHolder, ctx)`, the missing-media relinker (§7.2). `fuX.invokeSuspend` failed to decompile (620 instructions) |
| Function references | 690, 2250, 2325, 2480 | `onClickEditNavItem(Int)`, `logMultiLayerSelected(Set)`, `onSelectionChanged(Set)`, `onItemTapped(Long)` |
| `EnumC7492j` | 2580 | Add-popup tabs: `SHAPE, IMAGE_VIDEO, AUDIO, OBJECT, TEMPLATE` |
| `C7493n` | 2675 | (tabView, contentView) pair for the add-popup tabs |

### 2.5 Stub map: 619 PairIP natives grouped by responsibility

The list below groups every non-synthetic native method by name, parameters and callers. Synthetic `static … (EditActivity, …)` accessors and lambda bodies (about 265 of them) are bridges for the methods listed here. All behaviour is **Inferred** unless marked.

| Responsibility | Natives (line) | Reconstructed behaviour |
|---|---|---|
| Lifecycle | `onCreate` 4823, `onStart` 4844, `onResume` 4838, `onPause` 4832, `onStop` 4847, `onDestroy` 4826, `onSaveInstanceState` 4841, `onNewIntent` 4829, `onActivityResult` 4817, `onRequestPermissionsResult` 4835, `onBackPressed` 4820, `dispatchTouchEvent` 4765 | See §7 |
| Save | `fxm(saveEvenIfEmpty)` 4118, `qie()` 4855 | `fxm` → `projectHolder.m7071az(force)` (saveProjectImmediate). `qie` → `projectHolder.qie(...)` (debounced save) plus UI refresh |
| Player | `Vzj(InterfaceC3029Xo)` 4737 (setter), `j3I()` (getter), `cKA()` 4758 (rebind surfaces), `m50159Zy(frame, force)` 3957 (seek to frame), `mo4642iF(time)` 4789 (seek), `getCurrentTime()`, `m50323gy(Boolean)` 4780 (Inferred: play/pause), `E5K(force)` 3378 | Creates `p177Si.fuX("…", ctx, eventLogger, sceneHolder, …)`, which subscribes to the holder itself (`p177Si/fuX.java:1531-1560`). See doc 12 |
| Selection | `RkF(selectedItems)` 3770 (timeline multi-select), `m50243oW(selectedItemIds)` 4343, `Tpq(itemId)` 3815 / `onItemTapped(Long)` (tap a timeline row), `onSelectionChanged(Set)`, `logMultiLayerSelected(Set)`, `dSC()`/`UpJ()` (return the selected-id sets), `getSelection()` | Writes `sceneHolder.selection = SceneSelection(...)` and logs analytics |
| Touch on preview | `PeJ(MotionEvent)` 3707, `m50288wH(MotionEvent)` 4578, `m50108Pc(View, MotionEvent)`, `c52`/`m50264sg(MotionEvent)` (debug strings), `m50144Wc()`/`dDe()` (gesture detectors) | Hit-testing, drag-move, long-press select, double-tap to close a panel, two-finger pan/zoom through `previewPanZoomHandler` |
| Add layers | `m50047Fd(tab)` 3423 / `m50231mG(tab)` 4285 (open the add popup on a tab), `E9K(animated)` 3382 / `UCQ(animated)` 4726 (close it), `m50050Fz(projectId, packageId)` 3434 (add a template as a group), `m50199gS(presetId, defaultTitle)` 4133, `yRW(presetId, title)` 4881 (save or rename a preset), `m50328tp(Uri)` 4868 (add media by URI), `mo50319X(element, select)` 4741 (after an add: select it, seek, open its panel) | Delegate to `C7627VS` (§6) |
| Actions | `rV9(actionId)` 4861 | Dispatches `R.id.action_*` (see §5.4) to `editActionDelegate (nSC)`, the undo manager, the clipboard and the export flows |
| Undo | `mo4641ck()` (current batch), `KJJ()`/`NqA()`/`o3K()` (booleans, Inferred: canUndo, canRedo, isDirty) | §4 |
| Export | `tsI(xAo.DAz format, completion)` 4496, `mo11925E2(...)` 4687, `m50145Wl(unlocked)` 3885 (paywall gate), `RWu(continuation)` 3760 / `oKr(continuation)` 4338 (Inferred: run after the ad or permission flow) | Hands off to the export flow (doc 20) |
| Cloud | `AW8(projectInfo, triggerPoint, overwritePrevious)` 3313, `m50304zK(projectInfo, triggerPoint)` 4662, `hJ4()` (cloudBackupViewModel) | Upload or back up the current project (same signatures as `MainActivity.R3E/xSy`) |
| Guides and toasts | `vTq(propLabel, guideDuration)` 4876, `mUb(String)` 4796, `m50322aP(String)` 4750, `m50327rH(String)` 4858, `m50080K0(count)` 3570 | Short help overlays and toasts. `m50080K0` Inferred: an "N layers selected" hint |
| Panels | `mo4651HI(Class)` (find a fragment), `Gi1(Fragment)`/`m50300yd(Fragment)` (is it a property panel?), `i8z(Fragment)`/`m50305zk(int, Fragment)` (panel titles), `m50273uB(requestedVisible)` 4509 (show or hide the bottom panel), `mo4643nY()` 4805, `m50325oM(List)` 4812 | Fragment container management; see §8 |
| Missing fonts | `hmG(AMMissingTypefaceError)` | Builds the message for the missing-typeface dialog |
| Templates | `vZY(Intent)` 4560 (handle a template-editor result), `templateEditorLauncher` result `m50197g7`, `presetPreviewLauncher` result `C7B` | — |
| Misc | `m50309C6()`, `m50312Fu()`, `nSv()`, `pKJJ()`, `m50324i0()`, `ARa()`, `E0X()`, `Hez()`, `m50075JL()`, `M63()`, `NkL()`, `Nnj()`, `m50101O7()`, `Pj7()`, `Rd8()`, `UJb()`, `m50162aa()`, `m50179d1()`, `m50182eO()`, `kNi()`, `qE1()`, `uBv()`, `m50295xy()`, `yJD()`, `hxH()` 4169 | No-argument UI routines: layout setup, the toolbar state machine, tutorial guides, the lag notice (`showedLagNotice` pref) and the full-screen toggle. Individual mapping is **Unknown** |

### 2.6 Add / Premade bottom sheet and `EditViewModel` (readable, **Confirmed**)

`p089IG/C1408Ml` **EditViewModel** (source `maineditor/EditViewModel.kt`). Injected: `savePresetToFileUseCase`, `getPresetSceneElementByProjectIdUseCase`, `getSceneByProjectIdUseCase`, `applyStyleToLayersUseCase`, `newFeatureManager`, `isAddTemplateVisitedUseCase` / `setAddTemplateVisitedUseCase`, `countMediaUseCase`, `isAbleToSavePresetUseCase`, `createProjectFromTemplateUseCase`, `eventLogger`.

State `p089IG/Wre` (`EditViewModelState`): `isAddTemplateVisited`, `bottomSheetCollection: EnumC1410j {PROJECTS, TEMPLATES, PREMADE_TEMPLATE, PREMADE_PRESET}?`, `selectedSceneType`, `selectedSortOption`, `isPopupMenuNewTagVisible`, `isSavePresetNewTagVisible`. It maps to the UI state `InterfaceC1409aC` (`p089IG/I28.java:42-56`): `Editing(popupNewTag, savePresetNewTag)`, `BrowsingProjects(sceneType, sort)`, `BrowsingTemplates(sort)`, `BrowsingPremadeContent(TEMPLATE|PRESET)`.

Effects `InterfaceC1411n` and how `EditActivity.SPz.mUb` handles each (`EditActivity.java:1831-1880`):

| Effect | Trigger (VM method) | EditActivity handling |
|---|---|---|
| `AddElement(projectId)` | `onElementSelectedForAdding` (`m5046g`) | `editAddDelegate.m50716N(UUID)` adds a nested scene from `files/projects/<id>.xml` |
| `AddTemplateAsGroup(projectId, packageId)` | `onTemplateSelected` with a template that has no media | `editAddDelegate.s7N(projectId, packageId)` plus a log |
| `OpenTemplateEditor(projectId, packageId)` | `onTemplateSelected` with media (count > 0) | `WNG(...)` opens the template editor (`templateEditorLauncher`) to replace media |
| `Import(linkUri)` | `onPremadeItemClicked` | `p056Fg.afx.ViF(...)` imports the shared link. On success, if the import contains presets, opens `PresetPreviewActivity` with extras `projectID`, `nestedSceneIdPath` (long[]), `presets` (UUID strings), `sceneElementID`, plus a fifth extra (`:1794-1812`) |
| `ShowPresetAppliedToast` | after a preset is applied | Custom toast "Preset applied" (100/300/2000/300 ms timings) |
| `Close` | most actions | Hides the `ModalBottomSheet` |

`onTemplateSelected` (`C1408Ml.java:358-394`) loads the template scene, clones it with `createProjectFromTemplateUseCase(scene, id)` → new project id, counts media, then emits `OpenTemplateEditor` or `AddTemplateAsGroup`. `savePreset` (`m5043Z`) calls `savePresetToFileUseCase(element, scene, currentTime, title)`. `applyStyle` (`m5039S`) forwards to `applyStyleToLayersUseCase(elements, styleElement, categories, sceneHolder)` (§5.3).

---

## 3. Editor state: `SceneHolder`

### 3.1 Interface (`scene/SceneHolder.java`, **Confirmed**)

| Member | Meaning |
|---|---|
| `scene: Scene` (get/set) | Scene being edited. This is the nested scene when inside a group or element |
| `rootScene: Scene` (get/set) | Whole project |
| `selection: SceneSelection` | Current selection (§3.4) |
| `editMode: Int` | An `R.id.editmode_*` resource id, 0 = normal (§3.5) |
| `editCategory: EditCategory?` | Pending associated-edit hint (§3.6) |
| `userPreviewMode: p482yc.nKE` | View-only state: `previewScale`, `previewPan`, `prevPreviewScale/Pan`, `panAndZoomMode`, `showGrid`, `showPixels`, `gridSpacing`, `cameraPreviewScale/Pan`, `prev…`, `cameraPreview`, `hideEffects`, `selectedLayerMode` (`p482yc/nKE.java:183`) |
| `spoidEnv: SpoidEnv` | Eyedropper session: `location`, `previewWH`, `renderPos`, `callback` |
| `editingNestedSceneIds: List<Long>` | Path of element ids from the root to the edited nested scene |
| `editingSerial: Int` | Counter used by panels to detect stale edits (Inferred) |
| `add(element, insertIndex=-1)`, `update(element)`, `remove(element)`, `removeAll(ids)`, `duplicateAll(ids)`, `copyFrom(scene)`, `nextAvailableId()` | Edits |
| `editNestedScene(elementId)`, `endEditingNestedScene()` | Nesting |
| `subscribe(cb)`, `unsubscribe(cb)` | Observers |

Factory: `SceneKt.SceneHolder(scene = EMPTY_SCENE)` → `SceneHolderImpl` (see [05 §2.1](05-scene-model.md#21-scene-helpers-in-scenekt-pairip)).

### 3.2 `SceneHolderImpl` behaviour (**Confirmed**, `scene/SceneHolderImpl.java`)

| Operation | Lines | Behaviour |
|---|---|---|
| ctor | 46-55 | `spoidEnv` empty, `userPreviewMode` default, `selection = EMPTY_SCENE_SELECTION`, `scene = rootScene = initial`, no nesting, no callbacks |
| `dispatchStateChange` | 104-110 | Builds `SceneHolderState(scene, selection, editMode, userPreviewMode, editCategory)` and calls every callback synchronously, in subscription order |
| `setScene(v)` | 396-420 | No-op if `v === scene`. Otherwise `v' = performAssociatedEdit(v, editCategory)`. **At root**: `scene = rootScene = v'.copy(modifiedTime = now)`. **Nested**: `rootScene = copyUpdatingNestedScene(rootScene, editingNestedSceneIds, v').copy(modifiedTime = now)`, `scene = v'`, then `check(isNestedSceneValid(this))`. Finally dispatch |
| `setRootScene(v)` | 376-394 | No-op if identical. Pops `editingNestedSceneIds` while the path no longer resolves. `scene = nestedScene(path) ?: rootScene`; the path is cleared if `scene === rootScene`. Dispatch. Used by undo/redo, load and relink |
| `add(el, idx)` | 138-144 | `el' = prepElementForAdd(scene, el)`. Insert at `idx`, or append when `idx < 0`. `setScene(uniquifyIds(…))`. Returns `el'` |
| `update(el)` | 470-505 | Finds the element by id in `scene` (logs a warning and skips if absent). If it is a live shape whose `paramValues` object changed, regenerates `outline` from `LiveShapeScriptKt.getShapeOutline(el, 0f)`. Replaces it in place (`HI0.rv6.m4569nr`), then `setScene` |
| `remove(el)` | 321-327 | Removes it if contained |
| `removeAll(ids)` | 330-349 | Removes every element whose id is in `ids`. Returns the removed list |
| `duplicateAll(ids)` | 152-223 | For each selected element, in scene order: assign `newId = getNextAvailableId(scene)` (one map per id, made up front). Label rule: strip trailing digits and whitespace from the display label, strip a trailing `" Copy"`, then try `"<base> Copy"`, `"<base> Copy 2"`, `"<base> Copy 3"`, … until the label is unique among existing labels **and** labels made in this batch. Insert the copy **right after** the original, with `recreateEngineState(copy(id=newId, label=…))`. Finally `setScene(uniquifyIds(…))`. The selection is **not** changed here |
| `editNestedScene(id)` | 226-246 | `check(isNestedSceneValid)`. `path' = path + id`. `scene = getNestedScene(path')`, applying nested-scene clipping (`NestedSceneClippingKt`). Throws `IllegalArgumentException("No element with ID=…")` if missing. Dispatch |
| `endEditingNestedScene()` | 248-264 | `path' = path.dropLast(1)`. `parent = getNestedScene(path')`. Re-derives the trimming of the element just left (`SceneKt.withUpdatedTrimmingFor(parent, lastId)`). Sets `scene = parent` and dispatches |
| `setEditMode(m)` | 353-372 | Only on change. Logs `"SceneHolder:EditMode Changed -- old -> new (by caller)"` using resource entry names. **Always resets `spoidEnv`** (which dispatches); otherwise dispatches directly |
| `setSelection` / `setSpoidEnv` / `setUserPreviewMode` | 422-456 | Equality-guarded set, then dispatch |
| `setEditCategory` | — | Plain set, **no dispatch** |

`SceneHolderState` (`scene/SceneHolderState.java`) is a data class `(scene, selection, editMode, userPreviewMode, editCategory)`.

### 3.3 Nested-scene editing

```mermaid
sequenceDiagram
    participant UI as EditActivity (action_edit_nested_comp)
    participant SH as SceneHolderImpl
    UI->>SH: editNestedScene(groupId)
    SH->>SH: path += groupId; scene = clip(root…group.nestedScene)
    SH-->>UI: dispatch(state with nested scene)
    UI->>SH: update(child) / setScene(nested')
    SH->>SH: root = copyUpdatingNestedScene(root, path, nested')
    UI->>SH: endEditingNestedScene()
    SH->>SH: parent = withUpdatedTrimmingFor(parent, groupId); path.dropLast()
```

- Entry points: `action_edit_nested_comp` (edit group or element), `action_edit_original_element` / `action_edit_missing_original_element` (open the source element project), `action_convert_to_group`, `action_ungroup` (ids in `apktool/res/values/public.xml`). The handlers are stubs (**Inferred**).
- The path is persisted. `ProjectHolder` saves `nestedSceneIdPath` (long[]) in `onSaveInstanceState` and in the intent, and replays `editNestedScene` for each id after a load (`p113LM/Wre.java:245-247, 311-320, 361-368`). **Confirmed (decoded)**
- The timeline, the player and the panels all read `sceneHolder.scene`, so they automatically show only the nested scene. The rendering of a nested scene relative to its parent timing is described in [06 §9](06-keyframes-easing-animators.md#9-nested-scene-retiming-retimedscene).

### 3.4 `SceneSelection` (`scene/SceneSelection.java:32-270`, **Confirmed**)

| Field | Type | Meaning |
|---|---|---|
| `selectedElements` | `Set<Long>` | All selected element ids |
| `directSelection` | `Long?` | The single element whose panels are open. It must be in `selectedElements` (ctor check). `null` with a non-empty set = multi-select |
| `selectedContour` / `selectedPoint` | `Int?` | Bezier contour and point index in outline-edit mode |
| `multiSelectPoints` | `Set<Int>` | Multiple selected points |
| `lasso` | `WzY.Sis?` | Lasso rectangle or path while dragging |
| `selectedHandle` | `ControlHandle?` | Handle being dragged (transform, gradient, text box, …) |
| `selectableHint` | `Long?` | Element highlighted as "tap to select" |
| `overlaySelectableHint` | `Boolean` | Draw the hint as an overlay |
| `snapGuides` | `List<SnapGuide>` | Active snapping guides to render |
| `curvePos` | `Float?` | Position on a curve (motion path / add point) |
| `pendingAddPoint` | `Vector2D?` | Point about to be inserted |

Helpers: `isElementSelected(id)` (in the set, or direct), `isElementDirectlySelected(id)`, `isEmpty()` (set empty), `isMultiSelect()` (set non-empty and no direct). `SceneKt.singleElementSelection(id)`, `selectedElement(el)`, `selectionHint(id)`, `overlaySelectionHint()` and `getMultiSelectionElements(sel)` are PairIP stubs (see [05 §2.1](05-scene-model.md)).

### 3.5 Edit modes (`R.id.editmode_*`, ids `0x7f0a0336`–`0x7f0a0349`)

The edit mode is stored as an `int` resource id, not an enum. Roles are inferred from where each id is read:

| Edit mode | Read by | Meaning | Conf. |
|---|---|---|---|
| 0 (none) | — | Normal selection and transform | C |
| `editmode_hidden_selection` | `EditActivity` (pinch start), `ScenePlayer` (`p177Si/fuX.java:1722,1775`), `ControlPad`, several `f0P` panels | Hide selection chrome while a gesture or panel drag is in progress; the player then renders cheaply | C/I |
| `editmode_pivot`, `editmode_pivot_hidden_selection` | `f0P/C14233oC` (Move & Transform), `widget/ControlPad` | Edit the anchor point | I |
| `editmode_motion_path`, `editmode_motion_path_hidden_selection` | `ShapeElementTypeImpl.java:479-486`, `C14233oC`, `ControlPad` | Show and edit the motion path of location keyframes | C |
| `editmode_outline_points` | `ShapeElementTypeImpl.java:488` | Bezier point editing | C |
| `editmode_live_shape`, `editmode_live_shape_handle` | `ShapeElementTypeImpl.java:836,868`, `p482yc/C17909Ji`, `f0P/C14237oU` | Live-shape parameter handles | C |
| `editmode_text`, `editmode_text_move`, `editmode_text_wrapwidth` | `TextElementTypeImpl.java:7797-7840`, `f0P/mAi` | Text edit, text box move, wrap-width handle | C |
| `editmode_gradient_endpoints` | `f0P/C14128cF` | Drag the gradient start and end points | I |
| `editmode_spoid`, `editmode_spoid_drag` | `SceneRenderingKt.java:866`, `ScriptExecutorKt`, `ColorPickerWidget`, `p480yU/ViewOnTouchListenerC17841Ml`, many `f0P` panels | Eyedropper idle or dragging; the renderer samples colour for `spoidEnv.callback` | C |
| `editmode_adjust_effectparam` | `SceneRenderingKt.java:838`, `SceneElementRenderingKt.java:278`, `f0P/C14104ZJ` | Adjusting an effect parameter: the selection outline is suppressed and an on-canvas effect handle is drawn | C |
| `editmode_no_effects` | `SceneElementRenderingKt.java:544`, `DrawingElementTypeImpl.java:480`, `f0P/J2L` | Render the directly selected element without effects (and drawing tools) | C |
| `editmode_mixed` | `SceneElementRenderingKt.java:548`, `f0P/J2L` | Mixed preview (effects partly applied; see `action_preview_mixed`) | C/I |
| `editmode_parent`, `editmode_parent_indirect` | `WzY/EnumC3482c.java:47-50` | Pick a parent layer for layer parenting (direct or indirect highlight) | I |
| `editmode_speedctl` | `f0P/AbstractC14242p4`, `f0P/YSR`, `p482yc/C17955cF` | Speed-ramp (time remap) editing on the timeline | I |

### 3.6 Edit categories and associated edits (**Confirmed**)

`EditCategory` (`scene/EditCategory.java`) is a sealed hint set on the holder **before** a structural edit:

- `ClippingMask(index)`: a clipping-mask toggle on element `index`.
- `Reorder(from, to)`: an element was moved in the layer stack.

On each `setScene`, `AssociatedEditKt.performAssociatedEdit(scene, category)` (`AssociatedEditKt.java:143`) runs `editClippingMask`. When a layer moves across a run of clipping-masked layers, the function adjusts the `clippingMask` flags of the neighbouring layers so that existing clip groups stay intact. The moved element joins the group if it lands inside one; the trailing run is un-clipped if its base layer was moved away. A rebuild must keep this rule, otherwise reordering silently breaks masks.

---

## 4. Undo / redo: `LdY/AbstractC2065Ml` + `LdY/C2066j`

### 4.1 Model (**Confirmed**)

- Constructor `(context, tag, initialDocumentState, enabled, applyNewState: (T) -> Unit)`. `C2066j` is the `Scene` specialization. Its only call site is in the stubbed `EditActivity.onCreate` (**Inferred**: `tag` = project id, `applyNewState = { sceneHolder.setRootScene(it) }`).
- State: `past: ArrayDeque<T>`, `present: T`, `future: ArrayDeque<T>`. **No size limit.**
- `registerDocState(new)` (`m7291ck`): ignored if the manager is re-entered or `new === present`. **Inside an open batch**: the first change of the batch pushes `present` to `past`; later changes in the same batch only replace `present`, so one batch is one undo step. Outside a batch, every change pushes. Either way `future` is cleared.
- `undo()` (`m7292o`): `future.push(present); present = past.pop(); applyNewState(present)`. `redo()` (`m7286HI`) is the mirror. Both are guarded against re-entry and log under the tag `"UndoManager"`.
- Batches: `beginBatch()` (`m7288J2`) returns a `j` token `Ml` (weak-referenced in `openBatches`), and `token.mo7298n()` ends it. Disabled managers return the static no-op token `n` (`f8484o`, exposed as `AbstractC2065Ml.f8483Ik.m7300n()`, which is also the default for `EditActivity.undoBatch`). "In batch" means at least one live token exists.
- Availability listener `m7293r((canUndo, canRedo) -> Unit)` fires on change, and immediately when set. `qie()` returns a change counter (`f8498ty`).

Who calls `registerDocState`: only stubbed code (`EditActivity.onSceneUpdate`). Readable code shows panels open batches around drags (`f0P/AbstractC13952NO.java:541`, `f0P/C14128cF.java:683`, `f0P/YSR.java:100`; 26 files use the `AbstractC1305C.xMQ/m4604J2` batch helpers), and the pinch gestures do the same (`EditActivity.java:1401-1417`). **Inferred** flow: every `SceneHolderState` whose `rootScene` changed → `undoManager.registerDocState(rootScene)`. Undo → `setRootScene(prev)`, then the player and timeline refresh through the normal dispatch.

### 4.2 Persistence across process death (**Confirmed**)

- Directory `files/undo/`. On save (`m7294ty(outState)`), a new instance tag `"<tag>_<UUID>"` is created and each state is written to `<itag>_past_<i>.state`, `<itag>_future_<i>.state` and `<itag>_present.state`. The bundle gets `undomgr.<tag>.pastcount`, `.futurecount` and `.instancetag`.
- File format: `serializeScene(state)` UTF-8 bytes, **zlib-deflated** (`HI0/AbstractC1295s4.m4572n`, `Deflater`/`Inflater`, 8 KB buffer).
- Restore (`m7290az(bundle)`): reads all the files. It applies them only if every file is present (otherwise it logs "Malformed undo/redo state").
- Cleanup: files older than **3 h** (10,800,000 ms) that are not in the current instance list are deleted on every restore.

---

## 5. Copy, duplicate, paste style, clipboard

### 5.1 Action ids (from `apktool/res/values/public.xml`; handlers are stubs)

`action_copy_element`, `action_paste_element`, `action_duplicate_element`, `action_delete_element`, `action_paste_layer_style`, `action_copy_curve`, `action_copy_premium_curve`, `action_paste_curve`, `action_paste_curve_to_all_keyframe`, `action_select_all`, `action_clear_selection`. The layer-settings header overflow (`f0P/C14348zf.java:172-212`) offers `action_delete_element` "Delete Layer", `action_duplicate_element` "Duplicate Layer" and `action_reset_{location,pivot,rotation,scale,skew,transform}`.

### 5.2 Duplicate (**Confirmed** model, **Inferred** trigger)

`action_duplicate_element` → `sceneHolder.duplicateAll(selectedIds)` inside an undo batch (§3.2 for the labelling and placement rules). Multi-select duplicate uses the same call.

### 5.3 Paste style (`EnumC8407U4` categories, **Confirmed** names)

`widget/EnumC8407U4` has eight categories, each with two flags (enabled, checked): `ColorFill`, `BorderShadow`, `BlendingOpacity`, `MoveTransform`, `Text`, `Volume`, `Effects`, `Speed`. The popup (`widget/xuv.java:1148-1240`) shows the categories that apply to the copied layer. Labels: "Paste Color & Fill", "Paste Border & Shadow", "Paste Blending & Opacity", "Paste Move & Transform", "Paste Text Style", "Paste Volume", "Paste Effects", "Paste Speed". Text and Volume rows are only visible when present. "Paste Style" applies all checked categories (`action_paste_layer_style`). Toggling a category calls `EditActivity.RWT(EnumC8407U4)`. The work is done by `ApplyStyleToLayersUseCase` (`p098Je/C1581Ml`: `mo5923rl(targets, styleElement, categories, holder)`, PairIP). It interpolates scale and keyable values relative to timing (helpers `(Float, Float, Float) -> Float` and `(El, El, Keyable) -> Keyable`). **Inferred**: keyframes are retimed proportionally to each target's duration.

### 5.4 Clipboard (**Inferred**)

The element clipboard is not stored in preferences or in Android's `ClipboardManager` (no matching pref in `persist/C7987j`, no `ClipData` with element XML). It is an in-memory copy held by the stubbed `EditActivity`. The copied `SceneElement` (or list) acts as the style source for paste-style and as the payload for `action_paste_element`. Paste then calls `prepElementForAdd` / `uniquifyIds` through `sceneHolder.add`. Keyframe-curve copy is different: `f0P/C13965P.java:1302-1350` writes the serialized easing curve to the **system clipboard** and reads it back for `action_paste_curve(_to_all_keyframe)`. Colour codes use the system clipboard with the label `"AM_Color_Code"` (`activities/edit/widgets/ColorPickerWidget.java:772`).

### 5.5 The full editor action vocabulary

`R.id.action_*` ids dispatched to `rV9(int)` and `nSC.rV9` (names **Confirmed**, behaviour from names):

| Group | Ids |
|---|---|
| Add | `action_add_{arrow,audio,circle,group,image,pie,polygon,square,star,text,triangle,vector,video,bookmark}` |
| Align / distribute | `action_align_{left,hcenter,right,top,vcenter,bottom,starttime,endtime}`, `action_distribute_{horizontal,vertical,time}` |
| Fit | `action_fit_screen`, `action_fill_screen`, `action_stretch_to_screen`, `action_flip_horz`, `action_flip_vert`, `action_camera_to_fit_project` |
| Timing | `action_split`, `action_trim_{start,end,split,entire_project}`, `action_multi_expand_{start,end}`, `action_multi_move_to_{left,right}`, `action_time_remapping` |
| Structure | `action_convert_to_group`, `action_ungroup`, `action_group_mask`, `action_group_exclude`, `action_convert_outline`, `action_unlink_element`, `action_recreate_linked_project`, `action_edit_nested_comp`, `action_edit_original_element`, `action_edit_missing_original_element`, `action_save_element` |
| Panels | `action_move_and_transform`, `action_color_and_fill`, `action_border_style`, `action_blending_opacity`, `action_effects`, `action_presets`, `action_camera_options`, `action_edit_text`, `action_edit_points`, `action_edit_liveshape`, `action_edit_drawing`, `action_edit_element_props`, `action_rename_element`, `action_media_info`, `action_extract_audio` |
| Preview | `action_preview_normal`, `action_preview_no_effects`, `action_preview_mixed`, `action_fullscreen_preview` |
| Export / share | `action_export_{video,gif,image_sequence,png_seq,jpeg_seq,current_frame_png,xml,xml_embed}`, `action_share_{project,template,preset}`, `action_save_preset`, `action_upload_to_cloud` |
| Edit | the copy/paste/duplicate/select ids in §5.1, `action_reset_*` |

---

## 6. Adding layers: `EditAddDelegate` (`activities/C7627VS.java`, readable, **Confirmed**)

Every add uses the same placement:
- **Transform** `m50702eF`: centred in the scene, scaled to fit. If the camera preview is on, the transform is placed in front of the active camera (`p482yc.m8h.m85334n`).
- **Start** = `roundToFrameStart(current)`. **End** = `roundToFrameEnd(current) + C7987j.defaultLayerDuration` (groups use +2000 ms).
- **Label** = `SceneKt.makeNumberedLabel(scene, base)`.
- Then `sceneHolder.add(el)` → `activity.mo50319X(el, select=true)`.

| Method | Adds | Notes |
|---|---|---|
| `m50718T()` | Null object ("Null") | `NullObjectElement` |
| `m50719XQ()` | Drawing ("Drawing") | White stroke default; logs `add_layer_drawing` |
| `m50720Z()` | Empty group ("Group") | New nested `Scene` with the root's width, height, export size and fps, `TRANSPARENT` background, `ReTimingMethod.OFF` |
| `nHg(shapeOption)` | Shape or live shape | Random fill colour `rgb(55..254 ×3)`. Open paths get a random-coloured stroke and `FillType.NONE`. Live-shape parameters start at their defaults. Logs `add_layer_shape {id, live, closed}` |
| `m50722o()` | Camera ("Camera") | `CameraProperties.DEFAULT`, zoom = `calcCameraZoom(scene, fov)`, z = −zoom, spans `[now, totalTime]` |
| `m50717S(uri, …)` / `m50704g`, `m50709nY` | Image | Reads MediaStore orientation and title. Logs `add_layer_image {rotation, fileSize, mime, width, height}` |
| `rV9(uri, …)` / `m50693M7` | Video | Rejects unsupported formats, too-short clips and resolution above `maxResWithVideo` (long side > max·16/9 or short side > max), with a detailed format dialog. Logs `add_layer_video` |
| `m50721az(uri, persist)` / `m50712r` | Audio ("Audio") | Takes a persistable URI permission when requested. Logs `add_layer_audio` |
| `m50723te(list, mode, …)` | Batch media from the media browser | Collects per-reason failures: "Unable to read media", "The video format is not supported.", "Video is too short", "Video resolution is too high for editing on this device". Shows an "N of M could not be added" dialog |
| `m50716N(UUID)` / `s7N(projectId, packageId)` → `m50701e` | Nested element or project, or template group | Loads `files/projects/<id>.xml`, adds a `NestedSceneElement` with the source duration. Logs `add_layer_element` or `add_layer_project` |

---

## 7. Lifecycle: open → edit → save → close

### 7.1 `ProjectHolder` (`p113LM/Wre.java`, readable, strings **Confirmed (decoded)**)

| Item | Value |
|---|---|
| Intent and bundle keys | `projectID` (UUID string), `nestedSceneIdPath` (long[]), `projectTitle`, `projectType` (`SceneType` name, case-insensitive, default `SCENE`), `projectWidth` (default **1280**), `projectHeight` (default **720**), `projectFPHS` (default **3000** = 30 fps), `projectBGColor` (ARGB int, default 0), `templateLink` |
| Files | `files/projects/<uuid>.xml` (current), `.xmlbak` (previous), `.xmltmp` (in-flight), `.xml.bak` (legacy) (`HI0/afx.java:50-128, 290-307`) |
| Save debounce | `qie(force)` → `handler.postDelayed(save, 400 ms)`. `force=true` clears `lastSaved`, so the next save writes even when unchanged |
| Save worker | Single-thread executor. `m7071az(saveEvenIfMissing)` is synchronized on a global lock |

**Load** (`mUb(bundle, intent)`, `:255-385`):
1. **Restoring** (`bundle != null`): read `projectID` and `nestedSceneIdPath`. Try `.xml`, `.xmlbak`, `.xmltmp`, `.xml.bak` in order. The first that parses becomes `setRootScene`, and `MediaUriInfoKt.updateCache` runs for each media entry. A `FileNotFoundException` is logged ("Project file not found : '…' …") and sent to Crashlytics. Then end any nesting and replay `editNestedScene` for each saved id.
2. **Fresh intent**: if `<projectID>.xml` exists, load it the same way and replay `nestedSceneIdPath`. Otherwise create a **new** `Scene(title = projectTitle ?: "Untitled Project", width = height-clamp…)`:
   - width and height clamped to **[16, 4096]**, used for both the canvas and the export size;
   - `framesPerHundredSeconds` clamped to **[1200, 192000]** (12–1920 fps);
   - `background = SolidColor(projectBGColor)`, `type = projectType`, `templateLink`.
3. With no intent at all: `EMPTY_SCENE`.
4. `lastSaved = rootScene`.

**Save** (`m7071az(force)`, `:215-238`):
1. Cancel any pending debounced save.
2. If `rootScene !== lastSaved`, or (`force` and `.xml` is missing): serialize, write `.xmltmp` (`FileOutputStream` + `flush` + `fd.sync()`), then read it back. A mismatch throws `IllegalStateException("Project save failed…")`.
3. Delete `.xmlbak`, rename `.xml` → `.xmlbak`, rename `.xmltmp` → `.xml`. `lastSaved = rootScene`.

**Save instance state** (`m7072gh(bundle, isFinishing)`): logs "Project onSaveInstanceState : '<file>' (isFinishing=…)", saves immediately (forced unless finishing), then writes `projectID`, `nestedSceneIdPath` and `templateLink` to the bundle.

**Reload** (`xMQ()`): `setRootScene(parse(.xml))`. Used after an external edit, such as the template editor result (Inferred).

### 7.2 Missing-media relink (`p113LM/Dsr.m7049O`, **Confirmed** shape)

On IO, `m7052nr(rootScene, ctx)` checks every media URI (`UGc {NotExist, Exist, Error}`). Missing `fillImage`/`fillVideo`/`src` references are replaced with known replacements (log lines "Scene/fillVideo Not found: … replacementId=…"). The body is a JADX failure (2,466 instructions). Then, on Main, `sceneHolder.setRootScene(fixed)`. `EditActivity` coroutines `C7487c` and `l3D` run it.

### 7.3 Open sequence (reconstructed, **Inferred** where the stubs are)

```mermaid
sequenceDiagram
    participant Main as MainActivity (stub yUZ / mo12271nr)
    participant EA as EditActivity
    participant PH as ProjectHolder
    participant SH as SceneHolder
    participant UM as UndoManager
    participant PL as ScenePlayer
    Main->>EA: startActivity(extras projectID, projectType, …)
    EA->>PH: ctor (SceneHolder(EMPTY))
    EA->>EA: onCreate: inflate SJ0.CN3, set up toolbars and timeline
    EA->>PH: mUb(savedState, intent)  (load or create)
    PH->>SH: setRootScene(scene); replay nestedSceneIdPath
    EA->>UM: C2066j(ctx, projectId, rootScene, enabled, apply=setRootScene); m7290az(savedState)
    EA->>PL: p177Si.fuX(…, sceneHolder, …) subscribes to SH
    EA->>SH: subscribe(onSceneUpdate)
    EA->>EA: launch relink (p113LM.Dsr.m7049O)
    Note over EA: previewView SurfaceHolder callbacks → cKA() → player.mo11049iF(surface)
```

### 7.4 Edit loop (**Inferred** from readable pieces)

`onSceneUpdate(state)`:
1. Diff the `rootScene` identity. If changed: `undoManager.registerDocState(rootScene)` and `projectHolder.qie(false)` (debounced save).
2. Refresh the timeline adapter, the toolbar enablement (by element type and `editMode`), the info bar and the undo/redo buttons.
3. If `editMode` changed: show or hide the matching panel or overlay (`prevEditMode`).

The player re-renders through its own subscription.

### 7.5 Pause, stop and close

- `onPause` / `onStop` (stubs): pause the player, stop the level meter, release the audio preview, `fxm(false)` (save now), record the edit time (`projectEditTime`, `trackProjectEditTime` prefs). **Inferred**
- `onSaveInstanceState`: `projectHolder.m7072gh(outState, isFinishing)` and `undoManager.m7294ty(outState)`. **Inferred** wiring, **Confirmed** callee behaviour.
- `onBackPressed`: (1) back-aware views (`AbstractC1305C.m4627jB`); (2) the fragment back stack (property panels); (3) leave the nested scene (`endEditingNestedScene`); (4) close the add sheet; (5) save and `finish()`. **Inferred** order.
- `onDestroy`: release the player codecs (`releaseCodecInstances`), the thumbnail makers and the purchase observer. **Inferred**
- After close, `MainActivity` refreshes the project list (`projectListRefresher`, [04 §5](04-onboarding-home-projects.md#5-projects-tab-and-the-project-list)).

---

## 8. Layout, view ids and menus

### 8.1 Files and bindings (**Confirmed**)

Layout file names are stripped (`APKTOOL_RENAMED_0x7f0d….xml`), and there is no `activity_edit*.xml`. The editor has no landscape or tablet variants. The only variant is `layout-ldrtl` for the play bar. The manifest locks `EditActivity` to `screenOrientation="portrait"`, with theme `AppTheme.NoActionBar.BarsA10`, `windowSoftInputMode="adjustPan"` and parent `MainActivity` (`apktool/AndroidManifest.xml:129`).

| Layout | Role | ViewBinding |
|---|---|---|
| `layout/APKTOOL_RENAMED_0x7f0d0022.xml` | Editor root (ConstraintLayout) | `SJ0/CN3` (inflate at `SJ0/CN3.java:363`; ids at :182-312) |
| `…0026` | Top nav bar (`@id/navBar`) | `SJ0/Dsr` |
| `…0029` | Multi-select / canvas-align top bar (`@id/selectOptionsBar`) | `SJ0/C2972o` |
| `…0190` | Canvas zoom widget (`@id/canvasZoomButtonHolder`) | `SJ0/C2900Dt` |
| `…0027` (+ `layout-ldrtl`) | Play / undo bar (`@id/playBar`) | `SJ0/C2947aC` |
| `…0025` | Info bar (`@id/infoBarHolder`) | `SJ0/fuX` |
| `…0024` | Add-layer popup (`@id/addPopup`) | `SJ0/Wre` |
| `…0028` | Multi-select timeline bar (`@id/selectBottomOptionsBar`) | `SJ0/C2895C` |
| `…00a7` | One page of the add-shape grid | `SJ0/Ogx` |
| `…0086` | Dropdown widget used by `activities/kO4` | `SJ0/gnv` |

Dimensions from `apktool/res/values/dimens.xml`:

| Dimen | Value |
|---|---|
| `edit_timeline_height` | 280 dp |
| `edit_panel_height` | 200 dp |
| `add_popup_height` | 251 dp |
| `add_button_size` | 73 dp |
| `timeline_grip_width` | 35 dp |
| `timeline_header_width_expanded` | 70 dp |

The RTL play bar reverses the button order. It also lacks `buttonCopyPasteOverflowContainer` and `buttonCopyPasteNewTag`, which `SJ0/C2947aC` binds as required. **Inferred**: this is a latent crash in RTL locales.

### 8.2 View ids by region

Ids come from the layouts (**Confirmed**). Roles are **Inferred** from names and readable usage unless a line is cited. Click handlers are among the 110 natives of shape `(EditActivity, View)`, plus four `(C2972o, View)` natives at `EditActivity.java:3494, 3979, 4350, 4407`.

```
┌ navBar 42dp ─ exitToProjectList | projectTitle / editNestedNaviRecyclerView | editTimeView | projectSettings / groupSettings | share ┐
│   (selectOptionsBar overlays it in multi-select; actionBarHolder overlays it for context bars)                                   │
├ previewGuide ── previewView (SurfaceView) + overlays ─────────────────────────────── viewmodeHolder (50dp strip, right) ────────┤
├ playBar 46dp ─ levelMeterView | Undo Redo | SkipBack Play SkipFwd | CopyPasteOverflow | Bookmark | PreviewMode  (infoBar swaps in) ┤
├ timeline (RecyclerViewEx, 280dp) + playheadTouchZone + timelineOverflowButton ──────────────────── buttonAdd (73dp FAB) ─────────┤
└ elementFragmentHolder (200dp panel over timeline) / elementLargeFragmentHolder / addPopup (251dp) / selectBottomOptionsBar ──────┘
```

| Region | Ids and roles |
|---|---|
| **Top bar** (`navBar`) | `exitToProjectList` (back to the project list). `projectTitle` (`SettingEditText`, hint "(No Title)"; its TextWatcher writes `Scene.title`, `EditActivity.java:2110-2127`). `editNestedNaviRecyclerView` (nested-scene breadcrumb that replaces the title while inside a group). `editTimeView`. `projectSettings`, or `groupSettings` when nested. `share` (animated icon, `:1356, :2229`; opens the export menu, §8.3). `actionBarHolder` (overlay for context bars) |
| **Multi-select bar** (`selectOptionsBar`) | `normalMultiHolder`: `selectStateMessage` ("N selected"), `buttonGroupSelected`, `buttonGroupAndMask`, `buttonGroupAndExclude`, `buttonDeleteSelected`, `buttonRightCue` (next page), `cancelSelectMode`. `screenAlignHolder` (second page): `buttonLeftCue`, `align{Left,CenterHorizontal,Right,Top,CenterVertical,Bottom}Screen`, `alignDistribute{Horizontal,Vertical}Screen` |
| **Preview** | `previewGuide` (container between navBar and playBar). `previewView` (main `SurfaceView`; callbacks `:1498-1556`; shown 150 ms after layout `:2345-2395`; panels anchor the numeric keypad to its rectangle, `f0P/mnr.java:275`). `busyMessage`. Media-permission overlay: `mediaAccessBg`, `mediaAccessNotice` ("This project uses external video, photo or audio media… requires access to your media."), `mediaAccessAllowButtonContainer`, `mediaAccessAllowButton` ("Allow Access"), `mediaAccessSpacer`. Guides: `previewSwipeGuide`, `previewSwipeGuideText` ("Swipe to Adjust"), `previewSwipeTypeGuideText` (fed by `vTq(propLabel, SHORT/MEDIUM/LONG)`). `previewToast`, `debugOverlay` (FPS/lag), `buttonCanvasZoomMode`, `canvasZoomTextOnPreview` ("100%") |
| **View-mode strip** (`viewmodeHolder`; width synced at `:2152-2185`) | `buttonPixelMode` (`userPreviewMode.showPixels`), `buttonGridMode` (`showGrid`), `buttonSoloMode` (`selectedLayerMode` SOLO / REDUCED_OPACITY / NORMAL), `buttonCameraMode` (`cameraPreview`). `canvasZoomButtonHolder`: `buttonCanvasZoomIn`, `buttonCanvasZoomOut`, `canvasZoomText` |
| **Play bar** (`playBar`) | `levelMeterView` (`RunnableC7496qz`), `buttonUndo`, `buttonRedo` (enablement from the undo listener), `buttonSkipBack`, `buttonPlay`, `buttonSkipFwd`, `buttonCopyPasteOverflowContainer` / `buttonCopyPasteOverflow` (copy/paste/paste-style menu, §5), `buttonCopyPasteNewTag` ("New" badge, `:1927-1947`), `buttonBookmark` (`action_add_bookmark`), `buttonPreviewMode` (normal / no effects / mixed / fullscreen) |
| **Info bar** (`infoBarHolder`; replaces the play bar, `:878-1122`) | ICON mode: `infoBarIconMode`, `infoModeIcon`, `infoProjectTime`, `infoOffsetIcon`, `infoOffsetTime`. TEXT mode: `infoBarTextMode`, `infoBar1…6` with labels `infoBar1L…6L` |
| **Timeline** | `timeline` (`com.alightcreative.widget.RecyclerViewEx`, layout manager `activities.edit.widgets.TimelineLayoutManager`, `gripWidth` 35 dp, `rowHeaderWidth` 70 dp, `rowHeight` 28 dp; adapter `p482yc/C17986mz`, doc 12). `playheadTouchZone` (100×38 dp drag zone). `timelineOverflowButton` |
| **Add** | `addButtonSpacer`, `buttonAdd` (opens or closes `addPopup`, animation `:708-738`). `addPopup`: `elementTabHolder` with tabs `tabAddShape` "Shape", `tabAddImageVideo` "Media", `tabAddAudio` "Audio", `tabAddObject` "Object / Element", `tabAddTemplates` "Template" (+ `addTemplateNewTag`), mapped to `EnumC7492j`. `quickAddBar`: `buttonAddFreehandDrawing`, `buttonAddVectorDrawing`, `buttonAddText`. `buttonCloseAdd`. `tabContentHolder` → `tabContentAddShape` (`tabDots` + `elementViewPager` of shape-grid pages), `mediaListHolder` (`addMediaList`, `mediaListCue`, `noMediaText` "No photos or videos were found"), `addAudioList`, `tabContentAddObject` (`addCameraObject` + `tryIconOfCamera` + `membersBadgeOfCamera`, `addNullObject`, `addEmptyGroup`, `addElementsProjects`), `addCompList`, `miniBrowserStorageAccessNotice` (`allowStorageAccessExplain`, `allowStorageAccessButton`) |
| **Multi-select timeline bar** (`selectBottomOptionsBar`) | `buttonMultiTrimLeft`, `buttonMultiSplit`, `buttonMultiTrimRight`, `buttomMultiExpandStart` / `End`, `buttomMultiMoveToLeft` / `Right` (spelled "buttom" in the source), `alignLeftTimeline`, `alignDistributeTimeline`, `alignRightTimeline`. Groups toggled by the lazy fields `multiTrimButtons`, `multiLeftExtendButtons` and `multiRightExtendButtons` |
| **Fragment containers** | `elementFragmentHolder` (200 dp standard property panel; for example the easing editor `f0P/C13965P` is added with `replace(...)` + `addToBackStack(null)`, `f0P/AbstractC13952NO.java:581-596`). `elementLargeFragmentHolder` (tall panel, from the play bar to the bottom). `fullSizeFrameHolder`, `fullSizeFrameHolder2` (full-screen overlays). `composableContent` (`ComposeView`, elevation 5: the add/premade `ModalBottomSheet` and cloud-backup UI, §2.6). Numeric keypad `p428r/UGc` is added to `android.R.id.content` with back-stack tag `"NumericKeypad"` (`f0P/mnr.java:270-288`) |
| **Overlays** | `presetToast` / `presetToastText` ("Preset applied"). `fullScreenPlayer` + `fullScreenPreviewView` (full-screen playback surface, callbacks `:3081-3139`) |

### 8.3 Menus (**Confirmed** unless stated)

- **No `res/menu` XML is used by the editor.** The menu XMLs belong to the project list and the browsers (`apktool/res/values/public.xml` 0x7f0f0000-07).
- Editor menus are built in code with the popup DSL in `com/alightcreative/widget`:
  - `C8386Pl` is a RecyclerView-based PopupMenu.
  - The builder `InterfaceC8424eO` has `item(titleRes){…}`, `separator()` and `group()`.
  - The item builder `InterfaceC8389QJ` has `id(int)`, `icon(int)`, `title(String)`, `onClick(() -> Unit)` and `style(…)`.
  - Simpler popups: `widget/nKK` (checkable list) and `widget/xuv`.
- `EditActivity` builds two popup menus natively (`m50175ch` at `:4031` and `m50215jX` at `:4211`) with eight item lambdas. Their items are hidden in native code. **Inferred**: these are the timeline overflow menu and the copy/paste overflow menu.
- **Share / export menu** (`UO6/C3243vd.java:64-72`): `EXPORT_VIDEO` → `action_export_video`, `EXPORT_FRAME_PNG` → `action_export_current_frame_png`, `EXPORT_IMAGE_SEQUENCE`, `EXPORT_GIF`, `EXPORT_XML`, `SHARE_TEMPLATE`, `SHARE_PROJECT`, `CLOUD_BACKUP` → `action_upload_to_cloud`. Selections are delivered to `EditActivity.mo11925E2(id, exportInfo, isTemplateToggledOn, …)`.
- **Layer settings overflow** (`f0P/C14173gn.java:590-688`):

  | Title | Action |
  |---|---|
  | Save Element | `action_save_element` |
  | Flip Horizontally / Flip Vertically | `action_flip_horz` / `action_flip_vert` |
  | Fit / Fill / Stretch to Composition Area | `action_fit_screen` / `action_fill_screen` / `action_stretch_to_screen` |
  | Fit to Composition Area (camera) | `action_camera_to_fit_project` |
  | Create / Release Clipping Mask | — |
  | Convert to Outline | `action_convert_outline` |
  | Ungroup | — |
  | Recreate Linked Project | `action_recreate_linked_project` |
  | Convert to Group | `action_unlink_element` |
  | Extract Audio | `action_extract_audio` |
  | Media Info | `action_media_info` |

  With `experimentalFeatures` on, there is an extra item for text layers (`:646`).
- **Panel header overflow** (`f0P/C14348zf`): see §5.1.
- **Drawing preview menu** (`f0P/J2L.java:318-340`):

  | Title | Action | Edit mode |
  |---|---|---|
  | Preview: Final Result | `action_preview_normal` | `editmode_hidden_selection` |
  | Preview: 50% Transparent | `action_preview_mixed` | `editmode_mixed` |
  | Preview: Without Effects | `action_preview_no_effects` | `editmode_no_effects` |

  The choice is persisted in `C7987j.drawingPreview`.
- **Easing curve menu** (`f0P/C13965P`): Copy Curve, Paste Curve, Paste Curve to All Keyframes, copy premium curve, Enable/Disable Overshoot.

---

## Rebuild notes

1. **Keep a single holder with root and nested views.** `rootScene` + path + derived `scene`, a synchronous observer list, and immutable snapshots. Express "edit inside a group" as a path, and always write back to the root. Validate the path after undo or load (pop entries that no longer resolve).
2. **Snapshot undo with batches.** Whole-document snapshots are simple and correct. Coalesce gestures with begin/end batch tokens. Persist to disk only on `onSaveInstanceState`, and compress (zlib). Consider a cap or memory budget: the original has none.
3. **Atomic, debounced autosave.** Write tmp, fsync, verify, rotate to bak, rename. Debounce at about 400 ms. On load, fall back through xml → xmlbak → xmltmp → legacy.
4. **Typed edit modes.** Replace `R.id.editmode_*` ints with a sealed type. Keep the semantics that changing the mode resets the eyedropper and that "hidden selection" modes suppress overlays and allow cheap rendering.
5. **Associated edits on reorder.** Keep the clipping-mask adjustment, or masks break when layers move.
6. **Duplicate naming.** `"<base> Copy"`, `"<base> Copy 2"`, …, inserted directly above the original, with fresh ids and recreated engine state.
7. **Host interface for panels.** A small `EditorHost` API (holder, selection, time, seek, undo batch, toast) makes panels testable. Modern approach: a Compose-or-View editor with a `StateFlow<EditorState>` in a ViewModel, the same snapshot semantics, and Kotlin sealed `EditorAction`s instead of `R.id.action_*`.
8. **Add-layer defaults.** Centre and fit, a start/end rule that avoids zero-length layers at the scene end, `defaultLayerDuration` from settings, numbered labels, and random shape colours in `[55,255)`.

## Open questions

- Exact `EditActivity.onCreate` order, toolbar state machine and `onBackPressed` priority (all PairIP).
- Element clipboard storage and whether it survives across projects or process death.
- Whether `registerDocState` is fed from `rootScene` or `scene` changes, and whether selection-only changes are ever recorded (the identity check suggests not).
- What `editingSerial` is used for.
- Paste-style keyframe retiming formula (`p098Je/C1581Ml`, stubs).
- The fifth extra passed to `PresetPreviewActivity` (truncated at `EditActivity.java:1807`).
