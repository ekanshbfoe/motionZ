# 07 · Project XML format (`<scene>` documents)

This document specifies the XML format Alight Motion uses for projects. The same format is used for saved projects (`<id>.xml`), undo snapshots, `.amproj` packages, element presets, templates, the home-tab demo, and the effect preset files. It is reconstructed from the reader and writer code. The goal is that a reimplementation can read every file the app writes, and write files the app accepts.

## Scope & sources

All paths are relative to `analysis/ultra-motion-6.6.6/`. Java paths are under `jadx/sources/`.

| Area | Source |
|---|---|
| Root reader and writer | `com/alightcreative/app/motion/scene/serializer/SceneSerializerKt.java` (`readScene` :171, `serializeScene` :784, `unserializeScene` :836, `writeScene` :884, `getSerializedFormatVersion` :89, `getDeserializedSceneVersion` :77, `fpsStringFromFPHS` :63) |
| Version migrations | `.../serializer/SceneUpgraderKt.java` (`upgradeIfNeeded` :66) |
| Media-replacement fix-ups | `.../scene/bugfix/MediaOrientationUpdaterKt.java` (`withUpdatedMediaFillOf` :122/:207); callers `f0P/C14128cF.java:760`, `com/alightcreative/template/importpreview/p291ui/AbstractC8337aC.java:170` (§5.3) |
| Error type | `.../serializer/MalformedSceneException.java` |
| Element dispatch | `.../scene/SceneElementKt.java` (`elementReaders` :88/:222, `serializeCommonAttributes` :1634, `serializeCommonChildTags` :1718, `unserializeBaseSceneElement` :1767, `unserializeCommonChildTag`, `serialize(Stroke)` :1601, `unserializeStroke`) |
| Element types | `.../scene/SceneElementType.java` (Audio :32, Camera :213, NullObject :635), `ShapeElementTypeImpl.java` (:977 write, :1190 read), `DrawingElementTypeImpl.java` (:500/:516), `NestedSceneElementTypeImpl.java` (:435/:455), `TextElementTypeImpl.java` (:7867/:7894), `SceneElementTypeKt.java` |
| Keyable values | `.../scene/KeyableSerializerKt.java`, `.../scene/KeyableKt.java` (`smoothingFromSerializedString` :932) |
| Animators | `.../scene/animators/AnimatorSerializerKt.java`, `AnimatorKt.java`, `WaveAnimators.java`, `ColorAnimators.java` |
| Easing strings | `com/alightcreative/app/motion/easing/EasingUtilsKt.java` and each `*Easing.serializeToString()` |
| Sub-objects | `TransformKt.java` (:402 write, :101 read), `GradientFillKt.java`, `EdgeDecorationKt.java`, `KeyableEdgeDecoration.java`, `CameraProperties.java`, `CubicBSplineKt.java` (SVG path), `userparam/UserParameterKt.java` (:695 write, :750 read), `visualeffect/VisualEffectKt.java` (:1533 write, :1556 read) |
| Value text helpers | `HI0/YzO.java` (XML helpers), `HI0/DAz.java` (float format), `HI0/AbstractC1296u.java` (value to string), `HI0/AbstractC1292qf.java` (color int and hex), `HI0/gnv.java` (`m4504Uo` hex parse), `GeometryKt.java` (vector parse), `QuaternionKt.java` |
| Real samples | `apktool/assets/hometab/beta_anim.xml` (written by a 2018 debug build, no `ffver`), `apktool/assets/effects/presets/*.xml` (13 files written by Alight Motion 3.6/3.7 on iOS, `ffver="101"`) |

Related docs: data model [05](05-scene-model.md), keyframes and easing math [06](06-keyframes-easing-animators.md), packages and storage [08](08-storage-packages-backup.md), effect XML [09](09-effects-xml-format.md), live shapes and other assets [10](10-other-assets.md).

---

## 1. Pipeline overview

```mermaid
flowchart LR
  subgraph Write
    S[Scene] -->|hasUniqueIds else ISE| W[serializeScene]
    W --> H{pretty?}
    H -->|yes| C[indent + header comment]
    H --> WS[writeScene: scene root]
    WS --> M[media list, if includeExternalMedia]
    WS --> B[bookmark list]
    WS --> E[elements: SceneElementType.serialize]
  end
  subgraph Read
    X[XML string] --> P[XmlPullParser, namespaces on]
    P --> R[readScene]
    R --> U[uniquifyIds]
    U --> G{noUpgrade or noDowngrade?}
    G -->|no| UP[upgradeIfNeeded to ffver 106]
    G -->|yes| OUT[Scene]
    UP --> OUT
  end
```

### 1.1 `serializeScene(scene, pretty=false, uriInfoMap={}, updateModifiedTime=true, includeExternalMedia=true, templateLink=scene.templateLink)`

**Confirmed** (`SceneSerializerKt.java:784-834`).

1. If `SceneKt.hasUniqueIds(scene)` is false, it throws `IllegalStateException("Scene IDs aren't uniquified.")`. Element ids must be unique across the whole tree, including nested scenes. `hasUniqueIds` and `uniquifyIds` are PairIP stubs in `SceneKt` (R1).
2. It uses `android.util.Xml.newSerializer()` and `startDocument("UTF-8", null)`, so the output starts with `<?xml version='1.0' encoding='UTF-8' ?>`. There is no `standalone` attribute.
3. If `pretty` is true, it turns on `indent-output` and writes a comment before the root:
   `Created by Alight Motion (http://alightmotion.com)`, `Exported: <yyyy-MM-dd hh:mm a>`, `5.0.273.1028425 (1028425)`, and `2d5c0f8 (<BUILD_DATE formatted>)`. `BUILD_DATE` is `IvA/AbstractC1496o.f6024n = 1779225379066L`.
4. It writes the root with `writeScene(namespace=null, …, modifiedTime = updateModifiedTime ? now : scene.modifiedTime, includeExternalMedia, templateLink)`.

Known callers (**Confirmed**, grep):

| Caller | pretty | updateModifiedTime | media | Purpose |
|---|---|---|---|---|
| `LdY/C2066j.java:28` | false | false | false | Undo snapshot. The bytes are zlib-deflated (`HI0/AbstractC1295s4.m4572n`), and inflated again on undo (:38). |
| `p384lK/AbstractC15891n.java:172` | **true** | false | false | Export or share the project as XML |
| `p113LM/Wre.java:226`, `p113LM/qYU.java:666`, `p113LM/iwV.java:793` | false | false | false | Project save, package import, package export (`remapMediaUris` first). See [08](08-storage-packages-backup.md). |
| `GWY/AbstractC1193j.java:27`, `r53/C16669w6.java:42`, `p215X/C3507j.java:15` | false | false | false | Project duplicate and save helpers |
| `p120M/xTb.java:358`, `TutorialActivity.java:498` | false | – | – | Re-save a scene as `type=element` (element preset or tutorial) |

### 1.2 `unserializeScene(xml, isPackage=false, noUpgrade=false, noDowngrade=false)`

**Confirmed** (`SceneSerializerKt.java:836-864`).

1. It creates `Xml.newPullParser()` with `process-namespaces=true`, calls `nextTag()`, and then `readScene(parser, ns=null, isPackage, noDowngrade)`.
2. It calls `SceneKt.uniquifyIds(scene)` (PairIP stub). This reassigns duplicate or zero element ids. The old-to-new state is logged as `hasUniqueIds:a->b`.
3. If neither `noUpgrade` nor `noDowngrade` is set, it returns `SceneUpgraderKt.upgradeIfNeeded(scene)`.
4. Error handling: a `MalformedSceneException` that has no position info is re-thrown as `MalformedSceneException("Malformed Scene: <pos>", cause, true)`. An `XmlPullParserException` becomes `MalformedSceneException("Malformed XML: <pos>", cause, true)`. Other exceptions are not wrapped and reach the caller: `IllegalStateException` from the upgrader or from "Did not consume all tag contents", `NotImplementedError` from glow and inner shadow, `NumberFormatException` from easing or animator parsing, and `NoSuchElementException` for an unknown animator type.

Flag usage (**Confirmed**, grep of callers):

| Flag | Who sets it | Effect |
|---|---|---|
| `isPackage=true` | `p113LM/qYU.java:121` (package reader) | Effects are read with `locallyApplied=false`. A leading `local` token is dropped from easing strings. |
| `noUpgrade=true` | `project/AbstractC7992j.java:119` (project list scan) | Returns the raw `formatVersion` for `ProjectInfo` |
| `noDowngrade=true` | `p113LM/iwV.java:235` | Keeps `ffver` 107 and 108 as they are (no mapping to 106) and skips the upgrade |

### 1.3 `MalformedSceneException`

**Confirmed** (`MalformedSceneException.java`). It extends `Exception(message?, cause?)` and adds a field `hasPositionInfo: Boolean`, which defaults to false. Messages thrown directly by format code:

| Message | Thrown from |
|---|---|
| *(none)* | `<kf>` missing `v`, or `v` unparseable. Both `value=` and `<kf>` present. `value=` unparseable (`KeyableSerializerKt`). Shadow with `direction="centered"`. Edge decoration of type NONE. |
| `Animator missing type` / `Animator '<id>' is missing required parameters` | `AnimatorSerializerKt` |
| `Cannot mix <contour> and <knot> at same level within <path>` | `ShapeElementTypeImpl` |
| `Path 'M'/'L'/'C' command has wrong number of parameters`, `Expected 'M' at beginning of contour`, `Only supports 'Z' at end of contour`, `Unexpected token '<t>' in path` | `CubicBSplineKt.compoundCubicBSplineFromSVGPath` :84 |

`XmlPullParserException` (wrapped as "Malformed XML") is thrown for: `startTime missing:`, `endTime missing:` (`SceneElementKt.unserializeBaseSceneElement`), `<property>` without `name` or `type` (`id name: …`), `invalid type '<t>'` (`UserParameterKt`), and `<effect>` without `id` (`VisualEffectKt`; the message text is string-encrypted).

---

## 2. Value encodings

### 2.1 Scalars

| Kind | Write | Read | Evidence |
|---|---|---|---|
| int | `String.valueOf(i)` | `toIntOrNull`. An invalid value falls back to the default. | `YzO.m4441rl` |
| long | `String.valueOf(l)` | `toLongOrNull` | `YzO.m4442t` |
| bool | `"true"` / `"false"` | `Boolean.parseBoolean` (only `"true"`, case-insensitive) | `YzO.m4440nr` |
| float attr (`size`, `speed`, `orientation`, `end-size`, stroke `width`) | `String.format(Locale.ENGLISH, "%f")` → 6 decimals, e.g. `96.000000` | `toFloatOrNull` | `YzO.m4439n` |
| keyframe `t` | `String.format(Locale.ROOT, "%f")` | `Float.parseFloat`. NaN or infinite becomes 0. | `DAz.m4399t`, `XoT/AbstractC3562Xo.m13274rl` |
| keyable float value | `%f` (6 decimals) | `toFloatOrNull`, then NaN or infinite becomes 0 | `AbstractC1296u.m4575rl`, `KeyableSerializerKt` lambda$1 |
| keyable double | `%f` | `toDoubleOrNull` | same |
| drawing point components | `%.2f` (`Locale.ROOT`) | `toFloatOrNull` | `DAz.m4397n` |

Samples written by iOS and older builds use Java and Swift float `toString` forms such as `0.0083661415`. The reader accepts any form that `toFloat` accepts, including exponents.

### 2.2 Colors

- **Write**: `"#" + Integer.toHexString(argb).padStart(8,'0')`, which gives lowercase `#aarrggbb`. ARGB comes from `ColorKt.toInt`: each channel is `(int)(c*255)`, so values are truncated, not rounded. **Confirmed** (`AbstractC1292qf.m4555rl`, `ColorKt.java:210`).
- **Read**: strip a leading `#`, then `(int) Long.parseLong(hex, 16)`, then channels `/255f`. **Confirmed** (`gnv.m4504Uo`, `AbstractC1292qf.m4556t`). Upper or lower case is fine (iOS writes `#FF000000`). **Edge case:** a 6-digit `#rrggbb` parses with alpha 0 (fully transparent). A non-hex value throws `NumberFormatException`, which is not wrapped.

### 2.3 Vectors and quaternions

| Type | Write format | Read rules |
|---|---|---|
| `Vector2D` | `"%.6f,%.6f"` (`Locale.ROOT`) | `toVector2DOrNull` (`GeometryKt.java:1129`): needs at least 2 characters and one comma. **Legacy decimal-comma tolerance:** if a second comma exists, the text before the second comma becomes x with `,` replaced by `.`, and the rest becomes y. So `1,5,2,5` reads as (1.5, 2.5). |
| `Vector3D` | `"%.6f,%.6f,%.6f"` | `toVector3DOrNull` (:1166): a 2-component value is accepted with z=0. More than 3 components gives null. |
| `Vector4D` | `"%.6f,%.6f,%.6f,%.6f"` | `toVector4DOrNull` |
| `Quaternion` | written as its vec4 `x,y,z,w` (`QuaternionKt.getVec4`) | `toQuaternionOrNull` (`QuaternionKt.java:144`): exactly 4 doubles in the order x,y,z,w |

All of the above are **Confirmed**. If a vector does not parse inside `value=` or `v=`, a `MalformedSceneException` is thrown. If it does not parse in a plain attribute such as gradient `start`, the default is used.

### 2.4 Keyables (animatable properties)

Every animatable property is one element whose tag is the property name. **Confirmed** (`KeyableSerializerKt.serialize` / `unserializeKeyable`).

```
<tagName [extra attrs] value="V"/>                       static value
<tagName [extra attrs]> <animator …/>* </tagName>         static value (in value=) + animators
<tagName [extra attrs]> <animator …/>* <kf …/>+ </tagName> keyframed
```

**Write rules**

- If the keyable has no keyframes, nothing is written.
- If it is not keyed, its value equals the supplied default, and it has no animators, the whole tag is omitted. A `null` default means the tag is always written.
- Keyed: animators come first, then one `<kf>` per keyframe. `value` is not written.
- Not keyed: `value` is written if it differs from the default or the default is null. Then animators.

**`<kf>` attributes**

| Attr | Meaning | Default when absent |
|---|---|---|
| `t` | Keyframe time as a **fraction of the element's lifetime** (0…1, `fractionalTime = (ms-startTime)/(endTime-startTime)`, `SceneElementKt.java:503`). **Inferred** from samples (`t="0.28690946"`). | 0 |
| `v` | Value in the type's encoding (2.1–2.3) | required (Malformed) |
| `e` | Easing string (2.5). Omitted when linear. | `linear` |
| `s` | Smoothing: `none` or `auto` (`Smoothing.serializeToString` = lowercase name). Omitted when None. | `none` |

**Read rules**

- The value type is chosen by the type of the default: Float, Double, Vector2D, Vector3D, Vector4D, Quaternion or SolidColor. Any other type throws `IllegalArgumentException`.
- `value=` together with `<kf>` children is Malformed.
- `keyed = (value attr absent) && (at least one <kf>)`.
- With no `value` and no `<kf>`, the result is a single keyframe holding the default at t=0.
- Unknown child tags are skipped.

### 2.5 Easing strings (`e=`)

Tokens are separated by single spaces. Numbers are Java `Float.toString` on write and `Float.parseFloat` on read. **Confirmed** (`EasingUtilsKt.easingFromSerializedString`).

| Token | Arguments (in order) | Class | Notes |
|---|---|---|---|
| `linear` | – | `LinearEasing` | never written on a `<kf>` (read `EasingUtilsKt.java:47-51`; write `easing/LinearEasing.java:49`) |
| `cubicBezier` | p1x p1y p2x p2y | `CubicBezierEasing` | e.g. `cubicBezier 0.42 0.0 0.58 1.0` (read `EasingUtilsKt.java:27-31`; write `easing/CubicBezierEasing.java:233`) |
| `elastic` | stepLength attack decay magnitude | `ElasticEasing` | (read `EasingUtilsKt.java:32-36`; write `easing/ElasticEasing.java:161`) |
| `elasticStep` | stepLength magnitude | `ElasticStepEasing` | (read `EasingUtilsKt.java:72-76`; write `easing/ElasticStepEasing.java:127`) |
| `bounce` | firstStepLength bounciness | `BounceEasing` | (read `EasingUtilsKt.java:37-41`; write `easing/BounceEasing.java:139`) |
| `cyclic` | stepLength sharpness skew decay reserved | `CyclicEasing` | (read `EasingUtilsKt.java:42-46`; write `easing/CyclicEasing.java:204`) |
| `step` | stepLength smoothing | `StepEasing` | (read `EasingUtilsKt.java:57-61`; write `easing/StepEasing.java:126`) |
| `random` | frequency magnitude seed [attenuation warp tilt] | `RandomEasing` | with fewer than 7 tokens: attenuation=0.5, warp=0.5, tilt=0 (read `EasingUtilsKt.java:52-56`; write `easing/RandomEasing.java:208-209`) |
| `reverse` | *another easing string* | `ReversedEasing(base)` | recursive (read `EasingUtilsKt.java:67-71`; write `easing/ReversedEasing.java:85`) |
| `local` | *another easing string* | – | Prefix that is unwrapped recursively. In package mode a leading `local` is always dropped. (read `EasingUtilsKt.java:22-24, 62-66`) |

An unknown head token gives `null`, so the easing falls back to linear. A missing argument throws `IndexOutOfBounds`, which is not wrapped. The math for each easing is in [06](06-keyframes-easing-animators.md).

### 2.6 Animators (`<animator>`)

`<animator type="ID" field1="…" …/>` is a child of a keyable tag. **Confirmed** (`AnimatorSerializerKt`).

- **Write:** `type` is the `@Id` annotation of the class. Then every declared Kotlin member property is written as `name=toString()`.
- **Read:** the parser looks up the class by `type`. For each primary-constructor parameter it reads an attribute of the same name and converts it as `Int`, `IntRange` (`a..b`), `Float`, `ClosedFloatingPointRange<Float>` (`a..b`) or `Boolean`. All parameters must be present, or it throws `MalformedSceneException("Animator '<id>' is missing required parameters")`. An unknown `type` throws `NoSuchElementException`.

The registry is `AnimatorKt.ALL_ANIMATORS`, built from the nested classes of `WaveAnimators` and `ColorAnimators`:

| `type` | Class | Attributes |
|---|---|---|
| `float.sine` | `WaveAnimators.FloatAnimatorSine` | `frequency`, `magnitude` |
| `float.sine.mult` | `FloatAnimatorSineMult` | `frequency`, `high`, `low` |
| `v2d.rnd` | (random 2D) | `frequency`, `magnitudeX`, `magnitudeY` |
| `v2d.sine` | (sine 2D) | `frequencyX`, `frequencyY`, `magnitudeX`, `magnitudeY` |
| `v2d.tri` | (triangle 2D) | `frequencyX`, `frequencyY`, `magnitudeX`, `magnitudeY` |
| `color.sine` | `ColorAnimators.ColorAnimatorSine` | `frequencyR/G/B`, `magnitudeR/G/B` |
| `color.rnd` | `SolidColorAnimatorRandom` | `frequency`, `magnitudeR/G/B` |

### 2.7 Enumerations as text

| Enum | Text values (as written) | Case rule on read | Evidence |
|---|---|---|---|
| `SceneType` | `scene` (never written), `element`, `preset` | uppercased, matched by name | `SceneType.java` |
| `PrecomposeType` (`precompose`) | `off`, `dynamicResolution`, `fixedResolution` | exact tag match. Unknown values become DYNAMIC. | `PrecomposeType.java` |
| `ReTimingMethod` (`retime`) | `stretch`, `freeze`, `loop`, `loop-stretch`, `blank`, `off` | uppercased, `-` becomes `_`. Unknown values become FREEZE (**Inferred** from the null branch). | `ReTimingMethod.java` |
| `FillType` (`fillType`) | `none`, `color`, `media`, `gradient`, `intrinsic` | uppercased | `FillType.java` |
| `TextureCropMode` (`mediaFillMode`) | `stretch`, `fit`, `fill` | uppercased. Unknown values become STRETCH. | `scene/rendering/TextureCropMode.java` |
| `BlendingMode` (`blending`) | `normal`, `multiply`, `screen`, `mask`, `clipping-mask`, *(EXCLUDE: string-encrypted, likely `exclude`)*, `diff`, `exclusion`, `lighten`, `darken`, `lighter-color`, `darker-color`, `color-burn`, `linear-burn`, `color-dodge`, `linear-dodge`, `overlay`, `soft-light`, `hard-light`, `soft-overlay`, `vivid-light`, `linear-light`, `pin-light`, `hue`, `saturation`, `color`, `luminance`, `subtract`, `divide` | exact id. Unknown values become NORMAL. | `BlendingMode.java` |
| `ElementTag` (`tag`) | `+ruby`, `+red`, `+orange`, `+yellow`, `+green`, `+blue`, `+darkblue`, `+purple`, `+magenta`, `+gray`, `+black` (NONE = `""`) | exact id. Unknown values become NONE. Legacy tags without `+` (`tag="green"` in `beta_anim.xml`) therefore load as NONE (**Inferred**). | `ElementTag.java:47-58` |
| `GradientType` | `linear`, `radial`, `sweep` | uppercased. Unknown values become LINEAR. | `GradientType.java` |
| `StyledTextAlign` (`align`) | `left`, `center`, `right`, `justify` | uppercased. Unknown values become LEFT. | |
| `DrawingTool` (stroke `type`) | `pen`, `brush`, `fill`, `eraser` | uppercased. Unknown values become PEN. | |
| `CameraType` (`type` on camera and nullobj) | `perspective`, `orthographic` | exact id. Unknown values become Perspective. | `CameraType` |
| `EdgeDecorationDirection` (`direction`) | `inside`, `outside`, `centered` | uppercased | |
| `StrokeCap` (`cap`) | `butt`, `round`, `square` | id | |
| `StrokeJoin` (`join`) | `miter`, `round`, `bevel` | id | |
| `StrokeEnd` (`start`/`end`) | `none`, `arrow`, `t-line`, `square`, *(FilledSquare: encrypted)*, `diamond`, `diamond-filled`, `arrow-hollow`, `arrow-filled`, `circle-hollow`, `circle-filled`, `teardrop-hollow`, `teardrop-filled` | id | `StrokeEnd.java` |

### 2.8 Path data (`d=`)

This is a restricted SVG path syntax. **Confirmed** (`CubicBSplineKt.java:84`, `:1355`).

- **Write**: `M x y` followed by `C c1x c1y, c2x c2y, x y` or `L x y` segments, and `Z` for closed contours. Coordinates use Java `Float.toString`. A compound path concatenates its contours.
- **Read**: the tokenizer splits on changes between whitespace, letters and numbers. `e`/`E` exponents and leading `-` are handled. Only the **absolute uppercase** commands `M`, `L`, `C` and `Z` are accepted (`ZM` is allowed when merged). `Z` is allowed only at the end of a contour. Anything else is Malformed.

---

## 3. The `<scene>` root

### 3.1 Attributes

| Attr | Type | Write rule | Read default | Model field |
|---|---|---|---|---|
| `title` | string | always | `""` | `title` (`SceneSerializerKt.java` w :889, r :244) |
| `width`, `height` | int | always | 1280, 720 | `width`, `height` (`SceneSerializerKt.java` w :890-891, r :230-233) |
| `exportWidth`, `exportHeight` | int | always | = width / height | export size (`SceneSerializerKt.java` w :892-893, r :235-237) |
| `precompose` | enum 2.7 | always | `dynamicResolution` | `precompose` (`SceneSerializerKt.java` w :894, r :248) |
| `bgcolor` | color | always | `LIGHT_GRAY` (0.85 gray, #FFD8D8D8) | `background` (`SceneSerializerKt.java` w :895, r :239) |
| `totalTime` | int ms | always | **ignored on read**. Recomputed as the max `endTime` of the direct child elements (`Scene.java:74-93`). | – (`SceneSerializerKt.java` w :896; not read) |
| `fps` | decimal | `fpsStringFromFPHS(fphs)` | 30 | `framesPerHundredSeconds = round(fps*100)` (`SceneSerializerKt.java` w :897, r :290) |
| `modifiedTime` | long epoch ms | now or the stored value (1.1) | 0 | `modifiedTime` (`SceneSerializerKt.java` w :898, r :327) |
| `amver` | int | `1028425` | ignored | – (`SceneSerializerKt.java` w :899; not read) |
| `ffver` | int | `getSerializedFormatVersion` (§5) | 106 | `formatVersion` (`SceneSerializerKt.java` w :900, r :271) |
| `am` | string | `<packageName>/5.0.273.1028425` | ignored | – (`SceneSerializerKt.java` w :901; not read) |
| `amplatform` | string | `android` (iOS writes `ios`) | ignored | – (`SceneSerializerKt.java` w :902; not read) |
| `templateLink` | string | only if non-null | null | `templateLink` (`SceneSerializerKt.java` w :903-905, r :340) |
| `type` | enum | only if not SCENE (lowercase) | `scene` | `type` (`SceneSerializerKt.java` w :906-913, r :277-278) |
| `retime` | enum | always (lowercase, `_` becomes `-`) | `freeze` | `reTimingMethod` (`SceneSerializerKt.java` w :914-919, r :298) |
| `thumbnailTime` | int ms | only if ≥ 0 | -1 | `thumbnailTime` (`SceneSerializerKt.java` w :920-922, r :321) |
| `retimeIn`, `retimeOut` | int ms | only if ≠ 0 | 0 | `reTimingInMark/OutMark` (`SceneSerializerKt.java` w :923-928, r :309-315) |
| `retimeAdaptFPS` | bool | always | `EMPTY_SCENE.reTimingAdaptFrameRate` (false, **Inferred**) | `reTimingAdaptFrameRate` (`SceneSerializerKt.java` w :929, r :333) |

All rows are **Confirmed** (`SceneSerializerKt.java:229-358`, `:888-929`) unless marked otherwise. In the per-row citations, "w" is the `writeScene` line and "r" the `readScene` line in `SceneSerializerKt.java`. The JADX output of `readScene` is badly mangled, with duplicated blocks and inverted null tests (`if (attr != null || …) default`). The defaults above give the intended meaning: a missing or unparseable value uses the default.

`fpsStringFromFPHS(f)`: if `f % 100 == 0` it gives `f/100`. For a remainder of 1–9 it gives `f/100 + ".0" + r`. For 10–99 it gives `f/100 + "." + r`. A remainder in −9…−1 gives `""`. Examples: 3000 becomes `30`, 2997 becomes `29.97`, 2405 becomes `24.05`.

### 3.2 Children (any order, mixed)

| Tag | Handling |
|---|---|
| `<media>` | Read: if `uri` is non-blank, a `MediaUriInfo` is added to `scene.mediaInfo` (keyed by Uri). Write: only when `includeExternalMedia`. The set comes from `SceneKt.externalMediaSequence(scene)` (PairIP stub), and the info comes from `uriInfoMap` or the global `MediaUriInfo` cache. |
| `<bookmark>` | `t` (int ms, required: without it the bookmark is dropped) and `a` (appearance int, default 0, written only if ≠ 0). Stored as `bookmarks[t] = SceneBookmark(a)`. |
| element tags | The tag is looked up in `SceneElementKt.elementReaders` (map `xmlTag → SceneElementType.unserializeElement`). Order in the file is z-order (list order). |
| anything else | skipped (`YzO.m4437J2`) |

### 3.3 `<media>` attributes

**Confirmed**. Read at `:388-411`, write at `:943-976`. The constructor order is `MediaUriInfo(uri, filename, title, mime, size, infoUpdated, sig, width, height, orientation, duration, fphs)`.

| Attr | Type | Written when | Read default |
|---|---|---|---|
| `uri` | Uri string | always | required (skipped if blank) |
| `filename` | string | non-null | null |
| `title` | string | non-null | null |
| `type` | MIME string | non-null | null |
| `duration` | long ms | ≥ 0 | -1 |
| `size` | long bytes | ≥ 0 (**Inferred**: decompiled compare register) | -1 |
| `fps` | decimal | fphs ≥ 0 | -1 (stored as fphs) |
| `sig` | string (SHA-1 hex for packaged media) | non-null | null |
| `orientation` | int degrees | ≥ 0 | -1 |
| `infoUpdated` | long epoch ms | > 0 (the attribute name is string-encrypted on write; the reader uses `infoUpdated`) | -1 |
| `width`, `height` | int | both ≥ 0 | -1 |

URI schemes: inside `.amproj` packages media is referenced as `amproj:<entry>` (`p113LM/iwV.java:293`). After import it becomes `am:<file>` (`p113LM/qYU.java:773`). The bundled preset XMLs use `am-internal:///<SHA1-UPPERHEX>.<ext>` with `filename` = the same basename and `sig` = the SHA-1 (sample: `presets2021a.xml`). No readable code resolves `am-internal:`. `sig` is the uppercase SHA-1 of the media bytes. See [08](08-storage-packages-backup.md) §5.4.

---

## 4. Elements

### 4.1 Element tags and capability matrix

`SceneElementType` enum (`SceneElementType.java:28-635`). Capability flags come from each `*ElementTypeImpl`. They control which common attributes and children are written. **Confirmed.**

| Enum | XML tag | Transform | FillType + fillColor/gradient/fillImage/fillVideo | Outline (`<path>`) | Stroke (`path-stroke`) | Border/Shadow | Effects | Blending | Gain | SourceMedia (`src`) | Nested scene | Opacity | Evidence |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Shape | `shape` | ✔ | ✔ | ✔ | ✔ | ✔ | ✔ | ✔ | ✔ | – | – | ✔ | `SceneElementType.java:28`; flags `ShapeElementTypeImpl.java:59-79` (tag :64) |
| Drawing | `drawing` | ✔ | ✔ | – | – | ✔ | ✔ | ✔ | ✔ | – | – | ✔ | `SceneElementType.java:29`; flags `DrawingElementTypeImpl.java:43-63` (tag :50) |
| Scene (group / embedded project) | `embedScene` | ✔ | ✔ | – | – | ✔ | ✔ | ✔ | ✔ | – | ✔ | ✔ | `SceneElementType.java:30`; flags `NestedSceneElementTypeImpl.java:55-75` (tag :61) |
| Text | `text` | ✔ | ✔ | – | ✔ | ✔ | ✔ | ✔ | ✔ | – | – | ✔ | `SceneElementType.java:31`; flags `TextElementTypeImpl.java:50-70` (tag :55) |
| Audio | `audio` | – | – | – | – | – | – | – | ✔ | ✔ | – | – | `SceneElementType.java:32`; flags `SceneElementType.java:34-53` (tag :50) |
| Camera | `camera` | ✔ | – | – | – | – | ✔ | – | – | – | – | – | `SceneElementType.java:213`; flags `SceneElementType.java:215-236` (tag :233) |
| NullObject | `nullobj` | ✔ | – | – | – | – | ✔ | – | – | – | – | – | `SceneElementType.java:635`; flags `SceneElementType.java:637-657` (tag :654) |

The `Stroke` column is the type's `hasStroke` flag, which drives the editor UI. The writer emits `<path-stroke>`, `<border>` and `<shadow>` for every type with `hasBorderAndShadow`, whenever the value is not the default (§4.3).

Image and video layers are **shapes** (or text, drawings or groups) with `fillType="media"` and `fillImage` / `fillVideo` set. There is no separate image or video tag. `SceneElementTypeKt`: intrinsic fill is supported by Drawing and Scene, and media fill by Shape and Text.

### 4.2 Common attributes (`serializeCommonAttributes` :1634 / `unserializeBaseSceneElement` :1767)

| Attr | Type | Write rule | Read default | Evidence (`SceneElementKt.java`) |
|---|---|---|---|---|
| `id` | long | always | 0 (then uniquified) | w :1637; r :1822 |
| `tag` | ElementTag id | if not blank | NONE | w :1638-1640; r :1813 |
| `label` | string | if not blank | `""` | w :1641-1643; r :1791 |
| `hidden` | bool | only `true` | false | w :1644-1646; r :1875 |
| `startTime`, `endTime` | int ms (scene time) | always | **required** (XmlPullParserException) | w :1647-1648; r :1781-1786 |
| `clippingMask` | bool | only `true` | false | w :1649-1651; r :1877 |
| `fillType` | enum | if `hasFillType` | see below | w :1652-1659; r :1824 |
| `blending` | BlendingMode id | if `hasBlendingMode` and not normal | normal | w :1660-1662; r :1835 |
| `fillImage` | Uri | if `hasFillImage` and non-null | null | w :1663-1665; r :1858 |
| `src` | Uri | if `hasSourceMedia` (audio). The attribute name is string-encrypted on write; the reader uses `src`. | `Uri.EMPTY` | w :1673-1674; r :1879 |
| `fillVideo` | Uri | if `hasFillVideo` and non-null (and not source media) | null | w :1684-1685; r :1860 |
| `inTime`, `outTime` | int ms (media trim) | for embedScene with `retime=off`, for source media, or with fillVideo: `inTime` if ≠ 0, `outTime` if ≠ `Int.MAX_VALUE` | 0, `Int.MAX_VALUE` | w :1666-1672, 1675-1680, 1686-1691; r :1798-1800 |
| `loop` | bool | source media or fillVideo, only `true` | false | w :1681-1683, 1692-1694; r :1802 |
| `speed` | float | only if speedMap has exactly 1 keyframe and it is ≠ 1 | 1.0 (becomes a single-keyframe speedMap) | w :1696-1699; r :1796 |
| `mediaFillMode` | enum | **always** (lowercase) | `stretch` | w :1702-1704; r :1862 |
| `parent` | long (element id) | if non-null | null | w :1705-1707; r :1884 |
| `templatePPId` | string | if non-null | null | w :1708-1711; r :1886 |
| `presetId` | string | if non-null | null | w :1712-1715; r :1888 |

**fillType inference on read** (if `fillType` is absent): if `fillVideo` or `fillImage` is present it is `media`. Otherwise, if the type supports intrinsic fill (drawing, embedScene), it is `intrinsic`. Otherwise shape and text get `color`, and all other types get `none`. **Confirmed** (:1880ff).

### 4.3 Common child tags (`serializeCommonChildTags` :1718 / `unserializeCommonChildTag`)

The write order is fixed (below). On read, any order is accepted. **Confirmed.**

| # | Tag | Condition | Content | Default omitted |
|---|---|---|---|---|
| 1 | `<transform>` | hasTransform | §4.4 | – |
| 2 | `<fillColor>` | hasFillColor | keyable SolidColor | WHITE (#ffffffff) |
| 3 | `<gradient>` | hasFillGradient | `type`, `startColor`, `endColor`, `start` (vec2), `end` (vec2). The tag is skipped when equal to the default (`GradientFillKt.java:70`). | defaults LINEAR / black / white / 0,0 / 1,1 |
| 4 | `<effect>`* | hasVisualEffects, in `visualEffectOrder` | §4.6 | – |
| 5 | `<gain>` | hasGain | keyable float | 1.0 |
| 6 | `<speedMap>` | only if speedMap has more than 1 keyframe | keyable float (time-remap speed) | 1.0 |
| 7 | `<border>`* | hasBorderAndShadow, one per border | §4.5 | NO_*_BORDER by direction |
| 8 | `<path-stroke>` | hasBorderAndShadow | §4.5 | NO_STROKE |
| 9 | `<shadow>` | hasBorderAndShadow | §4.5 | NO_SHADOW |

On read, the reader also accepts `<glow>`, but it throws `NotImplementedError("Implement glow support")` (not caught). Unknown tags are skipped.

### 4.4 `<transform>`

**Confirmed** (`TransformKt.java:101-207`, `:402-423`).

| Item | Kind | Write rule | Read default |
|---|---|---|---|
| `lockAspectRatio` | attr bool | only when `false` | true |
| `orientation` | attr float (degrees, applied after pivot: `canvas.rotate(orientation)` in `TransformKt.transform`) | if ≠ 0 | 0 |
| `size` | attr float (uniform post-scale) | if ≠ 1 | 1 |
| `<location>` | keyable **Vector3D** (2D strings accepted, z=0) | if ≠ (0,0,0) | (0,0,0) |
| `<pivot>` | keyable Vector2D | if ≠ (0,0) | (0,0) |
| `<scale>` | keyable Vector2D | if ≠ (1,1) | (1,1) |
| `<skew>` | keyable Vector2D | if ≠ (0,0) | (0,0) |
| `<rotation>` | keyable float (degrees) | if ≠ 0 | 0 |
| `<opacity>` | keyable float 0…1 | if ≠ 1 | 1 |

### 4.5 Edge decorations: `<border>`, `<path-stroke>`, `<shadow>`, `<glow>`

**Confirmed** (`EdgeDecorationKt.java:52-115`, `KeyableEdgeDecoration.java:80-112`). The whole tag is skipped when it equals its "NO_" default. Defaults have `enabled=false`.

| Attr / child | Applies to | Write rule | Read default |
|---|---|---|---|
| `direction` | all | always | – |
| `enabled` | all | only when `false` | true |
| `id` | border | if borderId > 0 | 0. An id that is ≤0 or collides becomes max(existing)+1 (**Inferred** from mangled code). |
| `cap`, `join`, `start`, `end` | path-stroke | if ≠ default (Round, Bevel, None, None) | defaults |
| `end-size` | path-stroke | always (`%f`) | 1.5 |
| `<color>` | all | keyable color vs default | border/glow white, stroke/shadow black |
| `<opacity>` | shadow, glow | keyable float | 1 |
| `<size>` | all | keyable float | inner/outer border 6, centered border 4, stroke 4, shadow 4, glow 4 |
| `<hardness>` | shadow, glow | keyable float | 0 for shadow and glow (constructor default 1) |
| `<offset>` | shadow | keyable vec2 | (3,3) |

How tags map to model fields on read (`SceneElementKt.unserializeCommonChildTag`, switch maps :96-119):

| Tag | Direction | Result |
|---|---|---|
| `border` | inside / outside / centered | appended to `borders` |
| `path-stroke` | centered | `stroke` |
| `path-stroke` | inside / outside | `NotImplementedError` |
| `shadow` | outside | `dropShadow` |
| `shadow` | inside | `NotImplementedError("Implement inner shadow")` |
| `shadow` | centered | Malformed |
| `glow` | any | `NotImplementedError` |

### 4.6 `<effect>` and `<property>`

**Effect.** The attribute names come from mod-encrypted strings and are cross-checked against 275 samples (**Confirmed** by sample, **Inferred** for the exact code literals).

```
<effect id="com.alightcreative.effects.xyz" [hidden="true"] locallyApplied="true|false">
  <property …/>*
</effect>
```

- `id` is required (XmlPullParserException).
- `hidden` defaults to false.
- `locallyApplied` is always written. When read in package mode it is forced to false.
- On read, a new `instanceId` is assigned (`nextEffectInstanceId()`). Effect parameters that are missing from the XML are filled from the effect definition's defaults (`getDefaultKeyableUserParameterValue`).
- Effect parameter schemas are covered in [09](09-effects-xml-format.md).

**Property** (`UserParameterKt.java:695-900`, **Confirmed**). It is used for effect params, live-shape params (`<shape s=…>`) and embedScene user params.

| `type` | Encoding | Keyable? |
|---|---|---|
| `float` | keyable float (`value` or `<kf>`) | yes |
| `int` | `value` int | no |
| `color` | keyable color | yes |
| `vec2` / `vec3` / `vec4` | keyable vector | yes |
| `quat` | keyable quaternion `x,y,z,w` | yes |
| `bool` | `value` = `true` or `false` (read: equals `"true"`) | no |
| `uri` | `value` = Uri (texture) | no |
| `string` | **text content** of the element | no |

`name` is required. An unknown `type` throws `XmlPullParserException("invalid type …")`. For float and color, the default passed on write is null, so `value` is always written. For vec and quat the default is zero or identity, so a zero vector writes `<property name type/>` with no value attribute, and the reader then supplies zero. Samples confirm both forms.

### 4.7 Type-specific content

#### `<shape>`

**Confirmed** (`ShapeElementTypeImpl.java:977-1744`).

- Attr `s` = live-shape id with the `com.alightcreative.shapes.` prefix replaced by `.`, e.g. `s=".rect"`. On read, `.` is expanded back to the full id.
- **Live shape** (`s` present): children are `<property>` param values. Missing params are filled from the `LiveShape` definition (`assets/shapes/*.xml`, [10](10-other-assets.md)). The outline is not stored. It is recomputed with `LiveShapeScriptKt.getShapeOutline(el, 0)`.
- **Freeform** (no `s`): one `<path>` child.
  - Not keyed, single or plain compound path: `<path d="SVG"/>`.
  - Not keyed, and some contour after the first is an exclusion (hole): `<path><contour [exclude="true"] d="…"/>…</path>`.
  - Keyed, one contour: `<path closed="bool"><knot><in/>?<p/><out/>?</knot>…</path>`.
  - Keyed, several contours: `<path><contour [exclude="true"] closed="bool"> <knot>… </contour>…</path>`. A non-keyed contour inside uses `d`.
  - Each `<knot>` has keyable Vector2D children `<p>` (point) and optional `<in>` / `<out>` (curve handles). Whether the handles are relative or absolute is covered by [05](05-scene-model.md) / `CBKnot` (**Unknown** here).
  - `<path>` with a non-blank `d` ignores children. Mixing `<contour>` and `<knot>` is Malformed. An empty `<path>` gives `KeyableCompoundCubicBSpline.EMPTY`.

#### `<text>`

**Confirmed** (`TextElementTypeImpl.java:7867-7941`).

| Attr | Type | Write | Read default |
|---|---|---|---|
| `size` | float `%f` | always | 18 |
| `font` | string font locator, e.g. `googlefonts?name=Montserrat&weight=800` | always | `""` |
| `wrapWidth` | int px | always | 512 |
| `align` | left/center/right/justify | always | left |

Child `<content>` holds the text (written only if the text is non-empty). On read, all text nodes are concatenated. Between two chunks, when the accumulated string is not blank, the reader inserts `" '"` (`YzO.m4438O`, a quirk). Nested tags inside `<content>` are skipped. Character-level styling is not stored in this format. Rich text is handled through effects and properties ([14](14-element-types-deep-dive.md)).

#### `<drawing>`

**Confirmed** (`DrawingElementTypeImpl.java:500-539`, `SceneElementKt.java:1601-1632`). Any number of `<stroke>` children, in order:

| Attr | Encoding | Read default |
|---|---|---|
| `color` | color | BLUE |
| `width` | float `%f` | 5 |
| `type` | pen/brush/fill/eraser | pen |
| `points` | `x,y,pressure;x,y,pressure;…` each `%.2f` | `""`. Point groups with fewer than 3 numbers are dropped. |

A commented-out sample in the presets shows older attributes (`hardness`, `opacity`, uppercase `type="BRUSH"`) that are no longer read.

#### `<embedScene>` (group or nested project)

**Confirmed** (`NestedSceneElementTypeImpl.java:435-492`).

- Attr `link` = `linkedSceneUUID`, for linked projects or templates.
- Children:
  - common tags
  - `<property>`* = `userElementParamValues` (template-exposed params)
  - exactly one nested `<scene>`, written with `writeScene(ns, …, nested.modifiedTime, includeExternalMedia=false, templateLink=null)`. It therefore carries its own `amver`/`ffver`/`am`/`amplatform`/`retime`… but **no `<media>`**.
- Only the first `<scene>` child is read. A missing scene gives `EMPTY_SCENE`.
- For an embedScene, `inTime`/`outTime` are written only when the nested `retime` is `off`.

#### `<audio>`

Common attributes (`src`, `inTime`, `outTime`, `loop`, `speed`) plus `<gain>`, `<speedMap>`. Nothing else. **Confirmed** (`SceneElementType.java:180-210`).

#### `<camera>`

**Confirmed** (`SceneElementType.java:430-632`, `CameraProperties.java`).

- Attr `type` = perspective or orthographic.
- Child `<fov>`: keyable float, always written. Default 60.
- `<focus-blur [enabled="false"]>`: written if enabled, or if any value differs from the default. Children `<strength>` (0.5), `<depth-of-field>` (100), `<distance>` (500) are written unconditionally inside.
- `<fog [enabled="false"]>`: same rule. Children `<color>` (white, default-elided), `<near-z>` (0), `<far-z>` (500).
- On read, the presence of `<focus-blur>` or `<fog>` without `enabled` means **enabled=true**.

#### `<nullobj>`

Common attributes plus a `type` attribute (the camera type id is written for null objects as well) and common children. **Confirmed** (:855-886).

---

## 5. Format versions (`ffver`) and migrations

### 5.1 Version written

`getSerializedFormatVersion(scene)` (`:89-135`, **Confirmed**):

| Condition | `ffver` |
|---|---|
| Any element at any depth has a `speedMap` with more than 1 keyframe (time remapping) | **108** |
| else if `scene.type == PRESET` | **107** |
| else | **106** |

Nested `<scene>` blocks compute their own value.

On read, 107 and 108 are mapped to **106** (`getDeserializedSceneVersion`) unless `noDowngrade`. So 107 and 108 are "forward markers": the current app reads them as 106. **Inferred:** older app versions (which only upgrade to ≤106) reject them with "Project upgrade failed", which keeps files that use newer features away from old clients. A missing `ffver` means 106, so `beta_anim.xml` (no `ffver`) is treated as current. `amver` (app build) is never read.

### 5.2 `upgradeIfNeeded` chain

**Confirmed** (`SceneUpgraderKt.java:66-455`). Each step runs only if `formatVersion < N`, and then sets `formatVersion = N`. `frameMs = 100000 / fphs`.

```mermaid
flowchart LR
  A["<101"] -->|bump| B[101]
  B -->|intrinsic fill fix| C[102]
  C -->|nested retime normalise| D[103]
  D -->|bump| E[104]
  E -->|precompose mode| F[105]
  F -->|mediaFillMode intent| G[106]
  G --> H{==106?}
  H -->|no| X[IllegalStateException]
```

| Step | Action (applied recursively to every element in every nested scene) |
|---|---|
| →101 | Version bump only |
| →102 | For elements whose type supports intrinsic fill (drawing, embedScene) and whose `fillType == NONE`: set `fillType = INTRINSIC` |
| →103 | For each `embedScene` with `matches = |duration(nested) − (end−start)| < frameMs`. **Nested type SCENE:** if `link == null && matches`, the nested `retime=OFF`. Otherwise `retime=FREEZE, retimeIn=0, retimeOut=duration(nested)`. **Nested type ELEMENT:** if `link == null && retime==FREEZE && matches`, `retime=OFF`. Then for every embedScene: `inTime=0, outTime=end−start`. |
| →104 | Version bump only |
| →105 | Root: if `type==ELEMENT`, `precompose = FIXED if shouldUseFixedRes(root) else DYNAMIC`. Otherwise DYNAMIC. Each nested scene: `precompose = FIXED if shouldUseFixedRes(nested) else DYNAMIC`. `shouldUseFixedRes(s)` is true when width ≤ 2048, height ≤ 2048, the scene has elements, and some element has an effect whose definition `getHasWarpEffects`. |
| →106 | **Intended:** set `mediaFillMode = STRETCH` on all elements. **Actual:** the result of `SceneKt.copyUpdatingElement` is discarded (`:430`, `:440`), so this is a version bump only. Because a missing `mediaFillMode` already reads as `stretch`, the outcome is the same. **Inferred** (bug or decompiler artifact). |
| final | If the version is not 106: `IllegalStateException("Project upgrade failed; expected 106 but got N")`. This includes any future `ffver` > 108. |

### 5.3 Media-replacement orientation fix-ups (`scene/bugfix/MediaOrientationUpdaterKt`)

Paths in this section are under `jadx/sources/com/alightcreative/app/motion/scene/` unless given in full. Source file: `bugfix/MediaOrientationUpdaterKt.java` (271 lines; Kotlin source `MediaOrientationUpdater.kt`).

**When it runs.** Despite the `bugfix` package name, this code is **not** part of loading or of `upgradeIfNeeded` (§5.2): no reader, `unserializeScene` or upgrader calls it, and it does not change `ffver`. **Confirmed** (the only call sites in the readable code are the two below; `grep` over `jadx/sources`). It runs when the media of an existing media-filled element is **replaced**, and it edits the scene model so that the result is then saved with the normal writer. The two entry points are:

| Caller | Trigger | What it passes | Evidence | Conf. |
|---|---|---|---|---|
| `ColorAndFillFragment (f0P/C14128cF).onActivityResult` | The user picks new media for the selected element from `MediaBrowser` (extras `selectedUri`, `mediaType`; result code `RESULT_OK`) | `withUpdatedMediaFillOf(scene, selectedElement, uri, mediaType, ContentResolverExt(context))`, then `SceneHolder.setScene(result)` | `jadx/sources/f0P/C14128cF.java:721-764` (call at `:760`, `setScene` at `:763`) | C |
| Template import preview: `TemplateMediaReplace (template/importpreview/p291ui/AbstractC8337aC).qie(scene, path, targets, mediaUriInfo, j2, i2, j3, resolver)` | The user swaps a template's placeholder media for their own media before importing the template | For every element whose `(parentPath, id)` is in `targets` (built by `AbstractC8337aC.m52621KN(scene, oldUri)`, which collects every `fillType=media` element using the old URI at any depth, `:59-99`): first re-trims it (`m52624gh`, `:110-126`), forces `mediaFillMode = fill` (`TextureCropMode.FILL`), then calls `withUpdatedMediaFillOf(scene, element, mediaUriInfo.uri, mediaTypeOf(mediaUriInfo), resolver)`; recurses into nested scenes with the path extended by the group's id | `jadx/sources/com/alightcreative/template/importpreview/p291ui/AbstractC8337aC.java:153-179` (call at `:170`, recursion at `:175`) | C (code); I (trigger: the synthetic accessor `aC.O` at `apktool/smali_classes5/com/alightcreative/template/importpreview/ui/aC.smali:380` has no readable caller, so it is reached from PairIP-stubbed preview code) |

`m52624gh` only touches video replacements (`mediaTypeOf` = `p493zd/AbstractC18209w6.m86034KN`, a MIME-prefix test, `:172`). If the new media is shorter than the required span it clamps `inTime`/`outTime` to the media length (`AbstractC18209w6.m86036Uo` = `duration / 1000`, `:210-213`); otherwise it shifts the trim window by the offsets passed in (`j3`, `i2`). An image-filled element that becomes a video gets `inTime = j3` and `outTime = j3 + (endTime − startTime)`. **Confirmed** (code); the meaning of `j2`/`i2`/`j3` (required span, old trim origin, new start offset) is **Inferred**.

**Algorithm of `withUpdatedMediaFillOf(scene, element, newUri, mediaType, resolver)`** (`bugfix/MediaOrientationUpdaterKt.java:122-205`, **Confirmed**):

1. `mediaType` must be in `MediaType.Companion.rl()` (`p449tu/EnumC17274Ew.java:60-62`, a 2-element set whose constants are obfuscated; **Inferred** to be `{IMAGE, VIDEO}` because `withUpdatedMediaFill` handles only those two and throws `IllegalStateException("Unexpected fill type")` otherwise, `:110-119`). Otherwise it throws `IllegalArgumentException("Cannot replace fill uri of … since it has media type …")` (`:129-131`).
2. `newOrientation` = `mediaUriInfoOf(resolver, newUri, scene).orientation` (`MediaUriInfoKt.java:24`), `oldOrientation` = the same for `element.fillImage ?: element.fillVideo`. A value that is missing or not in `VALID_MEDIA_ORIENTATIONS = [0, 90, 180, 270]` (`:40`, `:68-70`) counts as 0 (`:132-162`).
3. `delta = oldOrientation − newOrientation` in degrees (`:163`). Possible values: 0, ±90, ±180, ±270.
4. If `delta == 0`: only swap the media URI (step 6) and return (`:164-166`).
5. Otherwise, keep the element looking the same on screen with the new media's pixel orientation:
   1. **Children detached.** Every element whose `parent` is this element is re-parented to `null` with `LayerParentingKt.updateParent(child, scene, null, 0)` (`LayerParentingKt.java:838`), which bakes the parent transform into the child's keyframes (`:167-190`).
   2. **Rotation and pivot** (`withUpdatedRotationAndPivot`, `:238-240` → `TransformKt.rotatedWithPivotBy(transform, delta)`, `TransformKt.java:341+`): the pivot keyframes are rotated by `delta` about the origin (`KeyableKt.rotatedBy`, `KeyableKt.java:663`); each location keyframe is shifted by `−(rotatedPivot(t) − pivot(t))` so the pivot stays in place; each rotation keyframe gets `− delta`.
   3. **Skew** (`withUpdatedSkewIfNeeded`, `:242-264`): only when `delta % 180 != 0`. Each skew keyframe `(x, y)` becomes `(−y, −x)` (`KeyableKt.flipped` swaps components, `KeyableKt.java:426`; `KeyableKt.mirrored` negates, `:592`; composed at `:267-270`).
   4. **Live-shape size** (`withUpdatedLiveShapeIfNeeded`, `:78-102`): only when the element's live shape has a `size` parameter (`:60-62`) and `delta != 180`. The `size` keyable's keyframes are flipped (width and height swapped) and written back into `liveShape.paramValues["size"]` (`:105-108`).
   5. **Outline** (`withUpdatedOutlineIfNeeded`, `:220-236`): only when the element has no live shape and a non-empty `outline` (`isOutline`, `:64-66`). Every knot's `p`, `curveIn` and `curveOut` is rotated by `delta` (`KeyableKt.rotatedBy` / `optionalRotatedBy`, `KeyableKt.java:617`).
   6. Order of application: rotation and pivot → skew → live shape → outline → media swap (`:191`).
6. **Media swap** (`withUpdatedMediaFill`, `:110-119`): IMAGE sets `fillImage = newUri, fillVideo = null`; VIDEO sets `fillVideo = newUri, fillImage = null`. `fillType`, trim times and `mediaFillMode` are not changed here.
7. The updated element replaces the old one (`SceneKt.copyUpdatingElement`), then each former child is re-parented back to the element with `updateParent(child, newScene, element.id, 0)` so its world placement is preserved under the new parent transform (`:192-204`).

The list overload `withUpdatedMediaFillOf(scene, toReplace, newUri, mediaType, resolver)` folds the single-element version over `toReplace` (`:207-218`).

**Effect on the saved format.** Nothing new is written: the result is ordinary `<transform>` (`location`, `rotation`, `pivot`, `skew` keyables), live-shape `<property name="size">` value (§4.7) and outline `<path>` data, plus `fillImage`/`fillVideo` attributes (§4.2–§4.7). A reader therefore never needs this code. A **writer or editor** that offers "replace media" must reproduce it, or replacing, for example, a landscape clip with a portrait phone video (orientation 90) makes the layer appear rotated by 90°. **Confirmed** (behaviour); purpose **Inferred** from the names and the arithmetic.

**Quirks (Inferred from the code).**
- The live-shape check compares `delta == 180` only, so `delta = −180` (old 0°, new 180°) swaps the shape's width and height although a half-turn needs no swap. Skew uses `delta % 180`, which handles both signs.
- Only the element's own outline, transform, skew and live-shape size are adjusted. Effects with geometric parameters (for example, points in layer space) and masks on other layers are not rotated.
- Orientation comes from the media probe cache (`mediaUriInfoOf`); if the probe fails both sides count as 0 and nothing is adjusted.

---

## 6. Annotated skeleton

The following skeleton was written for this document to show every construct. Comments give defaults and write rules. Attribute order follows the writer: common attributes (§4.2 order), then type-specific attributes (`s`, `link`, text attributes, `type`). It is not copied from the app.

```xml
<?xml version='1.0' encoding='UTF-8' ?>
<!-- pretty mode only: "Created by Alight Motion…", Exported date, version, git hash -->
<scene title="Demo"                      
       width="1080" height="1920"             
       exportWidth="1080" exportHeight="1920" 
       precompose="dynamicResolution"          
       bgcolor="#ff101820"                     
       totalTime="6000"                        
       fps="29.97"                             
       modifiedTime="1760000000000"
       amver="1028425" ffver="106"             
       am="com.alightcreative.motion/5.0.273.1028425" amplatform="android"
       templateLink="https://alight.link/…"   
       type="element"                          
       retime="freeze"                         
       thumbnailTime="1200"                    
       retimeIn="0" retimeOut="0"              
       retimeAdaptFPS="false">
  <!-- root: totalTime ignored on read; precompose ∈ off|dynamicResolution|fixedResolution;
       templateLink only if set; type omitted when "scene"; retime ∈ stretch|freeze|loop|loop-stretch|blank|off;
       thumbnailTime only if ≥0; retimeIn/retimeOut only if ≠0 -->

  <!-- media table: only with includeExternalMedia; one per external Uri.
       URI scheme shown is the preset style; projects use am:/content:, packages amproj: -->
  <media uri="am-internal:///0123456789ABCDEF0123456789ABCDEF01234567.mp4"
         filename="0123456789ABCDEF0123456789ABCDEF01234567.mp4" title="clip"
         type="video/mp4" duration="4000" size="1048576" fps="30"
         sig="0123456789ABCDEF0123456789ABCDEF01234567" orientation="0"
         infoUpdated="1760000000000" width="1920" height="1080"/>

  <bookmark t="1500"/>                 <!-- a="N" only if appearance ≠ 0 -->

  <!-- 1. freeform shape with media (video) fill, border, stroke, shadow -->
  <shape id="1" tag="+blue" label="Video" startTime="0" endTime="6000"
         fillType="media" blending="screen"
         fillVideo="am-internal:///0123456789ABCDEF0123456789ABCDEF01234567.mp4"
         inTime="500" loop="true" speed="1.500000"
         mediaFillMode="fit" parent="5">
    <transform lockAspectRatio="false" orientation="15.000000">
      <location value="540.000000,960.000000,0.000000"/>
      <scale>
        <animator type="float.sine" frequency="1.0" magnitude="0.1"/> <!-- animators precede kf -->
        <kf t="0.000000" v="0.500000,0.500000"/>
        <kf t="1.000000" v="1.000000,1.000000" e="cubicBezier 0.42 0.0 0.58 1.0" s="auto"/>
      </scale>
      <opacity value="0.800000"/>
    </transform>
    <!-- fillColor omitted (== white); gradient omitted (== default) -->
    <effect id="com.alightcreative.effects.example" locallyApplied="true">
      <property name="amount" type="float" value="0.250000"/>
      <property name="center" type="vec2"/>             <!-- zero vector: no value attr -->
      <property name="enabled" type="bool" value="true"/>
    </effect>
    <gain value="0.500000"/>
    <border direction="outside" id="1"><color value="#ffffffff"/><size value="8.000000"/></border>
    <path-stroke direction="centered" cap="square" end-size="1.500000">
      <color value="#ffff0000"/><size value="4.000000"/>
    </path-stroke>
    <shadow direction="outside"><opacity value="0.500000"/><offset value="6.000000,6.000000"/></shadow>
    <path d="M -270.0 -270.0L 270.0 -270.0L 270.0 270.0L -270.0 270.0Z"/>
  </shape>

  <!-- 2. live shape: params as <property>, outline recomputed -->
  <shape id="2" startTime="0" endTime="3000" fillType="color" mediaFillMode="stretch" s=".roundrect">
    <fillColor value="#ff3366ff"/>
    <property name="cornerRadius" type="float" value="40.000000"/>
  </shape>

  <!-- 3. keyed freeform path with a hole -->
  <shape id="3" startTime="0" endTime="3000" fillType="color" mediaFillMode="stretch">
    <path>
      <contour closed="true">
        <knot><p><kf t="0.000000" v="0.000000,0.000000"/><kf t="1.000000" v="10.000000,0.000000"/></p></knot>
        <knot><in value="-5.000000,5.000000"/><p value="100.000000,0.000000"/><out value="5.000000,5.000000"/></knot>
        <knot><p value="50.000000,80.000000"/></knot>
      </contour>
      <contour exclude="true" d="M 40.0 20.0L 60.0 20.0L 50.0 40.0Z"/>
    </path>
  </shape>

  <text id="4" label="Title" startTime="0" endTime="6000" fillType="color" mediaFillMode="stretch"
        size="96.000000" font="googlefonts?name=Inter&amp;weight=700" wrapWidth="900" align="center">
    <transform><location value="540.000000,400.000000,0.000000"/></transform>
    <content>Hello world</content>
  </text>

  <nullobj id="5" label="Rig" startTime="0" endTime="6000" mediaFillMode="stretch" type="perspective">
    <transform><rotation><kf t="0.000000" v="0.000000"/><kf t="1.000000" v="360.000000"/></rotation></transform>
  </nullobj>

  <camera id="6" startTime="0" endTime="6000" mediaFillMode="stretch" type="perspective">
    <transform><location value="540.000000,960.000000,-1000.000000"/></transform>
    <fov value="60.000000"/>
    <focus-blur><strength value="0.500000"/><depth-of-field value="100.000000"/><distance value="800.000000"/></focus-blur>
    <fog enabled="false"><near-z value="0.000000"/><far-z value="2000.000000"/></fog>
  </camera>

  <drawing id="7" startTime="0" endTime="6000" fillType="intrinsic" mediaFillMode="stretch">
    <stroke color="#ff000000" width="5.000000" type="brush" points="0.00,0.00,0.50;10.00,4.00,0.80"/>
  </drawing>

  <audio id="8" startTime="0" endTime="6000" src="am-internal:///89ABCDEF0123456789ABCDEF0123456789ABCDEF.m4a"
         outTime="6000" mediaFillMode="stretch">
    <gain><kf t="0.000000" v="0.000000"/><kf t="0.100000" v="1.000000"/></gain>
    <speedMap><kf t="0.000000" v="1.000000"/><kf t="1.000000" v="2.000000"/></speedMap> <!-- forces ffver=108 -->
  </audio>

  <embedScene id="9" label="Group" startTime="0" endTime="6000" fillType="intrinsic"
              mediaFillMode="stretch" link="123e4567-e89b-12d3-a456-426614174000">
    <property name="headline" type="string">Editable text</property>
    <scene title="" width="1080" height="1920" exportWidth="1080" exportHeight="1920"
           precompose="dynamicResolution" bgcolor="#00000000" totalTime="6000" fps="30"
           modifiedTime="0" amver="1028425" ffver="106" am="…" amplatform="android"
           type="element" retime="off" retimeAdaptFPS="false">
      <!-- no <media> in nested scenes -->
      <shape id="10" startTime="0" endTime="6000" fillType="color" s=".circle" mediaFillMode="stretch"/>
    </scene>
  </embedScene>
</scene>
```

---

## 7. Other uses of the format

| Use | Notes | Evidence |
|---|---|---|
| Saved projects | `<projectsDir>/<id>.xml` (plus `.xmlbak` / `.xmltmp`) | [08](08-storage-packages-backup.md) |
| Undo stack | deflated serialized scene bytes | `LdY/C2066j.java:28-38` |
| Element presets (`type="element"`) | `p120M/xTb.java:358` re-saves a scene as ELEMENT | **Confirmed** |
| Effect presets | `assets/effects/presets/*.xml` are ordinary scenes (iOS-authored, ffver 101). Their element `label`s carry a preset code (`; t:start`, `; t:end`, `; t:split`, `; t:extend`). They are parsed in `VisualEffectKt.java:861`. | [09](09-effects-xml-format.md) |
| Home-tab demo | `assets/hometab/beta_anim.xml` (2018, old tag ids, no `ffver`) | [10](10-other-assets.md) |
| Packages | `isPackage=true` read path. `amproj:` media URIs inside the zip, rewritten to `am:` on import. | [08](08-storage-packages-backup.md) |

## Rebuild notes

- **Compatibility first.** Read with a lenient pull parser: skip unknown tags, use defaults for unknown or invalid enum values, and accept both `#AARRGGBB` cases. Write exactly the rules above (default elision, fixed child order, `%f` floats, `Locale.ROOT`), so that files round-trip through the original app.
- **Keep the versioning contract.** Write `ffver=106`, or 107 for presets and 108 when any time-remap speedMap has more than one keyframe. On read, map 107/108 to 106. Implement all migration steps up to 106, including the 102 intrinsic-fill fix and the 103 nested-retime rules. Reject a higher `ffver` with a clear error.
- **Ids.** Element ids are `long` values that must be unique across all nested scenes. Uniquify after load (the original logic is a PairIP stub). Use a deterministic strategy such as max+1, and remap `parent` references accordingly (**Inferred** requirement).
- **Keyframe time is normalised (0…1 of element duration).** Changing `startTime` or `endTime` must not move keyframes in relative terms.
- **Live shapes store parameters, not geometry.** A rebuild must ship the same live-shape definitions ([10](10-other-assets.md)) to regenerate outlines.
- **Error model.** Wrap everything (including number and format errors, and unimplemented glow or inner shadow) in one `MalformedScene` error type with a position. The original leaks several unchecked exceptions.
- **Suggested approach.** Use a schema-driven (de)serializer, for example a Kotlin sealed class per element type plus a declarative attribute table built from §4.2–§4.7. Add golden-file tests using the 13 preset XMLs and `beta_anim.xml`.

## Open questions

- Exact string literals that are mod-encrypted in this build: the `<effect>` attribute names (confirmed only via samples), the `infoUpdated` / `src` writer constants, `BlendingMode.EXCLUDE` id, and `StrokeEnd.FilledSquare` id.
- Semantics of `<knot>` `in`/`out` (relative vs absolute handles) and of the `closed` default for multi-contour keyed paths. See [05](05-scene-model.md).
- Whether `SceneUpgraderKt` step 106 really discards its result in the original Kotlin (the decompiled code does).
- `SceneKt.externalMediaSequence`, `hasUniqueIds` and `uniquifyIds` are PairIP stubs. Which URIs count as "external" (content://, file://, am-internal://?) and how ids are reassigned is **Unknown** (R1).
- Whether legacy un-prefixed `tag` values (`green`) were ever migrated. In this build they load as NONE.
