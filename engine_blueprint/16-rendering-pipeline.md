# 16. Rendering pipeline (GPU scene renderer)

## Scope & sources

This document specifies how a `Scene` becomes pixels: GL context and surface setup for preview, export and thumbnails; the per-frame algorithm in `SceneRenderingKt.renderWithGpu`; the per-element path in `SceneElementRenderingKt`; the layer compositor `WzY/C3473P` (offscreen layers, effect chains, blend modes, clipping, backing store); the texture pools and memory budgets in `p087IB`; the video frame cache; editor overlays; and error handling.

It links to, and does not repeat:

* [05-scene-model.md](05-scene-model.md): `Scene`, `SceneElement`, `BlendingMode` table (§6.3), camera and edge-decoration model.
* [09-effects-xml-format.md](09-effects-xml-format.md): effect XML, the shader preamble and all `ac*` uniforms (§5.3), pass/buffer/iteration semantics (§6), executed by `C3473P.m12820FX`.
* [10-other-assets.md](10-other-assets.md) §1: core shader files, `ShaderProgram` classes, EGL config list, `AssetShaderSourceLoader`.
* [17-native-nanovg.md](17-native-nanovg.md): the vector rasterizer used for every path fill and stroke.

Sources (paths relative to `analysis/ultra-motion-6.6.6/jadx/sources/`):

| Area | Files |
|---|---|
| Frame driver | `com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.java` (1217 lines), `SceneElementRenderingKt.java` (1176) |
| Render environment | `rendering/RenderEnvironment.java`, `RenderEnvironmentImpl.java`, `RenderEnvironment{Adj,AltMode,ForElement,TimeOffset,TimeQuant}.java`, `RenderEnvironmentKt.java` |
| Enums and lock | `rendering/RenderMode.java`, `TextureCropMode.java`, `TextureCropModeKt.java`, `GlobalSceneRenderLock.java` |
| Compositor and paths | `WzY/C3473P.java` (1854), `WzY/InterfaceC3496s4.java`, `WzY/C3501z.java`, `WzY/C3500yg.java`, `WzY/AbstractC3472OU.java`, `WzY/SPz.java`, `WzY/C3476QJ.java`, `WzY/EnumC3482c.java` |
| GL resources | `p087IB/C1390z.java`, `C1377Ml.java`, `C1388s4.java`, `C1384j.java`, `C1385n.java`, `AbstractC1389w6.java` |
| GL primitives | `p484z/*` (68 files): `InterfaceC18049KH`, `C18072Y5`, `kO4`, `C18057N`, `UGc`, `Pmq`, `EnumC18044DC`, `C18102tI`, `Ogx`, `psW`, `rv6`, `AbstractC18092o`, `AbstractC18071Xo`, `AbstractC18045Ew`, `Dsr` |
| GL errors | `com/alightcreative/p285gl/{GLPBufferContext, ShaderSourceLoader, ShaderCompileError, OpenGLException, OpenGLOutOfMemoryException, GLContext$EGLException}.java` |
| Callers | `p177Si/fuX.java` (editor ScenePlayer), `p119Lv/AbstractC2089n.java` and `p119Lv/Wre.java` (export), `com/alightcreative/app/motion/scene/SceneThumbnailMaker.java`, `NestedSceneElementTypeImpl.java` |

Many GL enum values in these classes are XOR-hidden by the mod (`C18714.f114256 ^ 3930` and similar; keys in `p438s/C18709..C18715`), and log strings are XOR-encrypted short arrays (`chars[i] = arr[off+i] ^ key`). Both were decoded with a read-only script for this audit; decoded values are given in the text. **Confirmed** (the key fields are plain static ints, e.g. `p438s/C18714.java:8` = 843).

---

## 1. Architecture overview

```mermaid
flowchart TB
  subgraph Callers
    P[ScenePlayer p177Si/fuX<br/>RenderThread editor]
    E[Export p119Lv<br/>felliniExport, recordable EGL]
    T[SceneThumbnailMaker<br/>pbuffer, glReadPixels]
    N[NestedSceneElementTypeImpl<br/>recursive call]
  end
  P & E & T & N --> R[SceneRenderingKt.renderWithGpu]
  R -->|per element| SE[SceneElementRenderingKt.renderWithEffects]
  SE -->|type.render| ET[Element types<br/>Shape, Text, Media, Drawing, Nested]
  SE -->|beginLayer / endLayer| C[C3473P layer compositor<br/>implements InterfaceC3496s4]
  ET --> C
  C -->|path fill/stroke| VG[C3476QJ NanoVG facade<br/>libalight-nanovg]
  C -->|textured quads, effects| GL[C1390z GLResources<br/>InterfaceC18049KH]
  GL --> POOL[C1377Ml texture pool<br/>RAM-scaled budget]
  GL --> PROG[ShaderProgram cache<br/>20 core + effect programs]
  GL --> FBO[FBO stack<br/>render-to-texture]
```

Key types:

| Role | Class | Notes | Conf. |
|---|---|---|---|
| GLContext (EGL wrapper) | `p087IB/C1385n` implements `p484z/InterfaceC18090mz` | Owns EGL display/context/surface; current-thread checks; `ViF(target)` switches surface; `qie()` swap; `mo4882E2(ns)` presentation time | C |
| RenderTarget kinds | `p484z/AbstractC18081fg`: `l4Z` (1x1 dummy pbuffer), `C18059OU(w,h)` (pbuffer), `xZD(surface)` (window surface) | `C1385n.java:79-120` | C |
| GLResources / render context | `p087IB/C1390z` implements `p484z/InterfaceC18049KH` | FBO stack, texture pool, program cache, viewport, projection matrix, render-cache state, time state | C |
| Layer canvas / compositor | `WzY/C3473P` implements `WzY/InterfaceC3496s4` | Created per `renderWithGpu` call; layer stack, clip, backing store, effect execution | C |
| NanoVG facade | `WzY/C3476QJ` | One per GL context (`AbstractC1389w6.java:105`) | C |
| Texture | `p484z/g9s` (render texture, has FBO attachments), `p484z/InterfaceC18073Z` (any sampled texture), `p484z/Dsr` (bitmap texture), `p484z/afx`/`C18078ci` (SurfaceTexture/OES) | | C |
| Texture spec | `p484z/Pmq(width, height, format, magFilter=GL_LINEAR, minFilter=GL_LINEAR)` | Key for pooling (`Pmq.java:24-34`) | C |
| Quad geometry | `p484z/C18057N` (vertices + texcoords), CPU-transformed by `p484z/UGc.m85609gh(quad, matrix)` | | C |
| Textured quad program | `TexProgram (p484z/kO4)`, accessor `AbstractC18055Mf.m85576t(gctx)` | `tex2d` shaders, output = sample × alpha | C |
| Effect program | `EffectShaderProgram (p484z/C18072Y5)`, cached per `effectId + "/" + group` (`C1390z.java:832-842`) | | C |

---

## 2. GL contexts and surfaces

All contexts are created by `OffscreenGLContextFactory.m4901n(context, tag, recordable, shadersPath)` (`p087IB/AbstractC1389w6.java:72-128`; EGL attribute lists in [10 §1.1](10-other-assets.md)). The factory:

1. Chooses the first matching EGL config (ES2, PBUFFER, RGBA8, depth 24 then 16, stencil 8, plus `EGL_RECORDABLE_ANDROID=1` if `recordable`). **Confirmed** (`:79-91`).
2. Creates an ES2 context and a 1x1 pbuffer, registers the context with the GL tracer `rv6.m85689S(tag, ctx)`, makes it current temporarily (`:92-103`).
3. Creates the **NanoVG instance** `new C3476QJ()` (compiles NanoVG's shader in this context), queries `GL_MAX_TEXTURE_SIZE` (min 1024) and `GL_EXTENSIONS` (`GL_OES_packed_depth_stencil`), builds `C1390z` (`:105-113`).
4. Restores the previously current EGL state (`:114-118`).

| Use | Tag | Thread | Surface | Recordable | Evidence |
|---|---|---|---|---|---|
| Editor preview | caller's `contextTag` | `HandlerThread "RenderThread[<tag>]"`, priority −8 | `xZD(previewSurface)` per frame; on `IllegalArgumentException` falls back to `l4Z` | no | `p177Si/fuX.java:1549`, `:1568-1580`; `o7R/C16137j.java:78-82` |
| Export | `"felliniExport"` (also `"sceneExporterVideo"` in the codec path) | `RenderThread[felliniExport]` | encoder input `Surface` (`xZD`) | **yes** | `p119Lv/Wre.java:116`; `p017C6/RzR.java:547` |
| Scene/element thumbnails | thumbnail maker tag | thumbnail worker thread | `C18059OU(w,h)` pbuffer, re-created when size changes | no | `SceneThumbnailMaker.java:286-328`, `:709-742` |
| Video thumbnails | `"videoThumbs"` | own | pbuffer | no | [10 §1.1](10-other-assets.md) |
| Legacy SurfaceTexture helper | `"stf"` via `GLPBufferContext` | `p484z/YzO` thread | 1x1 pbuffer | no | `p484z/YzO.java:22`; `GLPBufferContext.java:95-150` |

Surface switching (`C1385n.m4881Xw`, `:79-120`): destroys the old non-dummy surface, creates the new one, makes it current, reads its size (pbuffer from spec, window via `eglQuerySurface`), then `C1390z.m4928B(w,h)` sets the default framebuffer size, resets the viewport and the projection matrix. Switching to the dummy target also calls `C1390z.rV9()`, which releases every cached texture (render cache, OES textures, bitmap textures). **Confirmed.**

`swapBuffers` failures (`C1385n.qie`, `:181-200`) are recorded to Crashlytics with pending GL errors, and the context falls back to the dummy surface. **Confirmed.**

Thread confinement: every `C1385n` call checks it is on the thread that made it current; a second thread throws `"The OpenGL context is already current on another thread"` (`:122-150`). **Confirmed.**

`GLPBufferContext` (`com/alightcreative/p285gl/GLPBufferContext.java`) is an older standalone EGL helper (ES2 pbuffer, `EGLException` on failure, projection matrix `scale(2/w, −2/h)`, `translate(−1, 1)`); its only user is `p484z/YzO`. **Confirmed.**

---

## 3. Render entry points

### 3.1 `renderWithGpu` signature

`SceneRenderingKt.renderWithGpu(...)` (`SceneRenderingKt.java:205`); parameter names from the Kotlin metadata (`:113`).

| # | Name | Type | Meaning |
|---|---|---|---|
| 1 | `scene` | `Scene` | scene to draw |
| 2 | `contentResolver` | `HI0/C1272Q` | media access |
| 3 | `frame` | int | frame number in `scene` fps |
| 4,5 | `viewWidth`, `viewHeight` | int | render size in pixels (may be downscaled) |
| 6,7 | `fullViewWidth`, `fullViewHeight` | int | undownscaled view size (stroke/UI scale) |
| 8 | `gctx` | `p484z/InterfaceC18049KH` | GL resources |
| 9 | `videoTextureCache` | `p484z/InterfaceC18077cA` | decoded video frames |
| 10 | `overrideVideoTextures` | `Map<Long, InterfaceC18073Z>` | per-track overrides (default empty) |
| 11 | `renderMode` | `RenderMode` | default `PAUSE` |
| 12 | `selection` | `SceneSelection` | default empty |
| 13 | `editingSerail` | int | edit serial (render-cache key) |
| 14 | `editMode` | `@IdRes int` | editor mode (`R.id.editmode_*`) |
| 15 | `spoidEnv` | `SpoidEnv` | eyedropper state |
| 16 | `opaque` | bool | target has no alpha (`targetHasAlpha = !opaque`) |
| 17 | `elementId` | `Long?` | render only this element (thumbnails) |
| 18 | `testBg` | bool | debug: clear to (0.25,0,0,0.25) |
| 19 | `topLevel` | bool | draw scene overlay (watermark) |
| 20 | `cropRect` | `Rectangle?` | viewport crop passed to `gctx.mo4947t` |
| 21 | `rootFPHS` | `Integer?` | root fps×100 (nested scenes) |
| 22 | `viewportIn` | `Rectangle` | scene-space rectangle mapped to the view |
| 23 | `optiRate` | int | preview downscale divisor |
| 24 | `userElementParamValues` | `Map<String, UserParameterValue>` | template parameter values |
| 25 | `exportParams` | `ExportParams?` | watermark-free period etc. |
| 26 | `watermarkOptions` | `cBL/C7276j` | overlay options |
| 27 | `drawSelection` | bool | **overlay-only pass** (no content) |
| 28 | `userPreviewMode` | `p482yc/nKE` | camera preview, solo/reduced opacity, zoom |

### 3.2 Callers

| Caller | Mode | Size | Notable args | Evidence |
|---|---|---|---|---|
| Preview content pass | `PLAY` if playing else `PAUSE` | view / `optiRate`, capped in user-zoom mode | `opaque=true`, `drawSelection=false`, `optiRate=i5`, `viewportIn` = letterboxed scene rect | `p177Si/fuX.java:1689`, `:1747-1756` |
| Preview overlay pass | same | full view | `drawSelection=true`, run only if selection or hint present and not `editmode_hidden_selection` | `fuX.java:1683`, `:1775-1782` |
| Export | `EXPORT` | encoder size | `opaque` from export params, `topLevel=true` (watermark), `viewportIn` = full scene | `p119Lv/AbstractC2089n.java:635` |
| Thumbnail | `SCENE_THUMB`, or `THUMB` when `elementId != null` | pbuffer | `watermarkOptions = C7276j(true,false)` | `SceneThumbnailMaker.java:395` |
| Nested scene | parent's mode | layer size | `rootFPHS`, viewport offset, merged user params | `NestedSceneElementTypeImpl.java:182` |

### 3.3 `RenderMode`

`PLAY, PAUSE, EXPORT, THUMB, SCENE_THUMB` (`rendering/RenderMode.java:9-14`). Effects of the mode:

| Mode | Video frame lookup (`RenderEnvironmentImpl.textureForVideoTrack`, `:360-456`) | Other effects |
|---|---|---|
| `PAUSE`, `THUMB`, `SCENE_THUMB` | exact frame only | THUMB/SCENE_THUMB: no matte outside frame (§4.9); always clear to scene background; text/shape use thumb-specific paths (`TextElementTypeImpl`, `ShapeElementTypeImpl`, `StrokeKt`) |
| `PLAY` | frame, else frame−1 | — |
| `EXPORT` | frame, then frame−1 … frame−5 | clear to background (not matte); watermark flag; scripts see `EXPORT` (`ScriptExecutorKt`) |

**Confirmed.**

### 3.4 `GlobalSceneRenderLock` and re-entrancy

`GlobalSceneRenderLock` is an empty singleton object (`GlobalSceneRenderLock.java:7-10`). The whole body of `renderWithGpu` runs in `synchronized (GlobalSceneRenderLock.INSTANCE)` (`SceneRenderingKt.java:239`), so frames from different GL threads (preview, export, thumbnails) never render concurrently. The lock is re-entrant (Java monitor), which allows nested scenes to call `renderWithGpu` recursively. A static `renderDepth` counter is incremented on entry and decremented on exit (`:240`, `:974`). **Confirmed.**

`RenderEnvironmentImpl` instances are pooled in `renderEnvCacheInternal` (`:188-195`, `:1209-1216`) and `reset()` after use (`RenderEnvironmentImpl.java:243-258`).

### 3.5 `RenderEnvironment`

`RenderEnvironment` extends `AnimatorEnvironment` (time inputs for keyframes, [06](06-keyframes-easing-animators.md)) and adds the members below (`rendering/RenderEnvironment.java:22-76`). `RenderEnvironmentImpl` is the mutable root implementation (getters, setters, `reset`, `textureForVideoTrack`; `RenderEnvironmentImpl.java:36-456`).

| Member | Type | Root value (`renderWithGpu`) |
|---|---|---|
| `time`, `previousFrameTime` | float | element fractional time now and one root frame earlier |
| `durationInSeconds` | double | element duration |
| `currentFrame` / `overrideFrame` | int | frame being rendered |
| `framesPerHundredSeconds`, `rootFPHS` | int | scene fps×100; root fps×100 (default 3000) |
| `scene` | `Scene` | scene being rendered |
| `renderMode` | `RenderMode` | §3.3 |
| `editMode` | int | `R.id.editmode_*` |
| `targetHasAlpha` | bool | `!opaque` |
| `activeCamera` | `SceneElement` | §4.2 step 3 |
| `userPreviewMode` | `p482yc/nKE` | camera preview, solo, zoom |
| `optiRate` | int | preview downscale divisor |
| `spoidEnv`, `uiColors`, `colorFromAttr(attr, default)` | — | editor UI support |
| `contentResolver`, `videoThumbnails`, `videoTextureCache`, `overrideVideoTextures`, `textureForVideoTrack(trackId)` | — | media access (§8.4) |
| `userElementParamValues`, `exportParams` | — | template params; watermark period |

Decorators (all forward everything else to the wrapped `env`):

| Class | Overrides | Created by |
|---|---|---|
| `RenderEnvironmentAltMode(env, editMode)` | `editMode` | `RenderEnvironmentKt.withMode` (only if different) |
| `RenderEnvironmentForElement(env, el)` | time and duration relative to `el` | `RenderEnvironmentKt.withTimingForElement` |
| `RenderEnvironmentAdj(env, time, prevTime, duration, frame)` | time, previous time, duration, `overrideFrame` | repeat effect copies (`SceneElementRenderingKt.java:970`) |
| `RenderEnvironmentTimeOffset(env, frameOffset)` | `overrideFrame + offset` | repeat/time-offset copies (`:1033`) |
| `RenderEnvironmentTimeQuant(env, stepsPerSecond)` | `overrideFrame` snapped to a step grid derived from `stepsPerSecond` (`RenderEnvironmentTimeQuant.java:55-60`) | `timequant` effect (`:296`) |

**Confirmed.**

---

## 4. Per-frame algorithm (`renderWithGpu`)

### 4.1 Sequence

```mermaid
sequenceDiagram
  autonumber
  participant Caller as Player / Export / Thumb
  participant RW as renderWithGpu
  participant GL as C1390z (gctx)
  participant VG as NanoVG (C3476QJ)
  participant CV as C3473P canvas
  participant EL as renderWithEffects
  Caller->>GL: bind target (surface or "mainScene" texture)
  Caller->>RW: renderWithGpu(scene, frame, ...)
  RW->>RW: lock GlobalSceneRenderLock, renderDepth++
  RW->>GL: setCropRect; disable SCISSOR, STENCIL, BLEND; set viewport
  RW->>VG: beginFrame(targetW, targetH, 1.0)
  RW->>RW: build RenderEnvironment (time, fps, mode, camera, video cache)
  RW->>RW: overdraw margin from effects with maxOverdraw
  RW->>CV: new C3473P(view, full view, logical, scene sizes, margin)
  RW->>GL: clearBackground (matte / bg / checker / transparent)
  opt margin or backing-store blend or composition texture
    RW->>CV: useBackingStore (alloc expanded RGBA+stencil FBO)
  end
  RW->>CV: adjustMatrix(viewport → target), clearBackgroundInTheBacking
  RW->>RW: filter clipping-mask children, sort by Z (stable)
  alt single selection at depth 1 (editor render cache)
    RW->>GL: validate/rebuild backCache and frontCache
    RW->>GL: blit backCache
  end
  loop each visible element in range
    RW->>EL: renderWithEffects(element, canvas, env, selection, viewport)
    EL->>CV: beginLayer(bounds, tf, prevTf, effects, blend, opacity)
    EL->>CV: type.render → fills, strokes, textures (NanoVG / quads)
    EL->>CV: endLayer → effect chain → composite with blend mode
  end
  opt render cache
    RW->>GL: blit frontCache (blend on)
  end
  RW->>CV: overlay (watermark), selection, snap guides, lasso, matte
  RW->>CV: releaseBackingStore → blit expanded store to target
  RW->>VG: endFrame (flush)
  RW->>RW: return env to pool, renderDepth--, unlock
```

### 4.2 Step by step

Line numbers are in `SceneRenderingKt.java`.

1. **Lock and log** (`:239-247`): enter the monitor, `renderDepth++`, debug log `"[renderWithGpu] Start frame …"`.
2. **GL reset** (`:248-256`): `gctx.mo4947t(cropRect)` (stores the crop rect and recomputes the viewport, `C1390z.java:819-822`, `:539-549`); `glDisable(GL_SCISSOR_TEST)`, `glDisable(GL_STENCIL_TEST)`, `glDisable(GL_BLEND)`; `gctx.mo4932J2()` (viewport); `NanoVG.beginFrame(targetW, targetH, 1.0)`; `glStencilMask(0xFF)`; `glClearStencil(0)`. **Confirmed.**
3. **Environment** (`:257-292`): take or create a `RenderEnvironmentImpl`; `rootFPHS = rootFPHS ?: scene.fphs`; time in ms `t = frame·100000/scene.fphs`; previous-frame time `tPrev = t − 100000/rootFPHS` (one root frame earlier); set content resolver, context, `targetHasAlpha = !opaque`, edit mode, eyedropper, frame, fps, video cache and overrides, render mode, scene, UI colors, user params, a per-content-resolver video thumbnail maker (`WeakHashMap`, `:278-288`), export params, `optiRate`, and the **active camera**: `getActiveCameraAtTime(scene, t)` when the user camera preview is on (`nKE.m85415nr()`), else `makeDefaultCamera(scene)` (`:291`).
4. **Background colour** (`:310-312`): if camera preview is on and the camera has fog, `bg = fogColor(t) atop scene.background`, else `scene.background`.
5. **Overdraw margin** (`:313-363`): collect elements alive at `t` with an effect whose `hasOverdaw` flag is set. Unless `drawSelection`, union their `boundsAtTime` expanded by 2 px, and track the maximum `maxOverdraw` of their effects. Margin `m = clamp(max over-extension of that union beyond viewportIn, relative to its width/height, 0, maxOverdraw)`. If `m > 1e-6`, the effective viewport `rectangle3` is `viewportIn` grown by `m` on every side; otherwise `m = 0`. **Confirmed.** Purpose: effects near the frame edge can sample content outside the visible frame.
6. **Canvas** (`:356-365`): `logicalW/H = renderDepth > 1 ? view size : scene size`; `new C3473P(gctx, cr, viewW, viewH, fullViewW, fullViewH, logicalW, logicalH, sceneW, sceneH, env, renderDepth, m)`; `xMQ(drawSelection)` stores the overlay flag in the root layer state.
7. **Out-of-frame display mode** `iwV` (`:374`): `REDUCED_OPACITY` if the scene has a visible camera and camera preview is on; `HIDE` if no camera (or no preview without camera); `SHOW` if there is a camera but preview is off.
8. **Clear** `clearBackground` (`:1003-1043`), skipped in the overlay pass:

   | Condition | Action |
   |---|---|
   | `testBg` | clear (0.25,0,0,0.25) |
   | `elementId != null` (element thumbnail) | clear transparent |
   | `topLevel && bg.a < 1` | clear opaque black, then draw a 25-px checkerboard (`CheckerProgram`, colours 0.8/0.9 grey) aligned to the scene |
   | `renderDepth > 1`, `iwV == SHOW`, `THUMB`, `SCENE_THUMB` | clear to `bg` |
   | `EXPORT` | clear to `bg`, then fill scene rect with `bg` |
   | otherwise (preview) | clear to the matte colour `PREVIEW_BACKGROUND_MATTE_COLOR` = `#FF101013` (XOR-decoded, `:174`), then fill the scene rect with `bg` |

   All clears use `GL_COLOR_BUFFER_BIT | GL_STENCIL_BUFFER_BIT` (17408). **Confirmed.**
9. **Backing store decision** (`:376-422`), **Confirmed (smali)**, `apktool/smali_classes5/com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.smali:2783-3090`. Right after `clearBackground`:

   ```
   needStore = hasMargin                                  # v75 = (m > 1e-6 && overdraw set non-empty), :2582-2596
            || scene.elements.any { el ->                 # ALL top-level elements, not only those alive at t
                   el.blendingMode.usesBackingStore
                || el.visualEffects.values.any { ref ->
                       (getEffect(ref)?.parameters ?: emptyList())
                           .any { (it as? UserParameter.Texture)?.srcType == COMPOSITION } } }
   if needStore && !drawSelection:                        # p26; the overlay pass never takes a store
       canvas.useBackingStore()                           # WzY/P.i(), :3086
       gctx.J2()                                          # z/KH.J2(): re-apply the viewport for the new FBO, :3088
   ```

   It is a plain Kotlin `any { }` short-circuit: the first matching element triggers the store, and the scan does not depend on element order, timing, visibility or hidden effects (the `KeyableVisualEffectRef.hidden` flag is not checked). The garbled JADX loop (`SceneRenderingKt.java:376-418`, empty `if` body and `continue`s) is a decompiler artefact. Both paths then continue at `adjustMatrix` / `clearBackgroundInTheBacking` (`:2797-2829`).
10. **View matrix** `adjustMatrix` (`:985-1001`): reset canvas matrix; at depth 1 use a uniform scale `s = (targetAspect > sceneAspect) ? targetH/vp.h : targetW/vp.w`; nested depths scale non-uniformly `(targetW/vp.w, targetH/vp.h)`; then translate by `−vp.left/vp.w·targetW`, `−vp.top/vp.h·targetH`. Then `clearBackgroundInTheBacking` repeats the clear inside the backing store (`:1045-1075`).
11. **Element list** (`:425-442`):
    * Drop elements with `clippingMask = true` from the top-level list (they are drawn inside their base layer, §5.4), unless rendering a single `elementId`.
    * **Z sort** `sortByZ` (`:1187-1207`): for each element evaluate `applyLayerParenting` + `runScripts`, take `location.z` at the element's fractional time, and stable-sort by `−z` (descending z). Elements with equal z keep document order (index 0 = bottom). **Confirmed.**
    * If the **topmost** element's blend mode is `MASK` or `EXCLUDE`, it is excluded from sorting and kept last (`:433`, `:442`).
12. **Element loop** (`:597-795`): for each element in range:
    * `SOLO` user-preview mode skips unselected elements when a selection exists.
    * **Time culling**: render only if `startTime ≤ t < endTime` (`:604`, `:671`, `:749`); otherwise just log.
    * Skip non-renderable types (`type.isRenderable()`).
    * Set `env.time = (t − start)/(end − start)` (fractional time), `env.previousFrameTime` from `tPrev`, `durationInSeconds`, and `gctx.mo4942n(TimeState(t/1000, fractional, start/1000, end/1000))` (feeds `acTime`, `acStartTime`, `acEndTime`).
    * `REDUCED_OPACITY` preview mode draws a selected element with opacity keyed to 0.5.
    * Call `SceneElementRenderingKt.renderWithEffects(el, canvas, env, selection, viewport3)`.
    * Hidden elements are still visited; `renderWithEffectsInternal` returns early for `hidden` (`SceneElementRenderingKt.java:275-276`).
13. **Watermark overlay** (`:820-837`): only when `topLevel` and not the overlay pass. Uses `SceneOverlayKt.getCurrentSceneOverlay(options)`; during export, frames inside `[startOfNoWatermarkPeriod, +duration)` use `SceneOverlay_None`. `renderOverlay(logicalW, logicalH, isExport, canvas, context, …)`. Watermark details: [20-export-pipeline.md](20-export-pipeline.md).
14. **Selection pass** (`:838-861`): only when `drawSelection`; not in `editmode_adjust_effectparam`. For every element alive at `t` (all, not only selected), call `type.renderSelection(...)`. Overlay-selectable hint draws the overlay bounds with style `SINGLE` (`WzY/SPz.m12924az`).
15. **Release backing store** `m12851HV` (`C3473P.java:1156-1173`): pop the store FBO, draw it into the real target with the expanded quad `f16897X` (which maps the margin-extended store so that only the original viewport is visible). Then `adjustMatrix` again with the unexpanded viewport if a margin was used (`:863-865`).
16. **Eyedropper** (`:866-926`): in `editmode_spoid`/`editmode_spoid_drag` content passes, flush NanoVG, `glReadPixels` one RGBA pixel at the touch point (Y flipped), convert to colour, invoke `SpoidEnv.callback`, and draw the loupe drawable as a bitmap quad.
17. **Overlay-pass extras** (`:927-935`): snap guides (`b1P/I28.m48762O`, red 2-px stroke `snapPaint`), lasso fill (`#00FFA8` at 50% alpha) and edge (2 px).
18. **Matte** (content pass, depth 1, no `elementId`, not thumbnails, `:936-963`): `HIDE` → opaque matte (alpha 1.0) over the four regions outside the scene rect; `REDUCED_OPACITY` → matte at 0.75; `SHOW` → draw a 50% frame outline stroke instead.
19. **Finish** (`:964-974`): `NanoVG.endFrame()` (flush), clear the crop rect, reset and pool the environment, log elapsed time, `renderDepth--`.

### 4.3 Editor render cache (single selection)

When the selection is a single element and `renderDepth == 1` (`:448-819`), the renderer caches layers that do not change while the user edits one layer:

* Scan bottom to top. `intRef` = index of the last element that can go into the **back cache**: everything below the first element that is selected, is a child of the direct selection (`LayerParentingKt.checkParent`), uses a backing-store blend mode, or has a COMPOSITION texture. A visible `com.alightcreative.effects.repeat.path` effect above the selection sets a minimum back start (`intRef3`, `:467`).
* Scan top to bottom. `intRef2` = first index of the **front cache**: stops at the selected element, its children, backing-store blends, or COMPOSITION textures (`:536-564`).
* Cache state `InterfaceC18049KH.n` = `RenderCacheState(backCache, frontCache, cacheSelectedItem, cacheTime, cacheEditSerial, cacheViewport, camera, index)` (`p484z/InterfaceC18049KH.java:61-165`).
* The cache is valid only if both textures exist, `editSerial` and `frame` match, the cached item is still selected, viewport and active camera are equal, the camera is not a descendant of the selection, and the element at the cached index has the cached id (`:573`). Otherwise it is rebuilt: release old textures, allocate `"backCache"` and `"frontCache"` from the pool at backing-store size, render `[0..intRef]` into back (with full background clear) and `[intRef2..n)` into front (cleared to transparent) (`:574-723`).
* Per frame: blit back cache (`kO4`, no blend state change), render `(intRef, intRef2)` live, enable `GL_BLEND` and blit the front cache (`:735-810`).

**Confirmed** (structure); the exact boundary rules come from garbled loops, so edge cases are **Inferred**.

### 4.4 Parent transforms, camera and scripts

Per element (`SceneElementRenderingKt.java:541-600`, `:258-299`):

1. `renderWithEffects` first applies `reverseInterpolateFirstFrame(el, env.time − env.previousFrameTime)` to the transform (`:249-256`, `:1173-1175`; see [06](06-keyframes-easing-animators.md)).
2. Edit-mode short cuts: `editmode_no_effects` + direct selection → draw raw element without effects; `editmode_mixed` + direct selection → skip (`:544-550`).
3. If the element type has visual effects and either the active camera carries a visible `com.alightcreative.effects.motionblur4` (camera preview on) or the element has script effects: run scripts (`ScriptExecutorKt.runScripts`, groups `BeforeRepeat` …) both for the current time and for the previous frame, then `applyCameraAndParenting` for the previous-frame transform (`:578-591`). Otherwise the previous-frame transform is `valueAtTimeOneFrameEarlier` after `applyLayerParenting` (`:569-577`).
4. `renderWithEffectsInternal`:
   * A visible `com.alightcreative.effects.timequant` effect wraps the environment in `RenderEnvironmentTimeQuant(env, stepsPerSecond)` (`:279-296`) — time is quantised (native effect, see [09 §11](09-effects-xml-format.md)).
   * `applyCameraAndParenting(el, env, time)` composes the parent chain and the active camera into the transform (`:297`); the result's `Transform.valueAtTime(env)` is the layer transform (`:298`).
   * The canvas matrix used to restore state after a layer: `translate(vp.left/logicalW, (logicalH − vp.bottom)/logicalH)` then `scale(vp.w/logicalW, vp.h/logicalH)` (`:300-306`).

Parenting, camera maths and scripts are specified in [05](05-scene-model.md), [06](06-keyframes-easing-animators.md) and [15](15-scripting-v8.md).

### 4.5 Layer decision (when an offscreen layer is used)

`renderWithEffectsInternal` (`SceneElementRenderingKt.java:319-503`):

```
nextIsClip   = next element in scene.elements has clippingMask
hasShaderFx  = type.hasVisualEffects && any non-hidden effect with an enabled shader group
            || has enabled edge decorations (border/shadow)
needsLayer   = (type.hasBlendingMode && blend != NORMAL) || nextIsClip || (hasShaderFx && opacity < 1)
```

| Case | Layers pushed | Evidence |
|---|---|---|
| `needsLayer`, blend has a `blendEffect`, opacity < 1 | outer layer (NORMAL, opacity) + inner layer with the blend effect as its effect list | `:323-336` |
| `needsLayer`, otherwise | one layer: effects = blend effect if any, blend = element blend (or NORMAL if a blend effect is used), opacity | `:337-344` |
| + `hasShaderFx` | an extra inner layer with the effect chain and edge decorations; content drawn with opacity forced to 1; then `renderOutline` | `:345-392` |
| + `nextIsClip` | after the content, each following `clippingMask` element is rendered inside a `CLIPPING_MASK` layer | `:404-441` |
| only `hasShaderFx` (opacity 1, NORMAL) | one effect layer with `opacity` | `:446-492` |
| none | draw directly into the current target (`renderWithRepeat`) | `:493-501` |

Effect values are evaluated at the element time (`VisualEffectKt.valueAtTime(ref, time, durationSec)`). Edge decorations are skipped for `Shape` + `BORDER` + `CENTERED` (shapes draw centred borders as strokes). `canvas.qie(selected && editmode_adjust_effectparam)` sets the `acShowGuides` flag for the duration (`:278`, `:502`). **Confirmed.**

`renderWithRepeat` (`:626-1170`) handles `com.alightcreative.effects.repeat*` effects by drawing the element several times with per-copy transforms and colours (see [14](14-element-types-deep-dive.md)). Element-type drawing (`type.render`) is documented in [14](14-element-types-deep-dive.md).

---

## 5. The layer compositor `C3473P`

### 5.1 State

| Field | Meaning | Source |
|---|---|---|
| `f16903fD : Pmq` | view-size spec, `RGBA_8888_STENCIL` | `C3473P.java:545-548` |
| `f16887E2 : Pmq` | expanded spec `(viewW + 2·round(viewW·m), viewH + 2·round(viewH·m))`, capped at `GL_MAX_TEXTURE_SIZE` | `:517-524`, `:549` |
| `eWT()` | spec used for layers: expanded if a backing store exists, else view size | `:920-922` |
| `f16902e` | fullscreen quad (−1..1) | `:551` |
| `f16897X` | quad that maps the expanded store back onto the view | `:552` |
| `f16904g : j` | current layer state: `isRoot`, `isLayer`, pending effects, blend, layer texture, bounds, transform, prev transform, alpha, overdraw scale, edge decorations, matrix | `:222-402` |
| `f16908nY` | stack of saved layer states (`C18205j`) | `:530-540` |
| `f16895T : g9s?` | backing store texture | `:1459-1489` |
| `f16892N` | "NanoVG frame suspended" flag | `:1395-1401`, `:1757-1763` |
| `f16914te` | clip active | `:1236-1269` |
| `f16894S` | `min(viewW/logicalW, viewH/logicalH)` px per logical unit; `WPU = 1/S` | `:525-527` |
| `aYN` | `1/min(fullViewW/sceneW, fullViewH/sceneH)` (stroke scale for optimised previews) | `:528` |
| `wTp` | `LruCache<Pair, Bitmap>` sized 16 MiB by `getAllocationByteCount` | `:204-218` |

### 5.2 NanoVG bracketing

NanoVG batches path draws until `endFrame`. The compositor interleaves raw GL draws with NanoVG, so it brackets every raw GL operation:

* `mo12872o()` (suspend): assert not already suspended, set flag, `NanoVG.endFrame()` (flush pending paths) (`:1757-1763`).
* `mo12862az()` (resume): clear flag, `NanoVG.beginFrame(currentTargetW, currentTargetH, 1.0)`, re-apply the canvas matrix with `resetTransform` + `transform(a,b,c,d,e,f)` from the Android `Matrix` values `(m[0], m[3], m[1], m[4], m[2], m[5])` (`:1395-1401`, `:891-896`).

Every quad draw (`fillWithBitmap`, `fillWithVideo`, gradient fill, cached draw), layer begin/end, clip and backing-store operation follows the pattern suspend → GL → resume. **Confirmed.**

### 5.3 Layer begin and end (offscreen buffers and blending)

`beginLayer` = `mo12871nY(bounds, tf, prevTf, effects, blend, alpha, edgeDecorations, overdrawScale)` (`:1711-1753`):

1. Mod hook `C16854.m81208(this, null, null, 0)` (resets `acUltra*` state; see [09 §5.3](09-effects-xml-format.md)).
2. Suspend NanoVG; push the current state; mark it a layer; store parameters.
3. Take a pooled texture `"layer…"` of spec `eWT()` (RGBA + stencil), push it as the render target, set the viewport, `glColorMask(1,1,1,1)`, disable blend and stencil, clear colour and stencil to 0, enable blend, resume NanoVG.

`endLayer` = `mo12868iF(matrix)` (`:1496-1616`):

1. Expand effects: each `VisualEffectRef` becomes `iterCount × enabledShaderGroups` refs with `acIter = 0..n−1` ([09 §6.3-6.4](09-effects-xml-format.md), `:1617-1676`). Edge decorations are appended as internal effects via `SPz.m12918HI` (§5.6).
2. Pop the layer state, pop the FBO (`gctx.mo4944o`), viewport, NanoVG `restore`, `glDisable(GL_STENCIL_TEST)`.
3. If there are **no effects**, composite the layer texture onto the parent target with a fullscreen quad:

   | Layer blend | GL blend (equation `GL_FUNC_ADD`) | Program | Notes |
   |---|---|---|---|
   | `SCREEN` | `ONE, ONE_MINUS_SRC_COLOR` | `kO4` with layer alpha | premultiplied screen |
   | `CLIPPING_MASK` | `DST_ALPHA, ONE_MINUS_SRC_ALPHA` | `kO4` alpha 1 | source-atop: child only where the base has alpha |
   | `MASK`, target has alpha | `ZERO, SRC_ALPHA` | `kO4` | destination-in |
   | `MASK`, opaque target | inherited `ONE, ONE_MINUS_SRC_ALPHA` (no blend call in this branch) | `CheckerOutProgram (C18065R6)`, `tex2d_checker_out.frag`, with scene background, checker colours 0.8/0.9, size 25 | `out = mix(D, B, (1 − m.a)·α)`: paints background `B` (background over checkerboard) where the mask is transparent. **Confirmed (smali + shader)**, math in [14 §10.2](14-element-types-deep-dive.md) |
   | `EXCLUDE`, target has alpha | `ZERO, ONE_MINUS_SRC_ALPHA` | `kO4` | destination-out |
   | `EXCLUDE`, opaque target | inherited `ONE, ONE_MINUS_SRC_ALPHA` | `CheckerInProgram (C18046Fl)`, `tex2d_checker_in.frag`, same inputs | `out = mix(D, B, m.a·α)`: paints background where the mask is opaque. **Confirmed** (`apktool/smali_classes2/WzY/P.smali:8967-9067, 9069-9181`) |
   | anything else (`NORMAL`, and blend modes realised by a blend effect) | current state `ONE, ONE_MINUS_SRC_ALPHA` | `kO4` with layer alpha | premultiplied source-over |

   Then restore `ONE, ONE_MINUS_SRC_ALPHA`. **Confirmed** (`:1553-1592`; GL constants decoded: 769, 770, 771, 772, 32774).
4. If there **are** effects: layer alpha must be 1 (`"Cannot combine UCanvas layer alpha with effect"`, `:1594-1596`). Apply each effect in order with `m12820FX(index, id, ref, input, bounds, tf, prevTf, count, matrix)`; each non-final effect returns a new texture that feeds the next (§5.5).
5. Release the last texture back to the pool; resume NanoVG.

Blend modes other than `SCREEN/MASK/CLIPPING_MASK/EXCLUDE/NORMAL` (multiply, overlay, …) are realised by their `blendEffect` shader ([05 §6.3](05-scene-model.md)), which reads the backdrop through a `COMPOSITION` texture (the backing store). **Confirmed** (blend effect wiring, `SceneElementRenderingKt.java:323`; COMPOSITION copy, `C3473P.java:672-682`).

`save()` / `restore()` (`mo12857O`, `mo12869n`, `:1289-1297`, `:1690-1700`) push and pop the layer state and NanoVG state without a texture; mixing them with `beginLayer/endLayer` throws.

### 5.4 Clipping masks and path clips (stencil)

Two mechanisms:

1. **Clipping-mask layers** (`SceneElement.clippingMask`): the base element is drawn into a layer; each following clipping-mask element is drawn inside a nested `CLIPPING_MASK` layer that composites with `DST_ALPHA, ONE_MINUS_SRC_ALPHA` onto the base layer (§5.3). Clip children are removed from the top-level list (§4.2 step 11).
2. **Path clip** `clipPath(Sis path)` = `mo12853J2` (`:1236-1269`), used by text gradient fills, shape media fills and `MediaFillKt`:
   * Suspend NanoVG; disable scissor; `glStencilMask(0xF0)`; `glClearStencil(0)`; `glClear(GL_STENCIL_BUFFER_BIT)`; resume.
   * `glColorMask(0,0,0,0)`; draw the path through NanoVG with an invisible paint (`f16906iF`, alpha 0) — the **modified NanoVG fill writes the value 0x20 into the stencil buffer for every covered pixel** ([17 §5](17-native-nanovg.md)); `glColorMask(1,1,1,1)`; suspend (flush).
   * `glEnable(GL_STENCIL_TEST)`; `glStencilFunc(GL_EQUAL, 0x20, 0xF0)`; `glStencilOp(GL_KEEP, GL_REPLACE, GL_REPLACE)`; `glStencilMask(0)`. NanoVG stays suspended while the clip is active; the following quad draws (gradient, bitmap, video) pass only where the high stencil nibble is 2.
   * `releaseClip` = `mo12874r` (`:1780-1787`): disable stencil test, resume NanoVG.

   Nesting is forbidden: applying a clip while one is active, or beginning/ending a layer, throws `"Must release clip before …"`. **Confirmed.** Every layer texture has its own stencil attachment (`RGBA_8888_STENCIL`), so stencil state is per layer.

### 5.5 Effect chain execution and buffer ping-pong

`m12820FX` is documented in [09 §6.2](09-effects-xml-format.md). Rendering-relevant details (`C3473P.java:606-805`):

* Mod hook `C16854.m81209(this, index, input)` runs first.
* Unknown effect id → draw the input unchanged with `kO4` and log a warning.
* Buffers for `srcType="buffer"` textures come from the pool: `"layerEffectBuffer"`, spec `eWT()` downsampled by `downsample` (min 16 px per side, aspect kept, `p484z/AbstractC18045Ew.m85542t`), cleared transparent.
* `COMPOSITION` textures: copy the current backing store into `"conpBuf"` (fullscreen `kO4` draw) so the shader can read the backdrop.
* **Final effect** (`index ≥ count−1`): passes with target `-` render straight into the parent target with blending `ONE, ONE_MINUS_SRC_ALPHA`; buffer targets render with blending off. The input texture is not released here (the caller releases it).
* **Non-final effect**: allocate `"layerEffectTarget"` (spec `eWT()`), clear it, run all passes into it with blending **off**, release the input, return the target. So consecutive effects ping-pong between pool textures of the same spec, and the pool reuses freed textures immediately.
* Each pass binds its program (`gctx.xMQ(effect, renderGroup)`), uniforms per [09 §4.2, §5.3](09-effects-xml-format.md) and draws `f16902e` (fullscreen quad).

### 5.6 Edge decorations (borders and shadows)

`SPz.m12918HI(edgeDecorations)` (`WzY/SPz.java:153-249`) converts them into internal effects that run after the user effects:

| Decorations | Effect id | Parameters |
|---|---|---|
| one border, inside / outside / centred | `com.alightcreative.internal.border-inside` / `-outside` / `-center` | `b0size`, `b0color` |
| 2 borders | `com.alightcreative.internal.border-two` | `b{i}size`, `b{i}color`, `b{i}direction` (−1 inside, 1 outside, 0 centre), `maxsize` |
| 3 borders | `com.alightcreative.internal.border-three` | same |
| other counts | `com.alightcreative.internal.border` | same |
| shadow (direction OUTSIDE only) | `com.alightcreative.internal.shadow` | `sigma = size`, `alpha`, `color` (default black), `sdx`, `sdy` (offset) |

**Confirmed.** Order: border effect, then shadow.

### 5.7 Backing store

`useBackingStore` = `m12867i` (`:1459-1489`): if none exists, suspend NanoVG, take `"backingStore"` with the expanded spec, push it, clear colour and stencil, resume. All subsequent drawing goes into it; layers use the same expanded spec. Released at the end of the frame (§4.2 step 15). Must not be held while a clip is active. **Confirmed.**

### 5.8 Drawing primitives

| Canvas method | Name (from debug strings) | Implementation |
|---|---|---|
| `mo12876te(path, paint)` | draw path | NanoVG: `C3501z.mo12934rl` emits commands, `C3500yg.m12954J2` fills/strokes (§6) |
| `mo12866gh(l,t,r,b,paint)` | rect | NanoVG `rect` after mapping through the view matrix `mYa()` |
| `mo12861Z(x,y,r,paint)` | circle | NanoVG `circle`, radius × `f16894S` |
| `mo12864fD(x1,y1,x2,y2,paint)` | line | path moveTo/lineTo |
| `mo12850HI(bitmap, rect, matrix, alpha, paint?, gradient?, cropMode)` | fillWithBitmap | quad with `TextureCropMode` mapping; `kO4` (plain), `TexSolidProgram` (tint), or `Tex*Gradient` programs; mod hook `C16854.m81208` before plain draws (`:1109-1150`) |
| `WPU(texture, rect, matrix, alpha, cropMode)` | fillWithVideo | `kO4` for `g9s`, `ExternalTexProgram` for OES `afx` (`:1332-1367`) |
| `mo12877ty(gradient, rect, matrix, alpha)` | gradient fill | `C18106yg` linear / `LEl` radial / `QaP` sweep; colours premultiplied and × alpha in Java (`:1808-1840`) |
| `mo12852Ik(key, rect, matrix, alpha, Normal/Erase, provider)` | drawWithCache | texture from `gctx.mo4941gh(key, provider)` (rendered once into an exact-size RGBA+stencil texture with the canvas in "self-contained" mode `s7N`), drawn with `ONE, ONE_MINUS_SRC_ALPHA` (Normal) or `ZERO, ONE_MINUS_SRC_ALPHA` (Erase) (`:1181-1230`, `:1065-1076`). Used by drawing elements |
| `mo12847E2` / `ViF(points, matrix, paint)` | brush / pen stroke | stamps `PointsProgram` point sprites every `max(0.01, r·0.25)` along the polyline, radius interpolated from pressure (brush) or constant (pen) (`:930-1010`) |
| `mo12853J2` / `mo12874r` | clip / release clip | §5.4 |

Quad geometry is transformed on the CPU: `matrix × layerMatrix × viewMatrix mYa() × gctx projection` (`UGc.m85609gh`, e.g. `:1124`). The projection matrix maps target pixels to NDC: `scale(2/w, −2/h)`, `translate(−1, 1)` (`C1390z.java:438-443`).

`TextureCropMode` (`STRETCH, FIT, FILL`; cycle order FILL→FIT→STRETCH→FILL in `TextureCropModeKt.nextTextureCropMode`) selects `UGc.xMQ` (stretch), `UGc.m85606KN` (fit, letterbox) or `UGc.m85608Uo` (fill, crop) to build the quad from the rect and the texture aspect (`p484z/C18057N.java` companion `m85585nr`). **Confirmed** (mapping), **Inferred** (exact letterbox maths).

---

## 6. Vector paths (`WzY/C3501z`, `C3500yg`)

`C3501z` ("UPath" in logs) stores a command array and a float array. Command codes and float counts (`AbstractC3472OU.f16886rl`, `C3501z.java:848-1140`):

| Code | Command | Floats | NanoVG emission |
|---|---|---|---|
| 1 | moveTo | 2 | (auto winding for previous subpath) `moveTo` |
| 2 | lineTo | 2 | `lineTo` |
| 3 | cubicTo | 6 | `bezierTo` |
| 4 | quadTo | 4 | `quadTo` |
| 20 | circle (cx, cy, r) | 3 | 4 cubic arcs, κ = 0.55191505 |
| 21 | oval (l, t, r, b) | 4 | 4 cubic arcs |
| 22 | rect (l, t, r, b) | 4 | moveTo + 4 lineTo |
| 23 | round rect | 6 | **throws** `NotImplementedError("Round rectangle not implemented for NanoVG yet")` |
| 50 | close (auto winding) | 0 | `pathWinding` from signed area, `closePath` |
| 51 | close, force solid | 0 | `pathWinding(1)`, `closePath` |
| 52 | close, force hole | 0 | `pathWinding(2)`, `closePath` |

Points are mapped on the CPU through the path matrix and the draw matrix before being sent. With auto-winding enabled (`m13002M()`), the shoelace sum `Σ (x2−x1)(y2+y1)` per subpath selects `pathWinding(1)` (NVG_CCW / solid) for negative and `pathWinding(2)` (NVG_CW / hole) for positive area. **Confirmed.**

Paint `C3500yg` → NanoVG (`C3500yg.java:162-213`):

| Paint field | NanoVG call |
|---|---|
| blending `SCREEN` | `globalCompositeOperation(8)` (`NVG_LIGHTER`, additive), reset to 0 after |
| cap BUTT/ROUND/SQUARE | `lineCap(0/1/2)` |
| join BEVEL/ROUND/MITER | `lineJoin(3/1/4)` |
| style FILL / FILL_AND_STROKE | `fillColor(r,g,b,a)` (straight alpha), `fill()` |
| style STROKE / FILL_AND_STROKE | `strokeColor`, `strokeWidth(width × strokeScale)`, `stroke()` |

`strokeScale` is `1/aYN` when the root layer is in overlay mode, otherwise 1 (`C3473P.m12829Rl`, `:884-889`). NanoVG premultiplies colours internally, so NanoVG output is premultiplied like the rest of the pipeline.

Who uses NanoVG: shape fills/strokes and media-fill clips (`ShapeElementTypeImpl`, `MediaFillKt`), **text glyph outlines** (`TextElementKt.getTextPath` → `mo12876te`, `TextElementTypeImpl.java:589-1070`), strokes (`StrokeKt`), drawing-element outlines, every selection gizmo, snap guide, lasso and matte (§7), and path clips (§5.4). Bitmaps, video, gradients and effects never go through NanoVG. **Confirmed.**

---

## 7. Editor overlays (selection, gizmos)

* The editor runs a separate overlay pass (`drawSelection = true`) after the content pass, at full view resolution (§3.2), so gizmos stay sharp when the content is downscaled.
* `type.renderSelection(el, canvas, env, selection, viewport)` per element; the general implementation `renderGeneralElementSelectionAndEditMode` (`SceneElementRenderingKt.java:192-198`) failed to decompile (1340 instructions) but is recovered from smali. **Confirmed (smali)**, `apktool/smali_classes5/com/alightcreative/app/motion/scene/rendering/SceneElementRenderingKt.smali:506-1876`; full pseudocode in [14 §11](14-element-types-deep-dive.md). It runs only for the directly selected element and draws, in order:
  * `editmode_gradient_endpoints` (GRADIENT fill only): a line plus two grips between the gradient start and end (bounds-relative). Drawn as background line, background circles, foreground line, foreground circles, then start and end colour dots. Radii and widths come from `@dimen/gradientGrip{Bg,Fg,Color}Radius` and `@dimen/multiSelectionStroke{Bg,Fg}Width`; colours from `UIColors.singleSelection{Bg,Fg}`. Returns true.
  * `editmode_motion_path[_hidden_selection]` and `editmode_pivot[_hidden_selection]`: the location motion path in `MOTION_PATH` style with one `SelectionPoint` per location keyframe; the dot for the current frame is active (except in `editmode_pivot`). `editmode_pivot` adds a pivot handle at `location(t)+pivot(t)`. Returns true, so the type's own handles are skipped.
  * Any other mode: if the element has a parent, a `PARENT_CONNECTION` arrow from the element to the parent's `location+pivot` (barbs 20 view px at ±145°, coloured by the parent's tag colours mixed 50 %, else white), then the parent's selection recursively in `editmode_parent`/`editmode_parent_indirect`. Unless the mode is a parent mode, the motion path in `MOTION_PATH_HINT` style. Returns false, so the type's own outline follows.
  Each drawing group is bracketed by `canvas.save()`/`restore()` (except the gradient grips). The motion-path sampler bisects in time until the squared chord-midpoint error is ≤ 1.5 or the depth reaches 10; the MOTION_PATH variant always bisects at least once.
* Selection style `EnumC3482c`: `NONE, SINGLE, MULTI, SELECTABLE_HINT, PARENT_OUTLINE, PARENT_OUTLINE_INDIRECT, OUTLINE, DETAIL, MOTION_PATH, MOTION_PATH_HINT, EDIT_POINTS, EDIT_POINTS_UNSELECTED, PARENT_CONNECTION`; the style for an element is derived from edit mode (`editmode_parent[_indirect]`) and selection state (`WzY/EnumC3482c.java:45-63`). Drawn with `SPz.m12926gh(canvas, path, style, points, colour)` (`SPz.java:298-512`).
* Stroke widths of overlays are scaled by `mo12859Uo()` (1/px-per-unit) so they are constant in screen pixels, e.g. the frame outline `min(4/zoom × scale, 2)` (`SceneRenderingKt.java:958`).
* User preview grid: when `nKE.m85413ck()`, the player draws `GridProgram` over the frame with spacing interpolated from zoom (`p177Si/fuX.java:1763-1774`).

---

## 8. Textures, caches and memory budgets

### 8.1 Render-texture pool (`p087IB/C1377Ml`)

`gctx.qie(spec, tag)` returns a pooled render texture (`C1390z.java:766-773`):

* The pool keys free textures by `Pmq` (size, format, filters). A hit moves the texture to MRU and marks it VALID; a miss allocates a new texture with FBO attachments (`m4909M`).
* `release()` on a pooled texture marks it RECYCLED (reusable); it is only destroyed when the pool total exceeds the budget, oldest RECYCLED first (`C1377Ml.java:146-196`). Using a recycled texture throws `"The texture is not in a valid state"`.
* Budget by device RAM (`ActivityManager.MemoryInfo.totalMem`, `p485z8/Wre.java:49-53`; table at `C1390z.java:141-158`):

  | Total RAM > | Budget (bytes) | ≈ 1080p RGBA frames |
  |---|---|---|
  | 4 GiB | 186,624,000 | 22.5 |
  | 3 GiB | 165,888,000 | 20 |
  | 2 GiB | 124,416,000 | 15 |
  | 1.5 GiB | 103,680,000 | 12.5 |
  | 1 GiB | 82,944,000 | 10 |
  | 512 MiB | 62,208,000 | 7.5 |
  | otherwise | 51,840,000 | 6.25 |

* Texture size for accounting = `w × h × (hasAlpha ? 4 : 3)` (`C1384j.java:42`).
* Attachments (`C1390z.m4909M`, `:345-366`): colour texture (`glTexImage2D` with the format's GL format/type, CLAMP_TO_EDGE, mag/min from spec); if the format has stencil: with `GL_OES_packed_depth_stencil` one `DEPTH24_STENCIL8_OES` renderbuffer used for both; otherwise `STENCIL_INDEX8` + `DEPTH_COMPONENT16`. FBO completeness is checked on every bind and throws `OpenGLException("Framebuffer Incomplete: …")` (`:376-416`).
* A single FBO object (lazily generated) is reused; binding a texture as target re-attaches its texture and renderbuffers (`:386-392`). The target stack is a `LinkedList`; `mo4945r` pushes, `mo4944o` pops and rebinds the previous texture or framebuffer 0 (`:740-783`).

Texture formats `EnumC18044DC` (`p484z/EnumC18044DC.java:9-18`):

| Value | GL format / type | Bytes | Alpha | Stencil |
|---|---|---|---|---|
| `ALPHA_8` | ALPHA / UNSIGNED_BYTE | 1 | ✓ | – |
| `LUMINANCE_8` | LUMINANCE / UBYTE | 1 | – | – |
| `LUMINANCE_ALPHA_88` | LUMINANCE_ALPHA / UBYTE | 2 | ✓ | – |
| `RGB_888` | RGB / UBYTE | 3 | – | – |
| `RGB_565` | RGB / UNSIGNED_SHORT_5_6_5 | 2 | – | – |
| `RGBA_8888` | RGBA / UBYTE | 4 | ✓ | – |
| `RGBA_8888_STENCIL` | RGBA / UBYTE | 5 | ✓ | `STENCIL_INDEX8` |
| `RGBA_4444` | RGBA / 4_4_4_4 | 2 | ✓ | – |
| `RGBA_5551` | RGBA / 5_5_5_1 | 2 | ✓ | – |
| `RGBA_5551_STENCIL` | RGBA / 5_5_5_1 | 2 | ✓ | `STENCIL_INDEX8` |

All compositing textures are `RGBA_8888_STENCIL` (8-bit per channel). There are no float or sRGB formats.

### 8.2 Other GL caches in `C1390z`

| Cache | Key | Budget | Use | Evidence |
|---|---|---|---|---|
| `mUb` (keyed render cache) | any object (e.g. nested `Scene`, drawing key) | 256 MiB, only entries not in use (`bzg()==false`) are evicted | `mo4941gh(key, provider)` / `mo4938Z(tex)` (mark unused) | `:261-276`, `:606-646` |
| `f5634gh` | `SurfaceTexture` | unbounded (weak keys) | OES textures for video | `:277-282`, `:589-602` |
| `qie`, `f5632az`, `f5641ty` | `Bitmap` | unbounded (weak keys) | bitmap textures for clamp / repeat / mirrored repeat | `:283-300`, `:713-736` |
| program cache | `KClass` | — | 20 core programs ([10 §1.2](10-other-assets.md)) | `:649-702` |
| effect programs | `effectId/group` | — | `C18072Y5` | `:832-842` |

Bitmap textures (`p484z/Dsr`) are uploaded with `GLUtils.texImage2D` (Android bitmaps are premultiplied), linear filtering, wrap from `EnumC18101t` (`clamp`, `repeat`, `mirrorRepeat`) (`Dsr.java:50-60`).

### 8.3 Nested scene cache

`NestedSceneElementTypeImpl.render` (`:289-402`): if the nested scene lasts at least half a frame, compute the visible part (`intersect(viewport, sceneRect, reverseRotation)` unless `precompose == FIXED`), size it in pixels (capped by the nested scene size and `GL_MAX_TEXTURE_SIZE`), and render it with a **recursive** `renderWithGpu` into a pooled `"nestedSceneElement"` RGBA+stencil texture (`:156-186`). When the element has no user params and the nested scene is not time-dependent, the texture is kept in the keyed cache (key = the nested `Scene` object) and reused across frames (`:323`, `:338-354`). The result is drawn with `kO4` (fill type default), `TexSolidProgram` (solid colour fill) or `Tex*Grad*` programs (gradient fill), blending `ONE, ONE_MINUS_SRC_ALPHA` (`:361-393`). **Confirmed.**

### 8.4 Video frames: override textures and the (dead) legacy cache

* **Live path.** `RenderEnvironmentImpl.textureForVideoTrack(trackId)` first returns `overrideVideoTextures[trackId]` (`RenderEnvironmentImpl.java:364-367`). The editor and export pass a per-track map built from the Fellini player (`p108Kp.I28.xMQ(...)` in `p177Si/fuX.java:1650`; `map` argument in `p119Lv/AbstractC2089n.java:635`), so in practice decoded video frames arrive as ready textures for the current frame. **Confirmed** (call sites); the decoder side is in [19](19-media-decode-and-audio.md).
* **Legacy cache.** Interface `InterfaceC18077cA { g9s get(uri, trackId, frame); void clear(); }` (`p484z/InterfaceC18077cA.java:7-12`); implementation `C18102tI` (extends `psW`) wraps an `LruCache<Long, entry>` keyed `(mediaIndex << 24) + frame`, `mediaIndex` being a process-wide counter per URI (`p484z/Ogx.m85590J2`) (`C18102tI.java:84-104`, `:161-164`). Capacity is 16 entries in count mode, otherwise the constructor value (thumbnails pass `w×h×16`, `SceneThumbnailMaker.java:742`).
* In this build the entry type `p484z/AbstractC18105w6` is an empty abstract class with no subclasses, and every read goes through `android/support/v4/media/AbstractC3922j.m14629n(obj)` (throws if non-null). R8 has proved the cache is never populated, so `psW.get` always returns null (`psW.java:55-83`). The fallback logic (exact frame; PLAY: frame−1; EXPORT: frame−1 … −5) in `textureForVideoTrack` (`:378-456`) therefore only matters in older builds. `getCachedVideoPtsLessOrEqual` is reduced the same way and returns null (`SceneRenderingKt.java:179-186`). **Confirmed** (dead code), **Inferred** (it was live in earlier versions).
* A miss logs `"Texture not found for trackId=…"` and returns null: the element draws no video.
* OOM shrink: `Ogx.m85593Uo()` reduces every live cache to 75% of its current entry count (not below `w×h×16`) and returns whether anything shrank (`Ogx.java:62-140`, `C18102tI.m85701HI`). With the dead cache this is a no-op, so GL OOM always ends in `OpenGLOutOfMemoryException` (§11).

### 8.5 GL tracer

`p484z/rv6` tracks every texture name per EGL context (tag, size), total memory, peak values, and pushes `gl_memsize`, `gl_texcount`, `gl_ctx_count` to Crashlytics custom keys; it is used in OOM messages (`rv6.java:69-72`, `:332-340`). **Confirmed.**

---

## 9. Precision and colour handling

| Topic | Behaviour | Conf. |
|---|---|---|
| Alpha | **Premultiplied** throughout: blend `ONE, ONE_MINUS_SRC_ALPHA`; `tex2d.frag` multiplies the sample by `alpha`; gradient colours premultiplied in Java (`ColorKt.premultiply`); bitmaps uploaded premultiplied; NanoVG premultiplies its paint colours | C |
| Colour space | No linearisation, no sRGB formats; all blending in gamma-encoded 8-bit RGBA | C (absence) |
| Intermediate precision | 8 bits per channel (`RGBA_8888_STENCIL`); effect shaders choose `lowp/mediump/highp` per group ([09 §5.3](09-effects-xml-format.md)) | C |
| Depth | Depth renderbuffers are attached but depth test is disabled; 3D layers are ordered by Z sort only (§4.2) | C |
| Readback | `glReadPixels(GL_RGBA, GL_UNSIGNED_BYTE)`; eyedropper swaps R/B when building the Android colour (`SceneRenderingKt.java:874-886`); thumbnails convert the RGBA buffer into an ARGB bitmap (`SceneThumbnailMaker.java:405-418`) | C |

---

## 10. Preview downscaling (`p177Si/fuX`)

Per preview frame (`fuX.m11089xg`, `:1703-1805`):

1. **Adaptive `optiRate`** (`m11090z`, `:1808-1824`): keep an average render time `avg = (avg + last)/2` ms. If `avg > 45` and more than 3 frames since the last change and `optiRate < 3`: `optiRate++`, `avg /= 2`. If `avg < 25` and more than 3 frames and `optiRate > 1`: `optiRate--`, `avg *= 2`.
2. `optiRate` is applied only while playing, in `editmode_hidden_selection`, or when a global engine state equals 2, and never when a drawing element is visible at that time (`checkDrawingAtTime`) (`:1722`).
3. Render size = view / `optiRate`; in user zoom/pixel-preview mode capped to `scene size / zoom` (and halved again when the `lowQualityPreview` preference is on) (`:1730-1732`).
4. If smaller than the view, render into a pooled `"mainScene"` texture (`RGB_888`, `GL_NEAREST` in pixel-preview mode, else `GL_LINEAR`) and blit it to the surface with `kO4` (`:1739-1762`).
5. `viewportIn` letterboxes the scene into the view aspect and applies zoom/pan (`:1733-1737`).
6. Overlay pass at full resolution (§7), then `swapBuffers` via the GL thread (`:1786-1787`).

`RenderEnvironment.optiRate` is also available to element renderers, and `fullViewWidth/Height` keep stroke and UI scale correct (`C3473P.aYN`).

---

## 11. Error handling

| Error | Raised by | Handling | Evidence |
|---|---|---|---|
| `GL_OUT_OF_MEMORY` (1285) on any checked GL call | `AbstractC18092o.m85664rl/m85665t` → `AbstractC18071Xo.m85633n` | First try to shrink video caches (`Ogx.m85593Uo`); if shrunk, continue. Otherwise sleep 10 ms and throw `OpenGLOutOfMemoryException("Error 1285 (Insufficient GPU RAM) GLStats=[[…]]")` | `p484z/AbstractC18071Xo.java:11-27` |
| `OpenGLOutOfMemoryException` in preview | `fuX.m11089xg` | Count skipped frames, `oomCount++` (pref), analytics event `gl_out_of_memory` (memory stats, at most every 30 ms), drain GL errors, clear the video texture cache, `trimImageCacheMemory(true)`; frame skipped | `fuX.java:1586-1618`, `:1796-1804` |
| Other GL errors | `m85664rl` | `OpenGLException("Error <n> (<glu string>)")` propagates | `AbstractC18092o.java:41-55` |
| Incomplete FBO | `C1390z.m4911N` | `OpenGLException("Framebuffer Incomplete: …")` with attachment diagnostics | `C1390z.java:394-415` |
| Shader compile/link | `p484z/AbstractC18076c:77`, `l3D:71` | `ShaderCompileError` with the info log and numbered source; effect programs retry with helper overloads ([09 §5.3](09-effects-xml-format.md)); otherwise propagates (no per-effect fallback in the renderer) | C |
| Missing effect | `C3473P.m12820FX` | draw input unchanged, warn | `C3473P.java:616-626` |
| Missing video frame | `RenderEnvironmentImpl` | null texture, element skipped, warn | `:360-456` |
| Context misuse | `C1385n`, `C1390z.m4927v` | `IllegalStateException` (wrong thread, released context) | `C1385n.java:122-150`; `C1390z.java:487-490` |
| Canvas misuse | `C3473P` | `IllegalStateException` for clip/layer/restore ordering errors | `:1156-1166`, `:1236-1241`, `:1496-1507`, `:1690-1696` |
| `swapBuffers` failure | `C1385n.qie` | Crashlytics + fallback to dummy surface | `C1385n.java:181-200` |

`XoT/AbstractC3559C.java:237` treats `OpenGLOutOfMemoryException` like cancellation (not reported as a crash). **Confirmed.**

---

## 12. Motion blur and time effects

There is no built-in accumulation motion blur. Motion blur is provided by effects (`motionblur` … `motionblur4`, two render groups each) that read `acVelocity`, `acAngularVelocity`, `acScaleVelocity`, computed from the current and previous-frame transforms passed to `beginLayer` ([09 §5.3](09-effects-xml-format.md)). A camera-level `motionblur4` in camera preview forces the script path that computes both transforms (§4.4). Time quantisation (`timequant`) and time offset (`RenderEnvironmentTimeOffset`) wrap the environment. **Confirmed** (wiring), **Inferred** (no other motion blur).

---

## Rebuild notes

* **Keep the frame contract**: one global render lock; re-entrant nested-scene recursion; per-element fractional time; previous-frame transform per layer for velocity uniforms; descending-Z stable sort with MASK/EXCLUDE top layer pinned last; clipping-mask children drawn inside their base.
* **Premultiplied 8-bit pipeline**: all layers RGBA8 premultiplied with `ONE, ONE_MINUS_SRC_ALPHA`; keep the exact fixed-function blends for SCREEN, CLIPPING_MASK, MASK and EXCLUDE, including the checker-in/checker-out variants for opaque targets; implement the other blend modes as backdrop-reading shaders. Higher precision (RGBA16F) is an optional improvement but changes output slightly.
* **Stencil convention**: path clips rely on a vector rasterizer that marks covered pixels with stencil value 0x20 in the high nibble while it uses the low nibble for winding. If you replace NanoVG, keep an equivalent "rasterize path into stencil, then draw quads with stencil EQUAL" clip.
* **Offscreen layers**: allocate from a size-keyed pool with a RAM-scaled budget; layers only when needed (§4.5). Effects ping-pong through pool textures; the last effect composites directly.
* **Overdraw margin** and **backing store**: keep them; effects such as blur or glow near the frame edge and backdrop blend modes depend on them.
* **Editor optimisations** to reproduce: back/front layer cache for single selection, adaptive downscale (45 ms / 25 ms thresholds, max ÷3), separate full-resolution overlay pass, keyed cache for static nested scenes.
* Suggested modern approach: a render graph on Vulkan/Metal/WebGPU (or GLES3) with explicit passes per layer; keep NanoVG or replace it with a stencil-then-cover or analytic-coverage path renderer that can also output a clip mask.

## Open questions

1. ~~`renderGeneralElementSelectionAndEditMode` gizmo geometry~~: recovered from smali (§7; [14 §11](14-element-types-deep-dive.md)).
2. ~~Backing-store trigger loop~~: resolved from smali (§4.2 step 9). It is "any top-level element", regardless of liveness.
3. `PREVIEW_BACKGROUND_MATTE_COLOR` (`#FF101013`) and the lasso colour (`#FF00FFA8`) are decoded from mod XOR constants and not verified on device.
4. The legacy video texture cache is dead code in this build (§8.4); confirm on device that all video goes through `overrideVideoTextures`.
5. Mod hooks `p438s/C16854.m81206/m81208/m81209` change texture sampling for mod effects; their full behaviour is in doc 24.
