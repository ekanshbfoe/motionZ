# 14. Element types: edit-time and render-time behaviour

This doc covers how each `SceneElementType` behaves when it is drawn, hit-tested, selected and edited. The data model (fields, defaults, capability flags, XML) is in [05](05-scene-model.md) and [07](07-project-xml-format.md), and this doc does not repeat it. Keyframe evaluation, retiming and trimming math are in [06](06-keyframes-easing-animators.md). Script execution (`runScripts`, live-shape `getPath`/`getHandles`) is in [15](15-scripting-v8.md). The frame loop, layer stack and effect passes are in [16](16-rendering-pipeline.md).

## Scope & sources

Paths are relative to `analysis/ultra-motion-6.6.6/`. `scene/` means `jadx/sources/com/alightcreative/app/motion/scene/`.

| Area | Main sources |
|---|---|
| Text | `scene/TextElementTypeImpl.java` (7,941 lines; the `render` method alone is about 7,400 lines because JADX duplicated its blocks), `scene/TextElementKt.java`, `scene/StyleParams.java`, `com/alightcreative/app/motion/fonts/CN3.java`, `fonts/C7984w6.java`; effect XMLs `apktool/assets/effects/text-transform.xml`, `text-spacing.xml`, `drawing-progress.xml` |
| Shapes and live shapes | `scene/ShapeElementTypeImpl.java`, `scene/ShapeElementKt.java`, `scene/liveshape/*`, `jadx/sources/p482yc/C17909Ji.java` (handle dragging), `scene/StrokeKt.java` |
| Drawing | `scene/DrawingElementTypeImpl.java`, `scene/DrawingElementKt.java`, `jadx/sources/f0P/J2L.java` (drawing input), `jadx/sources/WzY/C3473P.java:930-1010` (stroke rasteriser); `apktool/assets/effects/stroke-taper.xml`, `stroke-color.xml` |
| Media fills | `scene/MediaFillKt.java`, `scene/ImageCacheKt.java`, `jadx/sources/p484z/UGc.java`, `jadx/sources/p484z/C18057N.java` |
| Nested scenes and groups | `scene/NestedSceneElementTypeImpl.java`, `scene/NestedSceneElementKt.java`, `scene/NestedSceneClippingKt.java`, `scene/ElementGroupingKt.java` |
| Audio, camera, null object | `scene/SceneElementType.java` (inline impls, `:32-884`), `scene/AudioElementKt.java`, `scene/CameraElementKt.java`, `scene/NullObjectElementKt.java` |
| 3-D editing | `scene/TrackballKt.java`, `jadx/sources/p482yc/LIz.java`, `jadx/sources/f0P/C14233oC.java` (Z mode, camera FOV gesture), `jadx/sources/f0P/C13901I.java` (camera options) |
| Repeat effects | specified in [16 §4.6](16-rendering-pipeline.md#46-repeat-effects-renderwithrepeat-scenerepeatrepeateasingkt) (`scene/rendering/SceneElementRenderingKt.java:612-1171`, `scene/repeat/RepeatEasingKt.java`) |
| Parenting | `scene/LayerParentingKt.java` (bend parenting `:106-191`, `:310-445`, `:803-836`) |
| Masks, clipping, blending | `scene/rendering/SceneElementRenderingKt.java:258-504`, `scene/rendering/SceneRenderingKt.java:425-442, 1187-1205`, `jadx/sources/WzY/C3473P.java:1236-1290, 1496-1600, 1780-1790`; `apktool/assets/effects/blend-*.xml` |
| Bounds and hit testing | `scene/SceneElementKt.java:297-450, 1131-1170, 1338-1356` |
| Trimming | `scene/TrimmingKt.java` |

Canvas methods on `LayerCanvas (WzY/InterfaceC3496s4)`, implemented by `GLLayerCanvas (WzY/C3473P)`, are named by role in this doc:

| Obf | Role used here | Evidence |
|---|---|---|
| `mo12857O` / `mo12869n` | `save` / `restore` | Paired around every element draw (`C3473P.java:1289`, `:1690`) |
| `mo12860XQ(rect)` | `clipToViewport` (empty body in the GL canvas) | `C3473P.java:1371-1374` |
| `mo12876te(path, paint)` | `drawPath` | `C3473P.java:1800-1805` |
| `mo12853J2(path)` / `mo12874r()` | `beginStencilClip` / `endStencilClip` (one level only; nesting throws) | `C3473P.java:1236-1280`, `:1780-1788` |
| `mo12877ty(gradient, bounds, matrix, opacity)` | `fillGradient` | Callers in shape and text render |
| `mo12850HI(bitmap, bounds, matrix, opacity, paint, gradient, cropMode)` | `fillWithBitmap` | `C3473P.java:1109-1150` |
| `WPU(texture, bounds, matrix, opacity, cropMode)` | `fillWithTexture` (video) | `C3473P.java:1328-1366` |
| `mo12852Ik(key, bounds, matrix, alpha, mode, painter)` | `drawCachedStroke` | `C3473P.java:1181-1230` |
| `mo12847E2` / `ViF` | `drawPressureStroke` / `drawConstantStroke` | Both call `m12839k(points, m, paint, usePressure, erase)` (`:930`) |
| `mo12871nY(...)` / `mo12868iF(matrix)` | `beginLayer(bounds, transform, parentTransform, effects, blendingMode, opacity, edgeDecorations, scale)` / `endLayer` | Default-arg wrapper names it `beginLayer` (`InterfaceC3496s4.java`), `C3473P.java:1496`, `:1711` |
| `WzY/C3501z` | `PolyPath`, a flattened path with `bounds()` (`m13003M7`), `addPath` (`m13006XQ`), `split into contours` (`eTf`), `transform(Matrix)` (`m13004Mx`) | `C3501z.java:484-1246` |
| `WzY/C3500yg` | `Paint` (colour, style FILL/STROKE, width, cap, join, alpha multiplier) | |
| `WzY/l4Z.m12945t(path, tol, from, to)` | `trimPath` by arc length | `l4Z.java:61` |
| `WzY/SPz.m12929r(path, transform)` | `transformPath` | `SPz.java:533` |
| `WzY/SPz.qie(...)` → `m12926gh(canvas, path, style, points, colour)` | `drawSelectionOutline` | `SPz.java:298` |
| `WzY/EnumC3482c` | `SelectionStyle` | `EnumC3482c.java` (§10) |

## 1. Common pipeline around a type's `render`

`ISceneElementType.render` only draws the element's own content. Everything else is done around it by `SceneElementRenderingKt.renderWithEffectsInternal` (`rendering/SceneElementRenderingKt.java:258-504`), **Confirmed**:

1. Hidden elements return immediately (`:275`).
2. If a visible `com.alightcreative.effects.timequant` effect exists, the environment is wrapped in `RenderEnvironmentTimeQuant(stepsPerSecond)` (`:279-296`).
3. `CameraElementKt.applyCameraAndParenting` = `bakeCamera(applyLayerParenting(el))` (`CameraElementKt.java:46-58`) produces the transform actually used. Camera baking can add fog, focus-blur and motion-blur effects ([05 §6.7](05-scene-model.md#67-camera)).
4. Layer decision (`:320-322`). The element is drawn into its own offscreen layer when any of these is true:
   - it has a blending mode other than `NORMAL`;
   - the next element in the scene list has `clippingMask = true` (this element is a clipping base);
   - it has shader effects or edge decorations, and its opacity is below 1.
5. Otherwise, if it has shader effects or edge decorations, it gets a layer that carries the effect list and the evaluated edge decorations (`:446-491`). The element is then drawn with opacity forced to 1 inside the layer, and the layer applies the opacity.
6. Otherwise it is drawn directly (`:493-500`).
7. Every path goes through `renderWithRepeat`, which expands the repeat effects (`repeat`, `repeat.line`, `.grid`, `.radial`, `.scatter`, `.path`, `.echokf`) into transformed or time-shifted copies, then applies parenting and camera to each copy, runs `AfterRepeat` scripts and ends in `type.render(...)`. The full algorithm (copy transforms, `repeatWithEasing` profiles, colour blend, echo timing) is specified in [16 §4.6](16-rendering-pipeline.md#46-repeat-effects-renderwithrepeat-scenerepeatrepeateasingkt). Every element type that `render`s is repeated the same way; a type sees only one copy at a time.
8. After content, `type.renderOutline(...)` draws vector outlines that the layer compositor cannot do. Only Shape implements it (centred borders, §3.3).

Each type's `render` uses the **un-baked** `el.transform.valueAtTime(env)` for its own geometry. Parenting and camera are already folded into the element copy passed in (`:297-299`, the copy keeps the baked effects).

**Opacity in thumbnails.** In `RenderMode.THUMB` shapes and text ignore opacity and draw at alpha 1 (`ShapeElementTypeImpl.java:294`, `TextElementTypeImpl.java:556-561`). **Confirmed.**

## 2. Text (`TextElementTypeImpl`)

### 2.1 Layout model

Text is laid out with Android `StaticLayout` and rendered either as a cached bitmap or as a flattened vector path.

| Step | Behaviour | Evidence |
|---|---|---|
| Paint size | `TextPaint(ANTI_ALIAS)`, `textSize = fontSize × 3`. Every text-space unit is therefore 3 × the stored `size`. | `TextElementKt.java:111-120, 139-145, 217-235` |
| Typeface | `FontManager.getTypeface(AMTypeface.fromString(font), timeoutMs)` (`fonts/CN3.m51626S`). The timeout is 15,000 ms for drawing and 100 ms for `getTextDimensions`. It blocks on a `CountDownLatch`; on timeout or failure it logs and returns null (Android default typeface). Results are cached in a `WeakHashMap`. | `fonts/CN3.java:226-262` |
| Font string | `[scheme:]provider?name=…&weight=…&italic=0|1`. `provider` is `googlefonts` (or `com.google.android.gms.fonts`), `imported` or `systemfonts`. `weight` defaults to 400, `italic=1` means italic. An unknown font falls back to the default font. `toString` writes `googlefonts?name=N&weight=W[&italic=1]` or `imported?name=N`. | `fonts/C7984w6.java:209-320` |
| Letter and line spacing | `StyleParams.forElement(el, t)` reads a visible `com.alightcreative.effects.textspacing` effect: `letterspacing` (default 0) goes to `Paint.setLetterSpacing` (em units), and `linespacing` (default 1) is the `StaticLayout` spacing multiplier. Both are keyable, so spacing can animate. | `StyleParams.java` `Companion.forElement`; `TextElementKt.applyTo` `:105` |
| Line breaking | `StaticLayout(text, paint, wrapWidth, alignment, lineSpacing, 0, includePad=true)`. Android does the greedy line breaking at `wrapWidth`. | `TextElementKt.java:155, 278` |
| Alignment | LEFT → `ALIGN_NORMAL`, CENTER → `ALIGN_CENTER`, RIGHT → `ALIGN_OPPOSITE`. **`JUSTIFY` throws `NotImplementedError`** in the bitmap and path builders; only `getTextDimensions` maps it (to `ALIGN_OPPOSITE`). | `TextElementKt.java:146-160, 186-197, 238-262` |
| Element bounds | `getTextDimensions` = `(wrapWidth, layout.height)`, cached per `StyledText` in a `WeakHashMap`. The element box is centred on the origin: `(-w/2, -h/2, w/2, h/2)`. | `TextElementKt.java:174-215`; `SceneElementKt.boundsInScene` `:398-403` |

**Vector path (`getTextPath`, `TextElementKt.java:217-385`).** For each layout line, take `[lineStart, lineEnd)`, dropping one trailing whitespace character. Call `TextPaint.getTextPath(text, start, end, x, baseline - layoutHeight/2)`. Here `x` is `-wrapWidth/2` for LEFT, `0` for CENTER and `+wrapWidth/2` for RIGHT, with `Paint.textAlign` set to match. All lines are added to one `Path`, flattened to a `PolyPath` with tolerance 0.1 (`l4Z.m12943nr`), and cached in an `LruCache(30)` keyed by `StyledTextWithParams(text, params)`. A copy is returned on each call. **Confirmed.**

**Bitmap (`getTextBitmap`, `:122-172`).** The same layout is drawn with `StaticLayout.draw` into an ARGB_8888 bitmap. Its size is `(wrapWidth, layoutHeight)` scaled down to fit the canvas's maximum texture size (`AbstractC13580j.m70602KN(w, h, max, max)`). It is cached in `BitmapLruCache("styledTextCache")`. The bitmap is drawn into the rectangle `(±wrapWidth/2, ±h/2)` where `h = bmpH × wrapWidth / bmpW`.

### 2.2 Render decision (`render`, `TextElementTypeImpl.java:332-1363`)

```
eff  = visible texttransform effect (may be null)
prog = visible drawing.progress effect: start%, end% (defaults 0, 100) / 100
text = template substitution (§2.5)
if text is blank, or (fillType == NONE and stroke disabled): draw nothing
partial = start > 1e-5 or end < 0.99999
if partial or scale.x > 2 or scale.y > 2 or stroke enabled or eff != null or fillType == MEDIA:
    vector path      (§2.3, §2.4)
else:
    cached bitmap    (COLOR → tinted bitmap, GRADIENT → bitmap masked by gradient, MEDIA → nothing)
```

**Confirmed (smali)**: the condition is a plain OR chain, and any trigger forces the vector path (`apktool/smali_classes5/com/alightcreative/app/motion/scene/TextElementTypeImpl.smali:1670-1826`):

```
partial = (double)start > 1e-5 || (double)end < 0.99999     # :1722-1751
path    = getTextPath(text', style)                         # computed before the test, even for the bitmap branch
if partial || tf.scale.x > 2f || tf.scale.y > 2f || el.stroke.enabled
   || texttransformRef != null || el.fillType == MEDIA:     # :1770-1816
    vector path
else:
    bitmap = getTextBitmap(text', canvas.rl(), style)       # :1822-1828
```

`texttransformRef` is the first entry of `el.visualEffects.values` whose id is `com.alightcreative.effects.texttransform` and that is not `hidden` (`:800-849`). `text'` is `el.text.copy(text = substituted string)`, copy mask `0x1e`. The draw-nothing test before it is `text == null || isBlank(text) || (fillType == NONE && !stroke.enabled)` (`:1669-1697`). The `scale` compared is the element's evaluated `Transform.scale` (not the scene-space scale).

Fill dispatch on the vector path (`:1306-1333`). The path is transformed by the element transform. Then:

| `fillType` | Action |
|---|---|
| NONE | nothing (a stroke may still draw) |
| INTRINSIC | `IllegalStateException` (Text does not support intrinsic fill) |
| COLOR | `drawPath(path, paint(fillColor × opacity))` |
| MEDIA | `MediaFillKt.renderMediaFill(el, canvas, env, path, pathBounds)` (§5) |
| GRADIENT | `beginStencilClip(path)`, `fillGradient(gradient, untransformedPathBounds, transform.matrix, opacity)`, `endStencilClip` |

Then, if `stroke.enabled`, `StrokeKt.drawStroke` (§3.4).

### 2.3 Drawing progress

If a visible `com.alightcreative.effects.drawing.progress` exists and the range is partial, the total contour length of the text path is measured. It is then replaced by the sub-path `[start·L, end·L]` (`l4Z.m12945t(path, 0.01, a, b)`). If `end ≤ start`, the path is emptied (`:606-625`). **Confirmed.** Shapes do the same (§3.1).

### 2.4 Per-component animation: `com.alightcreative.effects.texttransform`

This is the "text animator". It is implemented natively in `TextElementTypeImpl.render` and not as a shader. Parameters (`text-transform.xml`; read at `TextElementTypeImpl.java:503-552`):

| Param | Type / default | Meaning |
|---|---|---|
| `start`, `end` | 0..1, defaults 0 / 1 | Window over the component sequence |
| `phase` | -1..2, default 0 | Shifts every component's position |
| `component` | 0 contour, **1 letter** (default), 2 word, 3 line | Granularity |
| `anchor` | 0 layer (default), 1 component | Pivot for scale and rotate |
| `offset` | vec2 | Translation at full strength (multiplied by the layer scale) |
| `angle` | degrees | Rotation at full strength |
| `scale`, `stretch` | default 0 | Added scale; `stretch` adds to y only |
| `alpha` | -1..1, default 0 | Opacity change |
| `useFillColor`, `fillColor` | bool, colour (default `#FF00FF00`) | Colour override mixed in by strength |
| `easeIn`, `easeOut` | -1..1 | Shapes the strength curve |
| `overlap` | 0..10 | Width of each component's window |
| `shape` | 0 square, 1 smooth, 2 triangle | Strength profile |
| `randomOrder`, `seed` | bool, 0..5 | Shuffles component order |

**Component splitting** (`:620-656`, lambdas `:107-145`, **Confirmed**). The text path is split into contours (`PolyPath.eTf()`). Adjacent contours are merged greedily while a predicate holds (`HI0/iwV.m4518rl` groups and `m4517n` folds them with `addPath`):

| `component` | Merge adjacent contours a, b when |
|---|---|
| 0 contour | `bounds(a)` intersects `bounds(b)`. Overlapping contours merge, so an "o" counter stays with its outer contour. |
| 1 letter | `expand(bounds(a), 0, 16000)` intersects `expand(bounds(b), -width(b)/3, 0)`. Horizontal overlap of more than a third of b means the same column, which joins the dot of an "i" with its stem. |
| 2 word | Letters first, then letters merge while `expand(bounds(b), 2/3·spaceWidth, 0)` intersects `bounds(a)`. `spaceWidth` is the width of `" "` at the same paint. |
| 3 line | `expand(bounds(a), 0, height(a)/4)` intersects `expand(bounds(b), 16000, 0)`. |

**Strength per component** (`:657-917`). With `N` components, `ov = overlap + 1`, `slot = 1/(N + 2·ov − 1)`, and `k` = the component's index (or its position in a `Random(15234322 + 35432883143·seed)` shuffle):

```
pos = (k + ov) · slot + phase
w   = slot · ov
c   = pos + w/2
square:   a = clamp((pos-start)/w, 0, 1); b = clamp((end-pos)/w, 0, 1)
          s = start < end ? min(a, b) : 1 - max(a, b)
smooth:   s = c in [start, end] ? exp(-(((c-start)/(end-start) - 0.5)·2π)² / 2) : 0
triangle: x = (c-start)/(end-start); s = c in range ? (x < 0.5 ? 2x : 2(1-x)) : 0
if easeIn or easeOut ≠ 0:
    s = CubicBezier(max(easeIn/2,0), max(-easeIn/2,0), 1-max(0,easeOut/2), 1-max(0,-easeOut/2)).interpolate(s)
```

All three branches and the easing are **Confirmed (smali)** (`apktool/smali_classes5/com/alightcreative/app/motion/scene/TextElementTypeImpl.smali:2315-2579`). Exact details:

- `shape` is compared as an int: 0 = square, 1 = smooth, 2 = triangle. Any other value goes to a separate fall-through (`:cond_4a`).
- Square uses `pos`, not `c`, as written above.
- Smooth: `x = (c − start)/(end − start)`, `s = (float) pow(2.71828, −pow((x − 0.5)·2·Math.PI, 2)/2)`. It is computed in double, and the base is the literal `2.71828`, **not** `Math.E`.
- Triangle: `s = x < 0.5f ? 2x : 2(1 − x)`.
- For both smooth and triangle, `s = 0` when `c < start` or `c > end`. So with `start > end` they are always 0, unlike square, which inverts.
- The easing is skipped only when `easeIn == 0 && easeOut == 0`.

**Applying strength `s` to a component** (`:713-811`, **Confirmed**):

- `anchor = 0` (layer). The component path is transformed by a copy of the layer transform with `location += offset·layerScale·s`, `rotation += angle·s`, `scale = layerScale + scale·s + (0, stretch·s)`.
- `anchor = 1` (component). The path is moved by `location + offset·layerScale·s`. Then a matrix about the component's bounds centre is applied: scale `(1 + scale·s, 1 + scale·s + stretch·s)` and rotate `angle·s + 1`°. **Confirmed (smali), the `+1°` is real bytecode, not a decompiler artefact.** The matrix is `postTranslate(−cx, −cy)`, then `postScale(scale·s + 1, stretch·s + (scale·s + 1))`, then `postRotate(angle·s + p5)` with `p5 = 1.0f`, then a translate back by `(cx, cy)`, where `(cx, cy)` is the centre of the component's bounds before the move. The register `p5` holds the constant `1.0f` loaded at `:2529`/`:2559` and copied at `:2654`/`:2700`. It is added both to the scale (correctly) and to the rotation (`TextElementTypeImpl.smali:2780-2794`). Every component-anchored texttransform therefore rotates each component by an extra 1°, even at `s = 0`. It is almost certainly a source bug, but it is what shipped.
- Opacity: THUMB → 1. If `alpha < 0`, `clamp(opacity + alpha·s, 0, 1)`; otherwise `clamp(opacity − (1 − s)·alpha, 0, 1)`. A positive alpha therefore fades components in as `s → 1`.
- Colour: `useFillColor ? mix(fillColor, overrideColor, s) : fillColor`.
- Each component is filled with the §2.2 dispatch, then stroked with `drawStroke(..., opacityOverride)`.

### 2.5 Template text (user element tags)

`isValidUserElementTag(s)` is just `!isBlank(s)`, and the tag id and label are the text itself (`SceneElementKt.java:1270-1300, 1489-1492`). Every non-blank text element therefore exposes one settable STRING user parameter whose id is its text (`getSettableUserParams`, `:1246-1268`). At render time, if `env.userElementParamValues[text]` is a non-empty STRING, that value replaces the displayed text. Otherwise the original text is shown (`TextElementTypeImpl.java:563-582`). Nested scenes pass these values down (§6.3). **Confirmed.**

### 2.6 Hit testing, selection and handles

- Hit test and outline use the layout box from §2.1 (§11).
- `renderOutline` is empty (`:7780-7786`).
- `renderSelection` (`:7789-7864`): first the shared `renderGeneralElementSelectionAndEditMode` (motion path, pivot, gradient grips and parent arrow; recovered from smali in §11). If it returns true, nothing more is drawn. In `editmode_text_move` nothing more is drawn. If the element is not directly selected, or the mode is not `editmode_text` or `editmode_text_wrapwidth`, the box outline is drawn in the selection style. Otherwise:
  - `editmode_text`: box outline plus a filled circle of radius `24 × density` at `(±wrapWidth/2, 0)`. The circle is on the right edge, or on the left when align = RIGHT. This is the wrap-width grip.
  - `editmode_text_wrapwidth`: the same, plus a vertical line through the grip spanning `±2 × canvas height` (`aYN()`).
  - Both are drawn twice: a 5 px 50 %-black base stroke and a 3 px top stroke in the theme accent colour (`TextElementKt.java:60-71`).

### 2.7 Not present

There is no text-on-path, no per-span styling (one font, size and colour per element), no kerning control beyond letter spacing, no vertical text and no font fallback chain beyond Android's. **Confirmed** by the absence of any such fields in `StyledText` or effect lookups in the render.

## 3. Shapes (`ShapeElementTypeImpl`) and live shapes

### 3.1 Geometry and render (`render`, `ShapeElementTypeImpl.java:231-318`)

1. `glClear(GL_STENCIL_BUFFER_BIT)` (`:247`).
2. Outline = `LiveShapeScriptKt.getShapeOutline(el, t)`. This is the live shape's script `getPath(params@t)` when `liveShape.id != null`, and otherwise the keyframed `outline` ([15](15-scripting-v8.md)). It is converted with `CubicBSplineKt.toPath`. `exclude` contours become holes.
3. Optional `drawing.progress` trim, as in §2.3 (`:273-291`).
4. The path is transformed by the element transform (`:292`). The paint alpha is multiplied by opacity (1 in THUMB).
5. Fill dispatch as in §2.2. INTRINSIC throws.
6. Stroke if enabled (§3.4).

### 3.2 Live-shape handles (edit time)

The handle schema (`type`, `invert`, `lock-ratio`, `style`, `icon`) is in [10 §2.2](10-other-assets.md). Handle positions come from the script `getHandles(params)` through `LiveShapeScriptKt.getShapeHandles(el, t)`, which returns `PositionedShapeHandle(shapeHandle, position, axis)`. `LiveShapeKt.times(h, transform)` maps the position by the element matrix and rotates the axis (`LiveShapeKt.java:236-240`).

**Drawing** (`renderSelection`, `ShapeElementTypeImpl.java:836-895`):

| Edit mode | What is drawn |
|---|---|
| `editmode_live_shape` | The shape outline, then every handle: an outline (`drawHandleOutline`) filled white, or with the multi-selection colour when it is `selection.selectedPoint`. Radius is `shapeHandleRadius` (or `selectedShapeHandleRadius` when selected) ÷ optiRate, then a black stroke and the icon (`drawHandleIcon`). |
| `editmode_live_shape_handle` (while dragging) | Only the dragged handle: a translucent halo of 3 × radius at 25 % alpha, then the handle. |

**Dragging** (`LiveShapeHandleController (p482yc/C17909Ji).m85076Uo`, `:320-699`, **Confirmed**):

- **Down.** Only in `editmode_live_shape`. Pick the handle nearest the touch in screen space. Reject the touch if the element's centre is nearer than that handle, or if the handle distance is more than 15 % of `min(sceneW, sceneH)` (`:391`). Start an undo batch, store `selectedPoint = handle index`, and switch to `editmode_live_shape_handle`.
- **Move.** The touch delta is converted to element space (`LIz.m85098n`). `invert` gives a sign vector: `x` → (-1, 1), `y` → (1, -1), `xy` → (-1, -1).
  - **Point param** (`UserParameter.Point`): X adds `dx·f`, Y adds `dy·f`, XY adds `d·f`, all times the sign. `f = 0.5` when the param is `pointType=SIZE`, the handle is directional and the "from centre" toggle (`f112836KN`) is off; otherwise 1. The result is clamped to the param's `minOffset..maxOffset`. With `lock-ratio` and the lock toggle on (`xMQ`), the other axis follows the old aspect ratio (XY averages both solutions). Axis, Angle and Radius on a point param throw `NotImplementedError`.
  - **Spinner param** (scalar): X adds `dx·sx`, Y adds `dy·sy`, XY adds `dx·sx + dy·sy`, Axis adds `(d·sign)·axis`, Angle adds the change of `atan2` about the element centre in degrees (wrapped to ±180), Radius adds the change in distance from the centre. The result is clamped to `min..max`.
- **Commit** (`m85068KN`, `:152-279`).
  - For a SIZE point with `f = 0.5`, the element is also translated by `(new − old)·sign`. Half the delta goes to size (a half-extent) and the location moves by the other half, so the opposite edge stays fixed.
  - Otherwise, if the location is not keyframed, **re-centring** runs: average all point params that are not SIZE or OFFSET (for example a line's `p1` and `p2`), subtract the average from each, and add it to the location. Live shapes therefore stay centred on their origin.
  - Values are written to the keyframe at the current time when the property is keyed (`mUb`/`qie` helpers `:295-305`).
- **Up / cancel.** Close the undo batch, return to `editmode_live_shape`, and clear the selected point.

### 3.3 Free-path editing (`editmode_outline_points`)

`renderSelection` `:488-835` draws the following, **Confirmed** (drawing only; the editing gestures live in `EditActivity`/PairIP and the fragment controllers):

- Non-selected contours in `EDIT_POINTS_UNSELECTED` style with their knots.
- The selected contour (`selection.selectedContour`, default 0) in `EDIT_POINTS` style.
- For each knot: the knot circle (`knotRadius`, `selectedKnotRadius`), and the `in`/`out` control-handle lines and dots (`curveHandleRadius`), only for the selected point. A diamond keyframe marker (`knotKeyframeSize`, `handleKeyframeSize`) appears when that knot or handle is keyed; it is filled when a keyframe sits on the current frame (`env.overrideFrame`). Open-contour endpoints suppress their outer handle.
- Pending add-point UI (`:897-949`). In "add" mode with `pendingAddPoint`, a crosshair and a dashed segment are drawn from the nearer contour end, chosen by `curvePos < 0.5`. When a segment is selected (`ControlHandle.CURVE_OUT`), the segment is highlighted and a dot is drawn at `curvePos` along it (`PathMeasure`).

Sizes come from `res/values/dimens.xml` (`knotRadius`, `curveHandleRadius`, `editPointsStroke{Bg,Fg}Width`, `pendingAddPoint*`, `addableKnotRadius`), divided by `env.optiRate` and the preview zoom (`AbstractC17934RP.m85148KN(userPreviewMode)`).

### 3.4 Strokes, centred borders and end caps (`StrokeKt`)

`drawStroke(el, path, canvas, env, opacityOverride)` (`StrokeKt.java:124-249`), **Confirmed**:

- Colour is the visible `drawing.strokecolor` effect's `color` if present, otherwise `stroke.color@t`. Width is `stroke.size@t`. Cap: Butt, Round or Square. Join: Miter, Round or Bevel. Alpha is multiplied by `opacityOverride ?? (THUMB ? 1 : opacity)`.
- The path passed in is already in parent space, so the stroke width is in parent-scene pixels and is **not** scaled by the element's scale (**Inferred** from the call order `transformPath` then `drawStroke`).
- End decorations. The start decoration is drawn when `startStyle ≠ None` and the path is not closed (`m12997B`). The end decoration uses the tangent at the end of the **last** contour and is skipped if that contour is closed. Size `s = strokeSize × endSize`; `d` = outward tangent; `perp` = ±90°.

| `StrokeEnd` | Geometry (stroked unless "filled") |
|---|---|
| Arrow | open chevron `p − d·s ± perp·s` → `p` |
| TLine | segment `p ± perp·s` |
| Square / FilledSquare | rectangle `p`, `p ± perp·s`, `+ 2s·d` |
| Diamond / FilledDiamond | `p`, `p + perp·s + d·s`, `p + 2s·d`, `p − perp·s + d·s` |
| HollowTeardrop / FilledTeardrop | four cubic arcs with κ = 0.55191505 (`StrokeKt.java:29`) to tip `p + 3s·d` |
| HollowCircle / FilledCircle | circle centre `p + s·d`, radius `s` |
| HollowArrow / FilledArrow | triangle `p`, `p ± perp·s`, `p + 2s·d` |

**Centred borders on shapes.** `ShapeElementTypeImpl.renderOutline` (`:321-395`) draws every enabled `CENTERED` border as a round-joined stroke of the outline in the border's colour and size. With drawing progress, the outline is resampled every 5 px between start and end. These borders are removed from the layer's edge-decoration list (`SceneElementRenderingKt.java:376, 478`), so they never go through the blur-based border shader. Inside and outside borders, shadows and glows are layer effects ([16](16-rendering-pipeline.md)).

## 4. Drawing (`DrawingElementTypeImpl`)

### 4.1 Input (edit time, `DrawingFragment (f0P/J2L)`)

- The tool is saved in prefs (`C7987j.drawingTool`, default PEN). The width slider maps through `progressToWidthTable` = 1–20, 22, 24, 26, 28, 30, 33, 36, 40, 45, 50, 60, 70, 80, 90, 100, 120, 140, 160, 180, 200, 250, 300 px (`J2L.java:244`).
- **Down.** Open an undo batch, snapshot the drawing, and start `Stroke([], currentColor, tool, width)` (`:368-378`).
- **Move.** Append every historical sample with `getHistoricalPressure`, then the current point **twice**. Each touch point is mapped by the inverse of the element's camera-and-parenting matrix into element space. Consecutive duplicates are dropped (`m71614U`, `:276-283`). There is **no smoothing or resampling** at input. The scene is updated on every move.
- **Up.** Close the undo batch.
- Preview modes `NORMAL`, `MIXED` and `NO_EFFECTS` map to edit modes `editmode_hidden_selection`, `editmode_mixed` and `editmode_no_effects` (`:318-343`). In `editmode_no_effects` the selection is not drawn.

### 4.2 Render (`render`, `DrawingElementTypeImpl.java:245-460`)

The whole drawing goes into a `beginLayer(opacity)`, so strokes composite among themselves (needed for the eraser) before the element opacity is applied. **Confirmed.**

Per-element effects read natively:

| Effect | Params | Behaviour |
|---|---|---|
| `drawing.progress` | start, end (%) | Counts the **points** across all strokes, total `P`. Keeps points `[round(start·P), round(end·P))`, trimming the first and last affected strokes. |
| `drawing.stroketaper` | start (0..1), end (0..1), squeeze (0..100) | Active when start or end < 0.995. Point `i` of `n` gets pressure × `mix(start, end, (i/n)^(squeeze/5 + 1))`. PEN points count as pressure 1. |
| `drawing.strokecolor` | color | Overrides every stroke's colour. The alpha is forced to 1 and the stroke alpha is applied separately. |

Per stroke (strokes with empty bounds are skipped):

| Tool | Rendering |
|---|---|
| PEN | Point-sprite rasteriser with constant width (`drawConstantStroke`). It switches to the pressure variant when taper is active. |
| BRUSH | Point-sprite rasteriser with width × pressure (`drawPressureStroke`). |
| FILL | Polygon through the points, filled with the stroke colour at alpha 1 (`drawPath` FILL). |
| ERASER | Rasterised in black, composited with `glBlendFunc(ZERO, ONE_MINUS_SRC_ALPHA)`, which punches holes in earlier strokes of the same layer. |

**Stroke cache.** `drawCachedStroke(key = Stroke object, bounds, matrix, alpha, Normal|Erase, painter)` renders each stroke once into an offscreen texture of its bounds. The `GLResources (p087IB)` texture cache is keyed by the immutable `Stroke` instance, and the texture is composited with premultiplied blending (`C3473P.java:1181-1230`). Changing the colour, taper or progress creates a new `Stroke` copy and therefore a new cache entry. **Confirmed.**

**Rasteriser** (`C3473P.m12839k`, `:930-1010`), **Confirmed**: for each segment between consecutive points, step along it with a radius that is linearly interpolated between the two points' `width × pressure / 2` (minimum 0.01). The step is `max(0.01, 0.25·radius)` and the step remainder carries over between segments. Each step emits one GL `POINTS` vertex with size `2·radius·matrixScale`, drawn by the round-point program `C18058O`. Strokes are therefore dense chains of round dabs with no curve fitting.

### 4.3 Bounds, hit test and selection

Stroke bounds are the union over points of `location ± (pressure_if_BRUSH × width / 2)`, cached per `Stroke` and per `Drawing` in `WeakHashMap`s (`SceneElementKt.java:1131-1170`). Hit test uses this box transformed (§11). `renderSelection` draws the box outline in the selection style (`:471-492`). `renderOutline` is empty.

## 5. Media fills (`MediaFillKt.renderMediaFill`)

Used by Shape and Text with `fillType = MEDIA` (`MediaFillKt.java`), **Confirmed**:

1. `fillImage != null` → `ImageCacheKt.loadImageFromUri`. Then `beginStencilClip(path)`, `fillWithBitmap(bmp, layerBounds, transform.matrix, opacity, cropMode = el.mediaFillMode)`, `endStencilClip`.
2. Otherwise `fillVideo != null` → `env.textureForVideoTrack(el.engineState.trackId)`, the decoded frame for this element's video track ([19](19-media-decode-and-audio.md)). If there is no texture yet, the video thumbnail at time 0 (`env.videoThumbnails`) is used as a still.

`layerBounds` is the **untransformed** bounds of the outline or text path, so media is mapped to the element's own bounding box in local space, then moved by the element matrix. Crop modes (`p484z/C18057N.m85585nr` → `p484z/UGc`), **Confirmed**:

| Mode | Quad | UVs |
|---|---|---|
| STRETCH | full bounds | 0..1 |
| FIT | shrunk to the texture aspect, centred (letterbox) | 0..1 |
| FILL | full bounds | cropped to the bounds aspect, centred (`0.5 ± …`) |

The editor cycles the modes FILL → FIT → STRETCH → FILL (`TextureCropModeKt.nextTextureCropMode`).

**Image decode** (`ImageCacheKt.loadImageFromUri`, `:99-190`): `inSampleSize` doubles until the decoded size is at most 2048 px per side (4096 when device RAM > 2 GB) and uses at most a third of the `uriBitmapCache` budget. On `OutOfMemoryError` it doubles again and retries. Results are cached per `(uri, flags)`. GIF and animated images are handled as video tracks ([19](19-media-decode-and-audio.md)). Chroma key is an ordinary shader effect, not part of the fill ([09](09-effects-xml-format.md)).

## 6. Nested scenes and groups

### 6.1 Render (`NestedSceneElementTypeImpl.render`, `:289-403`)

1. Skip if the nested scene is shorter than half a frame (`duration < 50000/fphs` ms) or if the canvas has no GL resources.
2. `retimeNestedScene(el, frameTime, fphs)` gives `(scene, frame, shouldRender)` ([06 §9](06-keyframes-easing-animators.md#9-nested-scene-retiming-retimedscene)). Nothing is drawn when `shouldRender` is false.
3. **Render-target size.** The nested rectangle is `(±w/2, ±h/2)` in element space.
   - `precompose = FIXED`: the texture is exactly `w × h`.
   - Otherwise the rectangle is intersected with the viewport through the element's matrix (`GeometryKt.intersect(viewport, rect, matrixReverseRotation)`), and the texture is the on-screen size, clamped to `[1, min(w|viewportW, maxTex)]`. Groups therefore render at screen resolution, which saves memory and keeps them crisp under zoom.
4. `renderGroup` (`:156-187`): allocate an `RGBA_8888_STENCIL` target named `nestedSceneElement`, clear it, and call `SceneRenderingKt.renderWithGpu(...)` recursively with the same render mode, the root fphs, the offset viewport, an empty selection, and merged user parameters (§6.3).
5. **Cache.** When the element has no user params and the nested scene is not time-dependent (`SceneElementKt.isTimeDependent`, `:1441-1487`: any video fill, any keyed property, any element not spanning the whole duration ±5 ms, or any naturally time-dependent effect), the texture is fetched from the GL resource cache keyed by the nested `Scene` instance (`mo4941gh(scene, builder)`) and kept (`mo4938Z`). Otherwise it is released after the draw.
6. **Composite** with premultiplied `(ONE, ONE_MINUS_SRC_ALPHA)`, stencil off, on a quad of the nested rectangle, using `getOptiMatrix` (`Transform.getOptiMatrix(sx, sy, -vpLeft, -vpTop)`). Fill types:

| `fillType` | Composite |
|---|---|
| INTRINSIC (default for groups) | plain texture × opacity |
| COLOR | `C18041B` program: the texture's coverage tinted with premultiplied `fillColor` |
| GRADIENT | linear, radial or sweep program (`p484z/RzR`, `C18095pq`, `xuv`) using the texture as a mask |
| NONE, MEDIA | **nothing is drawn** |

### 6.2 Selection and bounds

Bounds are `actualBounds(nestedScene)` (union of the children's lifetime bounds, where an element with MASK blending *replaces* the union; `actualBoundsFor`, `SceneElementKt.java:297-305`), re-centred by `−size/2`. If that is empty, the full scene frame is used (`:388-397`). `renderSelection` outlines this box. It is drawn twice, which looks like a harmless duplicate call (`:414-433`). `renderOutline` is empty.

### 6.3 Template parameters

`renderGroup` evaluates the element's `userElementParamValues` at time t. A STRING value that is itself a valid tag found in the outer `env.userElementParamValues` is replaced by the outer value, so templates can forward parameters through levels. The result is merged with the outer map, and the outer map wins on key clashes (`MapsKt.plus(local, outer)`) (`:170-185`). **Confirmed.**

### 6.4 Grouping (`ElementGroupingKt.groupElements`, `:49-176`)

1. If a `blendingMode` is passed and differs from the last element's, the last (top) element of the selection gets that mode. This is how "group with mask" is built.
2. Group frame by `GroupBoundsMode`:

| Mode | Frame |
|---|---|
| `WRAP_ELEMENTS` | union of the selected elements' lifetime bounds |
| `MATCH_SCENE` | the parent scene frame |
| `UNION_ELEMENTS_SCENE` | union of both (default for `groupElementsById`) |
| `AUTO` | the scene frame if the elements fit inside it, otherwise their bounds (default for `groupElements`) |

3. Elements outside the group that are parented to a grouped element are un-parented with `updateParent(null)`, which keeps their visual position. Grouped elements parented to something outside the group are also un-parented.
4. Children are time-shifted by `−min(startTime)`. Un-parented children are translated by `−frame.topLeft`.
5. A new `Scene` is created with size = frame, transparent background, `reTimingMethod OFF` and the parent's fps. The group element gets `location = frame.centre` and `pivot = boundsCentre − frame.centre`, spans `[min start, max end]`, uses `fillType INTRINSIC` and `NORMAL` blending, and is labelled with `makeNumberedLabel(scene, baseLabel)`.
6. It is inserted at the index of the first grouped element, the grouped elements are removed, and `uniquifyIds` runs. **Confirmed.**

Clipping of nested scenes with `reTimingMethod OFF` (`NestedSceneClippingKt`) is in [05 §8](05-scene-model.md#8-element-lifecycle-notes).

## 7. Audio

`AudioElementTypeImpl` (`SceneElementType.java:32-212`): `render`, `renderOutline` and `renderSelection` are all empty (`:156-180`), and it is not renderable, so it never takes part in hit testing (§11). All behaviour is in the audio engine ([19](19-media-decode-and-audio.md)): `src`, the `inTime`/`outTime`/`loop`/`speedMap` media-time mapping ([06 §6](06-keyframes-easing-animators.md#6-media-time-trim-and-loop)), and the keyable `gain`. The factory `AudioElement(start, end, inTime, outTime, id, loop, label, gain, src)` gives it a fresh engine track id (`AudioElementKt.java`). `hasAnyAudio` is true for Audio, for Shapes with a video fill, and recursively for nested scenes (`SceneElementKt.java:1314-1324`). Text and Drawing with video fills are **not** counted. This is a quirk of the `when` mapping.

## 8. Camera and 3D

Projection maths, fog, focus blur and the active-camera rule are specified in [05 §6.7](05-scene-model.md#67-camera) and are not repeated here. This section covers how the 3-D path is wired through rendering and editing.

### 8.1 What "3D" means in this engine

There is no 3-D mesh pipeline. A layer is always a flat 2-D drawing; `location.z` only feeds the camera. `Transform.matrix` ignores z ([05 §6.1](05-scene-model.md#61-transform)), and the only per-element rotation is the 2-D `rotation` (plus static `orientation`). `bakeCamera` turns depth into a 2-D scale, a 2-D offset and injected effects, so every downstream stage (layers, effects, blend modes) stays 2-D. **Confirmed** (`CameraElementKt.java:72-174`). Quaternions exist only as effect parameter values (`<orientation>` user parameters, `DataType.QUAT` uploaded as a `mat4` uniform, `userparam/DataType.java:17`) for shader effects that do their own 3-D maths (§8.5).

### 8.2 The 3-D path per frame

| Step | What happens | Evidence |
|---|---|---|
| Active camera | `renderWithGpu` sets `env.activeCamera = getActiveCameraAtTime(scene, t)` when the user camera preview is on, else `makeDefaultCamera(scene)` | [16 §4.2](16-rendering-pipeline.md#42-step-by-step) step 3, `SceneRenderingKt.java:291` |
| Background | With camera preview and fog on, the clear colour is `fogColor(t)` composited over `scene.background` | 16 §4.2 step 4 (`:310-312`) |
| Z sort | Non-clipped elements are stable-sorted by descending `location.z` after parenting and scripts; a top MASK/EXCLUDE layer stays last | §10.4, `SceneRenderingKt.java:429-442`, `:1187-1207` |
| Projection | Each element (and each repeat copy, [16 §4.6](16-rendering-pipeline.md#46-repeat-effects-renderwithrepeat-scenerepeatrepeateasingkt)) is projected by `bakeCamera(applyLayerParenting(el))` just before `type.render`. Camera elements are returned unchanged; the active camera itself is hidden in camera preview; an element with `z ≤ camera z` is hidden | `SceneElementRenderingKt.java:727`, `CameraElementKt.java:83-88`, `:116-118` |
| Depth effects | Focus blur, fog and camera motion blur are appended as effect instances with ids `max(existing ids) + 1, +2, …` in that order (`gaussianblur`, then `solidcolor`, then a copy of `motionblur4`) | `CameraElementKt.java:136-172` |
| Velocity | For motion blur the previous-frame transform is also camera-baked (script path when the camera has `motionblur4`) | [16 §4.4](16-rendering-pipeline.md#44-parent-transforms-camera-and-scripts) |
| Nested scenes | A nested scene has its own cameras: `bakeCamera` uses `env.scene`, which is the nested scene while it renders. The parent camera only sees the group as one flat layer (**Inferred** from `renderWithGpu` being re-entered for each nested scene, 16 §3.4) | `CameraElementKt.java:66-70`, `NestedSceneElementTypeImpl` (§6.1) |

`bakeCamera` has two overloads: the renderer's `(el, env, t)` uses `env.activeCamera` and runs the camera's scripts with the environment (`CameraElementKt.java:66-70`, `:89-90`); the editor's `(el, scene, userPreviewMode, t)` picks the camera from the preview flag itself (`:59-64`). `applyCameraAndParenting` is `bakeCamera(applyLayerParenting(el))` for both (`:46-57`). **Confirmed.**

### 8.3 Camera element: render, selection, bounds

Edit-time behaviour (`CameraElementTypeImpl`, `SceneElementType.java:349-428`), **Confirmed**:

- **Render.** Never in EXPORT. It is also hidden when the user preview mode is "through camera" (`nKE.m85415nr()`) and this is the active camera, or the render mode is PLAY. Otherwise it draws the camera's view rectangle at its own distance (`calcCameraDimensions(scene, fov@t, −z)`, centred), plus both diagonals for Perspective. The shape is transformed by the camera transform and drawn twice: a grey background stroke (`cameraBoundsStrokeBgWidth`, alpha 0.75) and a foreground stroke in the tag colour or black (`cameraBoundsStrokeFgWidth`).
- **Selection.** For the active camera, the whole scene frame `(0, 0, W, H)` is outlined. Otherwise the view rectangle is outlined after camera and parenting.
- **Bounds / hit test.** The view rectangle at distance `−z`, enclosed by the transform (`SceneElementKt.java:315-317`).
- **Creation.** "Add camera" builds `CameraElement` at `(W/2, H/2, −zoom(60))` with DEFAULT properties except `focusDistance = zoom`, `focusDepthOfField = zoom/10`, `fogNearZ = zoom`, `fogFarZ = 2·zoom`, starting at the playhead (clamped to `totalTime − 1`) (`activities/C7627VS.java:1024-1034`). Factory defaults: label from a mod-encrypted constant, start 0, end `Int.MAX_VALUE`, fresh engine state id (`CameraElementKt.java:35-44`).

### 8.4 Editing in 3-D

| Interaction | Rule | Evidence |
|---|---|---|
| Screen drag → scene delta | `LIz.n(delta, scene, el, frame, preview, withElementRotation)`: with camera preview on, the delta is rotated by `camRot − parentRot (− el.rotation)` and multiplied by the camera scale `getCameraTransform(cam, scene, frame, el.z).scale = (el.z − cam.z)/zoom(fov)` (Perspective; 1 for Orthographic), so a drag moves a deep layer by the right scene distance. The camera's own z counts as 0 when it is the active camera | `p482yc/LIz.java:18-48`, `CameraElementKt.java:212-223` |
| Z drag | In the Move/Transform panel's Z mode (`f13412HI` activated), vertical finger motion maps to `location.z −= dy`, clamped to the parameter range | `f0P/C14233oC.java:1153-1158` |
| Z snapping | Z mode snaps to z = 0 (`SCREEN` guide), to the active camera's focus plane `cam.z + focusDistance` when focus blur is on (`SCREEN`), and to every other visible layer's z (`NORMAL`) | `f0P/C14233oC.java:1509-1545`; [12 §5.2](12-timeline-and-playback.md#52-canvas-snapping-preview) |
| Camera FOV as zoom | The camera options panel shows FOV and an equivalent "zoom" (`calcCameraZoom`, range `zoom(179.9)…zoom(0.1)`, default `zoom(60)`) and converts back with `calcCameraFov` | `f0P/C13901I.java:246`, `:1677`, `:1791-1792`, `:2135-2136`, `:2217` |
| Camera scale gesture | Scaling a camera in Move/Transform changes FOV, not scale: `newFov = calcCameraFovForSize(d, calcCameraLargeDimension(fov, d) + Δ)` with `d = −z` (dolly-zoom style: the view rectangle at the camera's distance grows by Δ) | `f0P/C14233oC.java:400-420`, `:884-895` |
| Snap guides under a camera | Guides are drawn in scene space; `b1P.I28.O` receives the camera transform but only logs it (the mapping hook is identity) | `b1P/I28.java:78-142`, `SceneRenderingKt.java:928-931` |

### 8.5 Orientation trackball (`scene/TrackballKt.java`)

A classic virtual trackball (the SGI `trackball.c` algorithm) that turns a drag from `p1` to `p2` (normalised view coordinates, roughly −1..1) into a rotation quaternion. **Confirmed** (maths):

```
TRACKBALLSIZE = 0.8                                            # :12
projectToSphere(r, p):                                         # :20-30
    d = |p|
    z = d < r·0.70710677 ? sqrt(r² − d²)                       # on the sphere
                         : (r/1.4142135)² / d                  # on the hyperbolic sheet
    return (p.x, p.y, z)
axisToQuat(a, φ): v = normalize(a)·sin(φ/2); return Quaternion(v.x, v.y, v.z, cos(φ/2))   # :14-18
trackball_3d(p1, p2):                                          # :32-41
    if p1 == p2: return IDENTITY
    s1 = projectToSphere(0.8, p1); s2 = projectToSphere(0.8, p2)
    axis = normalize(cross(s2, s1))
    t = clamp(|s1 − s2| / 1.6, −1, 1)                          # 1.6 = 2·TRACKBALLSIZE
    return axisToQuat(axis, 2·asin(t)).normalize()
```

Callers: none in readable Java or smali (`grep trackball_3d` finds only `TrackballKt` itself and its smali, `apktool/smali_classes4/com/alightcreative/app/motion/scene/TrackballKt.smali`). R8 kept the public function, so it is either kept by a rule or called from PairIP-protected code. The only quaternion-valued editable values are `<orientation>` effect parameters (`UserParameter.Orientation`, parsed by `UserParamParserKt.readOrientationParam`, `userparam/UserParamParserKt.java:165-190`); their panel row (layout `0x7f0d009b`) shows pitch/yaw/roll spinners and a keypad (`f0P/C14104ZJ.java:3378-3436`), and the canvas parameter editor in Move/Transform treats `Orientation` like `Point` (`f0P/C14233oC.java:1199`, `:1267`, `:1667`). The trackball is therefore the drag gizmo for orientation parameters on the canvas, with the gesture code in PairIP stubs. **Inferred.** A rebuild applies `q = trackball_3d(prev, cur) · q` on each move event (composition order **Inferred**, standard for this algorithm).

## 9. Null object

`NullObjectElementTypeImpl` (`SceneElementType.java:635-884`). It is a pure transform carrier for parenting, **Confirmed**:

- **Render** (not in EXPORT): a crosshair (four 20 px arms starting 5 px from the centre) and four corner brackets (20 px legs at ±50 px). These are transformed by the element matrix and drawn grey under the tag colour, like the camera (`:796-823`, geometry `:669-694`).
- **Selection**: the corner brackets only, after camera and parenting.
- **Bounds / hit test**: a 50 × 50 box centred on the origin (`SceneElementKt.java:318-320, 403-405`).

## 10. Masking, clipping and blend modes

### 10.1 Clipping masks (`clippingMask = true`)

`clippingMask` on element *i* means "clip me to the nearest element below me that is not itself clipped". **Confirmed** (`SceneElementRenderingKt.java:320, 404-441`; `SceneRenderingKt.java:434-441`):

1. The scene loop skips every element with `clippingMask = true` (unless rendering a single isolated element, `l2 != null`).
2. When element *b* is drawn and `elements[b+1].clippingMask`, *b* is drawn into its own layer. Then, for each following consecutive clipped element *c*: `beginLayer(blendingMode = CLIPPING_MASK)`, `renderWithEffects(c)` (full pipeline, so effects, parenting and nested clipping all apply), `endLayer`. Finally the base layer is closed.
3. A `CLIPPING_MASK` layer composites with `glBlendFunc(DST_ALPHA, ONE_MINUS_SRC_ALPHA)`. This is "source-atop": the clipped content shows only where the base layer has alpha, and the base stays visible beneath.

### 10.2 Layer blend modes (`endLayer`, `C3473P.java:1553-1593`)

When a layer has no effects of its own, it is composited by fixed-function GL blending. All textures are premultiplied, and the blend equation is always `FUNC_ADD`. GL constants are XOR-hidden (`C18709`–`C18715` statics); the decoded values are listed:

| Mode | GL blend `(src, dst)` | Meaning |
|---|---|---|
| NORMAL (default branch) | `(ONE, ONE_MINUS_SRC_ALPHA)` via the copy program with opacity | Premultiplied over |
| SCREEN | `(ONE, ONE_MINUS_SRC_COLOR)` | Screen |
| CLIPPING_MASK | `(DST_ALPHA, ONE_MINUS_SRC_ALPHA)` | Source-atop |
| MASK | target has alpha: `(ZERO, SRC_ALPHA)`, which is destination-in and keeps what is below only where the mask is opaque. Opaque target: program `C18065R6` with the scene background and a 25 px checkerboard (`SPz.f16934rl`, `f16935t`). | Alpha matte |
| EXCLUDE | target has alpha: `(ZERO, ONE_MINUS_SRC_ALPHA)`, which is destination-out and cuts out what is below. Opaque target: program `C18046Fl` (same inputs). | Inverted matte |

The opaque-target case (no destination alpha, as in the editor and in video export) cannot express a matte by blending, so the app **repaints the scene background over the content the mask removes**. **Confirmed (smali + shader source).** Dispatch in `endLayer` (`apktool/smali_classes2/WzY/P.smali:8895-9181`; `WzY/P$n.$EnumSwitchMapping$1`: SCREEN→1, CLIPPING_MASK→2, MASK→3, EXCLUDE→4, `apktool/smali_classes4/WzY/P$n.smali:76-130`):

- MASK, `!targetHasAlpha` → `z.R6` (`CheckerOutProgram`), shaders `tex2d.vert` + `tex2d_checker_out.frag`.
- EXCLUDE, `!targetHasAlpha` → `z.Fl` (`CheckerInProgram`), shaders `tex2d.vert` + `tex2d_checker_in.frag`.
- Both take `texture` = the mask layer's texture, `alpha` = the layer opacity, `color` = `scene.background`, `color_a`/`color_b` = `SPz.nr()`/`SPz.O()` (the editor checkerboard colours), and `oneOverCheckSize = 1/25`.
- Unlike the other branches, these two do **not** call `glEnable(GL_BLEND)`/`glBlendFunc`. They inherit the canvas's standing state, premultiplied source-over `(ONE, ONE_MINUS_SRC_ALPHA)` with `FUNC_ADD`, which every branch restores at `:goto_9` (`:8946-8952`). The only state change before the switch is `glDisable(GL_STENCIL_TEST)` (XOR-decoded `0xB90`, `:8881-8885`).

The shader sources are plain GLSL ES 1.00 in `apktool/assets/shaders/` (not XOR-obfuscated). Both compute, per fragment (`m` = premultiplied mask texel):

```
f      = step(mod(floor(fragX/25) + floor(fragY/25), 2.0), 0.5)   # 1 on even cells
check  = mix(color_a, color_b, f)
B      = color + check·(1 − color.a)          # background over the checkerboard
checker_in  (EXCLUDE):  S = (B·m.a + m·(1 − B.a)·(1,1,1,m.a)) · alpha
checker_out (MASK):     S = (B·(1 − m.a) + vec4(m.rgb, 1 − m.a)·(1 − B.a)·(1,1,1,1 − m.a)) · alpha
framebuffer = S + D·(1 − S.a)                 # fixed-function source-over
```

With an opaque background (`B.a = 1`) this reduces to:

- EXCLUDE: `out = mix(D, B, m.a·alpha)`, i.e. the background is painted where the mask is opaque.
- MASK: `out = mix(D, B, (1 − m.a)·alpha)`, i.e. the background is painted where the mask is transparent.

The mask layer's own colour never reaches the output. With a transparent or partly transparent scene background, the checkerboard shows through `B`, which matches the transparency grid the editor shows. The `(1 − B.a)` terms only matter when `B` itself is not opaque, which happens only if the checker colours have alpha < 1.

### 10.3 Shader blend modes (`usesBackingStore = true`)

All other modes (MULTIPLY, DIFF, OVERLAY, HUE and so on; list in [05 §6.3](05-scene-model.md#63-blending-blendingmode-sceneblendingmodejava12-72)) carry `blendEffect = com.alightcreative.blend.<name>`. In `renderWithEffectsInternal` (`:323-344`), such an element's layer is opened with `effects = [VisualEffectRef(blendEffect)]` and `NORMAL` compositing. When the element's opacity is below 1, a second nested layer is used: the outer layer applies opacity and the inner one applies the blend effect.

Each blend effect is an internal effect XML (`apktool/assets/effects/blend-*.xml`, `internal="true"`) with two textures:

- `inputImg` (`srcType="content"`): the layer.
- `comp` (`srcType="comp"`): a **copy of the composite beneath** (the backing store).

The fragment shader computes the formula with `top = texColor.rgb` (premultiplied) and `bot = comp.rgb × texColor.a`, and outputs `vec4(result, texColor.a)`. The pass then composites premultiplied-over. For example, overlay uses `t = step(0.5, bot)` (`smoothstep(0.5, 0.5, bot)`), `result = t·(1 − (1 − 2(bot − 0.5))(1 − top)) + (1 − t)·2·bot·top` (`blend-overlay.xml`). **Confirmed.** Passes and the `comp` source are described in [09 §6](09-effects-xml-format.md).

Elements whose blend mode uses the backing store also affect the editor's selected-element fast path, which renders the layers below and above selection separately (`SceneRenderingKt.java:493`, [16](16-rendering-pipeline.md)).

### 10.4 Z-sorting

Before drawing, a scene's (non-clipped) elements are stable-sorted by **descending** `location.z` (farther first). The z used is the value after parenting and scripts at the element's current fractional time. If the top element's blend mode is MASK or EXCLUDE, it is kept last and only the others are sorted, so a scene-wide matte stays on top (`SceneRenderingKt.java:429-442, 1187-1205`). **Confirmed.**

### 10.5 Shape holes

`exclude = true` contours are subtracted inside the path itself (`CubicBSplineKt.toPath`; [05 §6.9](05-scene-model.md#69-shape-geometry-splines)).

## 11. Bounds and hit testing (all types)

`SceneElementKt.boundsInScene(el, scene)` gives the local, untransformed box (`:386-416`):

| Type | Local box |
|---|---|
| Shape | bounds of the outline at **time 0** (live shapes: script outline) |
| Drawing | union of stroke bounds (§4.3) |
| Scene | `actualBounds(nested) − nestedSize/2`, or the nested frame if empty |
| Text | `(±wrapWidth/2, ±layoutHeight/2)`, with spacing from `textspacing` at t = 0 |
| Camera | view rectangle at distance `−z` (t = 0) |
| NullObject | 50 × 50 |
| Audio | empty |

A NaN size is logged to Crashlytics but still returned.

**`boundsAtTime(el, scene, t)`** (`:313-375`) runs scripts first. Then:
- Camera: view rectangle enclosed by the transform.
- NullObject: 50 × 50 enclosed.
- Types without an outline: `enclosingTransform(boundsInScene, transform@t)`, an axis-aligned box of the transformed box.
- Shapes: the transformed outline path's exact bounds, grown by each enabled edge decoration. Growth per side is `max(∓offset + extent)`, where extent is 0 for INSIDE, `size` for OUTSIDE and `size/2` for CENTERED.

**`boundsOverLifetime`** (`:418-449`) is the union of `boundsAtTime` (after parenting) at every **transform keyframe time**. Non-keyed intermediate motion (scripts, animators, parent motion between keys) is therefore not captured. It is cached per `(scene, element)` in a `WeakHashMap`, uses fps 30 for its frame numbers, and feeds `actualBounds` (group bounds, export crop).

**`hitTestAtTime(el, scene, x, y, t, previewMode, frame, fphs)`** (`:1338-1356`), **Confirmed**:
1. `runScripts` at t (scripts can move the element).
2. Shapes: the exact script or keyframed outline transformed by camera and parenting, rasterised into an Android `Region` (`InfinityBounds` clip). This is pixel-exact on the filled area, ignores the stroke width, and holes are honoured.
3. Other renderable types (Text, Drawing, Scene, Camera, NullObject): the local box from `boundsInScene` as a path, transformed the same way. The test is therefore against an oriented rectangle, and transparent areas inside the box hit.
4. Non-renderable (Audio): never hits.
5. `region.contains((int) x, (int) y)`, so coordinates are truncated to integers.

The z-order of candidates and the tap cycling are in the editor gesture code ([11](11-editor-architecture.md)).

**Selection outline styles** (`WzY/EnumC3482c`): NONE, SINGLE, MULTI, SELECTABLE_HINT, PARENT_OUTLINE, PARENT_OUTLINE_INDIRECT, OUTLINE, DETAIL, MOTION_PATH, MOTION_PATH_HINT, EDIT_POINTS, EDIT_POINTS_UNSELECTED, PARENT_CONNECTION. The per-element style is chosen by `EnumC3482c.j.m12937n(selection, id, editMode)`, in order of precedence:

1. `editmode_parent_indirect` → PARENT_OUTLINE_INDIRECT.
2. `editmode_parent` → PARENT_OUTLINE.
3. Directly selected → SINGLE.
4. Selected while multi-selecting → MULTI.
5. Selected → SINGLE.
6. Equal to `selectableHint` → SELECTABLE_HINT.
7. Otherwise NONE.

**`renderGeneralElementSelectionAndEditMode(el, canvas, env, selection, viewport): Boolean`**, **Confirmed (smali)**, `apktool/smali_classes5/com/alightcreative/app/motion/scene/rendering/SceneElementRenderingKt.smali:506-1876`. JADX failed on it. It runs first in every type's `renderSelection` (Shape, Text, Drawing, Nested, generic `SceneElementType`). If it returns **true**, the caller draws nothing more. If it returns false, the caller draws its own outline/handles.

Resource ids are decoded from `apktool/res/values/public.xml`. Selection styles: `WzY/c.N` = PARENT_CONNECTION, `.E2` = MOTION_PATH, `.e` = MOTION_PATH_HINT. Handles are `WzY/l3D` = `SelectionPoint(p, active, selected, pivot, square, <6th flag>)`, with the unset flags defaulting via the `$default` mask. `canvas.Uo()` is `WPU = 1/S` (logical units per view pixel; [16 §5](16-rendering-pipeline.md)). `canvas.XQ(viewport)` has an empty body in `C3473P`, so it is a no-op. `SPz.qie(canvas, path, style, handles = [], color = null)` draws a path plus handles in a selection style.

Two position helpers are used:

- `posForTime(t) = applyCameraAndParenting(el, t).location(t) + el.pivot(t)` uses the element's **own** pivot.
- `posForTime$3(t) = parented.location(t) + parented.pivot(t)` uses the **parented** pivot.

Two subdivision helpers are used, both checking `|chordMid − curveMid|² > 1.5` with a maximum depth of 10:

- `addPoints` always subdivides at least once (`depth < 1`).
- `addPoints$6` does not force a subdivision.

The key handle's position is `applyCameraAndParenting(el, kf.time).location(kf.time).xy + el.pivot(kf.time)`. Its `active` flag is `env.currentFrame == frameNumberFromTime((int)(el.startTime + kf.time·env.durationInSeconds·1000.0), env.fphs)`. The keyframes are `el.transform.location.keyframes` sorted by time.

```
if !selection.isElementDirectlySelected(el.id): return false
when env.editMode:
  editmode_gradient_endpoints (0x7f0a0337):
      if el.fillType != GRADIENT: return false
      b = boundsAtTime(el, scene, t, frame, fphs)
      S = (b.left + b.w·grad.startLocation.x, b.top + b.h·grad.startLocation.y);  E likewise with endLocation
      line S→E   STROKE uiColors.singleSelectionBg width @dimen/multiSelectionStrokeBgWidth
      circle S,E FILL   singleSelectionBg  r @dimen/gradientGripBgRadius
      line S→E   STROKE singleSelectionFg width @dimen/multiSelectionStrokeFgWidth
      circle S,E FILL   singleSelectionFg  r @dimen/gradientGripFgRadius
      circle S   FILL   grad.startColor    r @dimen/gradientGripColorRadius;  circle E with grad.endColor
      return true                                        # no save/restore, no motion path
  editmode_motion_path, editmode_motion_path_hidden_selection, editmode_pivot, editmode_pivot_hidden_selection:
      path = moveTo(posForTime(k0.time)); for each next key: addPoints(prev, cur, depth 0); lineTo(posForTime(cur.time))
      handles = keys.map { SelectionPoint(keyPos, active = editMode != editmode_pivot && location.keyed && isCurrentFrame) }
      if editMode == editmode_pivot:
          handles += SelectionPoint(el.transform.location(t).xy + el.transform.pivot(t), pivot = true)   # raw transform, no camera/parenting
      save(); qie(canvas, path, MOTION_PATH, handles); restore(); return true
  else:
      if el.parent != null:                              # parent-connection arrow
          P = getParentTransform(el, scene, t).location.xy + .pivot;   C = posForTime$3(t).xy
          d = normalize(P − C);  L = 20·WPU
          path: moveTo(C + d·L) lineTo(P);  moveTo(P) lineTo(P + rot(d, −145°)·L);  moveTo(P) lineTo(P + rot(d, 145°)·L)
          colour = parent.tag?.colors ? mix(colors.n, colors.rl, 0.5) : WHITE
          save(); qie(canvas, path, PARENT_CONNECTION, [], colour)
          if parent element exists:
              renderSelection(parent, canvas,
                              env.withTimingForElement(parent).withMode(editMode == editmode_parent ? editmode_parent_indirect : editmode_parent),
                              singleElementSelection(parent.id), viewport)          # recurses up the chain
          restore()
      if editMode not in {editmode_parent, editmode_parent_indirect}:
          path via posForTime$3 + addPoints$6;  handles as above (active = isCurrentFrame)
          save(); qie(canvas, path, MOTION_PATH_HINT, handles); restore()
      return false                                       # caller still draws its own outline
```

So the motion path of the selected element is always shown as a hint, with key dots and the dot for the current frame active, under every other edit mode except the two parent modes. The dedicated motion-path and pivot modes draw it in MOTION_PATH style and suppress the type-specific handles. The parent arrow is 20 view pixels long with ±145° barbs. Because each recursive `renderSelection` sees `editMode == editmode_parent` for the first ancestor, the grandparent gets `editmode_parent_indirect` and the great-grandparent `editmode_parent` again (literal behaviour of the comparison).

## 12. Layer parenting: bend parenting

The general parenting math is in [05 §7](05-scene-model.md#7-layer-parenting-scenelayerparentingktjava). The bend case, used when the parent has a visible `com.alightcreative.effects.bendwarp` (`bend.xml`), is `LayerParentingKt.java:106-191`. The params are read at the child's time:

| Param | Values |
|---|---|
| `originType` | 0 left, 1 right, 2 top, 3 bottom (default 3) |
| `amount` | bend angle, ±180° |
| `offset` | start point, 0..1 |
| `oppositeType` | before start: 0 freeze, 1 bend same, 2 bend opposite |
| `highLimit` | tune head, default 0.75 |
| `lowLimit` | tune tail, default 0.25 |

The algorithm, **Confirmed** structure with the exact geometry **Inferred**:

1. **Docking** (`getDockedUVAngle`, `:506-690`). At the child's `startTime`, the child's location is converted into the parent's normalised (u, v) box space as if the parent were bent with amount 0. This gives `rel = (u, v, angle)` and `base`.
2. **Current pose** (`getBendPosRot`, `:310-366`). The child's current (u, v) relative to the parent bounds is shifted by `rel − base`. `f13 = 0.99·offset` is the bend start along the bend axis.
   - Past the start, the point is mapped onto a circular arc. The arc radius is `0.5/θ` in normalised units, with `θ = upperAngle` (`getUpperAngle`, `:824-832`: `amount·π/180·0.5/|1 − start|`, faded out linearly as the start approaches `0.99·highLimit`). The mapping is done by `getBendSolutionHorizontal` or `getBendSolutionVertical` (`:368-443`), which intersect the arc and return `(x, y, rotationDegrees)` in parent space.
   - Before the start, `oppositeType ≠ 0` bends the other side with `lowerAngle` (`:803-811`), sign-flipped for type 2. With `oppositeType = 0` the point is left in place.
   - Below `|θ| ≤ 0.01` no bend is applied.
3. **Compose.** The child's new location is `P.loc + rot2D((bendPos − P.pivot)·P.scale, P.rot) − C.pivot + P.pivot`. Scale is `P.scale·C.scale` (cameras keep their own scale). Rotation is `P.rot + C.rot + bendRot − rel.angle`. The result is stored as a constant `KeyableTransform`.

Elements with a visible `com.alightcreative.effect.movealongpath3` skip parenting entirely (`:73-80`). That effect positions the element itself ([15](15-scripting-v8.md)).

## 13. Trimming (`TrimmingKt`)

Keyframe times are normalised to `[0, 1]` of the element's duration, so trimming must rescale them. **Confirmed** (`TrimmingKt.java`):

| Op | New timing | Keyframe remap `k → k'` | Media |
|---|---|---|---|
| `trimStart(el, t, allowExtend=true)` | `start = t` | `k' = k·(oldDur/newDur) + (oldStart − t)/newDur` | `inTime = sourceTimeAt(t − start, inTime, speedFn)` |
| `trimEnd(el, t, allowExtend=true)` | `end = t` | `k' = k·(oldDur/newDur)` | `outTime` recomputed the same way |

Both return `null` when the new duration is under 1 ms. With `allowExtend = false`, a trim that would lengthen the element returns it unchanged. Splitting an element is done by the editor as a `trimEnd` copy plus a `trimStart` copy ([11](11-editor-architecture.md)) (**Inferred**).

## Rebuild notes

- **Text.** Keep the "font size × 3" layout scale, or every saved project's text will be a third of its size. Use a real shaper (HarfBuzz or platform) with greedy wrapping at `wrapWidth`, `includePad` metrics, and line spacing as a multiplier. Implement JUSTIFY properly, because the original crashes on it. Keep two paths: a cached raster for plain fills and an outline path for strokes, media, partial drawing and per-glyph animation. Glyph outlines from the font API are a better source for component splitting than contour heuristics; still reproduce the letter, word and line grouping rules above, so projects that use `texttransform` look the same.
- **Text animator.** Reproduce the `slot`, `overlap`, `phase` and `shape` formulas exactly. Decide deliberately whether to keep the `+1°` rotation quirk; keeping it matches legacy projects.
- **Live shapes.** Keep the handle semantics: half-extent size params, opposite-edge anchoring, lock-ratio, and re-centring of free point params. Script-generated geometry should be cached per (shape, params) ([15](15-scripting-v8.md)).
- **Drawing.** Store raw points with pressure and keep the dab rasteriser (spacing 0.25·r, linear radius interpolation) for visual parity. Rasterise each stroke once into a cached texture. Eraser is destination-out inside the drawing's own layer.
- **Media fills.** Map media to the untransformed path bounds with STRETCH, FIT and FILL as UV or quad adjustments. Clip by stencil, or by rasterising the path as a mask.
- **Groups.** Render nested scenes at on-screen resolution unless `precompose = FIXED`. Cache static groups by scene identity. Respect the NONE/MEDIA "draws nothing" behaviour, or migrate such groups to INTRINSIC.
- **Compositing.** Use premultiplied alpha throughout. Clipping = source-atop into the base layer. MASK = destination-in, EXCLUDE = destination-out. When the output has no alpha, composite masks against the background explicitly. Shader blend modes need a copy of the backdrop (read-back or ping-pong).
- **Hit testing.** Exact path for shapes, oriented box for everything else, after scripts, parenting and camera. A modern rebuild can add alpha-based hit testing for text and drawings, but should keep the box as a fallback.
- **Bounds over lifetime.** Sampling only at keyframes misses scripted motion. A rebuild should sample per frame, or at least add script-time samples.
- **Camera and 3D.** Keep the "2.5-D" model: flat layers, depth only through `bakeCamera` (scale, offset, injected blur/fog/motion-blur effects) and a descending-z sort (§8). Map screen drags through the camera scale (`LIz`) so depth editing feels right, and keep the classic trackball (§8.5) for orientation parameters. A true 3-D pipeline (per-layer 3-D rotation, depth buffer) would be a new feature, not a reimplementation.

## Open questions

1. ~~`renderGeneralElementSelectionAndEditMode` failed to decompile~~: recovered from smali (§11, "renderGeneralElementSelectionAndEditMode"). Still open: the label of the sixth `SelectionPoint` flag (its `toString` label is not a plain string) and the exact look of each `WzY/c` style in `SPz.gh`.
2. ~~Text vector-versus-bitmap boolean and the smooth/triangle branches~~: resolved from smali (§2.2, §2.4).
3. ~~The extra `+1°` rotation~~: it is real bytecode (§2.4). Device verification is optional.
4. ~~What `C18065R6` and `C18046Fl` draw~~: resolved (§10.2; shaders `assets/shaders/tex2d_checker_{out,in}.frag`).
5. The free-path editing gestures (add, delete and convert knots, drag handles) are not in the readable shape code. They are presumably in `EditActivity` (PairIP) or the `f0P`/`p482yc` controllers.
6. Whether the stroke width is meant to ignore element scale (current reading), or whether the canvas matrix re-applies it.
7. Who calls `TrackballKt.trackball_3d` (§8.5): no readable caller exists; confirm on device that dragging an `<orientation>` parameter on the canvas uses it, and the composition order.
