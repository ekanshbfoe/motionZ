# 13. Property panels, tools and browsers

The editor's bottom half is a stack of property panels (Android `Fragment`s in `f0P/`) built from custom views in `com/alightcreative/widget/`. This doc covers every panel: what it edits, its controls, how keyframes are toggled and how edits reach `SceneHolder` and undo. It also covers the full editor tool and menu tree, and the satellite activities: effect browser, media browser, audio browser, font browser, colour picker, preset preview and template-import preview.

The data model is in [05-scene-model.md](05-scene-model.md). Keyframes, easing and animators are in [06-keyframes-easing-animators.md](06-keyframes-easing-animators.md). Effect parameter (`UserParameter`) types are in [09-effects-xml-format.md](09-effects-xml-format.md) §4. This doc links to those and does not repeat them. Timeline views (`Timeline*View`, `KeyframeView`) belong to [12-timeline-and-playback.md](12-timeline-and-playback.md). `EditActivity` wiring belongs to [11-editor-architecture.md](11-editor-architecture.md).

## Scope & sources

| Area | Sources (relative to `analysis/ultra-motion-6.6.6/`) |
|---|---|
| Property panels | `jadx/sources/f0P/` (187 files). Original Kotlin names come from `@SourceDebugExtension` SMAP headers (`…/activities/edit/fragments/<Name>.kt`). Three readable Hilt bases are in `jadx/sources/com/alightcreative/app/motion/activities/edit/fragments/AbstractC77{38,39,40}…java`. |
| Fragment ↔ host glue | `jadx/sources/p076HW/AbstractC1305C.java` (fragment extension functions), `p076HW/I28.java` (editor host interface), `LdY/AbstractC2065Ml.java` (UndoManager), `scene/SceneHolder.java` |
| Canvas and timeline contracts implemented by panels | `jadx/sources/p482yc/{QhI,Buf,DAz,tpM,InterfaceC17971g,InterfaceC17901H,InterfaceC17950a}.java` |
| Custom views | `jadx/sources/com/alightcreative/widget/` (55 files), `activities/edit/widgets/ColorPickerWidget.java`, `activities/edit/{GradientSlider,GradationBar,ColorView,TryIcon}.java` |
| Add-element popup | `jadx/sources/p482yc/C17947Y5.java` (AddPopupController), `activities/C7627VS.java` (EditAddDelegate), `activities/C7465E3.java` (ShapeOption), `p482yc/{lej,C17915Ln,C18000qf}.java` (vector shapes) |
| Browsers | `activities/effectbrowser/`, `p226Y/` (57), `activities/mediabrowser/`, `activities/audiobrowser/` + `p388m/` (13) + `D5a/C0443j.java`, `activities/FontBrowserActivity.java`, `activities/ColorPickerActivity.java` |
| Preset and template previews | `com/alightcreative/maineditor/presetpreview/p288ui/`, `Vil/` (14), `yvM/`, `com/alightcreative/template/importpreview/p291ui/`, `p036E/` (12), `p474xr/` |
| Add-template / project picker sheet | `jadx/sources/p188UB/{Wre,Dsr}.java`, `p450u/` (15), `p089IG/` (9, EditBottomSheetViewModel), `six/{fuX,Dsr,I28}.java` |
| Layouts and strings | `apktool/res/layout/APKTOOL_RENAMED_0x7f0d*.xml`, `apktool/res/values/{strings,public,ids}.xml`, `apktool/res/menu/*.xml` |
| Numeric keypad | `jadx/sources/p428r/UGc.java` (`numerickeypad/NumericKeypadFragment`), `p428r/C16627n.java` (keypad field) |

**Resource names.** The mod renamed every layout and most strings (see [10-other-assets.md](10-other-assets.md)). Layouts appear as `APKTOOL_RENAMED_0x7f0d….xml`, so there are no `fragment_*` names. Layouts are mapped to fragments by resource id through the `SJ0` ViewBinding `inflate()` calls and `layoutResource` fields. View ids (`R.id.*`) kept their original names, and so do 944 strings.

**Integer obfuscation of resource ids.** Some call sites hide resource ids as `R.x.y ^ C1871n.f1142nn` or `(literal) ^ C1871n.f1142nn`, using seven static `int` keys in `p438s/C18709…C18715` (values −611, 317, −884, 664, −465, 843, −940; for example `p438s/C18714.java:8` = 843). XOR-ing gives the real id, which then resolves through `public.xml`. All menu labels quoted below were decoded this way. **Confirmed** (the decoded ids land on sensible strings such as "Flip Horizontally" and "Convert to Group").

---

## 1. Panel framework

### 1.1 Class hierarchy

```mermaid
classDiagram
  Fragment <|-- SettingFragmentBase
  SettingFragmentBase <|-- KeyableSettingFragmentBase
  KeyableSettingFragmentBase <|-- BlendingOpacityFragment
  KeyableSettingFragmentBase <|-- CameraOptionsFragment
  KeyableSettingFragmentBase <|-- BorderAndShadowFragment
  KeyableSettingFragmentBase <|-- ColorAndFillFragment
  KeyableSettingFragmentBase <|-- ElementPropertiesFragment
  KeyableSettingFragmentBase <|-- SpeedKeyframeFragment
  KeyableSettingFragmentBase <|-- VolumeEditFragment
  KeyableSettingFragmentBase <|-- EffectsFragment
  KeyableSettingFragmentBase <|-- LiveShapeFragment
  KeyableSettingFragmentBase <|-- MoveTransformFragment
  Fragment <|-- AnimationCurveFragment
  Fragment <|-- EditPointsFragment
  Fragment <|-- TextEditFragment
  Fragment <|-- DrawingFragment
  Fragment <|-- ElementEditFragment
  Fragment <|-- ElementActionBarFragment
  Fragment <|-- ProjectSettingsFragment
  Fragment <|-- ActionBarFragments
```

| Role | Obfuscated | Base | Notes |
|---|---|---|---|
| `SettingFragmentBase` | `f0P/AbstractC13955Ny` | `f0P/AbstractC14272sK` (Hilt base) | Tab strip, back button, overflow, content host. Layout `0x7f0d00cf`. **Confirmed** (SMAP, `:35`). |
| `KeyableSettingFragmentBase` | `f0P/AbstractC13952NO` | `SettingFragmentBase` | Adds the keyframe button, the easing button, the "Animators" tab and the animator settings sub-panel. **Confirmed** (`:72`). |
| Hilt bases | `AbstractC14272sK`, `AbstractC13899HD`, `AbstractC13953Nb`, `AbstractC14130cX`, `AbstractC14140dC`, `AbstractC14277t5`, `AbstractC14283tM`, `bcg`, `fGM`, plus `activities/edit/fragments/AbstractC7738j` (EffectsFragment), `AbstractC7739n` (LiveShapeFragment), `AbstractC7740w6` (MoveTransformFragment) | `Fragment` | Generated `Hilt_*` classes. Each has `ContextWrapper`, `componentManager()` and `inject()`, which calls the matching injector interface (`GFb`, `H5j`, `hzB`, `tUY`, `OQ5`, `InterfaceC13981R8`, `InterfaceC14098Yn`, `InterfaceC14152eF`, `InterfaceC14164fc`, `InterfaceC14211m`, `InterfaceC14323xM`, `InterfaceC14347zU`). **Confirmed** (`AbstractC14272sK.java:1-113`). |
| MembersInjectors | `AbstractC13856CR`, `AbstractC13922Jr`, `AbstractC13935Lj`, `AbstractC14004T9`, `AbstractC14183iF`, `AbstractC14228nW`, `AbstractC14311w8`, `AbstractC14324xS`, `bQd`, `cQd`, `Dqm`, `hMB` | n/a | Field setters for `eventLogger`, `iapManager` (`kgE.fuX`), `crisperManager` (`xAo.I28`), `getAlightSettingsUseCase`, `featureUnlockManager` (`p154Q.fuX`), `newFeatureManager` (`p208WK.I28`) and `injet`. **Confirmed**. |

### 1.2 `SettingFragmentBase` shell (layout `0x7f0d00cf`)

View ids (`apktool/res/layout/APKTOOL_RENAMED_0x7f0d00cf.xml`): `settingsTab1..4` (tab buttons), `settingsTab5` (keyframe button), `easingCurve`, `overflow`, `backButton`, `tabContentView` / `singleTabContentView`, `multiTabAnimatorList` / `singleTabAnimatorList` (ListViews), `animatorSettingsHolder` / `singleTabAnimatorSettingsHolder`. **Confirmed**.

- **Tab descriptor** `SettingFragmentBase.j(tabId, icon, altTabId, altIcon, Integer iconOverride, boolean tint)` (`AbstractC13955Ny.java:71-151`). A tab can be a **toggle pair**: tapping an already-active tab switches to `altTabId`, and tapping again switches back. Move ↔ Pivot is the only pair (`:211-241`).
- `getTabs()` returns the panel's tabs. `getExtraTabs()` returns the extra `tab_animators` tab, which `KeyableSettingFragmentBase` adds when `supportsAnimation` is true (`AbstractC13952NO.java:88`, `:623`).
- The panel content layout (`getLayoutResource()`) is inflated into `tabContentView`, or into `singleTabContentView` when there is a single tab (`AbstractC13955Ny.java:378-385`).
- When `supportsAnimation` is true (`:344-376`):
  - `settingsTab5`: a click toggles the keyframe at the playhead (`mo71674FX`); a long-press runs "delete all keyframes" (`mo71671B`).
  - `easingCurve`: a click opens the easing editor (`mo71677J`).
  - `overflow`: shown if `showOverflow()` (`mo71706eF`).
- The back button pops the fragment back stack (`getParentFragmentManager().popBackStack()`, `:197-203`).
- `piY(SceneElement el)` is the abstract "refresh controls from element" hook. `nHg(el)` is the refresh entry point, which `KeyableSettingFragmentBase` extends.

### 1.3 `KeyableSettingFragmentBase`: keyframes and animators

Each panel declares `keyableSettings: List<KeyableSetting>`, where `KeyableSetting` (`f0P/C13882F8`) = `(animatorOf: AnimatorOf, lens: PropertyLens<SceneElement, Keyable<*>>, tabIds: Set<Int>)`. The lens is built from Kotlin property references through `com.alightcreative.lens` (`p401oA/C16142n`, `C16140aC`; see doc 05 glossary). `UhV()` filters the settings that apply to the current tab (`AbstractC13952NO.java:632`).

| Action | Trigger | Behaviour | Evidence |
|---|---|---|---|
| Refresh | `nHg(el)` | `activeKeyframeAtCurrentTime` is true if any current-tab keyable is keyed and has a keyframe whose frame (`frameNumberFromTime(start + kf.time·(end−start), fphs)`) equals the playhead frame. The keyframe button shows a filled or hollow icon. The animator ListView is rebound with an `Sis` adapter. | `:737-790` |
| Add keyframe | tap `settingsTab5` while not on a keyframe | Opens an undo batch. Fires the Crisper trigger `did_tap_add_keyframe_button` (`xAo/Dsr`), then on every current-tab keyable runs `copyAddingNewKeyframe(scene, el, fractionalTime(el, playhead))` (doc 06 §3.4). Logs `InterfaceC2793j.crp`. Calls `addKeyframeClickListener`, then closes the batch. | `:520-543`, `:324-336`, `:453-462` |
| Remove keyframe | tap `settingsTab5` while on a keyframe | `copyRemovingKeyframe` on the keyframe on the playhead frame, for each current-tab keyable. | `:200-222` |
| Delete all keyframes | long-press `settingsTab5`, only on a keyframe | Dialog "Delete all keyframes?" (Delete / Cancel), then `copyWithOnlyKeyframe` (keeps only the keyframe on this frame, which collapses the animation; doc 06 §3.4). | `:472-487`, `:283-307` |
| Easing editor | tap `easingCurve` | Needs at least one current-tab keyable with ≥2 keyframes. Otherwise it shows the "Keyframes Required" toast ("Before adjusting animation easing you must first create at least two keyframes"). Pushes `AnimationCurveFragment.newInstance(keyableRefs, disableNonSplittableEasing, disableOvershoot)` into `R.id.elementFragmentHolder`, adding it to the back stack. | `:570-598` |
| Button enablement | `HBN()` | The keyframe and easing buttons are disabled (alpha 0.15) when `keyableSettings` is empty. | `:187-197` |
| Add animator | "Animators" tab, then "+" row | `m71660RQ` lists `ALL_ANIMATORS` whose categories include one of the panel's `AnimatorOf` values in a `PopupWindow` (layout `0x7f0d0111` = icon + label). Picking one runs `copyAddingAnimator(keyable, info.makeInstance())` on the first lens for that category. | `:238-281`, `:338-353` |
| Animator settings | tap an animator row | `p0N` inflates `0x7f0d0057` (`animatorSettingsPanel`, header, `buttonDelete`, `animatorSettingsList`) with an animated clip-bounds reveal (200 ms). The list adapter is `p482yc/nKK` (animator parameter rows). Edits run `lens.set(el, newAnimator)`. Delete runs `lens.remove(el)`. | `:378-445`, `:355-365` |

**Undo:** every tap action is wrapped in one undo batch (`AbstractC1305C.xMQ(fragment)` = begin, `.mo7298n()` = end). See §1.5.

### 1.4 Canvas and timeline contracts implemented by panels

| Interface (`p482yc/`) | Method | Meaning | Implemented by |
|---|---|---|---|
| `QhI` | `int t()` | **EditModeProvider**: returns an `R.id.editmode_*` id that tells the canvas overlay which handles to draw and how to treat touches. | most panels (see the edit-mode table in §1.6) |
| `Buf` | `boolean n(PreviewMotionEvent)` | **CanvasTouchHandler**: the panel consumes touches on the preview. `InterfaceC17950a` gives the raw `MotionEvent`, the scene-space point and the pointer-`i` scene point. | ColorAndFill, Effects, BorderShadow, LiveShape, EditPoints, Drawing, ElementEdit, Text |
| `DAz` | `boolean onBackPressed()` | Back interception. | BorderShadow, VolumeEdit, ElementEdit |
| `tpM` | `List lenses()`, `int O()` | **KeyableProvider**: the timeline (`KeyframeView`, doc 12) shows keyframes of these lenses for the selected layer. | `KeyableSettingFragmentBase` (`:798-808`), EditPoints, AnimationCurve, ElementEdit |
| `InterfaceC17971g` | `gh()` | Playhead time changed: refresh. | KeyableSettingFragmentBase, AnimationCurve, ElementEdit |
| `InterfaceC17901H` | `nr()` | Scene changed: refresh. | SettingFragmentBase, ElementActionBar, Text, Drawing, ElementEdit, AnimationCurve, EditPoints |

### 1.5 How an edit reaches `SceneHolder` and undo

```mermaid
sequenceDiagram
  participant V as Control (slider/spinner/pad)
  participant F as Panel fragment
  participant H as Editor host (HW.I28 = EditActivity)
  participant SH as SceneHolder
  participant U as UndoManager (LdY)
  V->>F: onStartTrackingTouch
  F->>H: undoBatch = host.beginBatch()  (AbstractC1305C.xMQ)
  H->>U: beginBatch()
  loop each move
    V->>F: value
    F->>F: el' = lens.set(el, copyWithValueForTime(keyable, scene, el, fractionalTime(el, playhead), v))
    F->>SH: update(el')
    SH-->>H: subscribe(SceneHolderState) callback → panels refresh (nr/gh)
  end
  V->>F: onStopTrackingTouch
  F->>U: undoBatch.n()  (endBatch)
```

- **Host accessors** (`p076HW/AbstractC1305C.java`, Kotlin extensions on `Fragment`, `Activity` and `View`; the activity implements `HW.I28`):
  - `sceneHolder` = `m4621e` (`:330`)
  - `scene` = `m4626iF`
  - `selectedElement` = `nHg` (looks up `selection.directSelection` in the scene, `:433-448`)
  - `currentTime` (ms) = `WPU` (`:248`)
  - `currentFrame` = `m4620ck` (`:322`)
  - `frameStart` / `frameEnd` = `m4618Z` / `m4602Ik`
  - `fractionalTime` = `aYN`
  - `updateSelectedElement(fn)` = `m4597D` (`:54-64`)
  - `beginUndoBatch()` = `xMQ` (`:585`); when there is no host it returns the no-op batch `AbstractC2065Ml.n`.
- **`HW.I28` (EditorHost)** (`p076HW/I28.java`): `sceneHolder()`, `projectId()`, `beginBatch()`, `getCurrentTime()`, `getSelection()`, `seekTo/scroll(int)`, `showToast(String)`, `previewScale()`, `requestRender()`, `qie()`, `xMQ()` (thumbnail cache). **Inferred** names.
- **`SceneHolder`** (`scene/SceneHolder.java:28-82`): `update(el)`, `add(el, index)`, `remove`, `removeAll`, `duplicateAll`, `copyFrom(scene)`, `editNestedScene(id)`, `endEditingNestedScene()`, `selection`, `editMode: Int`, `editCategory`, `userPreviewMode`, `editingSerial`, `spoidEnv`, `subscribe`. Panels only call `update`, and `setSelection` / `setEditMode` through the canvas helpers.
- **UndoManager** (`LdY/AbstractC2065Ml.java`):
  - Snapshot-based. It has `undo`/`redo` deques of document states and stores large states as files in `filesDir/undo/`; files older than 3 h (10 800 000 ms) and unreferenced are swept (`:181-196`).
  - `beginBatch()` (`:289-293`) returns a `Ml` batch token.
  - `endBatch()` (`Ml.n`, `:105-113`) closes it, so every `update` inside one batch collapses into a single undo step.
  - It emits `canUndo`/`canRedo` changes to a listener (`:203-211`). **Confirmed** mechanics; snapshot granularity is **Inferred**. Full detail is in doc 11.
- **Batch conventions**: sliders open the batch on `onStartTrackingTouch` and close it on stop (BlendingOpacityFragment `f0P/C13939M5.java:197-209`, inner `w6` SeekBar listener at `:168`). Keypad entry opens it lazily on the first value and closes it when the keypad is dismissed (`C16607Ln`). `ControlPad` opens on ACTION_DOWN and closes on UP (`widget/ControlPad.java:566-618`). Discrete taps use begin + end around one update.
- **Writing keyed values**: panels never touch keyframes directly. They call `KeyableKt.copyWithValueForTime(keyable, scene, el, fractionalTime(el, playhead), v)`. That replaces the static value when the property is unkeyed, and otherwise edits or creates the keyframe on the playhead frame (doc 06 §3.4). This is why turning a keyframe "on" is a separate explicit action.
- **Numeric keypad**: tapping a numeric readout opens `NumericKeypadFragment` (`p428r/UGc`) as a fragment tagged `"NumericKeypad"` over `android.R.id.content`.
  - It gets a list of `KeypadField(value, default, min, max, label, flag)` (`p428r/C16627n`).
  - Its anchor rect is the `previewView` SurfaceView rect minus the status bar.
  - It calls back with `List<Float>`. The panel converts vectors and quaternions (`Quaternion.fromEulerAngles`), and slider/spinner values through `UserParameterKt.calcSliderTypeValueForSaving`.
  - Evidence: BlendingOpacityFragment keypad callback `Ml` (`jadx/sources/f0P/C13939M5.java:82-164`, lazy batch open at `:120-122`) and keypad launch `m71647Zn` (`f0P/C13939M5.java:238-266`, `"NumericKeypad"` at `:265`); ElementEditFragment's equivalent `Ml` callback (`f0P/C14280tC.java:86-164`, Quaternion at `:132-133`, `calcSliderTypeValueForSaving` at `:150-152`). **Confirmed**.
- **Colour edits**: panels launch `ColorPickerActivity` with `CURRENT_COLOR` and `COLOR_LENS` (a serialized lens string). On result, `AbstractC1305C.s7N` (`:518-546`) reads `NEW_COLOR` and `OLD_COLOR` and applies them through the lens, either keyed (`copyWithValueForTime`) or static. In ColorAndFill, request code 100 = keyed fill colour and 200/300 = gradient start/end (static) (`C14128cF.java:516-524`, `:721-735`).

### 1.6 Edit modes (`R.id.editmode_*` ids returned by `QhI.t()` or set on `SceneHolder.editMode`)

| Id | Used by | Canvas behaviour (**Inferred** from names and panels) |
|---|---|---|
| `editmode_hidden_selection` | BlendingOpacity, Camera, BorderShadow, MoveTransform (non-move tabs) | No selection box |
| `editmode_motion_path` / `editmode_motion_path_hidden_selection` | MoveTransform `tab_move` | Show the motion path of keyed location |
| `editmode_pivot` / `editmode_pivot_hidden_selection` | MoveTransform `tab_pivot` | Pivot handle |
| `editmode_live_shape`, `editmode_live_shape_handle` | LiveShape | Live-shape handles |
| `editmode_speedctl` | SpeedKeyframe | Speed overlay |
| `editmode_text`, `editmode_text_move`, `editmode_text_wrapwidth` | TextEdit | Caret, move and wrap-width handles |
| `editmode_outline_points` | EditPoints | Vector knots and handles |
| `editmode_spoid`, `editmode_spoid_drag` | ColorPickerWidget eyedropper, Drawing | Pick colour from the canvas |
| `editmode_gradient_endpoints` | ColorAndFill (gradient) | Draggable gradient start and end |
| `editmode_adjust_effectparam` | Effects | On-canvas point and orientation handles for effect params |
| `editmode_mixed`, `editmode_no_effects` | Drawing preview, preview mode | Onion-skin (50 %) and no-effects preview |
| `editmode_parent`, `editmode_parent_indirect` | Layer parenting picker | Highlight parent candidates |

---

## 2. Editor tool and menu tree

The main editor layout is `0x7f0d0022` (binding `SJ0/CN3`, used by `EditActivity`). Its regions are listed below; ids are from the layout XML.

| Region | Layout | Controls |
|---|---|---|
| Nav bar | `0x7f0d0026` | `exitToProjectList`, `projectTitle`, `editNestedNaviRecyclerView` (breadcrumbs for nested-scene editing), `editTimeView`, `projectSettings` (opens ProjectSettingsFragment), `share` (export, doc 20), `groupSettings` |
| Canvas | `0x7f0d0022` | `previewView` (SurfaceView), `buttonPixelMode`, `buttonGridMode`, `buttonSoloMode`, `buttonCameraMode`, `canvasZoomButtonHolder` (`0x7f0d0190`: zoom in, out and text), `buttonCanvasZoomMode`, `previewSwipeGuide` ("Swipe to Adjust"), `fullScreenPlayer` |
| Play bar | `0x7f0d0027` | `levelMeterView` (`LevelMeterView`), `buttonUndo`, `buttonRedo`, `buttonSkipBack`, `buttonPlay`, `buttonSkipFwd`, `buttonCopyPasteOverflow` (LayerCopyPasteMenuPopup, §2.3), `buttonBookmark`, `buttonPreviewMode` (`action_preview_normal` / `_no_effects` / `_mixed`) |
| Info bar | `0x7f0d0025` | Project time, offset time, six info slots |
| Timeline | in `0x7f0d0022` | `timeline`, `playheadTouchZone`, `timelineOverflowButton` (doc 12) |
| Add | `buttonAdd` + `addPopup` (`0x7f0d0024`) | §2.1 |
| Element panels | `elementFragmentHolder`, `elementLargeFragmentHolder` | §3 |
| Multi-select (canvas) | `selectOptionsBar` (`0x7f0d0029`) | §2.4 |
| Multi-select (timeline) | `selectBottomOptionsBar` (`0x7f0d0028`) | §2.4 |
| Add-mode top bar | `0x7f0d0023` | Undo, redo, play, add, close |

### 2.1 Add-element popup (`0x7f0d0024`, controller `AddPopupController` = `p482yc/C17947Y5`, actions `EditAddDelegate` = `activities/C7627VS`)

Tabs (`EditActivity.EnumC7492j` = `SHAPE, IMAGE_VIDEO, AUDIO, OBJECT, TEMPLATE`, `EditActivity.java:2581-2585`). Strings were decoded from the layout.

```
+ Add
├── Quick bar: [Freehand Drawing] [Vector Drawing] [Text]
│     Freehand → EditAddDelegate.XQ(): DrawingElement, event "add_layer_drawing"
│     Vector   → .v(): empty ShapeElement (vector outline), event "add_layer_vectordrawing"
│     Text     → .wTp(): TextElement(StyledText("", size, align, font "googlefonts?name=Roboto&weight=400")), FillType.COLOR, event "add_layer_text"
├── Shape (tabAddShape, ViewPager elementViewPager + tabDots)
│     items = non-deprecated LiveShapes (com.alightcreative.shapes.circle, pie, rect, roundrect, poly, star, plus,
│             multifoil, arc, arrow, wideline, triangle, quad, penta, callout.roundrect)
│           + 44 vector shapes (com.alightcreative.vector.circle, cloud, heart, … amtextlogo, amlogo)
│     → .nHg(ShapeOption): ShapeElement with LiveShapeRef(id, defaults) or the fitted SVG outline;
│       open outline ⇒ FillType.NONE, else COLOR; event "add_layer_shape" {id, live, closed}
├── Media (tabAddImageVideo): recent gallery grid by bucket ("All" + albums, nKK popup);
│     tap → .S(uri) image / .rV9(uri) video; "more" → MediaBrowser (request 11, extras projectFPS, projectId)
├── Audio (tabAddAudio): 2-row grid, recently used (≤3) first; tap previews with MediaPlayer;
│     add → .az(uri); "more" → AudioBrowserActivity (request 8)
├── Object / Element (tabAddObject)
│     Camera (TryIcon + membersBadge: premium) → .o(): CameraElement at (W/2,H/2,−zoom(60)),
│            focusDistance = zoom, … (doc 05 §6.7)
│     Null → .T(): NullObjectElement
│     Empty Group → .Z(): NestedSceneElement(empty scene)
│     Element / Project (addCompList): My Elements and projects → .N(uuid) / .s7N(projectId, packageId)
│            (events InterfaceC2793j.T(…, ELEMENT|TEMPLATE))
└── Template (tabAddTemplates, "New" badge)
```

Evidence: `AddPopupController` `:126-688`; EditAddDelegate public actions `jadx/sources/com/alightcreative/app/motion/activities/C7627VS.java:817-1214` (e.g. `XQ` freehand `:913-926`, `nHg` shape `:971-985`, `te` media list `:1094`, `wTp` text `:1199-1214`; earlier lambdas log `add_layer_video` `:190`, `add_layer_element`/`add_layer_project` `:381-389`, `add_layer_image` `:764`, `add_layer_audio` `:787`); the shape list is built in `EditActivity.java:3219-3301`; vector ids are in `p482yc/C17915Ln.java` (44 `C18000qf(id, svgPath)`); live shape ids are in `scene/liveshape/LiveShapeKt.java`. New elements are placed at the playhead (`AbstractC1305C.m4637ty` = playhead rounded to the frame start, or one frame earlier at the very end) and run to the project end or a default duration; then `p482yc/Qik.C17932j.n(activity, element)` is called on it; it most likely selects the element and opens its tool bar (**Inferred**). **Confirmed** for the factory calls; default durations are in the PairIP part of `C7627VS` (**Inferred**).

The media and audio permission gate (`miniBrowserStorageAccessNotice`) uses `CHm.AbstractC0306j.Ml` permission sets (doc 03).

### 2.2 Per-element tool bar: `ElementEditFragment` (`f0P/C14280tC`, layout `0x7f0d00c8`, 97 PairIP stubs)

The header is `ElementActionBarFragment` (§3.2). The body is a horizontal button strip:

| Button id | Label | Opens / does | Shown for (**Inferred** from the type switch `$EnumSwitchMapping$1` at `:184-206` and capabilities in doc 05 §4.2) |
|---|---|---|---|
| `buttonSpeedControl` (+arrow, "New" tag) | Speed | Inline `panelSpeedControl`: slider `speedControlSetting` (log scale, slow ↔ fast), `retimeExtendStart/ReduceStart/ReduceEnd/ExtendEnd` | Nested scenes and media. The readable lambda `w6` sets `endTime = start + (end−start)·(nestedSceneSpeedFactor/newSpeed)` (`:223-246`). |
| `buttonTrimLeft` / `buttonSplit` / `buttonTrimRight` | Trim start / Split / Trim end at playhead | Element timing ops | All |
| `buttonMoveOrExpandLeft/Right` | Move or expand to the playhead | Timing | All |
| `buttonAudio` (+image, cue) | Volume | `panelVolumeHolder` → `VolumeEditFragment` (enum `j.VOLUME`, `:167-178`) | Audio, video, nested |
| `buttonColorAndFill` | Color & Fill | ColorAndFillFragment | `hasFill` types |
| `buttonBorderAndShadow` | Border & Shadow | BorderAndShadowFragment | Visual |
| `buttonBlendingAndOpacity` | Blending & Opacity | BlendingOpacityFragment | Visual |
| `buttonMoveAndTransform` | Move & Transform | MoveTransformFragment | `hasTransform` |
| `buttonEditPoints` | Edit Points | EditPointsFragment (+ EditPointsActionBar) | Shape without a live shape |
| `buttonEditText` | Edit Text | TextEditFragment | Text |
| `buttonEditComp` | (Edit group) | `SceneHolder.editNestedScene(id)` | Scene |
| `buttonEditDrawing` | Edit Drawing | DrawingFragment (+ DrawingActionBar) | Drawing |
| `buttonEditCamera` | Camera Options | CameraOptionsFragment | Camera |
| `buttonEditLiveShape` | Edit Shape | LiveShapeFragment (+ LiveShapeActionBar) | Live shape |
| `buttonPresets` (+`presetAnimationView`, "New") | Presets | `PresetPreviewActivity` (§6.1) | Visual |
| `buttonEffects` | Effects | EffectsFragment | `hasVisualContent` |

It implements `Buf` (canvas touch: drag to move the element when no sub-panel is open, through `p482yc/C17909Ji` "shapeEditHelper") and `DAz`. It keeps `initialElementState` and `undoBatch`. **Inferred**: the bodies are PairIP.

### 2.3 Layer actions

**Element overflow menu** (ElementActionBarFragment `overflow`, built with `AlightMenu` = `widget/C8386Pl`; ids and labels decoded at `C14173gn.java:580-707`; `z2` = element is a Camera, `:774`):

| Item (condition) | Action id |
|---|---|
| Save to My Elements (not a Camera, not a linked scene) | `action_save_element` |
| Flip Horizontally / Flip Vertically (`hasTransform`) | `action_flip_horz` / `action_flip_vert` |
| Fit Composition Area / Fill Composition Area / Stretch to Composition Area (`hasTransform`, not a Camera) | `action_fit_screen` / `action_fill_screen` / `action_stretch_to_screen` |
| Fit to Composition Area (camera only) | `action_camera_to_fit_project` |
| Create or Release Clipping Mask (`hasVisualContent`) | sets `clippingMask` (doc 05 §6.3) |
| Convert to Outline (live shape, or text with experimental features on) | `action_convert_outline` |
| Ungroup (Scene, not linked) | `action_ungroup` |
| Recreate Linked Project (linked scene whose file is missing) | `action_recreate_linked_project` |
| Convert to Group (linked scene) | `action_convert_to_group` |
| Unlink (linked scene) | `action_unlink_element` |
| Extract Audio (`hasAnyVideo && hasAnyAudio`) | `action_extract_audio` |
| Media Info (Audio, or `FillType.MEDIA`) | `action_media_info` |

**Header actions** (ElementActionBarFragment, layout `0x7f0d00c7`):
- `navBack`.
- `elementLabel` (`SettingEditText`, rename; defaults to "(Unnamed Layer)").
- `layerParent`: opens a layer-picker popup (`widget/C8409V1`) for **layer parenting**. Null and Camera parents get special labels. Logs an event with a bundle. Sets `parent` (doc 05 §7). It has a `TryIcon` and a members badge.
- Tag colour row: the `ElementTag` colour list (`C14173gn.java:540-560`).
- `delete` → `EditActivity.rV9(action_delete_element)`.

**Setting header overflow** (`SettingActionBarFragment` = `f0P/C14348zf`, layout `0x7f0d00ce`): "Delete Layer", "Duplicate Layer", and the MoveTransform resets ("Reset Location", "Reset Pivot Point", "Reset Rotation", "Reset Scale", "Reset Skew", "Reset Transform").

**Copy / paste** (play bar `buttonCopyPasteOverflow`, `LayerCopyPasteMenuPopup` = `widget/xuv`). The menu item kinds are `Normal, Inline, Dropdown, Radio` (`xuv.java:489-497`). It holds copy/paste of an element and **Paste Style** with toggle chips (`widget/EnumC8407U4`): `ColorFill` "Paste Color & Fill", `BorderShadow`, `BlendingOpacity`, `MoveTransform`, `Text` "Paste Text Style", `Volume`, `Effects`, `Speed` (`xuv.java:1029-1235`). The selected set is persisted in `widget/h6y(pasteOpt)`. The id is `action_paste_layer_style`. **Confirmed** labels.

### 2.4 Multi-select bars

- **Canvas multi-select** (`0x7f0d0029`):
  - `buttonGroupSelected` (Group), `buttonGroupAndMask` (`action_group_mask`), `buttonGroupAndExclude` (`action_group_exclude`), `buttonDeleteSelected`.
  - Screen align: left, centre-horizontal, right, top, centre-vertical, bottom.
  - Distribute: vertical, horizontal (`action_align_*`, `action_distribute_*`).
  - `cancelSelectMode`.
- **Timeline multi-select** (`0x7f0d0028`):
  - `buttonMultiTrimLeft`, `buttonMultiSplit`, `buttonMultiTrimRight`.
  - Expand end/start (`action_multi_expand_end/start`), move to right/left (`action_multi_move_to_right/left`).
  - Align left/right in time (`action_align_starttime/endtime`), distribute in time (`action_distribute_time`).

These handlers are in `EditActivity` (PairIP; doc 11).

### 2.5 Other action ids declared in `R.id` (`res/values/ids.xml`) relevant to the editor

`action_add_{arrow,audio,circle,group,image,pie,polygon,square,star,text,triangle,vector,video}` (legacy add menu ids; current UI uses the popup above), `action_split`, `action_trim_{start,end,split,entire_project}`, `action_time_remapping`, `action_select_all`, `action_clear_selection`, `action_copy_element`, `action_paste_element`, `action_duplicate_element`, `action_rename_element`, `action_edit_element_props`, `action_edit_original_element`, `action_edit_missing_original_element`, `action_edit_nested_comp`, `action_edit_points`, `action_edit_text`, `action_edit_drawing`, `action_edit_liveshape`, `action_effects`, `action_color_and_fill`, `action_border_style`, `action_blending_opacity`, `action_move_and_transform`, `action_camera_options`, `action_presets`, `action_save_preset`, `action_share_preset`, `action_export_{video,gif,image_sequence,png_seq,jpeg_seq,current_frame_png,xml,xml_embed}`, `action_fullscreen_preview`, `action_copy_curve`, `action_paste_curve`, `action_paste_curve_to_all_keyframe`, `action_copy_premium_curve`, `action_reset_*`. **Confirmed** (declared); use sites are mostly in PairIP code.

---

## 3. Panel catalogue

Layout ids are `0x7f0d….` in `apktool/res/layout/APKTOOL_RENAMED_<id>.xml`.

### 3.1 Panel → layout → binding map

| Kotlin name | Obfuscated | Base | Layout (binding) | Analytics event on attach |
|---|---|---|---|---|
| SettingFragmentBase | `AbstractC13955Ny` | Fragment | `00cf` (`SJ0/Qik`) | n/a |
| KeyableSettingFragmentBase | `AbstractC13952NO` | SettingFragmentBase | `0057` animator settings (`SJ0/C2918Md`), `0111` animator menu row, `017a` animator list (`SJ0/C2946a`) | n/a |
| BlendingOpacityFragment | `C13939M5` | Keyable… | `00bd` (`SJ0/C2966lS`) | `edit_blending_opacity` (`:328`) |
| MoveTransformFragment | `C14233oC` | Keyable… | `00cc` (`SJ0/C2932S`) | `edit_move_and_transform` (`:2117`), `adjust_z` |
| ColorAndFillFragment | `C14128cF` | Keyable… | `00c0` (`SJ0/mrQ`) | `edit_color_and_fill` (`:789`) |
| BorderAndShadowFragment | `C14014V` | Keyable… | `00be` stroke, `0060` border row, plus UserParameter rows | `edit_border_and_shadow` (`:4198`) |
| CameraOptionsFragment | `C13901I` | Keyable… | `00bf` (`SJ0/Pmq`) plus rows | `camera_edit_focusblur`, `camera_edit_fog` |
| EffectsFragment | `C14104ZJ` | Keyable… (`AbstractC7738j`) | `00c6` (`SJ0/FPL`), `0091` add row, `0092` effect row, rows `0099`–`00a4` | n/a (PairIP) |
| LiveShapeFragment | `C14237oU` | Keyable… (`AbstractC7739n`) | `00ca` (`SJ0/C2952dT`) plus rows | `edit_live_shape` (`:3275`) |
| ElementPropertiesFragment | `C14200kI` | Keyable… | `00c9` (`SJ0/L0y`) plus rows | `edit_effects` (`:664`, sic) |
| SpeedKeyframeFragment | `YSR` | Keyable… | `00d0` (`SJ0/z3w`) | `time_remapping` (`:463`) |
| VolumeEditFragment | `mnr` | Keyable… | `00d2` shell, `00d3` (`SJ0/HcS`) | `edit_volume` (`:467`) |
| AnimationCurveFragment | `C13965P` | Fragment | `00bb` (`SJ0/h6y`) | n/a |
| EditPointsFragment | `Wqz` | Fragment | `00c3` (`SJ0/C2922N`) | n/a |
| EditPointsActionBarFragment | `C14166fi` | Fragment | `00c4` (`SJ0/C2908IG`) | n/a |
| TextEditFragment | `mAi` | Fragment | `0089` (`SJ0/C2912KH`), `00d1` edit text (`SJ0/C2924OA`), font rows `013a–013c` | `text_size`, `text_font_spinner`, `text_font_change`, `text_align` |
| DrawingFragment | `J2L` | Fragment | `00c1` (`SJ0/C2928Pp`) | `edit_drawing` (`:429`) |
| DrawingActionBarFragment | `Iuj` | Fragment | `00c2` (`SJ0/C2960i`) | n/a |
| LiveShapeActionBarFragment | `SAy` | Fragment | `00cb` (`SJ0/AZy`) | n/a |
| SettingActionBarFragment | `C14348zf` | Fragment | `00ce` (`SJ0/C2939V`) | n/a |
| ElementPropertiesActionBar | `C14023WG` | Fragment | `00ce` (`SJ0/C2939V`), title "Element Properties" | n/a |
| ElementActionBarFragment | `C14173gn` | Fragment | `00c7` (`SJ0/C2943Y5`) | n/a |
| ElementEditFragment | `C14280tC` | Fragment | `00c8` (`SJ0/nSC`) | n/a (PairIP) |
| ProjectSettingsFragment | `C14185iP` | Fragment | `0197` (`SJ0/Kk1`) | n/a (PairIP) |

### 3.2 Shared parameter-row renderer (Effects, LiveShape, ElementProperties, Camera, BorderShadow)

These panels render `UserParameter` lists (doc 09 §4) in a RecyclerView. The view type is chosen by parameter class (`EffectsFragment` adapter `getItemViewType`, `C14104ZJ.java:5332-5370`; the other panels have the same switch at `C14237oU.java:2803`, `C14200kI.java:359`, `C13901I.java:1316`, `C14014V.java:2459`):

| `UserParameter` | Row layout | Controls |
|---|---|---|
| `Color` | `0099` | Label, `keyframeIndicator`, `ColorView` swatch → ColorPickerActivity |
| `HueDisc`, `HueRing` | `009a` | Up to 4 labels and values (A–D) with keyframe indicators, `HueDiscView`, `YBiasView` (colour-grading wheel) |
| `Orientation` | `009b` | `pointSpinner` (`ValueSpinner`), X/Y/Z values (Euler → `Quaternion.fromEulerAngles`) |
| `Point` | `009c` | `pointSpinner`, X/Y values, plus on-canvas drag through `editmode_adjust_effectparam` |
| `Selector` | `009d` | Up to 7 `selectorChoice` buttons or a dropdown (`SelectorStyle`) |
| `Slider` | `009e` | `AlightSlider` + value text |
| `Spinner`, `FloatValue`, `Angle` | `009f` | `ValueSpinner` + value + aux + `guideValue` |
| `StaticText` (style SECTION) | `00a0` | Section header with expand arrow and `sectionActiveSwitch`. A section followed by a Switch is merged into the header. |
| `StaticText` (other styles) | `00a1` | Tip icon + text |
| `Switch` | `00a2` | `propertySwitch` |
| (text value) | `00a3` | `textPropValue` |
| `XYZ` | `00a4` | `pointSpinner` + X/Y/Z values |

Each keyable row shows a `keyframeIndicator`. It is filled when the parameter has a keyframe on the playhead frame, and tapping it toggles that keyframe on that single parameter (per-row equivalent of §1.3). Rows disabled by `enableTargets` (doc 09 §4.1) are hidden. **Confirmed** (layouts, `getItemViewType`); indicator behaviour **Inferred** from ids and from the `copyAddingNewKeyframe`/`copyRemovingKeyframe` call sites in Effects (PairIP) and LiveShape.

### 3.3 Panel details

#### BlendingOpacityFragment (`C13939M5`)
- **Edits:** `transform.opacity` (keyable, `AnimatorOf.Opacity`) and `blendingMode` (doc 05 §6.1, §6.3).
- **Controls:**
  - `opacitySlider`: a SeekBar with max 512, so value = progress/512. Each change runs `update(el.copy(transform = transform.copy(opacity = copyWithValueForTime(...))))` (`:178-205`, `:360-366`).
  - `opacityValue` shows "NN%". Tapping it opens the keypad, range 0–100 (`:236-266`).
  - `blendModes` is a RecyclerView of `BlendModeCategoryAdapter` (`f0P/LEl`, row `005f`: category header, expand icon, selected mode, check, nested list of `BlendModeAdapter` `C14223mz`, row `005e`).
- **Categories** (`f0P/YzO`): Normal → NORMAL; Darken → MULTIPLY, DARKEN, DARKER_COLOR, COLOR_BURN, LINEAR_BURN; Lighten → SCREEN, LIGHTEN, LIGHTER_COLOR, COLOR_DODGE, LINEAR_DODGE; Contrast → OVERLAY, SOFT_LIGHT, HARD_LIGHT, SOFT_OVERLAY, VIVID_LIGHT, LINEAR_LIGHT, PIN_LIGHT; Difference → DIFF, EXCLUSION, SUBTRACT, DIVIDE; Color → HUE, SATURATION, COLOR, LUMINANCE; Mask → MASK, EXCLUDE. Choosing a mode runs `updateSelectedElement { el.copy(blendingMode = m) }` (blend mode is not keyable) (`:282-302`). **Confirmed**.
- **Edit mode:** `editmode_hidden_selection`.

#### MoveTransformFragment (`C14233oC`, `MoveTransformFragment.kt`)
- **Tabs:** Move ⇄ Pivot (toggle pair), Rotate, Scale, Skew. Skew is omitted for cameras (`:1948-1952`).
- **Keyable settings** (`:2005-2100`): Location (`transform.location`); Rotate (`transform.rotation`); Scale (`transform.scale`, or `cameraProperties.fov` for a camera, so "scale" is zoom); Skew (`transform.skew`); Pivot (`transform.pivot`, not for cameras). The `tabIds` restrict each to its tab.
- **Controls** (layout `00cc`):
  - `trackpad` (`ControlPad`): relative drag moves location ("Swipe here to move layer"). Edge-zone taps nudge 1 unit (§4).
  - `trackpadZGuidUp/Down`: Z adjust ("Swipe here to adjust Z position"; logs `adjust_z`, `:1515`).
  - `pivotPad` ("Swipe here to move pivot point").
  - `rotatePad` (`RotateView` dial; `setOnAngleChangedListener`, `:2207`).
  - `locationX/Y/Z` numeric readouts → keypad.
  - `elementWidth`/`elementHeight` with `elementLink` (aspect lock). The scale tab shows Width and Height in px and converts them to scale through bounds.
  - Skew: X SKEW / Y SKEW spinners.
  - The camera variant shows "Camera: Zoom %.1f, View Angle %.1fº" (`:1043-1095`).
- **Snapping:** `SameSizeGuideHelper` (`f0P/D9M`) collects the width and height of every other element's bounds at this time. While resizing it shows guides where the size matches another element within 0.01 px (`BOTH`) or exactly (`X`/`Y`). Guides are `b1P` snap-guide objects pushed to `SceneSelection.snapGuides` (`D9M.java:124-240`). The location pad uses `ControlPad.snapX/snapY` tree maps (see §4).
- **Overflow:** Reset Location, Pivot, Rotation, Scale, Skew or Transform for the current tab (`:1905-1932`).
- **Edit mode:** tab_move → `editmode_motion_path`; tab_pivot → `editmode_pivot_hidden_selection`; otherwise `editmode_hidden_selection` (`:1855-1865`, `:2433-2440`).

#### ColorAndFillFragment (`C14128cF`)
- **Edits:** `fillType`, `fillColor` (keyable, `AnimatorOf.Color`, only when `fillType==COLOR`, `:625-646`), `fillGradient` (GradientFill: type, start and end colour, start and end location), `fillImage`/`fillVideo` (media fill) and texture crop mode (doc 05 §6.2).
- **Controls** (`00c0`):
  - Fill-type buttons `btn_none`, `btn_fill`, `btn_gradation`, `btn_media`, `btn_intrinsic` (`FillType.NONE/COLOR/GRADIENT/MEDIA/INTRINSIC`).
  - Inline `ColorPickerWidget` (`color_picker`).
  - Gradient: `gradation_type1..3` = `GradientType.LINEAR/RADIAL/SWEEP`, `GradationBar` with `color_start`/`color_end` swatches (request codes 200/300).
  - Media: `selected_media`, `media_title` ("Select media" or "(Media not found)"), crop buttons Fill/Fit/Stretch = `TextureCropMode.FILL/FIT/STRETCH` (`:440-443`).
- **Canvas:** implements `Buf`. In gradient mode it hit-tests the start and end points (bounds-relative, `:655-700`) and drags them inside one undo batch (`editmode_gradient_endpoints`).
- **Media fill:** `MediaBrowser` with `MediaFillMode`. The result (`selectedUri`, `mediaType`) goes through `MediaOrientationUpdaterKt.withUpdatedMediaFillOf(scene, el, uri, type, probe)` (`:721-760`).

#### BorderAndShadowFragment (`C14014V`)
- **Tabs:** `tab_stroke`, `tab_borders`, `tab_shadow` (`:3853`). Data is `stroke`, `borders` and `shadow`: `KeyableEdgeDecoration` (doc 05 §6.4).
- **Stroke tab** (`00be`):
  - Colour switch and swatch.
  - Width spinner: `AnimatorOf.Thickness` on stroke width, `AnimatorOf.Color` on stroke colour.
  - Cap selector Butt/Round/Square (`StrokeCap.B/R/S`) and join selector Bevel/Round/Miter.
  - Start and end shape pickers (`EndStyleRecyclerAdapter` `C14253q9`, row `0083`) over `StrokeEnd` {None, Arrow, FilledArrow, HollowArrow, Diamond, FilledDiamond, Square, FilledSquare, FilledCircle, HollowCircle, FilledTeardrop, HollowTeardrop, TLine}, plus end size.
- **Borders tab:**
  - A list of border rows (`0060`: cue, size, `CircleColorView`, type, grip). "Add Border" appends one.
  - Each row cycles direction "Inside" / "Center" / "Outside" (`EdgeDecorationDirection.INSIDE/CENTERED/OUTSIDE`).
  - Drag the grip to reorder (`ItemTouchHelper`).
- **Shadow tab:** UserParameter-style rows. Offset is `AnimatorOf.Location`, opacity `AnimatorOf.Opacity`, and colour plus blur use Thickness/Color. The labels α/β/γ appear for angle components.

#### CameraOptionsFragment (`C13901I`)
- **Tabs:** `tab_camera_view`, `tab_camera_focus_blur`, `tab_camera_fog` (`:1891`).
- **View tab:** `perspectiveButton` toggles `CameraType.Perspective/Orthographic`; `cameraAngleSpinner` (fov, keyable); `cameraZoomSpinner` (zoom = `calcCameraZoom(fov)`); `CameraViewPerspective` diagram.
- **Focus blur tab:** `focusBlurSwitch` (`focusBlurEnabled`). Rows "Focus Distance", "Depth of Field", "Blur Strength" (keyable `focusDistance`, `focusDepthOfField`, `focusBlurStrength`).
- **Fog tab:** `fogSwitch`. Rows: colour (`fogColor`, `AnimatorOf.Color`), "Near Distance" (`fogNearZ`), "Far Distance" (`fogFarZ`). Fields are in doc 05 §6.7.

#### EffectsFragment (`C14104ZJ`, 6114 lines, 110 PairIP stubs)
- **Edits:** `visualEffects: Map<Long, KeyableVisualEffectRef>` and `visualEffectOrder` (doc 05 §6.11), and each effect's parameter values.
- **Layout `00c6`:** `effectList` (effect stack, adapter `C13991SF`: rows `0092` = name, premium badge or lock, `effectVisibility` eye toggle, `grip`; and add row `0091` "+ title") and `effectSettingsHolder` (header `settingsEffectName`, `buttonFxOverflow`, `buttonDelete`, `effectSettingsList` with the rows of §3.2).
- **Flow:**
  - "+" opens `EffectBrowserActivity` through an `ActivityResult` launcher.
  - The result (`effectId`, `presetCode`) → `m72160iV(effect, preset)` inserts a new `KeyableVisualEffectRef` with defaults or preset values (`adjustForTiming`, doc 09 §9.4).
  - Tapping a row expands its settings with a clip-rect animation.
  - Dragging the grip reorders `visualEffectOrder`.
  - The eye toggles the effect's `hidden` state.
  - Point and orientation params can be dragged on canvas (`sFO(dx, dy, orientation, inverted)`).
  - Effect affinity filters the list (`m72126WH(effectTypes, layerAffinity)`).
- **Signatures and events:** stubbed method signatures are listed at `:5828-6113`. Premium effects are checked against `iapManager` and `featureUnlockManager`. **Inferred** (stubs).

#### LiveShapeFragment (`C14237oU`)
- **Edits:** `liveShape: LiveShapeRef` parameters (doc 05 §6.10) through the shared row renderer (`00ca shapeSettingsList`). `AnimatorOf` categories Color, Float, Location and Orientation are offered for the respective param types.
- **Edit mode:** `editmode_live_shape`; on-canvas handles go through `Buf`.
- **Header:** `LiveShapeActionBarFragment` (`SAy`, `00cb`) has toggles `sizeKeepRatio` ("Aspect Ratio Locked" ⇄ "Resize Freely") and `sizeFromCenter` ("Size from center" ⇄ "Size from edge").

#### ElementPropertiesFragment (`C14200kI`)
- **Edits:** `SceneElement.userElementParamValues` for the `ElementProperty` list published by a nested scene's or "My Element"'s root (`nestedScene.…`). The values are typed float/colour/quat/string.
- **Buttons:** "Edit original Element" / "Edit original project" (`editOriginButton`) and "Convert to Group" (`convertToGroupButton`).
- **Header:** `C14023WG`, titled "Element Properties".

#### SpeedKeyframeFragment (`YSR`)
- **Edits:** `speedMap` (keyable float, doc 06 §8) through `SpeedComputationKt.speedValueAtTime`.
- **Controls:** `speedControlSetting` (`AlightSlider`, log-ish mapping with constants 0.35, 1000) and `retimeExtend/Reduce Start/End`. Long-press "Delete all keyframes?".
- **Edit mode:** `editmode_speedctl`.
- **Helpers:** `AbstractC14242p4` (`speedValue` update, keyframe-at-time lookup, keyframe equality).

#### VolumeEditFragment (`mnr`)
- **Edits:** `gain` (keyable, `AnimatorOf.Gain`).
- **Layout:** `00d3`: `gainSlider`, `gainValue`, "This layer has no audio" when there is no audio. It is hosted in `volumeFragHolder` of shell `00d2`. It implements `DAz` (back closes it).

#### AnimationCurveFragment (`C13965P`, 1879 lines)
- **Args:** `keyableRefs: String[]` (serialized lenses), `disableNonSplittableEasing`, `disableOvershoot` (`:202-214`).
- **Layout `00bb`:** easing type buttons Bezier / Bounce / Steps / Custom. Bounce and Steps carry a `TryIcon` (premium trial). There are 4 preset curve slots `curve0..3` with `EasingCurveView` thumbnails (Linear, `CubicBezierEasing.EASE_IN`, `EASE_OUT`, `EASE_IN_OUT`), a large `EasingCurveView` for dragging Bézier handles, and `backButton`.
- **Behaviour:**
  - Applies the easing to the keyframe segment at the playhead through `copyWithEasingForTime`, or to all keyframes through `copyWithEasingToAllKeyframe`.
  - Supports `BezierEasing`, `CubicBezierEasing`, `LinearEasing`, `StepEasing`, `BounceEasing`, `ElasticEasing`, `ElasticStepEasing`, `CyclicEasing`, `RandomEasing`, `AdvancedEasing`, `SplittableEasing` (doc 06 §4).
- **Overflow:** "Copy Curve", "Paste Curve", "Paste Curve to All Keyframes", "Enable/Disable Overshoot". The clipboard is `EasingUtilsKt.easingFromSerializedString`. There is a premium copy variant `action_copy_premium_curve`.
- **Gating:** `showedTrialPopup` and `iapManager`.

#### EditPointsFragment (`Wqz`, 4640 lines) and EditPointsActionBarFragment (`C14166fi`)
- **Edits:** `outline` (`KeyableCompoundCubicBSpline`, doc 05 §6.9), per knot `CBKnot.p/curveIn/curveOut`, with `ControlHandle` ∈ {MAIN, IN, OUT, CURVE_OUT}.
- **Controls** (`00c3`):
  - `outlineScroller` (`OutlineScrollerView`, a horizontal strip of knots).
  - `buttonCurveType` (corner/smooth).
  - `buttonAddRemoveCtrlPoint`, `addRemoveKeyframeButton`, `editEasingButton`, `keyingOverflow`.
  - `movePointTrackpad` with corner nudges ("Swipe to move point", "Swipe to add a new point", "Swipe here to position next point, then tap here to place it").
  - `prevContour`/`nextContour` ("Add Contour", "Contour %d").
- **Keyframes:** the outline is keyable as a whole. It uses `copyWithComputedOptionalValueForTime`, `copyAddingNewKeyframe` and `copyRemovingKeyframe` on the outline keyable.
- **Header** (`00c4`): `prevOutlineButton`, `nextOutlineButton`, mode toggle `modeEditKeyframes` / `modeEditPoints`.

#### TextEditFragment (`mAi`)
- **Edits:** `text: StyledText` (text, fontSize, align, font, wrapWidth; doc 05 §6.8), and `fillColor` for the text colour.
- **Controls** (`0089`):
  - `editText` (`EditTextEx` with selection listener, in layout `00d1`).
  - `buttonTextAlign` cycles LEFT/CENTER/RIGHT/JUSTIFY (`text_align`).
  - `fontSpinner` opens a popup list (`ydh` adapter, rows `013a–013c`) with `fontViewAll` → `FontBrowserActivity` (result `selectedFont`, `:1186`).
  - `sizeSpinner` opens a popup slider (`sizePopupSlider`, `text_size`).
  - `textColorSwatch` → inline `textEditColorPicker`.
- **Edit modes:** `editmode_text` / `_move` / `_wrapwidth`.

#### DrawingFragment (`J2L`) and DrawingActionBarFragment (`Iuj`)
- **Edits:** `drawing.strokes` (doc 05 §6.12).
- **Tools:** `toolPen`, `toolBrush`, `toolFilled`, `toolEraser` = `DrawingTool.PEN/BRUSH/FILL/ERASER`. Also `color_picker` (`ColorPickerWidget`, with eyedropper → `editmode_spoid`) and `strokeWidthSlider`.
- **Canvas:** `Buf` collects touch points into strokes.
- **Preview menu:** "Preview: Final Result", "Preview: 50% Transparent", "Preview: Without Effects" (`editmode_mixed`, `editmode_no_effects`).

#### ProjectSettingsFragment (`C14185iP`, 108 PairIP stubs)
- **Layout `0197`:**
  - Aspect presets `aspect16x9`, `9x16`, `4x5`, `1x1`, `4x3`, `Custom`, each with `d0`/`d1` variants.
  - `widthField`/`heightField` + `buttonSizeLink`.
  - `resolutionSpinner` (`resolutionIntList`), `frameRateSpinner`.
  - `bgColorSpinner` + `bgColorSwatch` (`bgColorOptions`).
  - `precomposeSpinner` (`PrecomposeType`), `retimingSpinner` (`ReTimingMethod`).
  - When editing a nested scene (`isEditingNestedScene`): `groupWidth/Height`, `groupBg`, `groupPrecompose`, `groupRetiming`.
  - `timerTextView` (edit time).
- **Edits** `Scene` fields (doc 05 §2, §3). **Inferred** (stubs).

---

## 4. Custom views (`com/alightcreative/widget/`, 55 files)

| View (obf) | Lines | Role and behaviour | Conf. |
|---|---|---|---|
| `AlightSlider` | 1019 | Slider (H or V). Fields: `minValue`, `maxValue`, `value`, `stepSize`, `originValue` (fill from origin), `logScale`, `tickMarkValues`, `snapValues` with `snapMargin`, `onValueChangeFromUser`, start/stop tracking callbacks, `touchSlop`. | C |
| `ValueSpinner` | 1094 | Infinite "jog wheel" with ticks (H or V orientation, display `curve` NONE/LEFT/RIGHT). Scroll with fling-settle (`_flingSettling`). Callbacks `onSpin(delta)` and `onSpinAbs(pos)`, optional `minValue/maxValue` with `limitRange`, `majorTickInterval`, `snapTickColor`, `brightMarks`. Gesture helper `eZk` (formats values; a tap opens the keypad). | C |
| `ControlPad` | 638 | Relative-drag trackpad. Smoothed speed `damp = 0.65·damp + 0.35·|d|/dt`; with the `controlpadAccel` preference, delta × clamp((damp/600)^1.1, 0.5, 2.5). With `compensateForElementTransform`, the delta is rotated by −rotation and divided by scale. The accumulated offset passes through `snapX/snapY` floor-entry maps (threshold 25 px default) and publishes matched `SnapGuide`s to `SceneSelection`. `motionHandler(scene, el, offset)` returns the new element. Taps (< tap timeout, < 20 px) in an outer quarter nudge ±1 unit (`ControlPad.java:225-300`, `379-420`, `540-620`). One undo batch per gesture. | C |
| `RotateView` | 469 | Rotation dial: `_angle`, `minAngle`/`maxAngle`, `increment`, grip, text badge, `showKeypadListener`. | C |
| `EasingCurveView` | 791 | Bézier easing editor: draggable control points, `allowOvershoot` grid, `otherEasings` overlay, `onValueChange`. | C |
| `HueDiscView`, `YBiasView` | 282/237 | Colour-grading disc (hue + amount) and Y-bias slider. Double-tap resets. | C |
| `HuePicker`, `HueRingView`, `SaturationValuePicker`, `AlphaValuePicker` | 331/499/222/238 | Colour picker parts: angle snapping in the hue ring, SV square, alpha strip with checkerboard. | C |
| `CameraViewPerspective` | 89 | Perspective or ortho diagram. | C |
| `LevelMeterView` | 128 | Audio level meter in the play bar (12 PairIP stubs). | C |
| `OutlineTextView` | 59 | TextView with an outline stroke. | C |
| `RecyclerViewEx` | 329 | RecyclerView with pinch (scale detector) and long-press interception (timeline lists). | C |
| `SettingEditText`, `EditTextEx` | 36/33 | Edit texts: commit on IME action; selection-change listener. | C |
| `KeyframeView`, `ThumbnailView`, `AudioThumbnailView`, `TimelineBackgroundView`, `TimelineSimpleHighlightView`, `ThumbnailTimelineHighlightView`, `TimelineTrimmingBarView`, `TimelineVerticalBarView` (+ bases `AbstractC8423dT`, `gnv`) | n/a | Timeline visuals; see doc 12. | n/a |
| `C8386Pl` | 880 | **AlightMenu** popup: groups, item builder `InterfaceC8389QJ` (`xMQ(id)`, icon, `mo52752Uo()` = disabled, click), menu builder `InterfaceC8424eO` (`O(label, fn)`, divider `Uo()`, width `n(px)`). Items gated by `iapManager`. | C |
| `C8463z` | 253 | AlightMenuItem (type, drawable, flags, label, action, submenu). | C |
| `nKK` | 922 | Simple dropdown/popup list (`ck(label,…,onClick)`, `X(width)`, `N(anchor)`), used for bucket and album pickers. | C |
| `xuv` | 1281 | LayerCopyPasteMenuPopup (§2.3). | C |
| `C8409V1` | 346 | Layer list popup for the parent picker (thumbnails through `SceneThumbnailMaker`). | C |
| `fuX` | 472 | Dialog builder (title, items, listeners). | C |
| `EnumC8407U4`, `h6y` | 123/36 | Paste-style options enum and set. | C |
| `oXP`, `EnumC8377Md` | n/a | Small enums (menu item style; slider orientation). | I |
| `C8384OU`, `LEl`, `AbstractC8445p` | n/a | Haptic helper (Vibrator / VibratorManager). | C |
| `AbstractC8436lS` | 22 | RecyclerView forEach helper. | C |
| `AbstractC8359D` | 27 | Feature flag check. | I |
| `l3D`, `nSC`, `psW`, `l4Z`, `AbstractC8382O`, `AbstractC8438mz`, `crp`, `DAz`, `C8454u`, `RunnableC8354CM` | small | Synthetic lambdas and listener stubs for the menus above. | C |

Editor widgets outside `widget/`:
- `activities/edit/widgets/ColorPickerWidget` (1022): the inline picker. It supports wheel, sliders, palette and image tabs, HSV and RGB, alpha toggle, eyedropper (`spoidEventListener`, `editmode_spoid`), clipboard copy/paste of hex, and palette editing. Events: `colorpicker_button_mini`, `_palette`, `_eyedropper`, `_toggle_alpha`, `_copypaste`, `_addcolor`. It holds its own `undoBatch`.
- `GradientSlider`, `GradationBar`, `ColorView`, `CircleColorView` (swatches), `TryIcon` (premium "try" badge).

---

## 5. Satellite activities

### 5.1 ColorPickerActivity (`activities/ColorPickerActivity.java`, 1349 lines)

- **Extras:** in `CURRENT_COLOR`, `COLOR_LENS`, `ALLOW_ALPHA`; out `NEW_COLOR`, `OLD_COLOR`, `COLOR_LENS`, `CHANGED_COLOR`.
- **Tabs:** `tab_color_wheel`, `tab_color_sliders` (RGB/HSV), `tab_color_palette`, `tab_color_image`.
- **Palette:** user palettes are editable ("palette_edit_add_color", "palette_adjust_hsva/rgba", trash).
- **Result:** the result is applied by the caller through `AbstractC1305C.s7N` (§1.5).

### 5.2 Effect browser (`activities/effectbrowser/EffectBrowserActivity` + `p226Y/`)

| Class | Kotlin name | Role |
|---|---|---|
| `EffectBrowserActivity` | EffectBrowserActivity | Host (stubs). Shows fragments with titles. Result callback `t(effectId, presetCode, source)` (`InterfaceC3589Ml`). Trial and unlock dialogs (`featureUnlockManager`, `iapManager`, `crisperManager`). |
| `SharedPreferencesOnSharedPreferenceChangeListenerC7757j` | EffectCategoryFragment | Category grid plus favourites (shared-prefs listener for the favourites list). |
| `p226Y/qYU` | SubEffectListFragment | Effects of one category (`effectCategoryIds`, `effectTypes`), then `showEffectDetail`. |
| `p226Y/LEl` | EffectSearchFragment | Search with tag chips (`allTag`, `addTagToSearch`, `effect_tag_tap` event). Match kinds `EnumC3596R6` {EQUALS, PREFIX, CONTAINS, NOTFOUND}. |
| `p226Y/C3585M` | EffectDetailFragment | Detail sheet with animated thumbnail, presets list (`C3625w6`: "PRESET: …", "Standard Settings"), favourite toggle, "add" (44 stubs). |
| `p226Y/c7r` | enum | Add source: `effect_card`, `search_match`, `search_suggested`. |
| Adapters | `C3577K`, `C3599Zs`, `C3607iF`, `C3586M5` (tags), `l3D` | Category, effect, search and tag lists. |

Categories and gating come from the effect XML (doc 09 §3.3–3.4). **Inferred** flow, because the host is stubbed.

### 5.3 MediaBrowser (`activities/mediabrowser/MediaBrowser.java`, 2605 lines)

- **Extras:** in `projectFPS`, `projectId`, `MediaFillMode` (`isMediaFillMode`), `MultiMode`. Out `selectedUri` + `mediaType` (single, `AddSingleMedia`) or `AddMediaList` (`ArrayList<AddVisualMediaInfo(uri, typeName, duration, startTrim, endTrim)>`).
- **Behaviour:**
  - Album bucket picker ("All", "Tap here to change albums.").
  - Side menu Albums / Timeline (`mediabrowser_sidemenu.xml`).
  - ExoPlayer preview with `VideoTrimView` for in and out trim.
  - Still-image frame duration (`linkImageFrame` / `unlinkImageFrame`, `fpsDurationPoint`).
  - Multi-add order `EnumC7869j` {ByStart, ByOrder}: all at the playhead, or sequential.
  - Event `add_media`.
- **Result:** handled by `EditAddDelegate.te(list, order, …)`.

### 5.4 AudioBrowserActivity (`activities/audiobrowser/`)

Files (all under `jadx/sources/com/alightcreative/app/motion/activities/audiobrowser/` unless stated): `AudioBrowserActivity.java` (957 lines, readable, 0 PairIP stubs), Hilt base `AbstractActivityC7661Ml.java`, AudioBucketFragment `C7662j.java` (355 lines, 38 PairIP stubs), CategoryAdapter `C7664w6.java`, `AudioPlayCircleProgressBar.java`; helper lambdas and the category model live in `p388m/` (13 files); the per-track list adapter is AudioListAdapter (`D5a/C0443j.java`, 508 lines).

**Layout and binding.** Binding `SJ0/C2969n` (layout `0x7f0d001d`, `jadx/sources/SJ0/C2969n.java:67-110`) has `buttonClose`, `title`, `categoryList` (RecyclerView), `fragmentHolder` (FrameLayout for bucket fragments), `divider`, `topBarGuide`, `content_frame`, and a permission block `storageAccessExplain` + `buttonAllowStorgeAccess`. **Confirmed**.

**Launch / result contract** (**Confirmed**):

| Direction | Key | Meaning | Evidence |
|---|---|---|---|
| in | `projectId` | Used only for the permission-analytics event | `AudioBrowserActivity.java:910-911` |
| out | `selectedUri` (Uri), `mediaType` (`EnumC17274Ew.name()`, always `AUDIO`) | Result `RESULT_OK` then `finish()` | `:779` |
| pass-through | request code 2 | A child picker's result (`selectedUri` + `mediaType`) is forwarded unchanged | `:867-885` |

**State fields.** `audioBrowserMode` = `Persist.AudioBrowserMode` (`persist/C7987j.j`), initialised from the persisted value `C7987j.INSTANCE.getAudioBrowserMode()` (`:85`); `bucketMode` = BucketMode (`D5a/Dsr`: `ALBUMS, ARTISTS, GENRES, FOLDERS, NONE`, default `NONE`, `:88`); `bucketId`; `forInitializeCategory`; `categoryItems`; `audioListLoader` (`HI0/l4Z`, background loader whose result goes to `m50735Jk`). **Confirmed**.

**Startup and permission flow** (**Confirmed**):
1. `onCreate` (`:888-936`) inflates the binding, applies system-bar insets as top/bottom padding (`Org`, `:442-447`), wires `buttonClose` → `finish()` and `buttonAllowStorgeAccess` → `m50733GD` (`:361-368`), which requests the audio permission set through `HI0/AbstractC1267Ml.m4425ty(activity, CHm/AbstractC0306j.n.KN, …)` and on grant re-runs `qm()`.
2. `qm()` (`:713-768`): if `XoT.fuX.m13297ty(this)` (audio read permission held) is false, hide `categoryList`, show the explanation text and the allow button, and stop. Otherwise set `forInitializeCategory = true`, show the list, configure a vertical `LinearLayoutManager` (initial prefetch 10) and start `audioListLoader`.
3. `onRequestPermissionsResult` (`:939-956`, request code 1) logs the permission result via `HI0/AbstractC1276Zs.m4453t(eventLogger, granted, rWZ.fuX.AUDIO_BROWSER_4, [projectId], …)` and re-runs `qm()` on success.
4. If permission is lost while loading, `m50735Jk` (`:378-439`) switches back to the permission UI and pops every fragment from the back stack.

**Category list (first level).** On the first load (`forInitializeCategory`) the loader (`m50737n1`, `:478-710`) queries MediaStore audio (`p449tu/AbstractC17283ci.m82622KN(ctx, {AUDIO}, sortOrder)`) and builds four `CategoryItem(browserMode, label, icon, count)` rows (`p388m/C15946c.java`), shown by `C7664w6` (item binding `SJ0/C2926P`: icon, label, count; click → `mYa(mode)`):

| Order | Mode | Label (res) | Icon | Count | Evidence |
|---|---|---|---|---|---|
| 1 | `SONGS` | "Songs" (`0x7f14008a`) | `0x7f080333` | number of audio files | `AudioBrowserActivity.java:552-556` |
| 2 | `ALBUMS` | "Albums" (`0x7f140084`) | `0x7f080330` | distinct albums | `:558-562` |
| 3 | `ARTISTS` | "Artists" (`0x7f140085`) | `0x7f080331` | distinct artists | `:564-568` |
| 4 | `GENRES` | "Genres" (`0x7f140088`) | `0x7f080332` | distinct genres | `:570-575` |

`Persist.AudioBrowserMode` also has `FOLDERS` (switch maps at `:268-329`), which is grouped by MediaStore `bucketId` but has no category row in 6.6.6 (**Confirmed** absent from `categoryItems`; reachable only if persisted). Counts are computed by grouping (`Grouping` helpers inside the activity with `keyOf` at `:119-264`: `CN3` = bucketId, `Dsr`/`I28` = artist, `C7655Ml`/`fuX` = album name, `Wre`/`C7656aC` = genreId; genre lists are first filled by `AbstractC17283ci.m82626nr` and sorted by genre name, `:114`, `:336`).

**Second level: buckets** (`mYa`, `:462-476`). Selecting a category replaces any existing `"AudioBucketFragment:<MODE>"` with a new `AudioBucketFragment` in `fragmentHolder`, added to the back stack. For SONGS the fragment lists tracks directly; for the others the loader groups tracks into synthetic `MediaSummaryInfo` rows of type `BUCKET` whose `childCount` is the number of tracks (copy with `type = BUCKET`, `childCount + 1` per member). SONGS returns the flat track list (`:683-684`). Grouping keys for the bucket list and the key passed when a bucket is opened (**Confirmed**, grouping `:620-709`, open `:786-843`):

| Mode | Grouped by (list) | Opened with (filter key) | Bucket title passed |
|---|---|---|---|
| ALBUMS | album name | `albumId` | `album`, else `title`, else "?" |
| ARTISTS | `artist` | `artist` | artist |
| GENRES | `genreId` | `genreId` | `genreName`, else "?" |
| FOLDERS | `bucketId` | `bucketId` | `bucketDisplayName`, else "?" |

**Third level: tracks in a bucket** (`EWS`, `:770-844`). Tapping a row: `IMAGE`/`VIDEO` → ignored; `AUDIO` → return result and finish; `BUCKET` → open a new `AudioBucketFragment` tagged `"AudioBucketFragment:<key>"` with arguments from `C7662j.Companion.m50772n` (`C7662j.java:168-195`): `audioBrowserMode`, `genreId`, `genreName`, `albumId`, `albumName`, `artistName`, `bucketId`, `bucketName`. The fragment (stubbed `onCreate`, **Inferred** caller) calls back `UhV(browserMode, bucketMode, bucketId)` (`:856-864`), which reloads with a filter: GENRES → `genreId == bucketId`, ARTISTS → `artist == bucketId`, ALBUMS → `albumId == bucketId`, otherwise `bucketId` (folder) (`:578-618`). **Confirmed**.

**AudioBucketFragment (`C7662j`)** (mostly PairIP, **Inferred** where noted):
- Holds a `MediaPlayer audioPreviewPlayer` (`C7662j.java:53`). Play/pause per row (`onItemPlayPauseClicked`, `:90-104`); a `Runnable` (`Wre`, `:110-131`) polls `getCurrentPosition()` every 15 ms and pushes it to the adapter's progress (`C0443j.m1550nY`). **Confirmed**.
- Callbacks `onMediaSelected` (`:232-249`) → activity `EWS`; `showMediaInfo` (`:75-87`, long-press info dialog, **Inferred**); `MediaPlayerCreateFailed` handler shows an error dialog (`p388m/C15944Xo`, `DialogInterfaceOnClickListenerC15943QJ`, `DialogInterfaceOnClickListenerC15947eO`; **Inferred** text). Completion listener `p388m/l3D` resets the play state.
- `m50768B(list)` (`:339`) receives the loaded list from the activity (stub). Body stubs: `onCreate`, `onCreateView`, `p5`/`rV9` (play/stop), `v` (binding `SJ0/C2945Zs`).
- **AudioListAdapter** (`D5a/C0443j.java`): observable `playingUri` (`:79-104`), item binding `AudiobrowserAudioItemBinding` (`SJ0/C2967m`) with album title/info, album-art thumbnail (logs `"loadThumbnail Error : "`, `:190`) and duration formatted `hhh:mm:ss:ttt` (`:306`). **Confirmed**.

**AudioPlayCircleProgressBar** (`AudioPlayCircleProgressBar.java`): a ring drawn with a stroke paint: full background track (`trackBackground`), then a foreground arc from 0° sweeping `currentDuration / totalDuration × 360°` (`:68-85`); `setCurrentDuration` ignores values ≤ 0 or when the total is unknown. **Confirmed**.

**DI.** `p388m/fuX` is the Hilt injector interface (`qie(AudioBrowserActivity)`), `p388m/Dsr.m77889n` injects `eventLogger` (`QmE/iF`). **Confirmed**.

### 5.5 FontBrowserActivity (`activities/FontBrowserActivity.java`, 1699 lines)

- **Filters:** All Fonts, Popular, Favorite, Imported; by language (Latin, Cyrillic, Greek, Arabic, Hebrew, Thai, Japanese, Korean); by style (Serif, Sans Serif, Display, Handwriting, Monospace); sort Alphabetical.
- **Import:** "Import Fonts" (`import_font` menu). Failure shows "This is not a font file…".
- **Result:** `selectedFont` = a font URI string such as `googlefonts?name=…&weight=…`. The font system is in doc 14.

### 5.6 Numeric keypad (`p428r/UGc`, NumericKeypadFragment, 623 lines)

An overlay fragment (§1.5). Fields are `p428r/C16627n(value, default, min, max, label, flag)`. It has value-list and dismiss callbacks (`bzg`, `rV9`) and an anchor rect (`m80185Xw`).

---

## 6. Preview activities (Compose)

### 6.1 PresetPreviewActivity (`maineditor/presetpreview/p288ui/PresetPreviewActivity`, 27 stubs; UI in `Vil/`, ViewModel `p288ui/fuX`)

- **Launch:** from `buttonPresets` with a `linkUri`.
- **ViewModel** (`fuX`, 832 lines) uses these use-cases: `getSceneByProjectIdUseCase`, `getSceneByNestedSceneIdPathUseCase`, `getPresetSceneElementByProjectIdUseCase`, `applyStyleToLayersUseCase`, `savePresetToFileUseCase`, `deleteProjectUseCase`, `createPlayerHelperUseCase` (`preset_preview_player_helper`), plus `editingNestedSceneIds`, `presetIds`, `newPresetsIds` and `newTitle`.
- **State:** `presetsData`, `previewTimelineRowState`, `selectedPresets` (`AbstractC8260aC`, `yvM/C18033aC`).
- **Effects:** `OpenBottomSheet`, `CloseBottomSheet`, `PresetImported(linkUri)`, `exportSnapshots` (`p288ui/Wre`).
- **UI callbacks:** `onPresetClicked`, `onApplyButtonTapped`, `onCloseButtonTapped`, `onDiscoverMoreClicked`, `onPremadeItemClicked`, `onRenameRequest`/`onRenameCanceled`, `onDeleteRequested`/`onDeleteCanceled`, `onSelect`, `onPlayButtonClicked`, `onDragStart`/`onDragEnd` (preview scrub), `updatePlayerView`/`updatePlayerWidthPx` (`Vil/AbstractC3364mz`).
- **Apply:** applying a preset copies style (properties, effects, animations) from the preset element onto the selected layers through `applyStyleToLayersUseCase`. **Inferred**.

#### 6.1.1 Preset rename and delete flows (`Vil/FKk`, `Vil/AbstractC3333C`, VM `p288ui/fuX`)

Paths below are under `jadx/sources/`; VM = `com/alightcreative/maineditor/presetpreview/p288ui/fuX.java`, activity = `…/p288ui/PresetPreviewActivity.java`.

The ViewModel state `PresetPreviewViewModelState` (`yvM/C18033aC.java:133`) has `presetsData: List<PresetData>`, `appliedPreset`, `selectedPresets`, `previewTimelineRowState`, `isRenamingPreset: PresetData?` and `isDeletingPresets: List<PresetData>?`. `PresetData(id, sceneElement, title)` is `p326e/C13675j` (`:86`). The two dialogs are shown whenever the corresponding field is non-null (`PresetPreviewActivity.java:593-656`, repeated for the second layout at `:672-758`). **Confirmed**.

| Step | Trigger | VM method | State change / side effect | Evidence |
|---|---|---|---|---|
| Open rename | `onRenameRequest(preset)` | `m52288J` | `isRenamingPreset = preset` | VM `:613-618`, activity `:346` |
| Cancel rename | dialog Cancel / dismiss | `m52287FX` | `isRenamingPreset = null` | VM `:607-611`, activity `:384` |
| Confirm rename | dialog Done | `m52284B(preset, newTitle)` via `C8252Ml.m52234Uo` | `savePresetToFileUseCase.rename(id, newTitle)` (`Ja/w6.mo5926rl`); the matching row in `presetsData` is replaced with the new title; `isRenamingPreset` cleared | VM `:567-585`, activity `:430-434` |
| Toggle multi-select | `onSelect(preset)` | `m52285D` | add/remove in `selectedPresets` | VM `:587-598` |
| Open delete | `onDeleteRequested(preset?)` | `m52298v(preset)` | `isDeletingPresets = [preset]`, or the current multi-selection when `preset` is null | VM `:787-795`, activity `:251` |
| Cancel delete | dialog Cancel | `s7N` | `isDeletingPresets = null` | VM `:781-785`, activity `:403` |
| Confirm delete | dialog Delete | `wTp(list)` via `C8252Ml.m52233KN` | `deleteProjectUseCase` on every id; if the applied preset was deleted, restore the original element on the `SceneHolder`; if no presets remain emit `ClosePreview(selectedPresetId = null, showDeleteToast = true)`, otherwise drop the deleted rows and clear `appliedPreset` (if deleted), `selectedPresets` and `isDeletingPresets` | VM `:797-831`, activity `:423-426` |

**PresetRenameDialog** (`Vil/FKk.m12317t(initialTitle, onCancel, onRename)`, `Vil/FKk.java:300`; Kotlin source `PresetRenameDialog.kt`): title "Rename preset" (`0x7f140b45`, `:162`); a single text field (the shared `AlightTextField`, `p450u/AbstractC17306qz`, see §6.3) pre-filled with the current title, 16 dp horizontal padding, 6 dp rounded corners; buttons "Cancel" (`0x7f1400f4`) and "Done" (`0x7f140c4f`, `Vil/C3365n.java:58`, `:91`). On Done the typed text is used unless it is blank, in which case the original title is kept (`FKk.java:97-104`). **Confirmed**.

**PresetsDeleteDialog** (`Vil/AbstractC3333C.m12300rl(titles, isAll, onCancel, onConfirm)`, `Vil/AbstractC3333C.java:218`; source `PresetDeleteDialog.kt`):
- Title: "Delete all presets" (`0x7f140ab7`) when `isAll`, otherwise the plural `preset_delete_dialog_title` = "Delete %d preset(s)" (`:161-165`; `apktool/res/values/plurals.xml`). `isAll` = the delete list size equals `presetsData.size` (`PresetPreviewActivity.java:633`, `:723`).
- Body: the titles joined by newlines, at most 15 lines then "…" (`GWY/AbstractC1193j.m4251rl`, `:171`; `GWY/AbstractC1193j.java:59-69`).
- Two full-width 44 dp text buttons separated by 0.5 dp dividers: "Delete" (`0x7f1401f2`, in the destructive colour token `AbstractC3848w6.m14345n1`) and "Cancel" (`Vil/C3362j.java:58`, `:91`; `AbstractC3333C.java:173-180`). **Confirmed**.

**PresetBottomSheet** (`Vil/Dsr.m12308rl(viewModelFactory, onPremadeItemClicked, onCloseButtonClicked)`, `Vil/Dsr.java:39-104`): opened by "Discover more" (`Wre.OpenBottomSheet`). It creates the PremadeContentViewModel (`zRY/g9s`) filtered to `PremadeContentType.PRESET` (`p447tN.fuX(CN3.PRESET)`, `:66`) and renders the PremadeContentScreen (`zRY/AbstractC18167c.m85922J2`, `:88`; screen documented in doc 04). Selecting an item calls `fuX.m52286E(item)`, which logs `InterfaceC2793j.C18777i(id, LIBRARY_UI)` and emits `Import(linkUri)` (VM `:600-605`). Host call: `PresetPreviewActivity.java:1027`. **Confirmed**.

**My Elements.** Elements saved by the user (`SceneType.ELEMENT` projects) have no dedicated rename/delete dialog in the editor: in the template-import project picker (§6.3) they are only listed and picked; rename/delete of element projects is done from the Projects tab (doc 04 §5.3). **Inferred** (no element-specific dialog found under `Vil/`, `p450u/`, `p188UB/`).

### 6.2 TemplateImportPreviewActivity (`template/importpreview/p291ui/`, 43 stubs; UI `p036E/`; VM factory `Dsr`)

- **Inputs:** `projectPackageId`, `origin` (`p474xr/AbstractC17784j`: `MainEditor`, `TemplateImport`, `TemplatesTab`) and `projectHolder`.
- **State:** `projectMedia`, `templateTimelineRowState` (`AbstractC8325C`).
- **Replace strategy:** `AbstractC8340w6` = `ReplaceDirectly` or `ReplaceWithFreezing`.
- **Effects** (`CN3`): `CloseEditor`, `CloseVideoTrimmingSheet`, `ExpandVideoTrimmingSheet`, `GoBackToMainEditor`, `OnMediaSelectedVibration`, `OpenGalleryToReplaceMedia`, `ProceedToTimeline`, `ShowExitConfirmationDialog`.
- **UI callbacks** (`p036E/AbstractC0732qz`, `AbstractC0720Q`, `AbstractC0731qf`, `rv6`): `onMediaClicked`, `onTextureCropButtonClicked`, `onReplaceMediaTooltipDismissed`, `onCropTooltipDismissed`, `onEditButtonClicked`, `onNextButtonClicked`, `onCloseTrimButtonClicked`, `onPlayButtonClicked`, `updateProgressOnInput`, `updateSelectionOnDrag`, `onHorizontalDrag`.
- **Flow:** the user taps each placeholder media, picks a replacement (`pickMedia` + permission), optionally trims it in a bottom sheet and sets crop, then goes "Next" to the main editor. **Inferred**.

### 6.3 Add-template / project picker sheet (`p188UB/`, `p450u/`, VM `p089IG/C1408Ml`)

The editor's "add project / template / element" bottom sheet (Kotlin package `com.alightcreative.maineditor.templateimport.ui`) lets the user pick an existing project, element, template or preset and insert it into the open project. The same `ProjectListSheetContent` is also reused by MainActivity's main bottom sheet (`com/alightcreative/app/motion/activities/main/AbstractC7860s4.java:282`). Paths under `jadx/sources/`.

**ViewModel** EditBottomSheetViewModel (`p089IG/C1408Ml.java`, readable). Injected use-cases (`:267`): `getProjectListSortOrderUseCase`, `getSceneByProjectIdUseCase`, `getPresetSceneElementByProjectIdUseCase`, `createProjectFromTemplateUseCase`, `countMediaUseCase`, `isAddTemplateVisitedUseCase`, `setAddTemplateVisitedUseCase`, `applyStyleToLayersUseCase`, `isAbleToSavePresetUseCase`, `savePresetToFileUseCase`, `newFeatureManager`, `eventLogger`.

- **State** `EditViewModelState` (`p089IG/Wre.java:119`): `isAddTemplateVisited`, `bottomSheetCollection: BottomSheetCollection?` (`p089IG/EnumC1410j`: `PROJECTS, TEMPLATES, PREMADE_TEMPLATE, PREMADE_PRESET`), `selectedSceneType`, `selectedSortOption` (`KA9/EnumC1689u`: `NAME, DATE`), `isPopupMenuNewTagVisible`, `isSavePresetNewTagVisible`.
- **View state** (`p089IG/InterfaceC1409aC`, mapped by `p089IG/I28.m5029n`): no collection → `Editing(isPopupMenuNewTagVisible, isSavePresetNewTagVisible)`; PROJECTS → `BrowsingProjects(selectedSceneType, selectedSortOption)`; TEMPLATES → `BrowsingTemplates(selectedSortOption)`; PREMADE_TEMPLATE / PREMADE_PRESET → `BrowsingPremadeContent(TEMPLATE / PRESET)` (`p089IG/I28.java:37-57`). **Confirmed**.
- **Effects** (`p089IG/InterfaceC1411n`): `OpenTemplateEditor(projectId, projectPackageId)` (`I28`, `:52`), `Import(linkUri)` (`Ml`, `:85`), `ShowPresetAppliedToast` (`Wre`), `AddElement(projectId)` (`j`, `:141`), `AddTemplateAsGroup(projectId, projectPackageId)` (`n`, `:188`), `Close` (`w6`).

| Action | VM method | Behaviour | Evidence |
|---|---|---|---|
| Open a collection | `T(collection)` | sets `bottomSheetCollection` | `C1408Ml.java:331-335` |
| Switch Projects/Elements chip | `e(sceneType)` | sets `selectedSceneType` | `:426-430` |
| Back from a collection | `ViF()` | if a collection is open, resets `selectedSceneType = ELEMENT` | `:342-348` |
| Pick element/project | `g(projectId)` | emits `AddElement(projectId)` then `Close` | `:438-443` |
| Pick template | `X(project)` | requires `templateId` (throws "onTemplateSelected was called on a project that isn't a template."); loads the scene, creates a copy with `createProjectFromTemplateUseCase`; if the template has media placeholders (`countMediaUseCase > 0`) logs `VY8(templateId, newId, type, mediaCount, origin = MainEditor)` and emits `OpenTemplateEditor` (goes to TemplateImportPreview, §6.2), else emits `AddTemplateAsGroup`; then `Close` | `:358-395` |
| Discover templates | `nHg(projectId)` | logs `Pp`, marks the `DiscoverTemplate` new-feature tag seen, opens `PREMADE_TEMPLATE` | `:457-463` |
| Discover presets | `N(projectId)` | logs `N`, opens `PREMADE_PRESET` | `:315-320` |
| Premade item tapped | `E2(item)` | logs `C18777i(id, LIBRARY_UI)`, emits `Import(linkUri)` | `:308-313` |
| Save as preset | `Z(projectId, scene, element, time, title)` | logs `op`, clears the `SavePresetButton` new tag, calls `savePresetToFileUseCase` | `:406-419` |
| Apply preset | `XQ(projectId, presetId, element, holder)` / `S(...)` | coroutine applying style to layers | `:397-404`, `:322-329` |
| Popup "Edit" | `iF(projectId)` | logs `V1`, clears the `PopupListEditButton` new tag | `:445-455` |
| Close | `aYN` / `nY` / `te` | emit `Close` | `:421-424`, `:465-478` |

**ProjectListSheetContent** (`p188UB/Wre.m11771J2(projectList, selectedSceneType, selectedSortOption, onSelectedSceneType, onProjectClicked, onCloseButtonClicked, bitmapLruCache, sceneThumbnailMaker)`, `p188UB/Wre.java:178`; host `p482yc/AbstractC18007t.java:121`). Column (**Confirmed**, `:290-410`):
1. `BottomSheetHandle` (`Dj7/AbstractC0547Ml`).
2. **ProjectTypeRow** (`p450u/AbstractC17299QJ.m82718rl(selectedProjectType, onCloseButtonClicked)`, `p450u/AbstractC17299QJ.java:74`): 16 dp horizontal padding; a 24 dp borderless close button at the start (12 dp end gap), then a centred title chosen from `ProjectType` (`six/fuX`: `SCENE, ELEMENT, TEMPLATE, PRESET`, plus a fifth obfuscated value): SCENE/5th → "Projects", ELEMENT → "Elements", TEMPLATE → "Templates", PRESET → "Presets" (`:134-146`). `SceneType` → `ProjectType` mapping is `six/Dsr.m81789n` (template id present → TEMPLATE, or PRESET for preset scenes; otherwise SCENE/ELEMENT/PRESET by type).
3. 44 dp spacer (`:296`), then `SceneTypeButtonsRow` (`KA9/AbstractC1660Md.m6189nr`, the same Projects/Elements toggle as the Projects tab, `:300`), 32 dp / 16 dp spacers.
4. If `projectList` is empty → **ProjectListSheetEmptyState** (`p450u/AbstractC17302eO.m82721rl(columnScope, projectType)`, `p450u/AbstractC17302eO.java:61`): text centred between two weighted spacers, 35 dp horizontal padding: TEMPLATE → "No templates", SCENE → "No projects", ELEMENT → "No elements", PRESET → "No presets", 5th → "No projects" (`:83-97`).
5. Otherwise two `AnimatedVisibility` panes (`:364`, `:391`), one for `SceneType.SCENE` and one for `SceneType.ELEMENT`, each a `ProjectItemList` (`KA9/AbstractC1682o.m6251Uo`, the Projects-tab list component, doc 04 §5.2) filtered by type, sorted by `selectedSortOption`, with its own `LazyListState` from `six/I28.C17053j`; the pane for the unselected type is hidden.

**TemplateListSheetContent** (`p188UB/Dsr.m11770t(viewState: BrowsingTemplates, templateList, onTemplateClicked, onCloseButtonClicked, …)`, `p188UB/Dsr.java:90`; host `p482yc/AbstractC18007t.java:174`): same handle + ProjectTypeRow ("Templates") + 44/16 dp spacers + template `ProjectItemList` or the empty state. **Confirmed**.

**Shared components in `p450u/`:**

| Component | Class | Notes |
|---|---|---|
| ProjectTypeRow | `AbstractC17299QJ` (+ close-icon lambda `C17298Pl`) | see above |
| ProjectListSheetEmptyState | `AbstractC17302eO` | see above |
| AlightTextField | `AbstractC17306qz` (stubbed `m82728nr`, `:207`; lambdas `C17295C`, `C17301aC`, `C17305o`) | text, onValueChange, modifier, label, leading icon res, placeholder, supporting/error texts, shape, padding, three text styles, keyboard options/actions, visual transformation. Used by PresetRenameDialog (§6.1.1) and the creator-program redeem screen (`p123MO/Wre.java`). Body is PairIP (**Inferred** from signature). |
| AlightDropdownList | `Dsr.m82691KN(items, selected, itemContent, onSelect, label, placeholder)` (`:303`, stub) | Popup list clipped to 12 dp rounded corners, max height 170 dp, width = anchor width (`:267`); the selected row shows a check icon `0x7f0803b4` (`:118`); expanded flag in a `MutableState` (`I28`, `C17304n`, `C17297Ml`). Used by `p123MO/Wre.java:478`, `:509`. |

---

## 7. `f0P/` full file inventory (187 files)

"Synthetic" rows are compiler-generated lambda or listener classes. Their owners are mostly PairIP-stubbed fragments (ElementEdit `C14280tC`, ProjectSettings `C14185iP`, Effects `C14104ZJ`), which is why these small classes survive as separate files. They only forward to the stubbed statics.

| Class | Lines | PairIP | Role |
|---|---|---|---|
| `f0P/AbstractC13856CR` | 12 |  | Hilt MembersInjector for mAi |
| `f0P/AbstractC13899HD` | 113 |  | Hilt_ generated base of C14348zf |
| `f0P/AbstractC13922Jr` | 17 |  | Hilt MembersInjector for J2L |
| `f0P/AbstractC13935Lj` | 22 |  | Hilt MembersInjector for Wqz |
| `f0P/AbstractC13952NO` | 796 |  | KeyableSettingFragmentBase: keyframe toggle, easing button, animator tab, keyable settings |
| `f0P/AbstractC13953Nb` | 113 |  | Hilt_ generated base of J2L |
| `f0P/AbstractC13955Ny` | 476 |  | SettingFragmentBase: tabbed property panel shell (5 tab buttons, back, overflow) |
| `f0P/AbstractC13966PD` | 50 |  | Animator end-listener helper |
| `f0P/AbstractC14004T9` | 10 |  | Hilt MembersInjector for C14348zf |
| `f0P/AbstractC14130cX` | 113 |  | Hilt_ generated base of C14185iP |
| `f0P/AbstractC14140dC` | 113 |  | Hilt_ generated base of mAi |
| `f0P/AbstractC14183iF` | 33 |  | Hilt MembersInjector for C13965P |
| `f0P/AbstractC14203kW` | 140 |  | Effect-state debug string helpers |
| `f0P/AbstractC14228nW` | 33 |  | Hilt MembersInjector for C14173gn |
| `f0P/AbstractC14242p4` | 183 |  | Keyframe/speed helpers (keyframe at time, speed value updates, keyframe equality) |
| `f0P/AbstractC14272sK` | 113 |  | Hilt_ generated base of AbstractC13955Ny |
| `f0P/AbstractC14277t5` | 113 |  | Hilt_ generated base of Wqz |
| `f0P/AbstractC14283tM` | 113 |  | Hilt_ generated base of C13965P |
| `f0P/AbstractC14311w8` | 23 |  | Hilt MembersInjector for C14280tC |
| `f0P/AbstractC14324xS` | 17 |  | Hilt MembersInjector for AbstractC13955Ny |
| `f0P/BJx` | 29 |  | Synthetic Function0 for C14185iP |
| `f0P/C13847BH` | 17 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C13868DG` | 36 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C13871Dq` | 32 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C13875EH` | 24 |  | Synthetic Function1 for C14280tC |
| `f0P/C13877Ec` | 30 |  | Synthetic Function0 for C14185iP |
| `f0P/C13882F8` | 69 |  | KeyableSetting(animatorOf, lens, tabIds) value class |
| `f0P/C13901I` | 2253 |  | CameraOptionsFragment (camera view / focus blur / fog) |
| `f0P/C13906IQ` | 16 |  | Synthetic Function1 for C14280tC |
| `f0P/C13908Ir` | 18 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C13929Kq` | 18 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C13939M5` | 381 |  | BlendingOpacityFragment |
| `f0P/C13946Mw` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C13958OG` | 33 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C13959OI` | 43 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C13961OW` | 17 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C13962Ok` | 17 |  | Synthetic OnEditorActionListener for C14185iP |
| `f0P/C13965P` | 1879 |  | AnimationCurveFragment (keyframe easing editor) |
| `f0P/C13982RL` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C13991SF` | 305 |  | Effect list adapter (effect rows + "add effect" row, drag grip) |
| `f0P/C13993SZ` | 16 |  | Synthetic AnimatorUpdateListener for C14280tC |
| `f0P/C14002T0` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14003T2` | 31 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C14014V` | 4446 |  | BorderAndShadowFragment (stroke / borders / shadow tabs) |
| `f0P/C14023WG` | 67 |  | ElementPropertiesActionBarFragment (header titled "Element Properties") |
| `f0P/C14104ZJ` | 6114 | 110 | EffectsFragment (effect stack + effect parameter editor) |
| `f0P/C14107Zb` | 16 |  | Synthetic Function1 for C14280tC |
| `f0P/C14108Zd` | 16 |  | Synthetic AnimatorUpdateListener for C14280tC |
| `f0P/C14117at` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14128cF` | 1010 |  | ColorAndFillFragment (none / color / gradient / media / intrinsic fill) |
| `f0P/C14148dw` | 29 |  | Synthetic Function0 for C14185iP |
| `f0P/C14149dy` | 19 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C14153eG` | 29 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C14163fU` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14166fi` | 220 |  | EditPointsActionBarFragment (header for EditPoints) |
| `f0P/C14173gn` | 976 |  | ElementActionBarFragment (element header: name, parent, delete, overflow menu) |
| `f0P/C14184iM` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14185iP` | 543 | 108 | ProjectSettingsFragment (aspect, resolution, fps, background, precompose, retiming) |
| `f0P/C14186iT` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14200kI` | 718 |  | ElementPropertiesFragment (published properties of a nested element) |
| `f0P/C14223mz` | 118 |  | BlendModeAdapter (modes inside a category) |
| `f0P/C14233oC` | 2452 |  | MoveTransformFragment (move / pivot / rotate / scale / skew) |
| `f0P/C14237oU` | 3338 |  | LiveShapeFragment (live-shape parameter list) |
| `f0P/C14253q9` | 135 |  | EndStyleRecyclerAdapter (stroke start/end cap picker) |
| `f0P/C14274sq` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/C14275su` | 17 |  | Synthetic OnEditorActionListener for C14185iP |
| `f0P/C14280tC` | 508 | 97 | ElementEditFragment (per-element tool bar: speed, trim, split, panel buttons, presets, effects) |
| `f0P/C14285td` | 36 |  | Synthetic Function2 for C14104ZJ |
| `f0P/C14289tr` | 24 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C14298vF` | 16 |  | Synthetic Function0 for C14280tC |
| `f0P/C14299vM` | 30 |  | Synthetic Function0 for C14185iP |
| `f0P/C14303vk` | 29 |  | Synthetic Function0 for C14104ZJ |
| `f0P/C14326xU` | 36 |  | Synthetic Function1 for C14104ZJ |
| `f0P/C14342zF` | 30 |  | Synthetic Function0 for C14185iP |
| `f0P/C14348zf` | 225 |  | SettingActionBarFragment (generic panel header with reset/duplicate/delete overflow) |
| `f0P/C18804VcI` | 16 |  | Synthetic Function0 for C14185iP |
| `f0P/CAG` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/D9M` | 307 |  | SameSizeGuideHelper: size-match guides while resizing |
| `f0P/DaM` | 15 |  | Synthetic Function0 for C14280tC |
| `f0P/DialogInterfaceOnClickListenerC13930L` | 12 |  | Synthetic OnClickListener for C14280tC |
| `f0P/DialogInterfaceOnClickListenerC13969Pa` | 12 |  | Synthetic OnClickListener for C14185iP |
| `f0P/Dqm` | 9 |  | Hilt MembersInjector for C14233oC |
| `f0P/DzF` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/Ee7` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/EjB` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/EnumC13960OU` | 33 |  | Blend mode category enum (Normal, Darken, Lighten, Contrast, Difference, Color, Mask) |
| `f0P/FqE` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/Fsa` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/G3H` | 28 |  | Effects panel helper lambda |
| `f0P/GFb` | 7 |  | Hilt injector interface for C14104ZJ |
| `f0P/GQt` | 16 |  | Synthetic OnEditorActionListener for C14185iP |
| `f0P/H5j` | 7 |  | Hilt injector interface for C14233oC |
| `f0P/InterfaceC13981R8` | 8 |  | Hilt injector interface for C14348zf |
| `f0P/InterfaceC14098Yn` | 8 |  | Hilt injector interface for mAi |
| `f0P/InterfaceC14152eF` | 7 |  | Hilt injector interface for AbstractC13955Ny |
| `f0P/InterfaceC14164fc` | 8 |  | Hilt injector interface for C14173gn |
| `f0P/InterfaceC14211m` | 8 |  | Hilt injector interface for C13965P |
| `f0P/InterfaceC14323xM` | 8 |  | Hilt injector interface for C14237oU |
| `f0P/InterfaceC14347zU` | 8 |  | Hilt injector interface for Wqz |
| `f0P/Iuj` | 138 |  | DrawingActionBarFragment |
| `f0P/J2L` | 555 |  | DrawingFragment (freehand drawing tools) |
| `f0P/KWv` | 24 |  | Synthetic Function0 for C14104ZJ |
| `f0P/LEl` | 231 |  | BlendModeCategoryAdapter |
| `f0P/MXJ` | 15 |  | Synthetic Function0 for C14185iP |
| `f0P/NDx` | 24 |  | Synthetic Function0 for C14104ZJ |
| `f0P/OQ5` | 6 |  | Hilt injector interface for C14185iP |
| `f0P/OSU` | 35 |  | Synthetic Function1 for C14104ZJ |
| `f0P/QFt` | 15 |  | Synthetic OnClickListener for C14185iP |
| `f0P/QRk` | 15 |  | Synthetic OnClickListener for C14185iP |
| `f0P/QrA` | 17 |  | Synthetic Function2 for C14104ZJ |
| `f0P/RVT` | 16 |  | Synthetic Function0 for C14104ZJ |
| `f0P/RunnableC14304vr` | 14 |  | Synthetic Runnable for C14104ZJ |
| `f0P/SAy` | 187 |  | LiveShapeActionBarFragment (size lock / from-centre toggles) |
| `f0P/Sis` | 222 |  | Animator list adapter (ListView of animators per keyable) |
| `f0P/SzA` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/TeH` | 29 |  | Synthetic OnClickListener for C14185iP |
| `f0P/U8A` | 51 |  | Synthetic OnClickListener for C14104ZJ |
| `f0P/UZd` | 16 |  | Synthetic OnEditorActionListener for C14185iP |
| `f0P/V44` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC13843AY` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC13878En` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC13895Gk` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC13940MA` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC13949NG` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC13963Ow` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC13970Pc` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14006TZ` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14016VJ` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14099Yo` | 12 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14105ZQ` | 30 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14120b8` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnClickListenerC14135cj` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14138d4` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14155ea` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14172ge` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14197jx` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14210ls` | 16 |  | Synthetic OnClickListener for C14280tC |
| `f0P/ViewOnClickListenerC14322xJ` | 38 |  | Synthetic OnClickListener for C14104ZJ |
| `f0P/ViewOnClickListenerC14339yv` | 16 |  | Synthetic OnClickListener for C14185iP |
| `f0P/ViewOnFocusChangeListenerC14097Ym` | 16 |  | Synthetic OnFocusChangeListener for C14185iP |
| `f0P/ViewOnFocusChangeListenerC14316wc` | 16 |  | Synthetic OnFocusChangeListener for C14185iP |
| `f0P/Vq3` | 29 |  | Synthetic Function0 for C14185iP |
| `f0P/Wqz` | 4640 |  | EditPointsFragment (vector outline point editor) |
| `f0P/YSR` | 541 |  | SpeedKeyframeFragment (time remapping / speed) |
| `f0P/YUN` | 17 |  | Synthetic Function1 for C14104ZJ |
| `f0P/Yvs` | 15 |  | Synthetic Function1 for C14280tC |
| `f0P/YzO` | 57 |  | Blend mode catalogue (category -> modes) |
| `f0P/Ze9` | 23 |  | Synthetic OnClickListener for C14104ZJ |
| `f0P/aTw` | 15 |  | Synthetic Function1 for C14280tC |
| `f0P/bQd` | 27 |  | Hilt MembersInjector for C14104ZJ |
| `f0P/bcg` | 112 |  | Hilt_ generated base of C14173gn |
| `f0P/bfp` | 23 |  | Synthetic Function1 for C14280tC |
| `f0P/bkl` | 24 |  | Synthetic AnimatorUpdateListener for C14185iP |
| `f0P/brv` | 16 |  | Synthetic Function1 for C14104ZJ |
| `f0P/buM` | 29 |  | Synthetic Function0 for C14185iP |
| `f0P/c1j` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/cDb` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/cQd` | 16 |  | Hilt MembersInjector for C14185iP |
| `f0P/dEF` | 15 |  | Synthetic Function0 for C14185iP |
| `f0P/fGM` | 112 |  | Hilt_ generated base of C14280tC |
| `f0P/fic` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/gnv` | 68 |  | Blend mode item (category, BlendingMode, icon, label) |
| `f0P/hMB` | 9 |  | Hilt MembersInjector for C14237oU |
| `f0P/hj8` | 15 |  | Synthetic OnClickListener for C14185iP |
| `f0P/hzB` | 7 |  | Hilt injector interface for C14280tC |
| `f0P/jfr` | 15 |  | Synthetic Function0 for C14185iP |
| `f0P/kuQ` | 15 |  | Synthetic Function1 for C14280tC |
| `f0P/lvN` | 24 |  | Synthetic AnimatorUpdateListener for C14185iP |
| `f0P/mAi` | 1269 |  | TextEditFragment (text entry, font, size, colour, align) |
| `f0P/mnr` | 530 |  | VolumeEditFragment (audio gain) |
| `f0P/n2z` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/q4d` | 15 |  | Synthetic Function0 for C14104ZJ |
| `f0P/r6f` | 26 |  | Synthetic Function2 for C14104ZJ |
| `f0P/rXW` | 15 |  | Synthetic Function0 for C14104ZJ |
| `f0P/tMG` | 15 |  | Synthetic Function1 for C14280tC |
| `f0P/tUY` | 7 |  | Hilt injector interface for J2L |
| `f0P/v0i` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/w6O` | 49 |  | Animator end-listener helper |
| `f0P/wE9` | 24 |  | Synthetic Function0 for C14104ZJ |
| `f0P/wVR` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/waf` | 15 |  | Synthetic OnClickListener for C14280tC |
| `f0P/wl0` | 5 |  | Marker interface for header/action-bar fragments |
| `f0P/xTb` | 49 |  | Animator end-listener helper |
| `f0P/y4A` | 44 |  | Synthetic Function0 for C14173gn |
| `f0P/ydh` | 263 |  | Font list adapter (text panel font popup) |
| `f0P/ynZ` | 25 |  | Synthetic Function2 for C14280tC |
| `f0P/yyp` | 15 |  | Synthetic OnClickListener for C14185iP |

---

## Rebuild notes

1. **One generic property panel.** Model a panel as `(tabs[], keyableSettings[(category, lens, tabIds)], content view, editMode(tab), canvasTouchHandler?)`. The keyframe button, easing button and animator tab then come for free (§1.3). Keep the Move ⇄ Pivot toggle-tab behaviour.
2. **Lens-based edits.** Every control writes through `lens.set(el, copyWithValueForTime(keyable, t, v))` and then `SceneHolder.update(el)`. Never mutate keyframes directly from controls. Keep the frame-quantised "keyframe at playhead" test: `frame(start + kf.t·duration) == playheadFrame`.
3. **Undo batching.** Open a batch on gesture start and close it on end. One tap = one batch. The keypad batch opens lazily. Snapshot-based undo with file spill is fine; a modern rebuild can use structural sharing (persistent data structures) instead of files.
4. **Edit-mode ids** drive the canvas overlay. Keep them as an enum (`EditMode.MotionPath`, `Pivot`, `LiveShape`, `Text`, `TextWrapWidth`, `OutlinePoints`, `Spoid`, `GradientEndpoints`, `AdjustEffectParam`, `SpeedCtl`, `HiddenSelection`, …).
5. **Parameter rows** are data-driven from `UserParameter` (doc 09). Implement one row component per type, following the table in §3.2, including the section+switch merge and `enableTargets` visibility.
6. **ControlPad semantics** matter for feel: relative drag, speed-based acceleration, element-space compensation, snap maps with guides, edge-tap nudge by 1 unit.
7. **Blend-mode categories** (§3.3) and the **paste-style** categories (§2.3) are user-visible groupings to keep.
8. **Element-type gating** of the tool bar uses the type capabilities (doc 05 §4.2). Overflow items follow the conditions in §2.3.
9. Use Jetpack Compose (or any declarative UI) for panels. The preset and template preview screens are already Compose with MVI (state + one-shot effects), which is a good pattern for all panels.
10. **Leave out:** the PairIP stubs, the mod's XOR'd resource ids and the obfuscated layout names. Analytics event names (`edit_*`, `add_layer_*`, `colorpicker_*`) are optional.

## Open questions

- Bodies of `ElementEditFragment` (97 stubs), `EffectsFragment` (110) and `ProjectSettingsFragment` (108). In particular: the exact button visibility per element type, default durations for new elements, the resolution and fps option lists, the effect insertion position, and premium gating rules.
- The fifth `ProjectType` value (`six/fuX.f109250r`, obfuscated name; labelled "Projects" / "No projects") is never produced by `six/Dsr.m81789n`; its meaning is unknown (§6.3).
- `AudioBucketFragment` (`activities/audiobrowser/C7662j`, 38 stubs): row long-press info dialog contents and the MediaPlayer error text (§5.4).
- `EditActivity` handlers for multi-select align/distribute and timeline expand/move (PairIP; doc 11).
- The exact speed-slider mapping in `SpeedKeyframeFragment` (constants 0.35 and 1000 seen; formula not traced).
- The meaning of `editmode_parent_indirect` and `editmode_live_shape_handle`. The per-row keyframe indicator behaviour in stubbed adapters is **Inferred**.
- Whether `PresetPreviewActivity` "apply" copies animations or only static style.
