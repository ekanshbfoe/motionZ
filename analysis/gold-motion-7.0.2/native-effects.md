# Gold Motion 7.0.2: native effects

Effects whose XML ships no shader: Alight Motion (AM) implements them in app code. This note records what the decompiled app shows for each, and what motionZ does (engine: `engine/crates/mz-render/src/native/`, `renderer/native.rs`, `layout.rs`).

Legend: **Obs** = observed in `jadx/sources/…` (class and method cited). **Inf** = inferred from the XML (setting names, ranges, defaults, descriptions) where the code is not in the decompiled output. The motionZ code is original; nothing below is copied.

Where to look: string-literal effect ids survive in a few classes only. Most of AM's render code reads effect settings through obfuscated strings (`C17455f.m65719h(...)`), and the classes that draw the repeat copies are not in the jadx output at all. Searches that came up empty: `"baseScale"`, `"scatterSeed"`, `"colorAltCopies"`, `"pathPhase"`, `"squeeze"`, `"scaleMode"`, `"radiusAdjust"` and callers of `RepeatEasingKt`.

## Repeat family

`com.alightcreative.effects.repeat`, `.repeat.grid`, `.repeat.line`, `.repeat.radial`, `.repeat.scatter`, `.repeat.path`.

- **Obs:** `scene/visualeffect/VisualEffectParserKt.readEffect` gives every id starting with `com.alightcreative.effects.repeat.` its own effect type (`EnumC0145AY.f763y`, the "repeat" category), separate from shader effects.
- **Obs:** `scene/repeat/RepeatEasingKt.repeatWithEasing(count, effect, env, action)` computes each copy's range amount. It reads `start`, `end`, `phase`, `shape`, `seed`, `randomOrder`, `invert`, `easeIn`, `easeOut` and `overlap`, and calls `action(index, index / (count − 1), amount)`.
  - With `ov = overlap + 1` and `span = count + 2·ov − 1`, copy *k* (or its shuffled slot) sits at `pos = (k + ov) / span + phase`, with centre `pos + ov / span / 2`.
  - Shapes (`TFX_SHAPE_*`): 0 Ramp `(centre − start) / clamp(end − start, 0, 1)`; 1 Square, a soft-edged window `min(clamp((pos − start)/w), clamp((end − pos)/w))` with `w = ov / span` (inverted when start > end); 2 Smooth, `2.71828^(−((x − 0.5)·2π)² / 2)` inside the window; 3 Triangle.
  - Easing: `CubicBezierEasing(max(easeIn/2, 0), max(−easeIn/2, 0), 1 − max(0, easeOut/2), 1 − max(0, −easeOut/2))` when either is non-zero. Invert gives `1 − amount`; the result is clamped to 0..1.
  - Random order: `(0 until count).shuffled(java.util.Random((long)(15234322 + 35432882176L · seed)))`, evaluated in single precision as the app does.
- **Obs:** `RepeatEasingKt.computeRepeatBlend(blend, base, fill)` turns Blend (0..2) into a colour range. Up to 1 it runs from the copy's own colour to `mix(own, fill, blend)`. Above 1 it runs from `mix(own, fill, blend − 1)` to the fill colour.
- **Inf (code not decompiled):** placement.
  - **Repeat:** each copy is the previous one moved by Offset, turned by Angle and scaled by Scale (a matrix power, so offset plus angle makes a spiral). Alpha multiplies per copy and Time shows each copy that many seconds earlier. The original stays on top.
  - **Grid Repeat:** Count × Count copies centred on the layer, spaced by Position, with every other row shifted by Stagger.
  - **Linear Repeat:** Count copies centred on the layer, Position apart.
  - **Radial Repeat:** Count copies on a circle of Radius. Angle 0 is at the top, going clockwise. They spread over Sweep (360° = evenly round) and each turns with its place plus Orientation, at Scale.
  - **Scatter Repeat:** Count copies at seeded random spots inside Radius (Seed), wandering smoothly as Evolution changes.
  - **Repeat Along Path:** copies spread from Start to End (plus Phase, wrapping) along the outline of the layer immediately beneath. Tangent turns them with the path.
  - **Range Transform:** each copy's range amount *v* (above) scales the Offset and Angle and moves Scale and Alpha from 1 towards their values. The fill colour mixes in by `computeRepeatBlend` at *v*. Alternate Copies tints every other copy fully instead.
- motionZ draws the copies from the layer's image as it reaches the effect, so earlier effects in the stack repeat too. Copies that show another time (Repeat's Time) are re-rendered at that time.

## Echo Keyframes and Time Quantization

`com.alightcreative.effects.repeat.echokf`, `com.alightcreative.effects.timequant`.

- **Obs:** `scene/rendering/RenderEnvironmentTimeQuant` wraps the render environment with `stepsPerSecond`. `getTime()` and `getPreviousFrameTime()` return `t − (t mod step) + step / 2` in scene seconds, and `getCurrentFrame()` rounds the same way. Everything the layer draws, including its other effects, sees that stepped time. motionZ draws the element and its effect chain at the stepped time and stepped position (`native::quantized_time`, used in `Renderer::draw_scene`).
- **Obs:** `scene/rendering/RenderEnvironmentTimeOffset` is the time-shifted environment AM uses for drawing a layer at another time. Its caller is not in the jadx output.
- **Obs:** the XML tip (`effect_tip_echokf` in `com/goldmotion/pnkj/R.java`): echoes come from the layer's keyframe animation.
- **Inf:** Echo Keyframes draws Count echoes of the layer as it was Seconds × *i* earlier (negative Seconds: later). Keyframes hold outside the layer's span, as `KeyableKt.valueAtTime` clamps. Echo *i* has opacity Alpha^*i*. Composite Behind puts the echoes under the layer and Atop over it.

## Text Spacing, Text Transform and GM Text Animator

`com.alightcreative.effects.textspacing`, `com.alightcreative.effects.texttransform`, `com.goldmotion.effects.aetextbounce`.

- **Obs:** `scene/StyleParams.Companion.forElement(el, t)` takes the first visible `com.alightcreative.effects.textspacing` and reads `letterspacing` (default 0) and `linespacing` (default 1) into `StyleParams(letterSpacing, lineSpacing)` for text layout. motionZ adds Letter Spacing to the layer's letter spacing (ems, as Android's `Paint.letterSpacing`) and multiplies its line spacing by Line Spacing (`native::text::spacing`). **Inf:** the em unit. Its use site is obfuscated.
- **Obs:** the text renderer in `scene/SceneElementType.java` (the text type's `render`, around lines 740–1300) picks the first visible `com.alightcreative.effects.texttransform` **or** `com.goldmotion.effects.aetextbounce` and reads `offset`, `start`, `end`, `component` (default 1), `phase`, `angle`, `scale`, `stretch`, `alpha`, `easeIn`, `easeOut`, `overlap`, `shape`, `anchor`, `seed`, `randomOrder`, `useFillColor` and `fillColor`.
  - Each component gets an amount from the same stagger as the repeat effects, without Invert. The shuffle seed is `15234322 + 35432883143 · seed`.
  - Shapes: 0 square, 1 smooth, 2 triangle. The decompiled branch for 3 is garbled, and motionZ uses the ramp that GM labels it.
  - The amount then goes through `com.goldmotion.textanim.GmCurve.XF(params, env, amount)`. Text Transform has no `gmPreset`, so the curve passes the amount through clamped to 0..1.
- **Obs:** with Anchor = Layer, the component is drawn with the layer transform changed by the amount *v*: location plus `offset · v · layerScale`, rotation plus `angle · v`, and scale plus `(scale · v, scale · v + stretch · v)`. With Anchor = Component it moves by the offset and scales and turns about its own centre (`Rectangle.getCx/getCy`).
  - Opacity is `opacity + alpha · v` for negative Alpha and `opacity − (1 − v) · alpha` otherwise. Override Fill Colour mixes the fill towards Fill Colour by *v*.
  - The decompiled Component branch rotates by `angle · v + 1`. motionZ treats the `+ 1` as a decompilation artefact and leaves it out.
- **Obs:** `GmCurve` has 12 presets plus None. motionZ ports their formulas (`native::text::shape`): Bounce In, Bounce Out, Elastic, Back, Spring, Wave, Pulse, Wobble, Smooth Settle, Expo Snap, Rubber Band and Double Bounce. The port includes Direction (backward = `1 − p`), Hold (stretches progress by `1 / (1 − hold)`), Secondary Wobble (`secondary · (1 − p)^(2·damping + 1) · sin(2.5 · 2π · freq · p + 2π · phase)`) and the frequency clamp (`≤ 0 → 2`, max 24).
- **Inf:** components. Contour is each closed outline of each glyph, Letter is each drawn glyph (spaces take no slot), and Word and Line follow the layout. GM labels component 0 "Whole Text", and motionZ treats it as one component for GM. For Text Transform, 0 is Contour as Gold's code has it.

## Drawing Progress, Stroke Color and Stroke Taper

`com.alightcreative.effects.drawing.progress`, `.drawing.strokecolor`, `.drawing.stroketaper`.

- **Obs:** `VisualEffectParserKt.readEffect` gives these three ids their own effect type (`EnumC0145AY.ASH`) instead of a shader. The element renderers read them directly.
- **Obs:** the text renderer in `SceneElementType.java` (around line 746) finds the first visible `drawing.progress` and reads `start / 100` and `end / 100`. It switches to partial outline drawing when start > 0.00001 or end < 0.99999.
- **Obs:** `DrawingElementTypeImpl.render` (the freehand renderer) is "Method not decompiled" in jadx, so how freehand drawings use them is not visible.
- **Inf:**
  - **Drawing Progress** trims the layer's stroke to Start..End of its length, inside any trim the stroke already has. On freehand drawings the range runs over all strokes in drawing order by length.
  - **Stroke Color** replaces the stroke colour (keeping its alpha) and the colour of a drawing's pen strokes. Erasers are left alone.
  - **Stroke Taper** (freehand only) scales each stroke's width from Start at its beginning to End at its end. Squeeze pinches both ends: `(4u(1 − u))^(squeeze / 100)`. The squeeze shape is a guess from the name and its 0..100 range.

## Move Along Path and Parenting Helper

`com.alightcreative.effect.movealongpath`, `movealongpath2`, `movealongpath3` (external scripts `com.alightcreative.script.movealongpath*`), `com.alightcreative.effects.parenthelper`.

- **Obs:** `VisualEffectParserKt.readEffect` maps an external script whose source is `com.alightcreative.script.movealongpath` to the scripted effect type (`EnumC0145AY.f734O`). The script bodies are built into the app and are not in the jadx output (no `growparts`, `shakeparts`, `morphpath` or `movealongpath2/3` strings outside `com/goldmotion/pnkj/R.java`). The XML marks the effect `auto-transform="true"`, and versions 1 and 2 are deprecated.
- **Inf:** Move Along Path sets the layer's position to the point at Progress along the outline of the layer immediately beneath (a shape layer). Inset/Outset moves it that many px towards the inside of the path (negative: outside), then Offset is added. Orientation adds to the rotation, and Tangent (Rotate Automatically) also turns the layer with the path. motionZ evaluates this with world transforms (`layout::resolve`, `native::placement::MoveAlong`), so other layers parented to it follow.
- **Obs:** the effect's tip string: "Parent this layer to another using Layer Parenting (this effect should be applied to a child layer)". **Inf** (no code found for `scaleMode`, `rotateMode`, `autoRotate`, `radiusAdjust`):
  - Scale and Rotation set how much of the parent's scale and turn reach the child. Normal takes all of it, Locked none, and Weighted takes the parent's value scaled by Scale Weight or Rotation Weight. The child's position always follows the parent fully.
  - Auto Rotate points the child's X or Y axis along the line from the parent's anchor to the child. Radius Adjust then moves the child that many px along that line.

## Grow Parts, Shake Parts and Morph Path

`com.alightcreative.effect.growparts`, `.shakeparts`, `.morphpath` (experimental, external scripts `com.alightcreative.script.growparts`, `shakeparts`, `morphpath`; the thumbnails are under `thumb/SKEXNXX/`, so these come from a mod).

- **Obs:** only their name strings exist (`effect_growparts_name`, `effect_shakeparts_name`, `effect_morphpath_name` in `com/goldmotion/pnkj/R.java`). The scripts are not in the jadx output.
- **Inf:** a part is a text layer's drawn letter, a freehand drawing's stroke, or the whole layer for anything else.
  - **Grow Parts:** parts scale up from nothing around their own centres, one after another as Progress goes 0 → 1, with Depth of them growing at once (cubic ease-out). At the default Progress 0 the layer is hidden.
  - **Shake Parts:** each part is offset by up to Magnitude px by smooth noise. Evolution moves it. motionZ does not add time to it, so it holds still unless Evolution is animated.
  - **Morph Path:** a shape layer's outline turns into the outline of the shape layer beneath it as Progress goes 0 → 1, in place. motionZ uses its shape morph for this (`Geometry::Morph`).

## Free Palette Color and About Us

`com.alightcreative.effects.freepalette` lists 54 colour swatches under section headings ("Choose The Color And Click +"). It renders nothing: it is a palette for copying colours, so it stays a no-op and in `known-issues.txt`. `com.alightcreative.effect.skexnxx` ("About Us") is the same kind of entry with nothing to render.
