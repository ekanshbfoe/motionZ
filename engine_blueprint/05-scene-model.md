# 05. Scene model

The in-memory document model of Ultra Motion 6.6.6: the `Scene` root, the `SceneElement` layer record, the seven element types and their capability flags, and every value type hanging off them (transform, fills, edge decorations, camera, text, drawing, outline, effects references, media info, bookmarks). Time, keyframes, easing, animators and retiming are in [06](06-keyframes-easing-animators.md). The XML encoding of these fields is in [07](07-project-xml-format.md); this doc names XML attributes only where they explain a field.

## Scope & sources

All paths are relative to `analysis/ultra-motion-6.6.6/`. To keep tables readable, **`scene/X.java:N`** means `jadx/sources/com/alightcreative/app/motion/scene/X.java:N`.

| Area | Files |
|---|---|
| Root and layer | `scene/Scene.java`, `scene/SceneElement.java`, `scene/SceneElementKt.java` (2308 lines), `scene/SceneKt.java` (99 PairIP stubs) |
| Element types | `scene/SceneElementType.java` (Audio, Camera, NullObject impls inline), `scene/ISceneElementType.java`, `scene/SceneElementTypeKt.java`, `scene/ShapeElementTypeImpl.java`, `scene/TextElementTypeImpl.java`, `scene/DrawingElementTypeImpl.java`, `scene/NestedSceneElementTypeImpl.java`, factory files `*ElementKt.java` |
| Enums and value types | `SceneType`, `PrecomposeType`, `ReTimingMethod`, `SceneBookmark`, `ElementTag`, `FillType`, `BlendingMode`, `EngineState`, `rendering/TextureCropMode`, `GradientFill`, `GradientType`, `SolidColor`, `KeyableEdgeDecoration` and its enums, `CameraProperties`, `CameraType`, `KeyableTransform`, `Transform`, `TransformKt`, `StyledText`, `StyleParams`, `StyledTextAlign`, `Drawing`, `Stroke`, `StrokePoint`, `DrawingTool`, `CBKnot`, `CubicBSpline`, `CompoundCubicBSpline` and their `Keyable*` twins, `liveshape/LiveShapeRef`, `MediaUriInfo`, `visualeffect/KeyableVisualEffectRef`, `userparam/KeyableUserParameterValue`, `userparam/DataType`, `EditCategory`, `GroupBoundsMode` |
| Behaviour helpers | `scene/LayerParentingKt.java`, `scene/CameraElementKt.java`, `scene/NestedSceneClippingKt.java`, `scene/TrimmingKt.java`, `scene/ElementGroupingKt.java`, `scene/serializer/SceneSerializerKt.java` (format version only) |

Confidence labels follow the README. Kotlin data classes decompile to a primary constructor plus a synthetic `$default` constructor whose bitmask branches carry the default values; the defaults below are read from those branches.

## 1. Architecture at a glance

```mermaid
classDiagram
    class Scene {
      String title
      int formatVersion
      int width, height
      int exportWidth, exportHeight
      List~SceneElement~ elements
      int framesPerHundredSeconds
      SolidColor background
      PrecomposeType precompose
      SceneType type
      Map~Int,SceneBookmark~ bookmarks
      ReTimingMethod reTimingMethod
      int reTimingInMark, reTimingOutMark
      int thumbnailTime
      bool reTimingAdaptFrameRate
      long modifiedTime
      Map~Uri,MediaUriInfo~ mediaInfo
      String? templateLink
      int totalTime (derived)
    }
    class SceneElement {
      SceneElementType type
      int startTime, endTime
      long id
      EngineState engineState
      String label
      KeyableTransform transform
      Keyable~SolidColor~ fillColor
      Uri? fillImage, fillVideo
      GradientFill fillGradient
      FillType fillType
      TextureCropMode mediaFillMode
      KeyableCompoundCubicBSpline outline
      Uri src
      Keyable~Float~ speedMap
      LiveShapeRef liveShape
      int inTime, outTime
      bool loop
      Keyable~Float~ gain
      StyledText text
      BlendingMode blendingMode
      Scene nestedScene
      UUID? linkedSceneUUID
      Map~Long,KeyableVisualEffectRef~ visualEffects
      List~Long~ visualEffectOrder
      ElementTag tag
      Drawing drawing
      Map~String,KeyableUserParameterValue~ userElementParamValues
      KeyableEdgeDecoration stroke
      List~KeyableEdgeDecoration~ borders
      KeyableEdgeDecoration dropShadow
      bool hidden
      CameraProperties cameraProperties
      Long? parent
      bool clippingMask
      String? templatePPId, presetId
    }
    class SceneElementType {
      <<enum>>
      Shape
      Drawing
      Scene
      Text
      Audio
      Camera
      NullObject
    }
    class ISceneElementType {
      <<interface>>
      has* capability flags
      xmlTag
      render() renderOutline() renderSelection()
      serialize() unserializeElement()
    }
    class KeyableTransform {
      Keyable~Vector3D~ location
      Keyable~Vector2D~ pivot
      Keyable~Vector2D~ scale
      Keyable~Float~ rotation
      float orientation
      float size
      Keyable~Float~ opacity
      Keyable~Vector2D~ skew
      bool lockAspectRatio
    }
    class Transform {
      Vector3D location
      Vector2D pivot, scale, skew
      float orientation, size, rotation, opacity
      Matrix parentTransform
      Matrix matrix (lazy)
    }
    class KeyableEdgeDecoration
    class CameraProperties
    class StyledText
    class Drawing
    class KeyableCompoundCubicBSpline
    class LiveShapeRef
    class KeyableVisualEffectRef
    class GradientFill
    class MediaUriInfo
    class SceneBookmark

    Scene "1" *-- "many" SceneElement : elements
    Scene "1" *-- "many" SceneBookmark
    Scene "1" *-- "many" MediaUriInfo
    SceneElement --> SceneElementType : type
    SceneElementType ..|> ISceneElementType
    SceneElementType --> ISceneElementType : impl
    SceneElement *-- KeyableTransform
    KeyableTransform ..> Transform : valueAtTime()
    SceneElement *-- "0..1" Scene : nestedScene
    SceneElement *-- KeyableEdgeDecoration : stroke / borders / dropShadow
    SceneElement *-- CameraProperties
    SceneElement *-- StyledText
    SceneElement *-- Drawing
    SceneElement *-- KeyableCompoundCubicBSpline : outline
    SceneElement *-- LiveShapeRef
    SceneElement *-- "many" KeyableVisualEffectRef
    SceneElement *-- GradientFill
    SceneElement ..> SceneElement : parent (by id)
```

Design notes (**Confirmed**):

- Everything is an **immutable Kotlin data class**. Edits produce new objects through `copy(...)`; there is no setter anywhere in the model. Undo works by keeping old `Scene` snapshots (see [11](11-editor-architecture.md)).
- **Groups and precompositions are elements whose type is `Scene`**, holding a full child `Scene` in `nestedScene`. The tree is therefore `Scene → SceneElement(type=Scene) → Scene → …`. `isGroup` = type `Scene` with no `linkedSceneUUID`; `isElementOrLinkedProject` = type `Scene` with a `linkedSceneUUID` (`scene/SceneElementKt.java:1431-1439`).
- **One element record carries the union of all type-specific fields.** A `SceneElementType` decides which fields are meaningful through its `has*` flags (section 4). Unused fields keep their defaults.
- Element identity is the `long id`. Parenting (`parent`), clipping-mask partners and effect ordering refer to ids, not object references.

## 2. `Scene`

`scene/Scene.java:20-94`. A data class with 20 constructor properties and one derived property.

| # | Field | Type | Default (`$default` ctor, `:97`) | Meaning | Conf. |
|---|---|---|---|---|---|
| 1 | `title` | `String` | `""` | Project or nested-scene title. XML `title`. | C |
| 2 | `formatVersion` | `int` | `106` | Data-model version after load. `SceneKt.PROJECT_FORMAT_VERSION = 106`, `PRESET_FORMAT_VERSION = 107`, `TIME_REMAPPING_VERSION = 108` (`scene/SceneKt.java:33-35`). On load, 107 and 108 normalize to 106 (`scene/serializer/SceneSerializerKt.java:77-82`); on save, `ffver` is 108 if any element has a multi-keyframe `speedMap`, 107 for `SceneType.PRESET`, else 106 (`:89-135`). Older files go through the upgrader chain 100→101→…→106 (`scene/serializer/SceneUpgraderKt.java:83-454`). | C |
| 3 | `width` | `int` | required | Composition width in scene pixels. The coordinate origin is the top-left corner; `getCenter` is `(w/2, h/2)` (`scene/SceneElementKt.java:1172-1175`). | C |
| 4 | `height` | `int` | required | Composition height. | C |
| 5 | `exportWidth` | `int` | required | Target export width (resolution may differ from the edit canvas). | C |
| 6 | `exportHeight` | `int` | required | Target export height. | C |
| 7 | `elements` | `List<SceneElement>` | `emptyList()` | Layers, **bottom to top** in draw order (Inferred from timeline/renderer order, see [16](16-rendering-pipeline.md)). | C / I |
| 8 | `framesPerHundredSeconds` | `int` | `3000` (= 30.00 fps) | Frame rate × 100. XML `fps` is written as a decimal string (`"30"`, `"29.97"`) and read back as `round(fps × 100)`, default 30 when missing (`SceneSerializerKt.java:63-75, 290-296`). | C |
| 9 | `background` | `SolidColor` | `SolidColor.LIGHT_GRAY` (0.85, 0.85, 0.85, 1) | Canvas background. XML `bgcolor` as ARGB hex. | C |
| 10 | `precompose` | `PrecomposeType` | `DYNAMIC` | How a nested scene is rasterized when used as an element (section 3.2). | C / I |
| 11 | `type` | `SceneType` | `SCENE` | Document kind (section 3.1). XML `type` only written when not `SCENE`. | C |
| 12 | `bookmarks` | `Map<Integer, SceneBookmark>` | `emptyMap()` | Timeline markers keyed by **time in ms**. XML `<bookmark t="ms" a="appearance"/>` (`SceneSerializerKt.java:978-988`). | C |
| 13 | `reTimingMethod` | `ReTimingMethod` | `FREEZE` | What happens when this scene is used as a nested element whose duration differs from the scene's own (see [06 §9](06-keyframes-easing-animators.md)). XML `retime` lower-case with `_`→`-`. | C |
| 14 | `reTimingInMark` | `int` (ms) | `0` | Start of the "middle" region that the retiming method stretches or loops. XML `retimeIn`. | C |
| 15 | `reTimingOutMark` | `int` (ms) | `0` (= end) | End of that region; 0 or less than in-mark means "scene end". XML `retimeOut`. | C |
| 16 | `thumbnailTime` | `int` (ms) | `-1` (unset) | Frame used for the project thumbnail. XML `thumbnailTime` only if ≥ 0. | C |
| 17 | `reTimingAdaptFrameRate` | `boolean` | `false` | XML `retimeAdaptFPS`. Not read by the readable retiming code; probably consumed in a PairIP-stubbed path. | C / U |
| 18 | `modifiedTime` | `long` (epoch ms) | `0` | Last save time. XML `modifiedTime`. | C |
| 19 | `mediaInfo` | `Map<Uri, MediaUriInfo>` | `emptyMap()` | Cached probe data for external media referenced anywhere in the tree. Written as `<media>` children when saving a package (`SceneSerializerKt.java:930-976`). | C |
| 20 | `templateLink` | `String?` | `null` | Share or template link the project came from. XML `templateLink`. | C |
| — | `totalTime` | `int` (ms), derived | — | `max(element.endTime)` over the **direct** children, 0 if empty. Computed in the constructor (`Scene.java:74-93`). Not a constructor parameter. XML `totalTime` is written for information only. | C |

`equals`/`hashCode` are generated over all 20 properties (`Scene.java:215-313`).

### 2.1 `Scene` helpers in `SceneKt` (PairIP)

`scene/SceneKt.java` has **99 `native` methods** (R1 in [99-roadblocks](99-roadblocks.md)). Only constants survive in readable form:

| Symbol | Value | Conf. |
|---|---|---|
| `PROJECT_FORMAT_VERSION` / `PRESET_FORMAT_VERSION` / `TIME_REMAPPING_VERSION` | 106 / 107 / 108 | C |
| `STANDARD_FRAME_RATES` | `[12, 15, 18, 20, 24, 25, 30, 48, 50, 60, 120, 240, 480, 960, 1920]`. Two entries are inlined constants: `AbstractC13306b.f91808v = 120`, `p438s/C16953.f108463 = 480` (`SceneKt.java:37`). | C |
| `EMPTY_SCENE` | `emptyScene(0, 0)` — default value of `SceneElement.nestedScene`. | C |
| `EMPTY_SCENE_SELECTION` | `SceneSelection` with an empty set. | C |
| `lastUsedElementId` | static `long`, backs `getNextAvailableId`. | C |
| `sceneHashes` | `WeakHashMap<Scene, String>`, backs `getSha1`. | C |

Reconstructed behaviour of the stubbed functions (all **Inferred** from names, signatures and readable callers):

| Stub | Signature | Reconstructed behaviour |
|---|---|---|
| `emptyScene(w, h)` | `(int,int)→Scene` | `Scene(width=w, height=h, exportWidth=w, exportHeight=h)` with defaults. |
| `getDuration(scene)` | `Scene→int` | Total length in ms; callers treat it as `totalTime` (e.g. `NestedSceneClippingKt.java:17`, `NestedSceneElementKt.java:111`). |
| `elementById` / `nestedElementById` / `nestedElementByTrackId` | `(Scene, Long)→SceneElement?` | Lookup in direct children, recursively, or by `engineState.trackId`. |
| `pathToElement(scene, el)` | `→List<SceneElement>?` | Chain of nesting elements from the root down to and including `el`. `absoluteTimingInScene` drops the last entry to get the ancestors (`SceneElementKt.java:242-244`). |
| `getRecursiveElements`, `forEachElementRecursive`, `forEachElementRecursiveWithLens`, `findElementRecursive` | — | Depth-first traversal of the element tree. The "WithLens" variant passes a lens so the visitor can write back into the tree. |
| `copyUpdatingElement(s)`, `copyUpdatingNestedScene`, `copyReplacingFirst` | — | Immutable update helpers: replace by id at any depth. |
| `getNextAvailableId`, `uniquifyIds`, `hasUniqueIds`, `prepElementForAdd` | — | Id allocation and repair. `prepElementForAdd` assigns a fresh id and track before insertion. The debug string in the unserializer prints `hasUniqueIds` before and after (`SceneSerializerKt.java:880-882`). |
| `getMainCameraId`, `hasCameraObject` | — | Camera discovery; see also readable `CameraElementKt.getActiveCameraAtTime` (§6.7). |
| `externalMediaSequence`, `audioUris`, `getHasExternalMedia`, `getHasExternalAudio`, `hasAnyAudio`, `hasAnyVideo` | — | Media inventory used by save, package and export. |
| `effectIdsSequence`, `getPremiumEffectIds`, `getHasTrialEffectItem`, `getHasTrialEasingItem`, `checkCanExport` | — | Inventory of effect ids and paid features, used to gate export ([22](22-account-iap-monetization.md)). |
| `getSettableUserParams(scene)` | — | Template "user element" parameters exposed by a nested scene. |
| `makeMediaComp`, `forEachElementWithActiveVideoTrackAtFrame`, `statsForFrame`, `checkDrawingAtTime` | — | Bridge to the Fellini media composition and per-frame statistics ([12](12-timeline-and-playback.md), [19](19-media-decode-and-audio.md)). |
| `remapMediaUris`, `withUpdatedTrimmingFor`, `makeNumberedLabel`, `getThumbTime`, `getSha1`, `getSize`, `getProjectInfo` | — | Media URI rewriting on import or package, trimming to media length, "Shape 2"-style labels, thumbnail time, content hash, size vector, project-list metadata. |
| `getEditingScene`, `isEditingNestedScene`, `isNestedSceneValid`, `getHasActiveReTiming`, `SceneHolder(scene)` | — | Editor-state helpers on `SceneHolder` ([11](11-editor-architecture.md)). |
| `selectionHint`, `singleElementSelection`, `overlaySelectionHint`, `getMultiSelectionElements` | — | Selection construction. |
| `getMAX_SUPPORTED_PROJECT_FORMAT_VERSION` | `→int` | Probably 108 (the highest version the writer emits). |

## 3. Scene-level enums

### 3.1 `SceneType` (`scene/SceneType.java:9-12`)

| Value | `label` | Meaning | Conf. |
|---|---|---|---|
| `SCENE` | `scene` | Normal project. | C |
| `ELEMENT` | `element` | A project saved as a reusable element (linked project). | I |
| `PRESET` | `preset` | An effect or animation preset document; serialized with `ffver 107`. | C / I |

### 3.2 `PrecomposeType` (`scene/PrecomposeType.java:9-12`)

| Value | XML `tag` | Meaning (Inferred from names; renderer in [16](16-rendering-pipeline.md)) |
|---|---|---|
| `OFF` | `off` | Child elements render directly into the parent, with no intermediate texture. |
| `DYNAMIC` | `dynamicResolution` | Render to an offscreen texture whose resolution follows the on-screen scale. Default. |
| `FIXED` | `fixedResolution` | Render to an offscreen texture at the nested scene's own `width × height`. |

### 3.3 `ReTimingMethod` (`scene/ReTimingMethod.java:9-15`)

`STRETCH`, `FREEZE`, `LOOP`, `LOOP_STRETCH`, `BLANK`, `OFF`. XML values are lower case with `-` (`loop-stretch`). The math is in [06 §9](06-keyframes-easing-animators.md#9-nested-scene-retiming-retimedscene). `OFF` means the nested element uses `inTime`/`outTime` trimming and its speed directly (§6.6).

### 3.4 `SceneBookmark` (`scene/SceneBookmark.java:10-15`)

| Field | Type | Meaning |
|---|---|---|
| `appearance` | `int` | Visual style index of the marker (colour or shape). XML attribute `a`, omitted when 0. Values beyond 0 are not enumerated in readable code (**Unknown**). |

## 4. `SceneElementType` and capability flags

`scene/SceneElementType.java:27-1043` is an enum whose constructor takes an `ISceneElementType` implementation and delegates every method to it.

| Constant | Implementation | XML tag | Factory |
|---|---|---|---|
| `Shape` | `ShapeElementTypeImpl` (1744 lines) | `shape` | `ShapeElementKt.ShapeElement(...)` `:126` |
| `Drawing` | `DrawingElementTypeImpl` (539 lines) | `drawing` | `DrawingElementKt.DrawingElement(...)` `:16` |
| `Scene` | `NestedSceneElementTypeImpl` (492 lines) | `embedScene` | `NestedSceneElementKt.NestedSceneElement(...)` `:61` |
| `Text` | `TextElementTypeImpl` (7941 lines) | `text` | `TextElementKt.TextElement(...)` `:95` |
| `Audio` | inline `AudioElementTypeImpl` (`:32-212`) | `audio` | `AudioElementKt.AudioElement(...)` `:11` |
| `Camera` | inline `CameraElementTypeImpl` (`:213-634`) | `camera` | `CameraElementKt.CameraElement(...)` `:35` |
| `NullObject` | inline `NullObjectElementTypeImpl` (`:635-884`) | `nullobj` | `NullObjectElementKt.NullObjectElement(...)` `:10` |

The XML reader table `SceneElementKt.elementReaders` maps each `xmlTag` to the type's `unserializeElement` (`SceneElementKt.java:88, 225`; `SceneElementKt$elementReaders$1$1.java`) (**Inferred** mapping of all seven).

### 4.1 `ISceneElementType` (`scene/ISceneElementType.java:11-60`)

18 boolean capability getters, `getXmlTag()`, `isRenderable()`, and five operations:

| Method | Purpose |
|---|---|
| `render(el, canvas, env, selection, viewport)` | Draw the element's content (GL canvas `WzY/InterfaceC3496s4`). |
| `renderOutline(...)` | Draw the outline used for hit feedback. |
| `renderSelection(...)` | Draw selection handles. |
| `serialize(el, ns, XmlSerializer)` | Write the element's XML. |
| `unserializeElement(ns, XmlPullParser, isPackage)` | Read one element. |

### 4.2 Capability matrix (**Confirmed**, static final fields of each impl)

| Flag | Shape | Drawing | Scene | Text | Audio | Camera | NullObject |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `hasTransform` | ✓ | ✓ | ✓ | ✓ | – | ✓ | ✓ |
| `hasOpacity` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasVisualContent` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `isRenderable` | ✓ | ✓ | ✓ | ✓ | – | ✓ | ✓ |
| `hasVisualEffects` | ✓ | ✓ | ✓ | ✓ | – | ✓ | ✓ |
| `hasBlendingMode` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasBorderAndShadow` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasStroke` | ✓ | – | – | ✓ | – | – | – |
| `hasOutline` | ✓ | – | – | – | – | – | – |
| `hasText` | – | – | – | ✓ | – | – | – |
| `hasNestedScene` | – | – | ✓ | – | – | – | – |
| `hasFillType` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasFillColor` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasFillGradient` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasFillImage` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasFillVideo` | ✓ | ✓ | ✓ | ✓ | – | – | – |
| `hasSourceMedia` (`src`) | – | – | – | – | ✓ | – | – |
| `hasVolume` | – | – | – | – | ✓ | – | – |
| `hasGain` | ✓ | ✓ | ✓ | ✓ | ✓ | – | – |

Sources: Shape `ShapeElementTypeImpl.java:59-79`, Text `TextElementTypeImpl.java:50-70`, Drawing `DrawingElementTypeImpl.java:43-63`, Scene `NestedSceneElementTypeImpl.java:55-75`, Audio `SceneElementType.java:34-53`, Camera `:215-236`, NullObject `:637-657`.

`hasGain` is true for visual types because a video fill carries audio. `hasVolume` (only Audio) controls whether `gain` is exposed as a keyable property lens (`SceneElementKt.java:548-552`), while `hasGain` controls XML serialization of `<gain>` (`:1736`).

### 4.3 Derived capabilities (`scene/SceneElementTypeKt.java:49-70`, `SceneElementKt.java:1201`)

| Function | True for |
|---|---|
| `canBecomeClippingMaskChild` | All except NullObject, Camera, Audio. |
| `canBecomeClippingMaskParent` | All except NullObject, Camera, Audio. |
| `supportsIntrinsicFill` | Drawing, Scene. |
| `supportsMediaFill` | Shape, Text. |
| `hasFill` | Any of the five `hasFill*` flags. |

### 4.4 Per-type field usage

| Type | Type-specific fields | Extra XML |
|---|---|---|
| Shape | `outline` (free path) **or** `liveShape` (parametric shape), `stroke`, fill fields | Attribute `s` = live-shape id without the `com.alightcreative.shapes.` prefix; `<path>` with `<contour closed exclude>` and `<knot in out d>` children; live-shape params as `<property>` (`ShapeElementTypeImpl.java:995-1184, 1213-1740`). |
| Text | `text: StyledText`, `stroke`, fill fields | `<text>` attributes `font`, `size`, `align`, `wrapWidth` and text body. |
| Drawing | `drawing: Drawing` (freehand strokes), fill fields | `<drawing>` with `<stroke>` children. |
| Scene | `nestedScene`, `linkedSceneUUID`, `userElementParamValues`, `inTime`/`outTime` (only when `nestedScene.reTimingMethod == OFF`), `speedMap` | Attribute `link` = UUID; child `<scene>`; `<property>` user params (`NestedSceneElementTypeImpl.java:442-470`). |
| Audio | `src`, `inTime`, `outTime`, `loop`, `gain`, `speedMap` | Attributes `src`, `inTime`, `outTime`, `loop`. |
| Camera | `transform`, `cameraProperties` | Attribute `type`; children `<fov>`, `<focus-blur enabled>{strength, depth-of-field, distance}`, `<fog enabled>{color, near-z, far-z}` (`SceneElementType.java:428-492`). |
| NullObject | `transform` only (a pure parenting handle) | Also writes the camera `type` attribute, which looks like a copy-paste artifact (`:861`). |

## 5. `SceneElement`

`scene/SceneElement.java:32-158`. 39 constructor properties, plus two lazy derived values and a cached hash. Defaults come from the `$default` constructor at `:160-162`. The **XML default** column shows the value `unserializeBaseSceneElement` uses when the attribute or child is absent (`SceneElementKt.java:1767-1895`); it differs from the constructor default in several places.

| # | Field | Type | Ctor default | XML default | Meaning | Conf. |
|---|---|---|---|---|---|---|
| 1 | `type` | `SceneElementType` | required | from tag | Element kind. | C |
| 2 | `startTime` | `int` ms | required | required (`startTime missing` error) | Start on the **parent scene's** timeline. | C |
| 3 | `endTime` | `int` ms | required | required | End on the parent timeline (exclusive-ish; see [06 §2](06-keyframes-easing-animators.md)). | C |
| 4 | `id` | `long` | required | `0` | Unique id within the project. XML `id`. | C |
| 5 | `engineState` | `EngineState(trackId: long)` | required | new `trackId` from the global counter `nCS/C16050j.m78336n()` | Runtime handle for the playback engine track. Regenerated on load and by `recreateEngineState` (`SceneElementKt.java:1539`). Not serialized. | C |
| 6 | `label` | `String` | required | `""` | User label. `displayLabel` falls back to the text content for blank-labelled text elements (`:1177-1180`). | C |
| 7 | `transform` | `KeyableTransform` | `KeyableTransform(location = (0,0,0))` with other defaults (§6.1) | `<transform>` defaults | Position, scale, rotation and so on. | C |
| 8 | `fillColor` | `Keyable<SolidColor>` | opaque **black** `(0,0,0,1)` | **white** | Solid fill colour. | C |
| 9 | `fillImage` | `Uri?` | `null` | `null` | Image used when `fillType == MEDIA`. | C |
| 10 | `fillVideo` | `Uri?` | `null` | `null` | Video used when `fillType == MEDIA`. | C |
| 11 | `fillGradient` | `GradientFill` | `GradientFill.DEFAULT` | `<gradient>` | Gradient fill (§6.2). | C |
| 12 | `fillType` | `FillType` | `NONE` | inferred: `MEDIA` if fillImage or fillVideo is set; else `INTRINSIC` for Drawing or Scene; else `COLOR` for Shape or Text; else `NONE` (`:1886-1894`) | Fill source (§6.2). | C |
| 13 | `mediaFillMode` | `TextureCropMode` | `FILL` | **`STRETCH`** (also for unknown values) | How a media fill maps to the shape's bounds (§6.2). | C |
| 14 | `outline` | `KeyableCompoundCubicBSpline` | `EMPTY` (one empty closed contour) | `<path>` | Shape geometry (§6.9). | C |
| 15 | `src` | `Uri` | `Uri.EMPTY` | `Uri.EMPTY` | Source media for Audio. | C |
| 16 | `speedMap` | `Keyable<Float>` | `keyable(1.0)` | from attribute `speed` (default 1) or child `<speedMap>` | Playback speed of the element's media or nested scene. One keyframe means constant speed; more means a speed ramp ([06 §8](06-keyframes-easing-animators.md#8-speed-ramps-timemapping)). | C |
| 17 | `liveShape` | `LiveShapeRef` | `LiveShapeRef.NONE` (`id = null`) | from attribute `s` | Parametric shape reference (§6.10). | C |
| 18 | `inTime` | `int` ms | required | `0` | Media or nested-scene time at which playback starts (trim in). | C |
| 19 | `outTime` | `int` ms | required | `Integer.MAX_VALUE` | Media time at which playback ends (trim out). | C |
| 20 | `loop` | `boolean` | required | `false` | Loop media between `inTime` and `outTime`. | C |
| 21 | `gain` | `Keyable<Float>` | `keyable(1.0)` | `<gain>` default 1 | Audio gain (linear multiplier, Inferred). | C / I |
| 22 | `text` | `StyledText` | `StyledText("", 18, LEFT, 512, "")` | `<text>` | Text content and style (§6.8). | C |
| 23 | `blendingMode` | `BlendingMode` | `NORMAL` | `NORMAL` (also for unknown ids) | Compositing mode (§6.3). | C |
| 24 | `nestedScene` | `Scene` | `SceneKt.EMPTY_SCENE` | child `<scene>` | Child composition of a group or precomp. | C |
| 25 | `linkedSceneUUID` | `UUID?` | `null` | attribute `link` | Non-null means the nested scene is a linked external project or element rather than a plain group. | C |
| 26 | `visualEffects` | `Map<Long, KeyableVisualEffectRef>` | `emptyMap()` | `<effect>` children | Effect instances keyed by instance id (§6.11). | C |
| 27 | `visualEffectOrder` | `List<Long>` | `emptyList()` | document order | Application order of the effect instance ids. `getVisualEffectsInOrder` resolves it (`:1300`). | C |
| 28 | `tag` | `ElementTag` | `NONE` | attribute `tag` | Colour label shown in the timeline (§6.5). | C |
| 29 | `drawing` | `Drawing` | `Drawing.EMPTY` | `<drawing>` | Freehand strokes (§6.12). | C |
| 30 | `userElementParamValues` | `Map<String, KeyableUserParameterValue>` | `emptyMap()` | `<property>` | Values for a template's exposed parameters (nested scenes). | C |
| 31 | `stroke` | `KeyableEdgeDecoration` | `NO_STROKE` | `<path-stroke>` / stroke tag | Outline stroke (§6.4). | C |
| 32 | `borders` | `List<KeyableEdgeDecoration>` | `emptyList()` | `<border>` children | Any number of inner, outer or centred borders, each with a unique `borderId`. | C |
| 33 | `dropShadow` | `KeyableEdgeDecoration` | `NO_SHADOW` | `<shadow>` | Drop shadow. A `<glow>` tag is parsed but throws `NotImplementedError("Implement glow support")` (`:2111+`, JADX comment block). | C |
| 34 | `hidden` | `boolean` | `false` | `false` | Hidden layer (eye toggle). | C |
| 35 | `cameraProperties` | `CameraProperties` | `CameraProperties.DEFAULT` | camera children | Camera settings (§6.7). | C |
| 36 | `parent` | `Long?` | `null` | attribute `parent` | Id of the parent layer for **layer parenting** (§7). This is not the nesting container. | C |
| 37 | `clippingMask` | `boolean` | `false` | `false` | This element acts as a clipping mask (§6.3.1). | C |
| 38 | `templatePPId` | `String?` | `null` | attribute | Template "placeholder" id used by template import. | I |
| 39 | `presetId` | `String?` | `null` | attribute | Id of the preset this element came from. | I |
| — | `nestedSceneSpeedFactor` | `float`, lazy | — | — | Only valid for type `Scene` and an **unkeyed** `speedMap`; returns the constant speed. Otherwise throws `IllegalStateException` (`SceneElement.java:218-227`). | C |
| — | `timeMapping` | `TimeMapping`, lazy | — | — | `speedMap` converted into a time-remapping function over `[inTime, inTime + duration]` ([06 §8](06-keyframes-easing-animators.md#8-speed-ramps-timemapping)) (`:230-232`). | C |
| — | `timeKeyframes` | `Keyable<Float>` | — | — | `timeMapping.itemKeyable`: speed keyframes re-expressed on the element's local timeline. Added to the keyable property lenses (`SceneElementKt.java:1220-1230`). | C |
| — | `_hashCode` | `int` (mutable cache) | `0` | — | `hashCode()` memoizes into this field (`SceneElement.java:630-645`). A safe pattern because the class is immutable. | C |

Derived helpers in `scene/SceneElementKt.java`:

| Helper | Line | Behaviour |
|---|---|---|
| `MAX_SCENE_SIZE` | 84 | `100000`. `InfinityBounds = Region(-100000, -100000, 100000, 100000)` (`:227`). |
| `MINIMUM_ELEMENT_SPEED` | 85 | `0.001`. |
| `fractionalTime(el, t)` | 503 | `(t - start) / (end - start)` → local time `p` ([06 §2](06-keyframes-easing-animators.md)). |
| `sceneTime(el, p)` | 1567 | `(int)((end - start) * p + start)`. |
| `getDurationInSeconds` | 1182 | `(end - start) / 1000`. |
| `getAudioVideoSpeedFactor` | 1126 | Always `1.0`, a vestigial hook. |
| `getEdgeDecorations` | 1187 | `borders + [dropShadow]` if `hasBorderAndShadow`. |
| `getMissingMedia` | 1232 | Checks fillVideo, fillImage or src existence. |
| `getBounds(Scene)` | 1149 | Rectangle centred on the origin, `(-w/2, -h/2, w/2, h/2)`. |
| `getFrame(Scene)` | 1196 | `(0, 0, w, h)`. |
| `getKeyableProperties` / `getKeyablePropertyLenses` / `getAdjustablePropertyLenses` | 520-1230 | Every animatable property of an element, in this order: transform keyables (location, pivot, scale, rotation, opacity, skew); fillColor; gain (if `hasVolume`); stroke size (if `hasOutline`); keyed outline knot points and handles (non-live shapes); drop-shadow colour, size, alpha, offset; each border's colour and size; each visual-effect keyable parameter (float, colour, vec2/3/4, quat); live-shape keyable parameters; camera fov, focus distance, blur strength, depth of field, fog colour, fog far and near; finally `timeKeyframes`. Used by "is time dependent", keyframe retiming and the timeline keyframe strip. |
| `isTimeDependent(el)` | 1456 | True if it has a video fill, any keyed property, or a time-dependent nested scene. |
| `isTimeDependent(scene)` | 1441 | Any element is time dependent, or starts more than 5 ms after 0, or ends more than 5 ms before the duration. |
| `copyAdjustingKeyframeTiming(el, f)` | 451 | Maps every keyframe time through `f` (used by trimming). |
| `absoluteTimingInScene`, `withAbsoluteTimingAndSpeedInScene` | 233, 2248 | Absolute time of a nested element; see [06 §7](06-keyframes-easing-animators.md#7-element-timing-and-nesting). |
| `sceneTimeToMediaTime{Millis,Micros,Nanos}`, `sceneFrameToMediaFrameMillis`, `sceneFrameToMediaTimeMillis` | 1552-1594 | Timeline time to media time with trim and loop; see [06 §6](06-keyframes-easing-animators.md#6-media-time-trim-and-loop). |
| `hitTestAtTime`, `boundsAtTime`, `boundsInScene`, `boundsOverLifetime`, `actualBoundsFor` | 297-450, 1338 | Geometry queries with `WeakHashMap` caches. |
| `mapChildren`, `mapChildrenWithDepth` | 1494, 1513 | Recurse into `nestedScene`. |
| `isValidUserElementTag`, `getUserElementTextProperty` | 1270-1298 | A text element whose text is a valid "user element tag" becomes a template string parameter (`UserElementProperty(id, label, DataType.STRING)`). |

## 6. Value types

### 6.1 Transform

#### `KeyableTransform` (`scene/KeyableTransform.java:13-50`)

| Field | Type | Default | Animatable | Meaning |
|---|---|---|---|---|
| `location` | `Keyable<Vector3D>` | required (factories use `(0,0,0)`) | yes | Anchor position in parent-scene pixels; `z` is depth for the camera (larger z is farther from a camera at negative z; see §6.7). |
| `pivot` | `Keyable<Vector2D>` | `KeyableVector2D.ZERO` | yes | Rotation and scale centre, **relative to `location`** (an offset, not an absolute point). |
| `scale` | `Keyable<Vector2D>` | `KeyableVector2D.ONE` | yes | Non-uniform scale. |
| `rotation` | `Keyable<Float>` | `KeyableFloat.ZERO` | yes | Degrees, clockwise in a y-down space (Android canvas convention). |
| `orientation` | `float` | `0` | **no** | Static pre-rotation in degrees applied inside the pivot frame (after skew). |
| `size` | `float` | `1` | **no** | Static uniform pre-scale applied innermost. |
| `opacity` | `Keyable<Float>` | `KeyableFloat.ONE` | yes | 0..1 multiplier. |
| `skew` | `Keyable<Vector2D>` | `KeyableVector2D.ZERO` | yes | Shear angles in **radians**. The GL path uses `tan(skew)` (`jadx/sources/p484z/AbstractC18069V.java:194-198`); the UI displays `skew × 180/π` degrees (`jadx/sources/f0P/C14233oC.java:1254, 2328`). The `android.graphics` paths pass the raw value to `Matrix.preSkew`, which treats it as a shear factor (tan), so the two paths diverge for large angles. |
| `lockAspectRatio` | `boolean` | `true` | — | UI lock for scale. XML writes it only when false (`TransformKt.java:407-409`). |
| cache | 3 × (`Transform`, `float time`) | — | — | `valueAtTime(float)` keeps a 3-entry most-recently-used cache (`:195-222`). The `valueAtTime(AnimatorEnvironment)` variant is uncached and applies animators. |

`valueAtTime` evaluates each keyable ([06 §3](06-keyframes-easing-animators.md)) and builds a `Transform`. `TransformKt.hasKeyframes` checks only location, scale and rotation (`TransformKt.java:92-95`).

#### `Transform` (`scene/Transform.java:16-156`)

The same fields evaluated at one time, plus `parentTransform: Matrix` (default identity) and the lazy `matrix`. Defaults: location 0, pivot 0, scale 1, orientation 0, size 1, rotation 0, opacity 1, skew 0 (`:87`). `IDENTITY` uses all defaults.

**Matrix composition (Confirmed, `Transform.java:144-156`).** Android `pre*` operations append on the right, so a point `p` in element-local coordinates maps as:

```
M = T(location.xy) · T(pivot) · R(rotation) · S(scale) · K(skew.x, skew.y)
    · T(-pivot) · R(orientation) · S(size)  ·  parentTransform
p_parent = M · p_local
```

- `location.z` is not part of the 2D matrix; the camera uses it (§6.7).
- `matrixReverseRotation` (`:128-140`) is the same but with skew arguments swapped `(y, x)`. `getOptiMatrix(sx, sy, ox, oy)` prepends a viewport scale and offset (`:240-253`).
- `TransformKt.transform(Canvas, t)` applies the same chain to a `Canvas` (without `parentTransform`) (`TransformKt.java:436-449`).
- `getInverse` (`:36-39`) negates rotation, orientation and skew and reciprocates scale. This is **not** a true matrix inverse; it is a component-wise approximation.
- `transformedBy(a, b)` adds locations, pivots and rotations and multiplies scales (`:470+`).

**Element-local coordinates.** Shape outlines, text and drawings are authored around the element origin (0,0) = `location`. A shape with `pivot = (0,0)` therefore rotates about its own centre (**Inferred** from live-shape geometry being centred).

### 6.2 Fill

#### `FillType` (`scene/FillType.java:9-14`)

| Value | Meaning |
|---|---|
| `NONE` | No fill (stroke or border only). |
| `COLOR` | `fillColor`. |
| `MEDIA` | `fillImage` or `fillVideo` mapped by `mediaFillMode`. |
| `GRADIENT` | `fillGradient`. |
| `INTRINSIC` | Use the content's own pixels: drawing strokes' colours, or the nested scene's rendering. Only Drawing and Scene (`supportsIntrinsicFill`). |

XML `fillType` is the lower-case name.

#### `TextureCropMode` = media fill mode (`scene/rendering/TextureCropMode.java:9-12`)

| Value | Meaning (Inferred from names and `MediaFillKt.renderMediaFill`) |
|---|---|
| `STRETCH` | Map the texture to the bounds and ignore aspect ratio. XML default. |
| `FIT` | Letterbox: whole texture visible, aspect preserved. |
| `FILL` | Cover: fill the bounds and crop the excess, aspect preserved. Constructor default. |

XML `mediaFillMode` is the lower-case name and is always written (`SceneElementKt.java:1702-1703`).

#### `GradientFill` (`scene/GradientFill.java:12-58`)

| Field | Type | DEFAULT |
|---|---|---|
| `type` | `GradientType` { `LINEAR`, `RADIAL`, `SWEEP` } | `LINEAR` |
| `startColor` | `SolidColor` | black |
| `endColor` | `SolidColor` | white |
| `startLocation` | `Vector2D` | (0, 0) |
| `endLocation` | `Vector2D` | (1, 1) |

Not keyable. Locations are normalized to the element bounds (**Inferred** from the 0..1 defaults).

#### `SolidColor` (`scene/SolidColor.java:13-153`)

`r, g, b, a: float` in 0..1, **straight (non-premultiplied) alpha**; `a` defaults to 1. Named constants: `TRANSPARENT (0,0,0,0)`, `BLACK`, `WHITE`, `RED`, `GREEN`, `BLUE`, `YELLOW`, `GRAY (0.5)`, `LIGHT_GRAY (0.85)`, palette entries `P1 P2 P3 P6 G3 Y1` and `CHROMA_KEY_GREEN`, `CHROMA_KEY_BLUE` (ARGB ints `-16731840`, `-16758853`). `SolidColorHSV (h, s, v, a)` exists for the picker. Interpolation is component-wise linear on all four channels ([06 §3.2](06-keyframes-easing-animators.md)).

### 6.3 Blending: `BlendingMode` (`scene/BlendingMode.java:12-72`)

Fields: `id` (XML value), `usesBackingStore` (needs a copy of the destination), `blendEffect` (shader effect id that implements it).

| Value | `id` | Backing store | `blendEffect` |
|---|---|:-:|---|
| `NORMAL` | `normal` | – | – |
| `MULTIPLY` | `multiply` | ✓ | `com.alightcreative.blend.colormultiply` |
| `SCREEN` | `screen` | – | – (fixed-function GL blend, Inferred) |
| `MASK` | `mask` | – | – |
| `CLIPPING_MASK` | `clipping-mask` | – | – |
| `EXCLUDE` | string-encrypted constant; `exclude` (Inferred) | – | – |
| `DIFF` | `diff` | ✓ | `com.alightcreative.blend.diff` |
| `EXCLUSION` | `exclusion` | ✓ | `com.alightcreative.blend.exclusion` |
| `LIGHTEN` | `lighten` | ✓ | `…blend.lighten` |
| `DARKEN` | `darken` | ✓ | `…blend.darken` |
| `LIGHTER_COLOR` | `lighter-color` | ✓ | `…blend.lightercolor` |
| `DARKER_COLOR` | `darker-color` | ✓ | `…blend.darkercolor` |
| `COLOR_BURN` | `color-burn` | ✓ | `…blend.colorburn` |
| `LINEAR_BURN` | `linear-burn` | ✓ | `…blend.linearburn` |
| `COLOR_DODGE` | `color-dodge` | ✓ | `…blend.colordodge` |
| `LINEAR_DODGE` | `linear-dodge` | ✓ | `…blend.lineardodge` |
| `OVERLAY` | `overlay` | ✓ | `…blend.overlay` |
| `SOFT_LIGHT` | `soft-light` | ✓ | `…blend.softlight` |
| `HARD_LIGHT` | `hard-light` | ✓ | `…blend.hardlight` |
| `SOFT_OVERLAY` | `soft-overlay` | ✓ | `…blend.softoverlay` |
| `VIVID_LIGHT` | `vivid-light` | ✓ | `…blend.vividlight` |
| `LINEAR_LIGHT` | `linear-light` | ✓ | `…blend.linearlight` |
| `PIN_LIGHT` | `pin-light` | ✓ | `…blend.pinlight` |
| `HUE` | `hue` | ✓ | `…blend.hue` |
| `SATURATION` | `saturation` | ✓ | `…blend.saturation` |
| `COLOR` | `color` | ✓ | `…blend.color` |
| `LUMINANCE` | `luminance` | ✓ | `…blend.luminance` |
| `SUBTRACT` | `subtract` | ✓ | `…blend.subtract` |
| `DIVIDE` | `divide` | ✓ | `…blend.divide` |

`EXCLUDE`'s id comes from a mod string-decryption field (`QiDPjiOCZHDS.RaSQWgNiQxsH`) that has no static initializer, so the literal is not recoverable statically (**Unknown**; `exclude` is the likely value). `MASK` and `EXCLUDE` act on the layers below as alpha masks (keep or cut out) (**Inferred**). XML `blending` is written only when the mode is not `NORMAL`.

#### 6.3.1 Masks and clipping

There are three mechanisms:

1. **`clippingMask = true`** on an element. Mask parent and child rules are in §4.3. Editor reordering uses `EditCategory.ClippingMask(index)` (`scene/EditCategory.java:16-30`). Nested scenes carry the effect through `NestedSceneClippingKt` ([06 §7](06-keyframes-easing-animators.md#7-element-timing-and-nesting)).
2. **Blending modes `MASK`, `CLIPPING_MASK`, `EXCLUDE`**, which make an element a stencil for what is below it.
3. **Shape `exclude` contours.** A `CubicBSpline` contour with `exclude = true` is subtracted from the compound path (a hole) (§6.9).

The exact compositing order belongs to [16](16-rendering-pipeline.md).

### 6.4 Edge decorations: stroke, borders, shadow (`scene/KeyableEdgeDecoration.java:13-145`)

| Field | Type | Ctor default | Meaning |
|---|---|---|---|
| `type` | `EdgeDecorationType` { `BORDER`, `SHADOW`, `GLOW`, `STROKE`, `NONE` } | required | Kind. |
| `direction` | `EdgeDecorationDirection` { `INSIDE`, `OUTSIDE`, `CENTERED` } | `OUTSIDE` | Side of the edge. |
| `enabled` | `boolean` | `false` | On or off. |
| `color` | `Keyable<SolidColor>` | black | Colour. |
| `alpha` | `Keyable<Float>` | 1 | Opacity. |
| `size` | `Keyable<Float>` | 1 | Width or blur radius in px. |
| `hardness` | `Keyable<Float>` | 1 | Edge softness (1 = hard) for borders and shadows. |
| `offset` | `Keyable<Vector2D>` | (0, 0) | Shadow offset. |
| `cap` | `StrokeCap` { `Butt`=`butt`, `Round`=`round`, `Square`=`square` } | `Round` | Stroke cap. |
| `join` | `StrokeJoin` { `Miter`=`miter`, `Round`=`round`, `Bevel`=`bevel` } | `Bevel` | Stroke join. |
| `startStyle` | `StrokeEnd` | `None` | Line-start decoration. |
| `endStyle` | `StrokeEnd` | `None` | Line-end decoration. |
| `endSize` | `float` | `1.5` | Size of end decorations relative to stroke width (Inferred). |
| `borderId` | `int` | `0` | Distinguishes multiple borders; the reader assigns `max(existing) + 1` (`SceneElementKt.java`, JADX comment block near `:2111`). |

`StrokeEnd` ids (`scene/StrokeEnd.java:10-23`): `none`, `arrow`, `t-line`, `square`, `FilledSquare` (encrypted id, likely `square-filled`), `diamond`, `diamond-filled`, `arrow-hollow`, `arrow-filled`, `circle-hollow`, `circle-filled`, `teardrop-hollow`, `teardrop-filled`.

Predefined "disabled" templates (`:80-118`), all `enabled = false`:

| Constant | type | direction | color | size | other |
|---|---|---|---|---|---|
| `NONE` | NONE | OUTSIDE | black | 1 | — |
| `NO_INNER_BORDER` | BORDER | INSIDE | white | 6 | — |
| `NO_OUTER_BORDER` | BORDER | OUTSIDE | white | 6 | — |
| `NO_CENTERED_BORDER` | BORDER | CENTERED | white | 4 | — |
| `NO_STROKE` | STROKE | CENTERED | black | 4 | — |
| `NO_SHADOW` | SHADOW | OUTSIDE | black | 4 | hardness 0, offset (3, 3) |
| `NO_GLOW` | GLOW | CENTERED | white | 4 | hardness 0 |

On save, each decoration is diffed against the matching template and only non-default parts are written (`SceneElementKt.java:1743-1764`). `EdgeDecoration` (non-keyable) and `EdgeDecorationKt` (1047 lines) hold the evaluated form and the XML code.

### 6.5 `ElementTag` (`scene/ElementTag.java:24-89`)

Timeline colour label. JADX could not restore the enum, but values are clear (`:46-59`):

| Value | XML `id` | Colours (light, dark) |
|---|---|---|
| `NONE` | `""` | transparent |
| `RUBY` | `+ruby` | FF1D00, EF4F1B |
| `RED` | `+red` | EE4767, BA2D42 |
| `ORANGE` | `+orange` | FAA261, D66D32 |
| `YELLOW` | `+yellow` | FAD961, FFF9A1 |
| `GREEN` | `+green` | 52CCBC, 90F7EC |
| `BLUE` | `+blue` | 46A7EE, 52C8F6 |
| `DARKBLUE` | `+darkblue` | 1D6BD6, 0E579C |
| `PURPLE` | `+purple` | 9621F0, CB6FDA |
| `MAGENTA` | `+magenta` | D500FF, C817A5 |
| `GRAY` | `+gray` | F0F0F0, A9A9A9 |
| `BLACK` | `+black` | 595959, 242424 |

The colour pair is a `p482yc/C17917M`. Camera and null-object outlines use its first colour.

### 6.6 Media trimming fields

`inTime`, `outTime`, `loop` and `speedMap` together define which media time plays at a given timeline time. They apply to Audio (`src`), video fills (`fillVideo`) and nested scenes with `reTimingMethod == OFF`. The math is in [06 §6](06-keyframes-easing-animators.md#6-media-time-trim-and-loop). `TrimmingKt.trimStart` and `trimEnd` (`scene/TrimmingKt.java:24-86`) move `startTime`/`endTime`, rescale every keyframe time so keyframes keep their absolute timeline position, and recompute `inTime`/`outTime` through the speed function. They return `null` if the remaining duration is under 1 ms.

### 6.7 Camera

#### `CameraProperties` (`scene/CameraProperties.java:12-70`)

| Field | Type | DEFAULT | Meaning |
|---|---|---|---|
| `type` | `CameraType` { `Perspective`=`perspective`, `Orthographic`=`orthographic` } | `Perspective` | Projection. |
| `fov` | `KeyableFloat` | 60 | Field of view in degrees, across the larger scene dimension. |
| `focusBlurEnabled` | `boolean` | false | Depth-of-field blur on or off. |
| `focusDistance` | `KeyableFloat` | 500 | Focus plane distance (scene px along z). |
| `focusDepthOfField` | `KeyableFloat` | 100 | In-focus band width. |
| `focusBlurStrength` | `KeyableFloat` | 0.5 | Blur multiplier. |
| `fogEnabled` | `boolean` | false | Distance fog on or off. |
| `fogColor` | `KeyableSolidColor` | white | Fog colour (alpha = maximum fog). |
| `fogNearZ` | `KeyableFloat` | 0 | Fog starts at this distance. |
| `fogFarZ` | `KeyableFloat` | 500 | Fog reaches full strength at this distance. |

#### Camera math (`scene/CameraElementKt.java`, **Confirmed**)

- `zoom(fov) = max(W, H) / 2 / tan(fov/2)` (`calcCameraZoom`, `:196-199`). The default camera (`makeDefaultCamera`, `:225-232`) sits at `(W/2, H/2, -zoom(60))`, spans `0..totalTime`, id 0, label "Camera", and fixed track id `640982598`. At that distance a z=0 layer has scale 1.
- Active camera at time t (`getActiveCameraAtTime`, `:201-210`): iterate top-level elements; take the first non-hidden `Camera`, and switch to a later one whose `[start, end]` contains t. If there is none, use the default camera.
- `bakeCameraInternal` (`:72-175`) projects one element through the camera. With `cam = camera.transform` after scripts and parenting, translated by `-center`, and `el = element.transform`:
  - `dz = el.location.z - cam.location.z`. If `dz ≤ 0`, the element is **hidden** (behind the camera).
  - `k = zoom(fov)/dz` for Perspective, `1` for Orthographic.
  - New location: `center + k · rot2D(el.loc + el.pivot - center - cam.loc, -cam.rotation) - el.pivot`. New scale `el.scale · k`. New rotation `el.rotation - cam.rotation`.
  - Fog: if enabled, inject a `com.alightcreative.solidcolor` effect with `color = fogColor` (alpha 1), `alpha = fogColor.a · clamp((dz - near)/(far - near), 0, 1)`, `blendMode 0`.
  - Focus blur: if enabled, `blur = max(|focusDistance - dz| - dof, 0) · strength / (dz + dof/2)`. If > 0, inject `com.alightcreative.effects.gaussianblur` with `strength = blur`.
  - If the camera has a visible `com.alightcreative.effects.motionblur4` and the element does not, copy it onto the element.
  - In "camera preview" user mode, the active camera element itself is hidden.
- `calcCameraDimensions(scene, fov, distance)` gives the visible rectangle at a distance. `calcCameraFov` is the inverse of zoom.

### 6.8 Text: `StyledText`, `StyleParams`, `StyledTextAlign`

| Class | Field | Type | Default |
|---|---|---|---|
| `StyledText` (`scene/StyledText.java:15-37`) | `text` | `String` | `""` |
| | `fontSize` | `float` | `18` |
| | `align` | `StyledTextAlign` { `LEFT`, `CENTER`, `RIGHT`, `JUSTIFY` } | `LEFT` |
| | `wrapWidth` | `int` px | `512` |
| | `font` | `String` (font id or path) | `""` (system default) |
| `StyleParams` (`scene/StyleParams.java:22-74`) | `letterSpacing` | `float` | `0` |
| | `lineSpacing` | `float` (multiplier) | `1` |
| `StyledTextWithParams` | `text`, `params` | — | — |

Text is not keyable; animation comes from transform and effects (per-character animation is implemented as effects; see [14](14-element-types-deep-dive.md)).

### 6.9 Shape geometry: splines

| Class | Fields | Notes |
|---|---|---|
| `CBKnot` | `p: Vector2D`, `curveIn: OptionalVector2D`, `curveOut: OptionalVector2D` (default `NONE`) | Cubic Bézier knot; handles are absent for corner points. |
| `CubicBSpline` | `knots: List<CBKnot>`, `closed: Boolean`, `exclude: Boolean = false` | One contour; `exclude` makes it a hole. |
| `CompoundCubicBSpline` | `contours: List<CubicBSpline>` | Multi-contour path. |
| `KeyableCBKnot` | `p: Keyable<Vector2D>`, `curveIn`, `curveOut: OptionalKeyableVector2D` | Each knot coordinate animates independently. |
| `KeyableCubicBSpline` | `knots: List<KeyableCBKnot>`, `closed`, `exclude` | `EMPTY` = no knots, closed. |
| `KeyableCompoundCubicBSpline` | `contours: List<KeyableCubicBSpline>` | `EMPTY` = one empty contour. |
| `OptionalKeyableVector2D` | sealed: `NONE` or a `KeyableVector2D` (which extends it) | — |

Path morphing interpolates each knot keyable separately, so both keyframes must share the same knot topology.

**Handle coordinates differ between the two knot forms** (**Confirmed**): in a `KeyableCBKnot` the handles are offsets from `p`; in an evaluated `CBKnot` they are absolute. `valueAtTime(KeyableCBKnot, t)` adds `p` to each present handle, and `keyable(CBKnot)` subtracts it (`CubicBSplineKt.java:1406-1410`, `:770-773`). `toPath`/`toPathSegment` on a `CubicBSpline` therefore use the handles as absolute control points (`:1222-1305`), while `toPathSegment(KeyableCubicBSpline, i, t)` adds `p` itself (`:1306-1344`).

#### `CBSegment` and segment splitting (`scene/CBSegment.java:11-111`, **Confirmed**)

`CBSegment(p1, p2, p3, p4: Vector2D)` is one cubic Bézier segment in absolute coordinates (start, start handle, end handle, end); a second constructor takes eight floats (`:18-20`). It is a plain data class (`copy`, `equals`, `hashCode`, `toString`) with no geometry of its own. Helpers in `CubicBSplineKt`:

| Function | Behaviour | Lines |
|---|---|---|
| `segmentBetween(a: KeyableCBKnot, b: KeyableCBKnot, t)` | `p1 = a.p(t)`, `p2 = a.p(t) + (a.curveOut(t) or 0)`, `p3 = b.p(t) + (b.curveIn(t) or 0)`, `p4 = b.p(t)`. A missing handle becomes a zero offset, i.e. the control point sits on the knot | `:972-979` |
| `splitCubicBezierSegment(u, seg)` | de Casteljau at parameter `u`: `q01 = lerp(p1,p2,u)`, `q12 = lerp(p2,p3,u)`, `q23 = lerp(p3,p4,u)`, `r0 = lerp(q01,q12,u)`, `r1 = lerp(q12,q23,u)`, `s = lerp(r0,r1,u)`; returns `(p1, q01, r0, s)` and `(s, r1, q23, p4)` | `:981-1004` |

The only reader is "insert point on segment" in the point editor: if both adjacent handles are `NONE` the new knot is placed on the straight line; otherwise the segment at the current time is split, the left knot's `curveOut` becomes `q01 − p1`, the right knot's `curveIn` becomes `q23 − p4`, and the new knot `CBKnot(s, in = r0, out = r1)` is inserted after the left knot and converted with `keyable(…)` (handles relative again). All three are written as static (unkeyed) values (`f0P/Wqz.java:3786-3812`).

#### Quadratic B-splines: `QBPoint`, `QBSpline`, `MutableQBSpline` (`scene/QBSplineKt.java:13-89`, **Confirmed**)

| Type | Fields | Notes |
|---|---|---|
| `QBPoint` | `x, y: Float`, `onCurve: Boolean` (`QBPoint.java:13-17`) | TrueType-style point: on-curve point or off-curve quadratic control point |
| `QBSpline` | interface, `points: List<QBPoint>` (`QBSpline.java:8-9`) | Always treated as a closed contour |
| `MutableQBSpline` | extends `QBSpline` with a mutable `points` (`MutableQBSpline.java:8-10`) | — |

Factories `qbSplineFromPoints(vararg)` / `qbMutableSplineFromPoints(vararg)` wrap an array in an anonymous implementation (`:14-52`). `QBSpline.toPath()` builds an `android.graphics.Path` with the TrueType implied-on-point rule (`:54-89`):

```
if points.size < 2: return empty path
first, last, beforeLast = points[0], points[n−1], points[n−2]
start = last.onCurve ? last
      : !first.onCurve ? midpoint(first, last)
      : beforeLast.onCurve ? beforeLast            # as decompiled
      : midpoint(beforeLast, last)
moveTo(start); prev = last
for p in points + [first]:
    if p.onCurve:  prev.onCurve ? lineTo(p) : quadTo(prev, p)
    else if !prev.onCurve: quadTo(prev, midpoint(prev, p))   # implied on-curve point
    prev = p
close()
```

No class outside these four files references `QBSpline`, `QBPoint` or `QBSplineKt` in JADX output (grep over `jadx/sources`), so the quadratic spline is unused in this build. It is **not** used by the drawing tools (drawings are point lists, §6.12) or by shapes (always cubic). **Confirmed** (no references), **Inferred** (it is a leftover, perhaps from font outline import). A rebuild does not need it.

### 6.10 Live shapes: `LiveShapeRef` (`scene/liveshape/LiveShapeRef.java:16-46`)

| Field | Type | Default |
|---|---|---|
| `id` | `String?` | `null` (`NONE` = free path) |
| `paramValues` | `Map<String, KeyableUserParameterValue>` | `emptyMap()` |

`id` is a full id such as `com.alightcreative.shapes.<name>`, one of the 20 `assets/shapes/*.xml` definitions ([10](10-other-assets.md)). When set, `outline` is ignored and geometry comes from the live-shape script.

### 6.11 Effects reference: `KeyableVisualEffectRef` (`scene/visualeffect/KeyableVisualEffectRef.java:20-28`)

| Field | Type | Meaning |
|---|---|---|
| `id` | `String` | Effect id such as `com.alightcreative.effects.gaussianblur` ([09](09-effects-xml-format.md)). |
| `instanceId` | `long` | Key in `SceneElement.visualEffects`. |
| `parameters` | `Map<String, KeyableUserParameterValue>` | Parameter values. |
| `renderGroup` | `int` | Pass grouping. |
| `hidden` | `boolean` | Effect disabled. |
| `locallyApplied` | `boolean` | Applies in local element space. XML `locallyApplied`. |
| `disabledRenderGroups` | `Set<Integer>` | Render groups switched off. |

`KeyableUserParameterValue` (`scene/userparam/KeyableUserParameterValue.java:29-39`) is a tagged union: `dataType: DataType` plus one of `floatValue: Keyable<Float>`, `intValue: int`, `colorValue: Keyable<SolidColor>`, `vec2DValue`/`vec3DValue`/`vec4DValue`, `quatValue: Keyable<Quaternion>`, `booleanValue`, `textureValue: Uri`, `stringValue`. `DataType` (`userparam/DataType.java:11-21`): `FLOAT(float, keyable)`, `INT(int)`, `SOLID_COLOR(vec4, keyable)`, `VEC2`, `VEC3`, `VEC4`, `QUAT(mat4, keyable)`, `BOOLEAN(bool)`, `TEXTURE(AC_ImageInfo)`, `STRING`, `NONE`. The second constructor argument says whether the type is keyable.

### 6.12 Drawing

| Class | Fields |
|---|---|
| `Drawing` | `strokes: List<Stroke>`; `EMPTY`. |
| `Stroke` | `points: List<StrokePoint>`, `color: SolidColor`, `tool: DrawingTool`, `width: float`. |
| `StrokePoint` | `location: Vector2D`, `pressure: float`. |
| `DrawingTool` | `PEN`, `BRUSH` (pressure-sensitive width: bounds use `pressure × width / 2`), `FILL`, `ERASER`. |

Drawings are not keyable (`SceneElementKt.java:1154-1170`).

### 6.13 `MediaUriInfo` (`scene/MediaUriInfo.java:15-70`)

| Field | Type | Default | XML (`<media>`) |
|---|---|---|---|
| `uri` | `Uri` | required | `uri` (e.g. `am-internal:///<sha1>.ext`) |
| `filename` | `String?` | null | `filename` |
| `title` | `String?` | null | `title` |
| `mime` | `String?` | null | `type` |
| `size` | `long` bytes | -1 | `size` |
| `infoUpdated` | `long` epoch ms | `System.currentTimeMillis()` | encrypted attribute name; probably `infoUpdated` |
| `sig` | `String?` | null | `sig` (content signature) |
| `width` / `height` | `int` | -1 | `width`, `height` |
| `orientation` | `int` degrees | -1 | `orientation` |
| `duration` | `long` ms | -1 | `duration` |
| `fphs` | `int` | -1 | `fps` (decimal string) |

### 6.14 Small types

| Type | Definition |
|---|---|
| `Vector2D (x, y)`, `Vector3D (x, y, z = 0)`, `Vector4D (x, y, z, w)` | `float` components. `Quaternion (x, y, z, w: double)`, `IDENTITY = (0, 0, 0, 1)`. |
| `Rectangle (left, top, right, bottom)` | Also constructed from `(origin, size)`; `EMPTY`. |
| `EngineState (trackId: long)` | §5. |
| `ElementTiming (startTime, endTime)` | [06 §7](06-keyframes-easing-animators.md#7-element-timing-and-nesting). |
| `UserElementProperty (id, label, type: DataType)` | Template parameter descriptor. |
| `GroupBoundsMode` | `WRAP_ELEMENTS`, `MATCH_SCENE`, `UNION_ELEMENTS_SCENE`, `AUTO`: size of the nested scene created by `ElementGroupingKt.groupElements` (`:49`). |
| `EditCategory` | Sealed edit descriptors, including `ClippingMask(index)` and `Reorder(from, to)` (`scene/EditCategory.java`). |
| `PosPos (rel: Vector3D, base: Vector2D)` | Parenting bookkeeping. |
| `Axis2D` | `X`, `Y`. |
| `ColorRange (startColor, endColor)` | — |

## 7. Layer parenting (`scene/LayerParentingKt.java`)

`SceneElement.parent` names another element **in the same scene** whose transform the child follows (After Effects-style parenting, independent of nesting).

`applyLayerParenting(el, scene, p)` → `applyParentingInternal(el, scene, p, visited)` (`:33-262`), **Confirmed**:

1. If `parent == null` or `el.id ∈ visited`, return unchanged (cycle guard). If the element has a visible `com.alightcreative.effect.movealongpath3` effect, parenting is skipped.
2. Find the parent by id. Convert the child's local time `p` to scene time, then to the parent's local time `pp`. Run the parent's scripts at `pp` ([15](15-scripting-v8.md)), then recursively apply the parent's own parenting (`visited + el.id`).
3. If the parent has a visible `com.alightcreative.effects.bendwarp`, a special "bend parenting" path positions the child along the bent parent (parameters `originType`, `amount`, `offset`, `oppositeType`, limits). It is long and is left to [14](14-element-types-deep-dive.md).
4. Otherwise read an optional `com.alightcreative.effects.parenthelper` effect on the **child**: `autoRotate` (0 none, 1 from x, 2 from y), `radiusAdjust`, `scaleMode` (0 inherit, 1 ignore, 2 weighted by `scaleWeight`), `rotateMode` (0 inherit, 1 ignore, 2 weighted by `rotateWeight`).
5. With `P = parent.transform(pp)` and `C = child.transform(p)`:
   - `loc = P.loc + rot2D((C.loc + C.pivot - P.pivot) · P.scale, P.rotation) - C.pivot + P.pivot`
   - `scale = mix(1, P.scale, scaleW) · C.scale`; cameras keep `C.scale`.
   - `rotation = P.rotation · rotateW + C.rotation`
   - Opacity, skew, orientation and size are **not** inherited.
   - `autoRotate` adds `loc.x` (or `loc.y`) ÷ (2π · (min(bounds·scale)/2 + radiusAdjust·min(scale))) × 360° of rolling rotation.
6. The result is written back as a constant `KeyableTransform` (`asKeyable`) for that instant.

`getParentTransform` (`:813-820`) evaluates the parent chain at a child time. `updateParent(el, scene, newParent, p)` (`:838+`) re-parents while keeping the child visually in place: it converts every location, rotation and scale keyframe from the old parent space to the new one (`updateParent$O`, inverse rotation, scale division). `checkParent` detects whether `el` is (transitively) parented to an id. `deg2rad = π/180` (`:30`).

## 8. Element lifecycle notes

- **Factories** (`*ElementKt`) build elements with `new EngineState(C16050j.m78336n())` (a fresh track id) and the type-appropriate subset of fields. For example `NestedSceneElement(transform, start, end, scene, uuid, id, label, inTime, outTime, fillType, fillColor, loop, blendingMode, templatePPId)` (`scene/NestedSceneElementKt.java:61-69`), and `CameraElement(..., cameraProperties, trackId)` (`scene/CameraElementKt.java:35-41`).
- **Grouping**: `ElementGroupingKt.groupElements(scene, elements, insertIndex, baseLabel, boundsMode, blendingMode)` (`:49-176`) moves the elements into a new nested `Scene` and inserts one `Scene`-type element.
- **Nested clipping**: `NestedSceneClippingKt.getNestedSceneApplyingClipping` (`:14-32`) pre-trims the children of a `reTimingMethod == OFF` nested scene to `[inTime, inTime + duration·speed]`. It is skipped when `inTime == 0` and the length matches within 8 ms.

## Rebuild notes

- **Keep the "one wide record + type flags" model**, or use a tagged union with shared common fields. The XML format and many helpers assume every element has every field with sensible defaults. Preserve the capability matrix in §4.2 exactly; serialization decisions depend on it.
- **Two default sets.** Constructor defaults (black fill, `FILL` crop) differ from XML-load defaults (white fill, `STRETCH` crop, inferred `fillType`). A loader must use the XML defaults or old projects will render differently.
- **Immutability and structural sharing.** Use persistent data structures (Kotlin data classes, Swift structs, Rust `Arc` trees). Undo, caching (`WeakHashMap` keyed by object identity) and lazy `timeMapping` all rely on value semantics.
- **Ids.** Element ids are `long`, unique per project (`uniquifyIds` repairs duplicates on load). Parenting and effect order use ids, so keep them stable across save and load. `engineState.trackId` is runtime only and should be regenerated.
- **Transform order.** Implement §6.1's matrix chain verbatim, including the static `orientation`/`size` innermost and `pivot` as an offset from `location`. Pick one skew convention (radians → `tan`) and apply it on both CPU and GPU paths; the original is inconsistent.
- **Camera.** Perspective is a per-layer scale by `zoom/dz` plus a 2D rotation, not a real 3D projection. Layers with `dz ≤ 0` are culled. Reproduce fog and focus blur by injecting effects, or with equivalent shader uniforms.
- **Modern approach.** A Rust or Kotlin-multiplatform core with serde-style (de)serializers, an ECS-free tree, and a capability table per element kind. Expose `valueAtTime` as pure functions so rendering, export and scripting share them.

## Open questions

1. The literal `id` of `BlendingMode.EXCLUDE` and of `StrokeEnd.FilledSquare`, and the `<media>` `infoUpdated` attribute name, come from mod-encrypted string fields (**Unknown**; probably `exclude`, `square-filled`, `infoUpdated`).
2. `SceneBookmark.appearance` value meanings.
3. `reTimingAdaptFrameRate` has no readable consumer; its effect is in a PairIP-stubbed path.
4. `SceneType.ELEMENT` semantics compared with `linkedSceneUUID` (saved-as-element projects).
5. Exact semantics of `PrecomposeType.DYNAMIC` and `FIXED` (renderer doc 16).
6. Bodies of the 99 `SceneKt` stubs, especially `uniquifyIds`, `prepElementForAdd`, `checkCanExport` and `getMAX_SUPPORTED_PROJECT_FORMAT_VERSION`.
