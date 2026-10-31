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
