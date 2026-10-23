# 06. Keyframes, easing, animators and time

How every animatable value in Ultra Motion 6.6.6 is stored and evaluated. It covers time units and conversions, the `Keyable` and `Keyframe` model, interpolation per value type, the nine easing curves, procedural animators, speed ramps (`TimeMapping`), nested-scene retiming (`RetimedScene`), and element timing. The data model these attach to is in [05](05-scene-model.md); the XML encoding is in [07](07-project-xml-format.md).

## Scope & sources

All paths are relative to `analysis/ultra-motion-6.6.6/`. **`scene/X.java:N`** means `jadx/sources/com/alightcreative/app/motion/scene/X.java:N`, and **`easing/X.java:N`** means `jadx/sources/com/alightcreative/app/motion/easing/X.java:N`.

| Area | Files |
|---|---|
| Keyable core | `scene/Keyable.java`, `scene/Keyframe.java`, `scene/Smoothing.java`, `scene/KeyableKt.java` (1107 lines), `scene/KeyableFloat/Double/Vector2D/Vector3D/Vector4D/SolidColor/Quaternion.java`, `scene/KeyableTransform.java`, `scene/KeyableCompoundCubicBSpline.java`, `scene/KeyableCubicBSpline.java`, `scene/KeyableCBKnot.java`, `scene/OptionalKeyableVector2D.java`, `scene/MotionPathInfo.java`, `scene/KeyableSerializerKt.java`, `scene/ColorKt.java`, `scene/QuaternionKt.java` |
| Easing | `easing/` (16 files): `Easing`, `SplittableEasing`, `SplittableEasingKt`, `LinearEasing`, `CubicBezierEasing`, `StepEasing`, `BounceEasing`, `ElasticEasing`, `ElasticStepEasing`, `CyclicEasing`, `RandomEasing`, `ReversedEasing`, `EasingHandle`, `HandleStyle`, `EasingKt`, `EasingUtilsKt` |
| Animators | `scene/animators/` (26 files) |
| Time | `scene/TimeKt.java` (all PairIP), `scene/ElementTiming.java`, `scene/SceneElementKt.java`, `scene/rendering/RenderEnvironmentForElement.java`, `scene/TrimmingKt.java` |
| Speed and retiming | `scene/timemapping/` (4 files), `scene/RetimedScene.java`, `scene/ReTimingMethod.java`, `scene/NestedSceneElementKt.java`, `scene/NestedSceneClippingKt.java`; Fellini speed library `jadx/sources/H7v/`, `jadx/sources/p271bK/AbstractC7174n.java`, time value classes `jadx/sources/d2n/C13582Ml.java` and `jadx/sources/d2n/C13584j.java` |

## 1. Big picture

```mermaid
classDiagram
    class Keyable~T~ {
      <<interface>>
      bool keyed
      List~Keyframe~T~~ keyframes
      List~Animator~T~~ animators
      T interp(T a, T b, float p)
      copyWith(keyframes, keyed, animators)
    }
    class Keyframe~T~ {
      T value
      float time
      Easing easing
      Smoothing smoothing
    }
    class Easing {
      <<interface>>
      float interpolate(float t)
      String serializeToString()
      List~EasingHandle~ handles
      copyWithUpdatedHandle(id, pos)
    }
    class SplittableEasing {
      <<interface>>
      split(t) Pair
    }
    class Animator~T~ {
      <<interface>>
      T animate(T value, AnimatorEnvironment env)
    }
    class AnimatorEnvironment {
      <<interface>>
      float time
      float previousFrameTime
      double durationInSeconds
    }
    Keyable *-- Keyframe
    Keyable *-- Animator
    Keyframe --> Easing
    SplittableEasing --|> Easing
    LinearEasing ..|> SplittableEasing
    CubicBezierEasing ..|> SplittableEasing
    StepEasing ..|> Easing
    BounceEasing ..|> Easing
    ElasticEasing ..|> Easing
    ElasticStepEasing ..|> Easing
    CyclicEasing ..|> Easing
    RandomEasing ..|> Easing
    ReversedEasing ..|> Easing
    ReversedEasing --> Easing : baseEasing
    KeyableFloat ..|> Keyable
    KeyableDouble ..|> Keyable
    KeyableVector2D ..|> Keyable
    KeyableVector3D ..|> Keyable
    KeyableVector4D ..|> Keyable
    KeyableSolidColor ..|> Keyable
    KeyableQuaternion ..|> Keyable
    RenderEnvironment --|> AnimatorEnvironment
    FloatAnimatorSine ..|> Animator
    FloatAnimatorSineMult ..|> Animator
    Vector2DAnimatorRandom ..|> Animator
    Vector2DAnimatorSine ..|> Animator
    Vector2DAnimatorTrangle ..|> Animator
    ColorAnimatorSine ..|> Animator
    SolidColorAnimatorRandom ..|> Animator
```

Evaluation of one property at one frame (**Confirmed**, `scene/KeyableKt.java:1052-1077`):

```mermaid
flowchart LR
  A[scene time ms] -->|fractionalTime| B[local time p in 0..1]
  B --> C{keyframes}
  C -->|before = closest kf with t<=p| D
  C -->|after = closest kf with t>=p| D
  D[u = after.easing.interpolate of p-before.t over after.t-before.t] --> E[value = interp of before.v, after.v, u]
  E --> F[for each animator: value = animate value, env]
  F --> G[result]
```

## 2. Time units and conversions

| Quantity | Unit | Where | Conf. |
|---|---|---|---|
| Scene and element time (`startTime`, `endTime`, `inTime`, `outTime`, bookmarks, `totalTime`, retime marks, `thumbnailTime`) | **integer milliseconds** | `Scene`, `SceneElement` | C |
| Frame rate | **`framesPerHundredSeconds` (fphs)** = fps × 100, e.g. 3000 = 30 fps, 2997 = 29.97 fps | `Scene.framesPerHundredSeconds`, `MediaUriInfo.fphs` | C |
| Keyframe time | **local fraction `p` of the element's lifespan**: 0 = `startTime`, 1 = `endTime`; values outside 0..1 are allowed | `Keyframe.time` | C |
| Speed-map keyframe time | **source (media) time in nanoseconds**, stored in the float | `SceneElement.speedMap` (§8) | C / I |
| Animator time | local fraction `p`, multiplied by `durationInSeconds` to get seconds | `AnimatorEnvironment` | C |
| Engine time | `d2n/C13582Ml` "Time(nanos)" and `d2n/C13584j` "Duration(nanos)", both inline `long` ns value classes | Fellini bridge | C |

Conversions that are readable (**Confirmed**):

- **Local fraction:** `p = (t_ms - start) / (end - start)` (`scene/SceneElementKt.java:503-506`). Inverse: `t_ms = (int)(start + (end - start) · p)` (`KeyableKt.sceneTimeFromLocalTime`, `scene/KeyableKt.java:749-752`; `SceneElementKt.sceneTime`, `:1567`).
- **Frame to ms:** `t_ms = frame · 100000 / fphs` (integer). Used by `RenderEnvironmentForElement` (`scene/rendering/RenderEnvironmentForElement.java:38-55`), where `100000` appears as `SilenceSkippingAudioProcessor.DEFAULT_MINIMUM_SILENCE_DURATION_US` (an inlined constant equal to 100000).
- **ms to frame:** `frame = (int)(t_ms · fphs / 100000)` (`scene/scripting/ScriptExecutorKt.java:259`).
- **Frame duration:** `100000 / fphs` ms (`ScriptExecutorKt.java:260`, `SceneUpgraderKt.java:86`, `SceneThumbnailMaker.java:336`).
- **Element environment** (`RenderEnvironmentForElement`, `:38-55`): `t = currentFrame·100000/fphs`; `tPrev = t - 100000/rootFphs`; `time = p(t)`; `previousFrameTime = p(tPrev)`; `durationInSeconds = (end - start)/1000`.
- **`AnimatorKt.getNextFrameTime(env) = 2·time - previousFrameTime`** (`scene/animators/AnimatorKt.java:373-376`).
- `fpsStringFromFPHS(f)` writes `f/100` when `f % 100 == 0`, `f/100 + "." + r` for two-digit remainders, `f/100 + ".0" + r` for a one-digit remainder, and `""` for negative remainders (`scene/serializer/SceneSerializerKt.java:63-75`). The reader uses `round(parseDouble(fps) · 100)`, default 30 fps.

### 2.1 `TimeKt` (PairIP, `scene/TimeKt.java:7-52`)

Every function except the constant `NS_PER_MS = 1000000` is a `native` stub. The reconstruction below is **Inferred** from callers and the readable formulas above:

| Stub | Signature | Reconstructed behaviour |
|---|---|---|
| `frameNumberFromTime(t, fphs)` | `int,int→int` | `floor(t · fphs / 100000)` |
| `timeFromFrameNumber(n, fphs)` | `int,int→int` | `n · 100000 / fphs` |
| `frameStartTimeFromFrameNumber(n, fphs)` | `int,int→int` | First ms that falls in frame n: `ceil(n · 100000 / fphs)` |
| `frameEndTimeFromFrameNumber(n, fphs)` | `int,int→int` | Last ms of frame n: `frameStart(n + 1) - 1` |
| `frameNumberFromStartTime(t, fphs)` | `int,int→int` | Frame whose start is at or after t (rounding up) |
| `roundToFrame(t, fphs)` | `int,int→int` | `timeFromFrameNumber(frameNumberFromTime(t))`, i.e. snap down to the frame boundary (used to snap nested start offsets, `SceneElementKt.java:247-249`) |
| `roundToFrameStartTime(t, fphs)` / `roundToFrameEndTime(t, fphs)` | `int,int→int` | Snap to the start or end ms of t's frame (absolute timing, `SceneElementKt.java:250, 268`) |
| `differenceFromFrameTime(t, fphs)` | `int,int→int` | `t - roundToFrame(t)` |
| `frameNumberFromMicros(us, fphs)`, `frameNumberFromNanos(ns, fphs)`, `frameNumberFromPTSNanos`, `frameNumberFromPTSTime` | → `int` | Same as `frameNumberFromTime` with unit scaling. The PTS variants probably round to nearest to tolerate encoder jitter. |
| `microsFromFrameNumber`, `nanosFromFrameNumber`, `roundToFrameNanos` | → `long` | `n · 10^11 / fphs` µs (or `10^14 / fphs` ns). |
| `formatTimeMillis(t, sep, flag)`, `formatFrameNumber(n, fphs, sep)`, `formatFPS(fphs)`, `zeroPad2`, `zeroPad3` | → `String` | UI time-code strings (`mm:ss.fff` or `mm:ss:ff`). |

## 3. `Keyable<T>` and `Keyframe<T>`

### 3.1 Data

`Keyable<T>` (`scene/Keyable.java:11-41`):

| Member | Meaning |
|---|---|
| `keyed: Boolean` | `false` means a static value: `keyframes` holds exactly one keyframe whose `time` is ignored (written at t = 0). `true` means animated. |
| `keyframes: List<Keyframe<T>>` | **Unordered** list; lookups scan it (§3.3). Insert helpers append. Never empty: the XML reader inserts the default value if nothing was read (`scene/KeyableSerializerKt.java:195-200`). |
| `animators: List<Animator<T>>` | Procedural modifiers applied after interpolation (§5). |
| `interp(a, b, p)` | Type-specific lerp. |
| `copyWith(keyframes, keyed, animators)` | Immutable update. |

`Keyframe<T>` (`scene/Keyframe.java:17-38`):

| Field | Type | Default | Meaning |
|---|---|---|---|
| `value` | `T` | required | Value at this keyframe. |
| `time` | `float` | `0` | Local fraction `p` (§2). The constructor throws if it is NaN or infinite. |
| `easing` | `Easing` | `LinearEasing` | Easing of the **segment that ends at this keyframe** (incoming segment): evaluation uses `after.easing` (`KeyableKt.java:1031`). `copyWithEasingForTime(t)` writes to the closest keyframe **strictly after** t (`:336-339`). |
| `smoothing` | `Smoothing` { `None`, `Auto` } | `None` | Spatial smoothing for motion paths (§3.5). XML `s="auto"`. |

Concrete keyable classes (all `data class (keyed, keyframes, animators)`):

| Class | `T` | `interp(a, b, p)` | Constants | Source |
|---|---|---|---|---|
| `KeyableFloat` | `Float` | `a + (b - a)·p` | `ZERO`, `ONE` | `scene/KeyableFloat.java:124-125` |
| `KeyableDouble` | `Double` | `a + (b - a)·p` | — | `scene/KeyableDouble.java:99-100` |
| `KeyableVector2D` | `Vector2D` | component-wise lerp | `ZERO`, `ONE`, `UNIT` | `scene/KeyableVector2D.java:139-142` |
| `KeyableVector3D` | `Vector3D` | component-wise lerp | `ZERO`, `ONE`, `UNIT` | `scene/KeyableVector3D.java:137-140` |
| `KeyableVector4D` | `Vector4D` | component-wise lerp | `ZERO`, `ONE`, `UNIT` | `scene/KeyableVector4D.java:137-140` |
| `KeyableSolidColor` | `SolidColor` | lerp on **r, g, b and a**, straight alpha, in sRGB (no linearization) via `ColorKt.plus/minus/times` | `BLACK`, `WHITE`, `GRAY` | `scene/KeyableSolidColor.java:137-140`; `scene/ColorKt.java:112-137` |
| `KeyableQuaternion` | `Quaternion` | **slerp** (below) | `IDENTITY` | `scene/KeyableQuaternion.java:120-123` |

`KeyableVector2D` also extends `OptionalKeyableVector2D` so it can serve as an optional Bézier handle. Default keyables: `KEYABLE_FLOAT_DEFAULT = 0`, `DOUBLE = 0`, `SOLID_COLOR = ColorKt.SolidColor()`, `VECTOR2D/3D/4D = zero` (`KeyableKt.java:46-51`).

**Quaternion slerp** (`scene/QuaternionKt.java:67-90`, **Confirmed**): `d = a·b`; if `d < 0`, negate b and d (shortest arc). If `d > 1 - ε` (ε = 1.1920929e-7), use component-wise linear mix without renormalizing. Otherwise `θ = acos d`, `r = (a·sin((1-p)θ) + b·sin(pθ)) / sin θ`.

**Composite keyables** (not `Keyable` themselves):

| Composite | Structure | Interpolation |
|---|---|---|
| `KeyableTransform` | 6 keyables (location V3, pivot V2, scale V2, rotation F, opacity F, skew V2) + static `orientation`, `size`, `lockAspectRatio` | Each component independently ([05 §6.1](05-scene-model.md)). |
| `KeyableCompoundCubicBSpline` → `KeyableCubicBSpline` → `KeyableCBKnot(p, curveIn, curveOut)` | One `Keyable<Vector2D>` per knot point and per handle | Each knot or handle independently, so morphing needs matching topology. |
| `KeyableEdgeDecoration` | color, alpha, size, hardness, offset keyables | Independent. |
| `CameraProperties` | fov, focus*, fog* keyables | Independent. |
| `KeyableUserParameterValue` | One keyable per data type | Per type. |

### 3.2 Keyframe lookup (`scene/KeyableKt.java:71-237`)

| Function | Rule |
|---|---|
| `closestBeforeTime(t)` | Among keyframes with `time ≤ t`, the one with the largest time. |
| `closestAfterTime(t)` | Among keyframes with `time ≥ t`, the one with the smallest `|t - time|`. |
| `closestStrictlyAfterTime(t)` | Same with `time > t`. |
| `closestSurroundingTime(t)` | Pair `(≤ t, > t)`. |
| `closestToTime(t)` | Minimum `|t - time|`; falls back to `keyframes[0]`. |
| `firstKeyframe` | Minimum time. |

Exactly at a keyframe time, `before` and `after` are the same keyframe.

### 3.3 `valueAtTime` (**Confirmed**)

Two overloads:

- **`valueAtTime(keyable, t: Float)`** (`KeyableKt.java:1024-1050`). Keyframes and easing only; **animators are ignored**.
- **`valueAtTime(keyable, env: AnimatorEnvironment)`** (`:1052-1077`). Same with `t = env.time`, then each animator in list order: `value = animator.animate(value, env)`.

Algorithm:

```
B = closestBeforeTime(t); A = closestAfterTime(t)
if B and A:
    if B === A or A.time == B.time: v = B.value
    else: u = A.easing.interpolate((t - B.time)/(A.time - B.time)); v = interp(B.value, A.value, u)
elif B: v = B.value          # hold after last keyframe
elif A: v = A.value          # hold before first keyframe
else: throw IllegalStateException("before and after kf both null: t=… keyframes=…")
```

The `keyed` flag is **not** consulted. An unkeyed keyable works because its single keyframe is both before and after (or one of them) for every t. Easing output `u` is not clamped, so overshooting easings (elastic, bounce, cubic Bézier with y outside 0..1) extrapolate the value.

**`valueAtTimeOneFrameEarlier(env)`** (`:1079-1106`) evaluates at `env.previousFrameTime`. If that is negative (first frame), it extrapolates `interp(v(t), v(nextFrameTime), -1)`. Animators are still applied with the current env. This is used for motion blur and velocity-based effects.

### 3.4 Keyframe editing helpers (`KeyableKt.java:239-440`)

All edits are **frame-quantized**: two times are "the same keyframe" if they map to the same frame number (`frameNumberFromTime(sceneTimeFromLocalTime(el, t), scene.fphs)`).

| Helper | Behaviour |
|---|---|
| `copyAddingNewKeyframe(scene, el, t)` | Unkeyed: becomes keyed with one keyframe `(currentValue, t)`. Keyed: if a keyframe already sits on t's frame, unchanged; else append `(valueAtTime(t), t)` with linear easing. |
| `copyRemovingKeyframe` | Removes the keyframe on t's frame. Removing the last one sets `keyed = false`, keeping it as the static value. |
| `copyWithValueForTime(…, v)` | Unkeyed: replace the static value. Keyed: replace the value of the keyframe on t's frame (resetting its easing to linear), or append a new keyframe. |
| `copyWithComputedValueForTime(…, f)` | Same with `v = f(old)`. |
| `copyWithOnlyKeyframe` | Keep only the keyframe on t's frame. |
| `copyWithEasingForTime(t, e)` / `copyWithEasingToAllKeyframe(e)` | Set incoming easing. |
| `copyWithSmoothingForTime(t, s)` | Set smoothing on `closestAfterTime(t)`. |
| `copyAdjustingTime(f)` | Remap every keyframe time (trim and retime). |
| `copyAddingAnimator` / `copyRemovingAnimator` | Edit the animator list. |
| `reverseInterpolateFirstFrame(k, d)` (`:642-661`) | If the first keyframe lies within ±d, prepend a keyframe at `first.time - 2d` whose value extrapolates the first segment backwards. For linear and cubic Bézier the next keyframe's easing is evaluated at a negative input; for other easings the slope is estimated from samples at 0.01 and 0.02. |
| `offsetBy`, `scaleBy`, `scaledBy(sx, sy, cx, cy)`, `translatedBy`, `rotatedBy(deg)`, `flipped`, `mirrored` | Value-space transforms applied to every keyframe. |

### 3.5 Motion-path smoothing (`Smoothing.Auto`)

`smoothedVector2DAtTime(keyable, env)` (`KeyableKt.java:772-930`) turns a keyed `Vector2D` into a curved motion path:

1. With fewer than 2 keyframes, return the first value with animators applied.
2. Otherwise, build and cache (in `KeyableKt.motionPathInfoCache`, a `WeakHashMap<Keyable, MotionPathInfo>`) an `android.graphics.Path` plus a `KeyableFloat timeToLengthMap` (initially keyed, empty). The keyframes are sorted by time. For each index `i` with `cur = k[i]`, `prev = k[i-1]` (or null) and `next = k[i+1]` (or null):

```
if prev == null and next?.smoothing == Auto:            # first key, next is Auto
    path.moveTo(cur.value);  map += Kf(0f, cur.time, cur.easing)
elif next != null:
    if prev == null:                                     # first key, next is None
        path.moveTo(cur.value);  map += Kf(0f, cur.time, cur.easing)
    target = (next.smoothing == None) ? next.value : (cur.value + next.value) / 2
    if cur.smoothing == None: path.lineTo(target)
    else /* Auto */:          path.quadTo(cur.value /*control*/, target)
    tEnd   = (next.smoothing == None) ? next.time : cur.time + 0.5·(next.time - cur.time)
    map += Kf(pathMeasure(path).length, tEnd, cur.easing)
elif prev != null:                                       # last key
    path.lineTo(cur.value);  map += Kf(pathMeasure(path).length, cur.time, cur.easing)
```

   So an `Auto` keyframe is never passed through: it is the **control point** of a `quadTo` whose end point is the midpoint between it and the next keyframe (or the next keyframe itself if that one is `None`). The path always ends with a straight `lineTo` to the last keyframe, even if the last keyframe is `Auto`. The first-key `Auto` case only adds the `moveTo`; the curve towards the midpoint is added by the next iteration. Each map keyframe carries `cur.easing` (smoothing defaulted to `None`), and the time mapping is cumulative arc length at segment end. Length is measured with the shared `scratchPathMeasure` (`forceClosed = false`). A `when` on a smoothing value that is neither `None` (mapping 1) nor `Auto` (mapping 2) throws `NoWhenBranchMatchedException`. **Confirmed (smali)**: `apktool/smali_classes3/com/alightcreative/app/motion/scene/KeyableKt.smali:4912-5585`; helpers `d.j.mUb`=`moveTo`, `d.j.xMQ`=`lineTo`, `d.j.gh(path, c, e)`=`quadTo(c.x, c.y, e.x, e.y)` (`apktool/smali_classes5/d/j.smali:253, 289, 508`); `Smoothing` mapping None→1, Auto→2 (`KeyableKt$WhenMappings.smali`).
3. Evaluate: `len = valueAtTime(timeToLengthMap, env.time)` (so the keyframe easing shapes speed along the path); `MotionPathInfo.pathMeasure.getPosTan(len, posAry, tanAry)`; result `Vector2D(pos[0], pos[1])` (the tangent is ignored); then apply every animator in order. **Confirmed (smali).**

The earlier text described the `Auto` point as something the path "curves through"; the smali shows it is an off-curve control point, which this section now reflects. **No caller** of `smoothedVector2DAtTime` exists anywhere in the smali (only `KeyableKt` and its own `sortedBy` comparator reference it), and `transform.location` is a `Vector3D`. It is dead code unless a PairIP stub calls it (**Unknown**; PairIP cannot be recovered statically).

### 3.6 Serialization recap (`scene/KeyableSerializerKt.java:40-200`)

- Unkeyed and equal to the default with no animators: the tag is omitted.
- Unkeyed otherwise: `<tag value="…">` with optional `<animator>` children.
- Keyed: `<tag>` with `<animator>` children first, then `<kf t="p" v="…" [e="easing"] [s="auto"]/>`. `e` is omitted for linear easing and `s` for `None`.
- Reading: `value=` together with `<kf>` children is a `MalformedSceneException`. `t` that is NaN or infinite is coerced to 0 (`XoT/AbstractC3562Xo.m13274rl`). A missing or unparseable `e` means linear.

## 4. Easing

### 4.1 Interface

`Easing` (`easing/Easing.java:9-17`):

| Member | Meaning |
|---|---|
| `interpolate(t: Float): Float` | Maps segment progress `t` (nominally 0..1) to the blend factor. Not clamped. |
| `serializeToString()` | Space-separated text form (table below). |
| `handles: List<EasingHandle>` | Draggable graph handles for the easing editor. |
| `copyWithUpdatedHandle(id, position)` | Returns the easing updated from a dragged handle. |

`SplittableEasing` adds `split(t) → (left, right)` so a segment can be split at t while keeping the curve shape (used when inserting a keyframe mid-segment). Only `LinearEasing` and `CubicBezierEasing` implement it. `SplittableEasingKt.getClamped` clamps all four Bézier coordinates to 0..1.

`EasingHandle(id, position, origin? = null, allowOvershoot = false, dampingFactor = 1.0, handleStyle)` (`easing/EasingHandle.java:16-36`). `origin` is where the handle's guide line is anchored, `dampingFactor` scales drag speed, and `HandleStyle(handleColor, lineColor, isDashed)` sets appearance.

Parsing: `EasingUtilsKt.easingFromSerializedString(s, stripLocal)` (`easing/EasingUtilsKt.java:18-78`) splits on spaces. A leading `local` token is skipped (when `stripLocal` is true or as an explicit `local …` prefix). An unknown keyword returns `null` (the reader then uses linear).

### 4.2 Catalogue

| Class | Serialized form | Default | Splittable | Reversible | Category label (`getExportSnapshotLabel`) |
|---|---|---|:-:|:-:|---|
| `LinearEasing` | `linear` | singleton | ✓ | – (returns itself) | `linear` |
| `CubicBezierEasing` | `cubicBezier p1x p1y p2x p2y` | presets below | ✓ | ✓ (mirrored Bézier) | `bezier` |
| `StepEasing` | `step stepLength smoothing` | (0.25, 0) | – | – | `steps` |
| `BounceEasing` | `bounce firstStepLength bounciness` | (0.3, 0.8) | – | ✓ | `bounce` |
| `ElasticEasing` | `elastic stepLength attack decay magnitude` | (0.25, 1, 0.5, 1) | – | ✓ | `elastic` |
| `ElasticStepEasing` | `elasticStep stepLength magnitude` | (0.2, 0.5) | – | ✓ | `elastic_steps` |
| `CyclicEasing` | `cyclic stepLength sharpness skew decay reserved` | (2/7 ≈ 0.2857143, 0, 0.5, 0, 0) | – | – | `cyclic` |
| `RandomEasing` | `random freq mag seed att warp tilt` (or the legacy 3-arg `random freq mag seed`) | (0.5, 0.5, 0.5, 0.5, 0.5, 0) | – | – | `random` |
| `ReversedEasing` | `reverse <base…>` | — | – | (unwraps) | label of base |

`EasingKt` (`easing/EasingKt.java`): `isBasic` = Linear or Bézier after unwrapping; `getAdvanced = !basic` (premium "advanced easing" gate, see `SceneKt.getHasTrialEasingItem`); `isReversible` is false for Linear, Step, Random and Cyclic (`:221-224`); `reversed(e)` returns Linear unchanged, mirrors Bézier to `(1-p2x, 1-p2y, 1-p1x, 1-p1y)`, unwraps `ReversedEasing`, and otherwise wraps (`:226-236`); `requiresManualOvershoot` is a Bézier with any coordinate outside 0..1; `getUIVisualRange` gives the graph's y-range: Elastic -0.3..2.05, Cyclic -0.5..1.5, Bézier, Linear, Step, Bounce, ElasticStep and Random -0.25..1.25, and Reversed mirrors its base (`:176-203`).

### 4.3 Formulas (all **Confirmed** from code)

Helpers: `mix(a, b, t) = a(1-t) + bt` (`scene/QuaternionKt.java:51-53`); `smoothstep(e0, e1, x) = c²(3 - 2c)` with `c = clamp((x - e0)/(e1 - e0), 0, 1)` (`jadx/sources/HI0/AbstractC1297vd.java:20-23`). `π` is written as `3.14159f` in several places.

#### Linear (`easing/LinearEasing.java`)

`f(t) = t`. Handles "1" at (0.25, 0.25) and "2" at (0.75, 0.75). Dragging either converts it to `CubicBezierEasing` with the other handle fixed at its linear position (`:24-36`).

#### Cubic Bézier (`easing/CubicBezierEasing.java`)

CSS-style curve through (0,0), (p1x, p1y), (p2x, p2y), (1,1). Presets: `EASE_IN (0.42, 0, 1, 1)`, `EASE_OUT (0, 0, 0.58, 1)`, `EASE_IN_OUT (0.42, 0, 0.58, 1)` (`:31-33`).

```
A(a1,a2) = 1 - 3a2 + 3a1 ;  B = 3a2 - 6a1 ;  C = 3a1
bez(s; a1,a2)   = ((A·s + B)·s + C)·s
slope(s; a1,a2) = 3A·s² + 2B·s + C

tForX(x):                                   # Newton-Raphson, :121-148
  x1 = min(p1x, 0.95); x2 = max(p2x, 0.05)  # keeps the x-curve monotone
  k = 3 if x < 0.05 or x > 0.95 else 1;  maxIter = 8k
  s = x; prevSlope = 1000
  repeat i = 0..maxIter:
     m = slope(s; x1,x2); if m == 0: return s
     if i > 2 and |m - prevSlope| < 0.01/k: return s
     s -= (bez(s; x1,x2) - x)/m ; prevSlope = m
  return s

interpolate(x):                             # :221-230
  if p1x == p1y and p2x == p2y: return x    # degenerate = linear
  if x >= 0: return bez(tForX(x); p1y, p2y)
  else:      return x · (bez(tForX(0.01)) - bez(tForX(0))) / 0.01   # linear extrapolation
```

`split(x)` (`:237-256`): de Casteljau at `s = tForX(x)` on the x and y control polygons, then renormalizes each half's handles into 0..1 space. Handles "1" and "2" have origins (0,0) and (1,1); drags clamp x to 0..1 and leave y free.

#### Step (`easing/StepEasing.java:120-123`)

```
L = stepLength, s = smoothing
f(t) = (t - t mod L) + L · smoothstep(L - s·L, L, t mod L)
```

The output holds at the start of each step and ramps (smoothstep) to the next step during the last `s·L` of the step. With s = 0 it is a pure staircase. Handles: `main` at (L, 0), origin (L, L), drag sets `L = clamp(x, 0, 1)`; `smooth` at (L + sL, 1), drag sets `s = clamp((x - L)/L, 0, 1)`.

#### Bounce (`easing/BounceEasing.java:109-136`)

```
f = firstStepLength, b = bounciness
if f == 0: return 1
x = t + f/2 ; s0 = 0 ; L = f ; A = 1
loop:
  end = s0 + L
  if x <= end:
     if (s0 + L/3 > f/2 + 1) or (L < 0.1 and end > f/2 + 1): return 1
     return A · ((2·((x - s0)/L - 0.5))²) + (1 - A)
  L *= b ; A *= b
  if A < 0.005: return 1
  s0 = end
```

The first half-parabola rises from 0 to 1 over `t ∈ [0, f/2]`, then come parabolic bounces of length `f·bⁿ` dipping to `1 - bⁿ`. Handle `main` at ((f + f·b)/2, 1 - b) with damping 0.85; drag sets `f = 2·clamp(x, 0, 1)/(b + 1)` and `b = 1 - clamp(y, 0, 1)`.

#### Elastic (`easing/ElasticEasing.java:51-81, 155-158`)

```
L' = max(stepLength, 0.01)
basic(t) = cos(π·t/L') · | (1 - max(t, 0.005))^(15·decay² + 1) |
f(t) = 1 - basic(t)·magnitude                                       if t >= stepLength
f(t) = mix( (1 - cos(π·t/L'))/2 · (1 - basic(stepLength)·magnitude),
            1 - basic(t)·magnitude,
            (t/L')³ )                                                 otherwise
```

A damped cosine overshoot around 1 with an eased-in attack. **`attack` is not used in `interpolate`**; it only positions the `main` handle at (L(attack + 1), decay). Drags: `main` sets `stepLength = clamp(x/(attack + 1), 0.01, 1)` and `decay = clamp(y, 0, 1)`; `magnitude` (handle at (0, m + 1), allowOvershoot) sets `magnitude = clamp(y - 1, 0, 1)`.

#### ElasticStep (`easing/ElasticStepEasing.java:56-64`)

```
L = stepLength, m = magnitude
if t < L: return 0
e = Elastic(stepLength = 0.5 - 0.45m, attack = 1, decay = 1 - 0.5m, magnitude = 0.5(1 - m) + 0.5)
f(t) = (t - t mod L) + L·(e.interpolate((t mod L)/L) - 1)
```

A staircase where each step lands with an elastic wobble. Handles: `main` (L, 0) sets `L = clamp(x, 0, 1)`; `magnitude` (1, m) with origin (2L, L) sets `m = clamp(y, 0, 1)`.

#### Cyclic (`easing/CyclicEasing.java:76-201`)

```
Ls = max(L, 0.001) ; pct(t) = (t mod Ls)/Ls
skewInterp(t): p = pct(t)
     q = 0.5·p/k                    if p < k
       = 0.5 + ((p - k)/(1 - k))/2  if p > k
       = 0.5                        otherwise
     return t - p·L + L·q
cosI(u) = 1 - (cos(2π·u/Ls) + 1)/2        # 0 → 1 → 0 per cycle
sawI(u) = 1 - |pct(u) - 0.5|·2            # triangle 0 → 1 → 0
s = skewInterp(t) ; v = mix(cosI(s), sawI(s), sharpness)
base = t - t mod Ls
if base + L/4 > 1: v = 0                                  # last partial cycle settles at 0
elif base + L/2 < 1 and base + 3L/4 > 1 and pct(t) > k: v = 1
f(t) = v·(1 - t·decay) + t·decay
```

The value oscillates between the two keyframe values `1/L` times. `skew` (k) shifts the peak inside each cycle, `sharpness` blends cosine to triangle, and `decay` blends toward a linear ramp as t grows. `reserved` is unused. Handles: `step` (L, 0) sets `L = clamp(x, 0, 1)`; `sharpness` (h·L, 1.5) sets `h = clamp(x/Ls, 0, 1)`; `skew` (k·L, 1) sets `k = clamp(x, 0, L)/Ls`; `decay` (1, d) sets `d = clamp(y, 0, 1)`.

#### Random (`easing/RandomEasing.java:183-205`)

```
M' = 1 - |1 - magnitude| ; u = 2t - 1 ; env = 1 - |u|³
noise = env·simplex(30·freq·t, 10·seed)·M' + env·simplex(60·freq·t, 10·seed + 23453.234534)·M'·0.5
g = mix(1, 1 - t, 2|att - 0.5|)  if att > 0.5
  = mix(1, t,     2|att - 0.5|)  if att < 0.5
  = 1                            otherwise
w = 2|warp - 0.5| ; t' = t^(5w+1) if warp < 0.5 ; 1 - (1-t)^(5w+1) if warp > 0.5 ; t otherwise
f(t) = mix(t', 1 - t', tilt) + noise·g²
```

`simplex(x, y)` is 2D simplex noise (`scene/SimplexNoiseKt.java:76`; 3D and 4D overloads at `:129` and `:237`). The envelope forces noise to 0 at both ends, so the segment still starts and ends on the keyframe values (unless tilt > 0). Handles and drags: `seed` (0, seed) sets `seed = clamp(y)`; `attmag` sets `magnitude = 1 - clamp((y - x)/0.4, -1, 1)` and `att = 1 - (clamp(x, 0.15, 0.85) - 0.15)/0.7`; `freq` sets `freq = 1 - clamp(x)/0.8`; `tilt` (1, 1 - tilt) sets `tilt = 1 - clamp(y)`; `warp` (1 - warp, 0) sets `warp = 1 - clamp(x)`.

#### Reversed (`easing/ReversedEasing.java:80-82`)

`f(t) = 1 - base(1 - t)`. Handles are the base handles mirrored through `(1,1) - p`, and drags are mirrored back.

## 5. Animators (procedural modifiers)

### 5.1 Framework (`scene/animators/`)

| Type | Role |
|---|---|
| `Animator<T>` (`Animator.java:8-9`) | `animate(value, env): T`. |
| `AnimatorEnvironment` (`AnimatorEnvironment.java:7-12`) | `time` (local fraction), `previousFrameTime`, `durationInSeconds` (element length). Implemented by every `RenderEnvironment` (`RenderEnvironmentImpl`, `RenderEnvironmentForElement`, `RenderEnvironmentTimeOffset` for frame offsets, `RenderEnvironmentTimeQuant` for time quantization/"posterize time"). |
| Typed sub-interfaces | `AnimatorOfFloat`, `AnimatorOfSolidColor`, `AnimatorOfVector2D`. |
| `AnimatorOf` enum (`AnimatorOf.java:9-20`) | Property categories: `Rotate`, `Scale`, `Skew`, `Location`, `Orientation`, `Color`, `Thickness`, `Opacity`, `Gain`, `Float`, `Pivot`. |
| Category annotations | `@AnimatorOfRotate`, `@AnimatorOfScale`, `@AnimatorOfSkew`, `@AnimatorOfLocation`, `@AnimatorOfColor`, `@AnimatorOfThickness`, `@AnimatorOfOpacity`, `@AnimatorOfGain`. There are none for Orientation, Float or Pivot. |
| `@InterfaceC8086Id(id)` (`InterfaceC8086Id.java:16-18`) | Stable serialization id. |
| `@UILabel(resourceId)`, `@UIControlSlider(min, max, steps)`, `@UIControlSwitch(onResourceId, offResourceId)` | Per-class or per-field UI metadata. |
| `AnimatorInfo(id, animatorClass, getLabel, categories)` (`AnimatorInfo.java:37-63`) | Built by reflection. `parameters` (lazy) is one `AnimatorParamInfo(id = property name, label, UIControl, parent)` per declared property. Without an annotation, a `Float` defaults to `Slider(0, 100, 200 steps)`, an `Int` to `Slider(0, 100, 100)` and a `Boolean` to a switch "On/Off" (`:154-180`). |
| `UIControl` | `Slider(min, max, steps)` or `Switch(labelFn)`. |
| `AnimatorKt` (`AnimatorKt.java:91-106`) | `ALL_ANIMATORS` = nested classes of `WaveAnimators` + `ColorAnimators`; `ANIMATORS_BY_CLASS`; `getFloatParam`/`getIntParam`/… by reflection; `getIconResource(AnimatorOf)`; `getNextFrameTime`. |
| `AnimatorSerializerKt` (`:38-145`) | `<animator type="id" prop="value" …/>`: every declared property is written with `toString()`. The reader calls the primary constructor `callBy` with parsed `Int`, `IntRange` (`a..b`), `Float`, `ClosedFloatingPointRange` (`a..b`) or `Boolean`. If **any parameter is missing**, it throws `MalformedSceneException("Animator '<id>' is missing required parameters")`; an unknown `type` throws `NoSuchElementException`. |

Animators run only through `valueAtTime(keyable, env)` and `valueAtTimeOneFrameEarlier`, after keyframe interpolation, in list order (`KeyableKt.java:1073-1076`).

### 5.2 Catalogue (**Confirmed**, `WaveAnimators.java`, `ColorAnimators.java`)

Notation: `τ = env.time · env.durationInSeconds` (seconds since element start); `ω·τ` means `sin(2·f·τ)`. **There is no π factor**, so a frequency `f` gives `f/π` cycles per second.

| id | Class | Category | Params: default [UI min..max, steps] | Formula |
|---|---|---|---|---|
| `float.sine` | `FloatAnimatorSine` (`:26`) | Rotate | `frequency` 20, `magnitude` 45 (no UI annotations, so default slider 0..100) | `v + magnitude · sin(2·frequency·τ)` |
| `float.sine.mult` | `FloatAnimatorSineMult` (`:112`) | Opacity | `frequency` 2 [0.05..5, 200]; `low` 0.2 [0..1, 100]; `high` 0.8 [0..1, 100] | `v · (low + (high - low)·(sin(2·frequency·τ) + 1)/2)` |
| `v2d.rnd` | `Vector2DAnimatorRandom` (`:218`) | Location | `frequency` 10 [0.05..5, 200]; `magnitudeX` 50, `magnitudeY` 50 [0..300, 300] | `v + (mX·simplex4(v.x, v.y, frequency·τ, 123), mY·simplex4(v.x, v.y, frequency·τ, 456))` |
| `v2d.sine` | `Vector2DAnimatorSine` (`:324`) | Location | `frequencyX` 5, `frequencyY` 5 [0.05..5, 200]; `magnitudeX` 10, `magnitudeY` 10 [0..300, 300] | `v + (mX·sin(2·fX·τ), mY·sin(2·fY·τ))` |
| `v2d.tri` | `Vector2DAnimatorTrangle` (sic) (`:447`) | Location | same as `v2d.sine` | `v + (mX·tri(2·fX·τ), mY·tri(2·fY·τ))`, `tri(x) = 4·(|((x + 0.75) mod 1) - 0.5| - 0.25)` (`WaveAnimatorsKt.java:9-10`), period 1, range ±1 |
| `color.sine` | `ColorAnimatorSine` (`ColorAnimators.java:24`) | Color | `frequencyR` 0.2, `frequencyG` 0.6, `frequencyB` 1.3 [0.05..10, 200]; `magnitudeR/G/B` 10 [0..1, 256] | `rgb + m·sin(2·f·τ)` per channel; alpha kept; **not clamped** |
| `color.rnd` | `SolidColorAnimatorRandom` (`:182`) | Color | `frequency` 2 [0.05..10, 200]; `magnitudeR/G/B` 50 [0..1, 256] | `r + mR·simplex4(r, g, f·τ, 123)`, `g + mG·simplex4(g, b, f·τ, 456)`, `b + mB·simplex4(b, r, f·τ, 789)`; alpha kept |

Notes:

- Several defaults are **outside** their slider ranges (`v2d.rnd` frequency 10 > 5; colour magnitudes 10 and 50 > 1). A rebuild must accept these values from files.
- The random animators seed the noise with the **current value**, so two layers at different positions wiggle differently.
- The Vector2D animators are tagged `Location`, but `transform.location` is `Keyable<Vector3D>`. How they attach to location (an adapter or a dropped feature) is not visible in readable code. They do apply directly to `Vector2D` keyables such as pivot, skew, scale and effect `vec2` params (**Unknown** for location).

## 6. Media time: trim and loop

`scene/SceneElementKt.java:1552-1594` maps a scene time `t` to a media time, for audio, video fills and `OFF`-retimed nested scenes:

```
len = outTime - inTime
d   = min(t, endTime) - startTime
media = inTime + (loop ? d mod len : min(d, len))
```

`sceneFrameToMediaFrameMillis(el, frame, fphs)` applies `getAudioVideoSpeedFactor` (always 1) and returns a frame number. `sceneFrameToMediaTimeMillis(el, frame, fphs, absStart)` uses `max(absStart, startTime)` as the origin. The Micros and Nanos variants scale `startTime`, `endTime` and `len` but **add `inTime` unscaled (ms)**, which looks like a latent bug. With a speed ramp the Fellini path uses `TimeMapping` instead (§8).

## 7. Element timing and nesting

### 7.1 `ElementTiming` (`scene/ElementTiming.java:10-17`)

`(startTime: Int, endTime: Int)` in **root-scene** ms.

### 7.2 `absoluteTimingInScene(el, rootScene)` (`SceneElementKt.java:233-282`)

1. `path = pathToElement(root, el)`; `ancestors = path.dropLast(1)` (the enclosing `Scene`-type elements).
2. `offset = Σ roundToFrame(ancestor.startTime, rootFphs)`.
3. `absStart = roundToFrameStartTime(el.startTime + offset)`.
4. For each ancestor i, its end in root time is `Σ_{j<i} roundToFrame(ancestor_j.start) + ancestor_i.endTime`; `absEnd = min(roundToFrameEndTime(el.endTime + offset), min over ancestors)`. A child is clipped by every container's end.
5. Results are cached in a `WeakHashMap<SceneElement, WeakHashMap<Scene, ElementTiming>>`.

This simple offset model ignores nested speed. `withAbsoluteTimingAndSpeedInScene(el, path, clippingCache)` (`:2248-2308`) is the speed-aware version used by the media engine. Folding down the path (each container first replaced by its clipping-applied copy, `NestedSceneClippingKt`):

```
child.start' = container.start + itemTimeAt(child.start - container.inTime) clamped to container.end
child.end'   = container.start + itemTimeAt(child.end   - container.inTime) clamped to container.end
child.speedMap values := container.nestedSceneSpeedFactor   (constant speed replaces the child's)
```

`itemTimeAt` is `p271bK/AbstractC7174n.m48927nr(t, inTime, speedFn)` (§8.3).

## 8. Speed ramps: `TimeMapping`

### 8.1 Model

`SceneElement.speedMap: Keyable<Float>`. One keyframe means constant speed (XML attribute `speed`, default 1). Several keyframes are a **speed ramp** (XML `<speedMap>`, and the file gets `ffver 108`). Values are playback-rate multipliers, clamped to at least `MINIMUM_ELEMENT_SPEED = 0.001` (`TimeMappingKt.getCoercedAtLeastToMinSpeed`, `scene/timemapping/TimeMappingKt.java:110-123`). **Keyframe time is source (item) time in nanoseconds** cast to float (`getSpeedTimePair`, `:125-127`). The editor converts its playhead with `AbstractC7174n.m48929t(timelineNs, inTimeNs, speedFn)` before reading or writing speed keyframes (`jadx/sources/f0P/AbstractC14242p4.java:167-171`; `f0P/YSR.java:254-299`). Allowed easings for speed keyframes are **only Linear or CubicBezier**; anything else throws `"Speed keyframes cannot have easing different than Linear or CubicBezierEasing."` (`scene/timemapping/SpeedComputationKt.java:24-29`).

### 8.2 `speedValueAtTime(speedMap, s)` (`SpeedComputationKt.java:15-41`)

Speed at source time s:

- Before the first keyframe: that keyframe's value. After the last: the last keyframe's value. If both neighbours have equal values: that value.
- If the segment's easing is not linear (Bézier): `valueAtTime(speedMap, s)` (plain keyframe interpolation in source time).
- Linear: speed is treated as **linear in timeline time**, not source time. With `v0, v1` at source times `s0, s1`:

```
Δs = s1 - s0 ; T = Δs / ((v0 + v1)/2)          # timeline duration of the segment
a = (v1 - v0)/T                                # acceleration (per timeline unit)
τ = (sqrt(v0² + 2a(s - s0)) - v0)/a            # timeline time to reach s
v(s) = v0 + a·τ
```

The code writes this as `v0 + f5·(sqrt(v0² - 4·(f5/2)·(s0 - s)) - v0)/(2·(f5/2))` with `f5 = Δv/(Δs/((v0 + v1)/2))`, which is the same expression.

### 8.3 `toTimeMapping` (`TimeMappingKt.java:147-187`) and the Fellini speed function

Inputs: `speedMap`, `inTime` (ns), element duration `D` (ns, at least 1 ms), sampling interval 50 ms (`EASYING_SAMPLING_INTERVAL_MILLIS`), maximum 250 intervals (`EASYING_SAMPLING_MAX_INTERVALS`).

1. `interpolatedKeyframes(speedMap, maxSamplingIntervalDuration, maxSamplingIntervals)` is `sequence { … }.toList()`. The body is the coroutine `TimeMappingKt$interpolatedKeyframes$1.invokeSuspend`, which JADX could not decompile. `toTimeMapping` passes `maxSamplingIntervalDuration = (float)` of the raw `FMSourceDuration` long, i.e. 50 ms = 50 000 000 ns (`d2n.j$j.t(ms)` multiplies by `0xf4240`), and `maxSamplingIntervals = 250` (the `$default` bridge supplies `50` ms and `0xfa`). **Confirmed (smali)**:

```
ks = speedMap.keyframes.sortedBy { it.time }          # times are source ns
if ks.isEmpty(): return
prev = ks[0];  yield IK(prev.coercedAtLeastToMinSpeed, isOriginal = true)
for next in ks[1..]:
    if next.easing !is LinearEasing:                    # easing of the arriving key
        span = next.time - prev.time
        n    = min(ceil(span / 5e7f).toInt(), 250)
        step = span / n
        t    = prev.time + step
        repeat(n - 1):                                   # interior samples only
            v = speedMap.valueAtTime(t)                  # full eased evaluation
            yield IK(Keyframe(v, t /*Linear, None*/).coercedAtLeastToMinSpeed, isOriginal = false)
            t += step
    yield IK(next, isOriginal = true)                   # NOT coerced
    prev = next
```

   `coercedAtLeastToMinSpeed` replaces a value `< 0.001` with `0.001` (`TimeMappingKt.smali:80-170`). Only the first original keyframe and the synthetic samples are coerced; later original keyframes are yielded as is. A segment whose arriving keyframe is linear gets no samples. A zero-length segment gives `n = 0` and no samples. Sources: `apktool/smali_classes8/com/alightcreative/app/motion/scene/timemapping/TimeMappingKt$interpolatedKeyframes$1.smali:404-785`; caller and defaults `apktool/smali_classes2/com/alightcreative/app/motion/scene/timemapping/TimeMappingKt.smali:227-256, 427-437, 800-852`. The kotlin metadata names the constants `EASYING_SAMPLING_INTERVAL_MILLIS` and `EASYING_SAMPLING_MAX_INTERVALS`.
2. Find the timeline offset of `inTime`. If keyframes precede it, sum `itemDurationBetween` back from `inTime` and negate it; otherwise use `itemDurationBetween((speed(inTime), inTime), first)`. Here `itemDurationBetween(k1, k2) = 2·(s2 - s1)/(v1 + v2)` is the timeline time to traverse a linear speed segment (`:133-144`).
3. Walk the keyframes accumulating timeline time `T`. Emit speed points `T → v` and, for original keyframes, an output keyframe with `time = T/D` (element-local fraction).
4. Return `TimeMapping(itemKeyable = KeyableFloat(keyed, outputKeyframes), speedFunction = FMSpeedFunction(points, LINEAR))`.

`TimeMapping` (`scene/timemapping/TimeMapping.java:13-23`) holds `itemKeyable` (shown on the timeline as `SceneElement.timeKeyframes`) and `speedFunction` (`H7v/C1248j`, whose `toString` is `"FMSpeedFunction(points=…, interpolationType=…)"`). `InterpolatedKeyframe(keyframe, isOriginal)` is the intermediate record.

The Fellini speed library (`jadx/sources/H7v/`, package `com.bendingspoons.fellini.fmfoundation.domain.speed` per its reflection strings) works on `Time`/`Duration` ns longs:

| Symbol | Role |
|---|---|
| `C1248j` FMSpeedFunction | `points: SortedMap<Time, Double>` (timeline time → speed; must be non-empty) and `interpolationType` `EnumC1250w6` { `NONE` (piecewise constant), `LINEAR` }. Precomputes the cumulative timeline↔item maps. `C1248j.j.m4369n(speed)` builds a constant function. |
| `C1247Ml` | Read-only sorted `Time → value` map. |
| `AbstractC1249n.m4373Uo(fn, t)` "sourceTimeAt" | Timeline offset to item offset by integration: linear speed gives a quadratic, constant speed a linear term; outside the points it extrapolates with the end speeds. |
| `AbstractC1249n.m4372O(fn, t)` "itemTimeAt" | Inverse: item offset to timeline offset, solving `t = t0 + (sqrt(2·a·Δ + v0²) - v0)/a` (or `Δ/v0` when a = 0) (`H7v/AbstractC1249n.java:42-60`). |
| `p271bK/AbstractC7174n` | Wrappers: `m48929t(timelineOffset, inTime, fn) = inTime + sourceTimeAt(offset)` (media time) and `m48927nr(t, inTime, fn) = itemTimeAt(t - inTime)` (timeline offset). |

`TrimmingKt.recomputeInTime` and `recomputeOutTime` (`scene/TrimmingKt.java:12-22`) use `inTime + sourceTimeAt(newEdge - startTime)` so trimming a speed-ramped clip keeps the media aligned.

## 9. Nested-scene retiming: `RetimedScene`

`RetimedScene(scene, frame, shouldRender)` (`scene/RetimedScene.java:13-17`) answers which frame of a nested scene to show and whether to show it at all.

`NestedSceneElementKt.retimeNestedScene(el, t, fphs)` (`scene/NestedSceneElementKt.java:82-285`), **Confirmed** (variable names from its debug strings):

1. `elementDuration = end - start`; `localTime = (t - start) - (roundToFrame(t) - roundToFrameStartTime(t))`; `totalTime = nested.totalTime`; `matchesOriginalDuration` = same frame count for element and nested scene.
2. **Sampling-rate boost:** `fphs' = min(fphs · nextPow2(ceil(max(elementDuration/totalTime, 1))) · speedFactor · 16, 192000)`, where `speedFactor = round(1/speed)` if speed < 0.99999, else 1. The nested scene is copied with this fphs so slowed or stretched playback has sub-frame resolution (`AbstractC17842O.m84947n` = next power of two).
3. **`reTimingMethod == OFF`:** `frame = frameNumberFromTime(min(round((t - start)·speed + inTime), duration - 1), fphs')`; `shouldRender = totalTime > 0`.
4. Otherwise, with in and out marks normalized to fractions of `totalTime` (`inMark = max(0, retimeIn)`; `outMark = retimeOut` if valid, else total; invalid ranges mean "no middle"):
   - `nestedMax = roundToFrame(totalTime - 1)/totalTime`.
   - `startMargin = inMark·total/speed` (head played at speed), `endMargin = (total - outMark·total)/speed` (tail). If they do not fit in `elementDuration`, both are scaled proportionally.
   - `localStart = startMargin`, `localEnd = elementDuration - endMargin`, `localMid = max(localEnd - localStart, 0.5)`, `nestedMid = (outFrac - inFrac)·total`.
5. Fractional position `x` in the nested scene:
   - If `matchesOriginalDuration` **or** `BLANK`: `x = localTime/total`; `x > 1` means hidden (`-1`).
   - Head (`localTime ≤ localStart`): `x = (localTime/localStart)·inFrac`.
   - Tail (`localTime ≥ localEnd`, with a non-zero end margin): `x = outFrac + ((localTime - localEnd)/endMargin)·(1 - outFrac)`.
   - Middle, by method:

| Method | Middle mapping |
|---|---|
| `STRETCH` | `x = inFrac + ((localTime - localStart)/localMid)·(outFrac - inFrac)`: the middle is time-stretched to fill the element. |
| `FREEZE` | `x = min(inFrac + (localTime - localStart)·speed/total, outFrac)`: plays at speed, then holds the out-mark frame. |
| `BLANK` | Same formula as FREEZE when reached; in practice handled by the "direct" branch above, so it shows nothing past the end. |
| `LOOP` | `x = inFrac + (((localTime - localStart)·speed) mod nestedMid)/total`: loops the middle at speed. |
| `LOOP_STRETCH` | `n = max(round(localMid/(nestedMid + 1)·speed), 1)`; `period = localMid/n`; `x = inFrac + (((localTime - localStart) mod period)/period)·nestedMid/total`: a whole number of loops stretched to fit exactly. |
| `OFF` | Unreachable here (`NotImplementedError`). |

6. `resultTime = x < 0 ? total + 1000000 : round(min(x, nestedMax)·total)`; `frame = frameNumberFromTime(resultTime, fphs')`; `shouldRender = x ≥ 0`.

`NestedSceneClippingKt.getNestedSceneApplyingClipping` (`:14-32`) provides the static counterpart for `OFF`: shift children by `-inTime` and trim them to `round(duration·speed)` using `TrimmingKt`, skipped when nothing changes (8 ms tolerance).

## 10. Edge cases worth preserving

- Keyframe times outside 0..1 are legal; values hold beyond the extreme keyframes.
- Two keyframes at the same time: the evaluator returns `before.value` (whichever the scan found).
- Easing belongs to the **destination** keyframe; changing the first keyframe's easing has no visible effect.
- Unclamped easing output drives overshoot for every value type, including colours (which can leave 0..1) and quaternions (slerp with p outside 0..1 extrapolates).
- `valueAtTime(float)` (used by `KeyableTransform.valueAtTime(float)`, parenting and the camera) **skips animators**; only env-based evaluation (rendering) applies them. Parenting therefore follows the parent's un-wiggled transform.
- Animator frequency is in radians per second ÷ 2 (no 2π).
- Keyframe edits are frame-quantized at the **root** fps of the scene passed in.

## Rebuild notes

- Represent `Keyable<T>` as `{ keyed, keyframes sorted by time, animators }`. Sort on load: the original keeps them unsorted and scans, but the semantics (largest t ≤ x, smallest t ≥ x) equal a binary search over a sorted array. Keep "easing on the destination keyframe".
- Implement `interp` per type exactly: straight-alpha RGBA lerp in sRGB (no premultiply, no linear light), and quaternion slerp with the shortest-arc flip and an ε-lerp fallback.
- Port the easing formulas verbatim, including quirks: Bézier Newton iteration with clamped control x (0.95/0.05), linear extrapolation for t < 0, `π ≈ 3.14159`, the unused `ElasticEasing.attack` and `CyclicEasing.reserved`, the legacy 3-argument `random`, and the `local` prefix. The serialized strings are a file-format contract.
- Animators: keep the reflection-free equivalent (an explicit registry id → params schema → factory). Write every parameter on save and reject missing ones on load, as the original does. Preserve the `sin(2·f·τ)` convention and the value-seeded noise.
- Implement a 2D, 3D and 4D simplex noise identical to `SimplexNoiseKt` for bit-exact random easings and animators. The permutation table must be copied ([18](18-native-other-libs.md) or a follow-up).
- Time: keep integer ms on the timeline and fphs = fps × 100. Do all conversions with integer math `t·fphs/100000` and `n·100000/fphs`, as the readable code does. Reimplement the `TimeKt` stubs from §2.1 and validate against exported frame timestamps.
- Speed ramps: speed keyframes are keyed by source-time nanoseconds, with speed linear in timeline time between keyframes, so source time is the integral (quadratic), and Bézier segments are sampled every 50 ms. Use a monotone, invertible time map (timeline↔source) and cache it per element, as the lazy `timeMapping` does.
- Nested retiming: port `retimeNestedScene` as a pure function `(element, t, fps) → (frame, visible)` with the five methods, and keep the fps boost (cap 192000) so slowed nested scenes are sampled finely.

## Open questions

1. Bodies of the `TimeKt` stubs: exact rounding of `frameNumberFromTime`, `roundToFrame*` and the PTS variants (**Inferred** in §2.1).
2. ~~`TimeMappingKt.interpolatedKeyframes` sampling rule~~: resolved from smali (§8.3).
3. How `Location`-category Vector2D animators apply to `Vector3D` location. `smoothedVector2DAtTime` has no smali caller, so it is reachable only through a PairIP stub, if at all.
4. ~~Branch polarity of the `Smoothing` `when` blocks~~: resolved from smali (§3.5).
5. Whether `sceneTimeToMediaTimeMicros`/`Nanos` adding unscaled `inTime` is an actual bug or the callers compensate.
6. `Scene.reTimingAdaptFrameRate` is unused by `retimeNestedScene`; it may affect the fps boost in a stubbed path.
