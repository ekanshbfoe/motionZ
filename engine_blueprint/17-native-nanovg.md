# 17. Native vector rasterizer: `libalight-nanovg.so`

## Scope & sources

This document specifies the JNI library `libalight-nanovg.so`, its Java binding `com.alightcreative.nanovg.NanoVGWrapper`, the Kotlin facade `WzY/C3476QJ`, how the renderer drives it per frame, and how it differs from upstream NanoVG (memononen/nanovg, `nanovg.c` + `nanovg_gl.h`, GLES2 backend). The rendering context around it is in [16-rendering-pipeline.md](16-rendering-pipeline.md); the asset copies of its shaders are listed in [10-other-assets.md §1.3](10-other-assets.md).

Sources (relative to `analysis/ultra-motion-6.6.6/`):

| Source | Use |
|---|---|
| `apktool/lib/arm64-v8a/libalight-nanovg.so` (314,024 bytes, AArch64; `.comment`: Android clang 18.0.1 build r522817, LLD 18.0.1) | `readelf -d`, `nm -D`, `strings`, Ghidra 12.1.4 headless decompilation of all 595 functions |
| `jadx/sources/com/alightcreative/nanovg/NanoVGWrapper.java` | Java native declarations |
| `jadx/sources/WzY/C3476QJ.java` | Kotlin facade (handle owner) |
| `jadx/sources/WzY/C3501z.java`, `C3500yg.java`, `C3473P.java`, `AbstractC3472OU.java` | callers |
| `jadx/sources/p087IB/AbstractC1389w6.java`, `td9/psW.java`, `com/alightcreative/app/motion/activities/main/MainActivity.java` | creation and library loading |
| `apktool/assets/shaders/nanovg_base.{vert,frag}` | asset copies of the embedded shaders |

Ghidra addresses below are image addresses with base 0x100000 (file offset = address − 0x100000 for the text segment). Function names for non-exported backend functions are given as their upstream equivalents, identified by debug strings, call shape and the `NVGparams` callback order; these identifications are **Inferred** unless marked otherwise.

Only an arm64-v8a build ships (`apktool/lib/` has no other ABI directory). **Confirmed.**

---

## 1. Library overview

| Property | Value | Conf. |
|---|---|---|
| SONAME | `libalight-nanovg.so` | C |
| NEEDED | `liblog.so`, `libGLESv2.so`, `libm.so`, `libdl.so`, `libc.so` | C |
| Symbols | dynamic symbols kept: 48 JNI functions, 83 `nvg*`/`nvgl*` C API functions, libc++abi/libunwind; no static symbols (stripped) | C |
| Statically linked | libc++abi, libunwind, compiler-rt (outline-atomics init `_INIT_0/_INIT_1` reading `ro.arch` and checking `exynos9810` — the standard LSE-atomics workaround, not Alight code) | C |
| GL imports | 48 `gl*` functions from GLES2: shaders/programs, buffers, textures, stencil (`glStencilFunc`, `glStencilMask`, `glStencilOp`, `glStencilOpSeparate`), `glBlendFuncSeparate`, `glColorMask`, `glCullFace`, `glFrontFace`, `glClear`, `glFinish`, `glGenerateMipmap` | C |
| Not present | fontstash / `nvgText*` / `nvgFont*` / `nvgCreateFont*`; GL2/GL3/GLES3 backends; `nvgluCreateFramebuffer` | C (absence of symbols and strings) |
| Backend | `nanovg_gl.h` compiled for **GLES2** (`nvgCreateGLES2`, `nvgDeleteGLES2`, `nvglCreateImageFromHandleGLES2`, `nvglImageHandleGLES2`) with the state filter enabled | C |

Library loading: `td9/psW` (SplitInstallInitializer) loads `alight-nanovg` at startup (`td9/psW.java:34`), `MainActivity` loads it again (`MainActivity.java:818`), and `C3476QJ` loads it in its static initializer through `lfy/AbstractC15901j.m77634n(context, "alight-nanovg")` (`WzY/C3476QJ.java:32-33`). See [03](03-startup-and-di.md). **Confirmed.**

---

## 2. JNI API

### 2.1 Handle model

`newInstance()` allocates a 16-byte C++ object `NanoVGWrapper { vtable; NVGcontext* vg; }`, sets `vg = nvgCreateGLES2(3)` and returns the object pointer as the Java `long` handle (`Java_..._newInstance` @0x123580). Flags `3 = NVG_ANTIALIAS | NVG_STENCIL_STROKES` (no `NVG_DEBUG`). A creation failure logs `"ERROR: Failed to create NanoVG instance!!!!!"` (tag `NanoVGWrapper`, priority ERROR) but still returns the wrapper, whose `vg` is then null; success logs `"Wrapper created %lx"` (DEBUG). `freeInstance(h)` calls the virtual deleting destructor, which logs `"Wrapper destroyed %lx"` and calls `nvgDeleteGLES2(vg)` (@0x123614, @0x123a64). **Confirmed.**

Every other JNI function checks `handle != 0` and forwards to the `nvg*` function with `handle->vg`. Floats and ints pass through unchanged; `fillColor/strokeColor` build `nvgRGBAf(r,g,b,a)` first. `beginPath` and `beginFrame` additionally log at DEBUG (`"beginPath()"`, `"beginFrame() vg=%lx"`). **Confirmed.**

`newInstance` must be called with a current GLES2 context (it compiles the shader). All later calls must be made on the thread that owns that context. **Confirmed** (§4).

### 2.2 Declared natives (25) — `NanoVGWrapper.java`

`NanoVGWrapper` is a Kotlin `object` (`f73116n` = INSTANCE, `NanoVGWrapper.java:13`). All methods are `public final native`.

| Java signature | JNI symbol @addr | C call | Facade method (`WzY/C3476QJ`) |
|---|---|---|---|
| `long newInstance()` | @0x123580 | `nvgCreateGLES2(NVG_ANTIALIAS\|NVG_STENCIL_STROKES)` | field init `f16930n` |
| `void freeInstance(long h)` | @0x123614 | `delete wrapper` → `nvgDeleteGLES2` | `m12900Ik()` (release), `finalize()` |
| `void beginFrame(long h, int windowWidth, int windowHeight, float devicePixelRatio)` | @0x12366c | `nvgBeginFrame(vg, w, h, ratio)` | `m12911n(w, h, ratio)` |
| `void endFrame(long h)` | @0x123740 | `nvgEndFrame` (flush) | `m12901J2()` |
| `void beginPath(long h)` | @0x12362c | `nvgBeginPath` | `m12915rl()` |
| `void moveTo(long h, float x, float y)` | @0x1236e0 | `nvgMoveTo` | `m12908az` |
| `void lineTo(long h, float x, float y)` | @0x1236f0 | `nvgLineTo` | `qie` |
| `void bezierTo(long h, float c1x, float c1y, float c2x, float c2y, float x, float y)` | @0x123700 | `nvgBezierTo` | `m12916t` |
| `void quadTo(long h, float cx, float cy, float x, float y)` | @0x123710 | `nvgQuadTo` | `m12899HI` |
| `void closePath(long h)` | @0x123974 | `nvgClosePath` | `m12903O` |
| `void pathWinding(long h, int dir)` | @0x123984 | `nvgPathWinding` (1 = CCW/solid, 2 = CW/hole) | `m12917ty` |
| `void rect(long h, float x, float y, float w, float h)` | @0x1239ac | `nvgRect` | `m12909ck` |
| `void circle(long h, float cx, float cy, float r)` | @0x1239f0 | `nvgCircle` | `m12912nr` |
| `void fill(long h)` | @0x123730 | `nvgFill` | `m12905Uo` |
| `void stroke(long h)` | @0x123720 | `nvgStroke` | `m12906XQ` |
| `void fillColor(long h, float r, float g, float b, float a)` | @0x1238a8 | `nvgFillColor(vg, nvgRGBAf(...))` | `m12902KN` |
| `void strokeColor(long h, float r, float g, float b, float a)` | @0x12387c | `nvgStrokeColor(vg, nvgRGBAf(...))` | `m12904S` |
| `void strokeWidth(long h, float width)` | @0x1237b4 | `nvgStrokeWidth` | `WPU` |
| `void lineCap(long h, int cap)` | @0x1237d4 | `nvgLineCap` (0 BUTT, 1 ROUND, 2 SQUARE) | `mUb` |
| `void lineJoin(long h, int join)` | @0x1237e8 | `nvgLineJoin` (1 ROUND, 3 BEVEL, 4 MITER) | `m12910gh` |
| `void globalCompositeOperation(long h, int op)` | @0x123918 | `nvgGlobalCompositeOperation` | `xMQ` |
| `void save(long h)` | @0x123770 | `nvgSave` | `m12907Z` |
| `void restore(long h)` | @0x123780 | `nvgRestore` | `m12913o` |
| `void transform(long h, float a, float b, float c, float d, float e, float f)` | @0x12380c | `nvgTransform` | `aYN` |
| `void resetTransform(long h)` | @0x12381c | `nvgResetTransform` | `m12914r` |

The facade throws `IllegalStateException("Check failed.")` when called after release (every facade method), and `finalize()` (`C3476QJ.java:151-157`) logs `"WARNING: Leaked NanoVG reference; missing call to NanoVG.release()"` (tag `NanoVG`) before freeing. **Confirmed.**

### 2.3 Exported but undeclared (23)

The library exports JNI entry points that the Java class does not declare (so they are unreachable from this APK). Their argument lists follow the upstream C functions (floats travel in FP registers, so Ghidra only shows the handle and integer arguments). **Confirmed** (exports), **Inferred** (parameter lists).

| JNI name | Forwards to | Presumed Java parameters after `handle` |
|---|---|---|
| `arc` | `nvgArc` | `cx, cy, r, a0, a1: Float; dir: Int` |
| `arcTo` | `nvgArcTo` | `x1, y1, x2, y2, radius: Float` |
| `ellipse` | `nvgEllipse` | `cx, cy, rx, ry: Float` |
| `roundedRect` | `nvgRoundedRect` | `x, y, w, h, r: Float` |
| `roundedRectVarying` | `nvgRoundedRectVarying` | `x, y, w, h, rTL, rTR, rBR, rBL: Float` |
| `translate`, `rotate`, `scale`, `skewX`, `skewY` | `nvgTranslate` … | floats |
| `miterLimit`, `globalAlpha` | `nvgMiterLimit`, `nvgGlobalAlpha` | `Float` |
| `shapeAntiAlias` | `nvgShapeAntiAlias` | `enabled: Int` |
| `scissor`, `intersectScissor` | `nvgScissor`, `nvgIntersectScissor` | `x, y, w, h: Float` |
| `resetScissor` | `nvgResetScissor` | — |
| `globalCompositeBlendFunc` | `nvgGlobalCompositeBlendFunc` | `sfactor, dfactor: Int` (NVG blend-factor bits) |
| `globalCompositeBlendFuncSeparate` | `nvgGlobalCompositeBlendFuncSeparate` | `srcRGB, dstRGB, srcAlpha, dstAlpha: Int` |
| `deleteImage` | `nvgDeleteImage` | `image: Int` |
| `reset` | `nvgReset` | — |
| `cancelFrame` | `nvgCancelFrame` | — |
| `deleteInternal` | `nvgDeleteInternal` | — |
| `debugDumpPathCache` | `nvgDebugDumpPathCache` (prints `"Dumping %d cached paths"`, `"   - fill: %d"` …) | — |

There is no JNI entry for images (`nvgCreateImageRGBA`, `nvgImagePattern`), gradients or text, even though the C image and gradient functions are exported.

---

## 3. C API surface (exported `nvg*`)

83 exported C functions (`nm -D`): context (`nvgCreateInternal`, `nvgInternalParams`, `nvgDeleteInternal`, `nvgBeginFrame`, `nvgCancelFrame`, `nvgEndFrame`), composite (`nvgGlobalCompositeOperation`, `nvgGlobalCompositeBlendFunc`, `nvgGlobalCompositeBlendFuncSeparate`), colour helpers (`nvgRGB`, `nvgRGBf`, `nvgRGBA`, `nvgRGBAf`, `nvgLerpRGBA`, `nvgTransRGBA`, `nvgTransRGBAf`, `nvgHSL`, `nvgHSLA`), state (`nvgSave`, `nvgRestore`, `nvgReset`, `nvgShapeAntiAlias`, `nvgStrokeColor`, `nvgStrokePaint`, `nvgFillColor`, `nvgFillPaint`, `nvgMiterLimit`, `nvgStrokeWidth`, `nvgLineCap`, `nvgLineJoin`, `nvgGlobalAlpha`), transforms (`nvgResetTransform`, `nvgTransform`, `nvgTranslate`, `nvgRotate`, `nvgSkewX`, `nvgSkewY`, `nvgScale`, `nvgCurrentTransform`, `nvgTransformIdentity/Translate/Scale/Rotate/SkewX/SkewY/Multiply/Premultiply/Inverse/Point`, `nvgDegToRad`, `nvgRadToDeg`), images (`nvgCreateImageRGBA`, `nvgUpdateImage`, `nvgImageSize`, `nvgDeleteImage`), paints (`nvgLinearGradient`, `nvgBoxGradient`, `nvgRadialGradient`, `nvgImagePattern`), scissor (`nvgScissor`, `nvgIntersectScissor`, `nvgResetScissor`), paths (`nvgBeginPath`, `nvgMoveTo`, `nvgLineTo`, `nvgBezierTo`, `nvgQuadTo`, `nvgArcTo`, `nvgClosePath`, `nvgPathWinding`, `nvgArc`, `nvgRect`, `nvgRoundedRect`, `nvgRoundedRectVarying`, `nvgEllipse`, `nvgCircle`, `nvgFill`, `nvgStroke`, `nvgDebugDumpPathCache`), GLES2 backend (`nvgCreateGLES2`, `nvgDeleteGLES2`, `nvglCreateImageFromHandleGLES2`, `nvglImageHandleGLES2`). **Confirmed.**

Notes on version:

* `nvgBeginFrame` takes `int` window sizes and forwards them as ints to `renderViewport`, which converts them to float (@0x11f504, @0x12410c). Upstream switched these to `float` in 2019, so the code base predates that change. `nvgGlobalCompositeOperation`, `nvgShapeAntiAlias` and per-call blend state (blend factors stored in each draw call) are present, so it is at least 2017-era. **Inferred** (approximate vintage 2017–2019).
* `nvgCreateInternal` (@0x11f1b0) allocates a 0x1FB8-byte context, a 256-float command buffer and a path cache of 16 paths / 128 points / 256 vertices (upstream `NVG_INIT_*` defaults), and creates no fontstash. **Confirmed.** State entries are 0xF8 bytes (index at +0x1F88), consistent with upstream's 32-entry state stack. **Inferred.**

---

## 4. GL backend (`nanovg_gl.h`, GLES2)

### 4.1 Creation and shader

`nvgCreateGLES2(flags)` (@0x123acc) `calloc`s a 0xA8-byte `GLNVGcontext`, stores `flags`, fills `NVGparams` with 12 callbacks in upstream order and calls `nvgCreateInternal`:

| Callback | Address | Upstream name | Conf. |
|---|---|---|---|
| renderCreate | 0x123bb8 | `glnvg__renderCreate` | I |
| renderCreateTexture | 0x123cdc | `glnvg__renderCreateTexture` | I |
| renderDeleteTexture | 0x123f1c | `glnvg__renderDeleteTexture` | I |
| renderUpdateTexture | 0x123fb0 | `glnvg__renderUpdateTexture` | I |
| renderGetTextureSize | 0x1240c0 | `glnvg__renderGetTextureSize` | I |
| renderViewport | 0x12410c | `glnvg__renderViewport` (stores view size) | C |
| renderCancel | 0x12411c | `glnvg__renderCancel` (zero counters) | C |
| renderFlush | 0x124130 | `glnvg__renderFlush` (logs `"renderFlush IN/OUT"`) | C |
| renderFill | 0x124dcc | `glnvg__renderFill` | I |
| renderStroke | 0x125344 | `glnvg__renderStroke` | I |
| renderTriangles | 0x1257d4 | `glnvg__renderTriangles` | I |
| renderDelete | 0x125a28 | `glnvg__renderDelete` (deletes program, shaders, VBO, textures without `NODELETE`) | C |

`renderCreate` builds the program with `glnvg__createShader` (@0x125c98): header `"#version 100\n#define NANOVG_GL2 1\n#define UNIFORMARRAY_SIZE 11\n\n"`, then `"#define EDGE_AA 1\n"` when `NVG_ANTIALIAS` is set, then the stock vertex and fragment sources. It binds attribute 0 = `vertex`, 1 = `tcoord`, links, and looks up uniforms `viewSize`, `tex`, `frag` (array of 11 `vec4`). Errors print `"Shader %s/%s error:\n%s\n"` or `"Program %s error:\n%s\n"` to stdout (not logcat) and creation fails. It then creates one VBO, sets the fragment-uniform stride to 0xB4 (180 bytes: 176-byte uniform block + 4, the upstream alignment formula) and calls `glFinish()`. **Confirmed.**

The embedded shader sources are byte-for-byte the upstream GL2/GLES2 sources (vertex: pixel → NDC with Y flip using `viewSize`; fragment: `frag[11]` uniform array, `sdroundrect`, `scissorMask`, `strokeMask`, paint types 0 gradient, 1 image, 2 stencil-fill, 3 textured triangles, `texType` 1 = premultiply RGBA, 2 = alpha/luminance). `assets/shaders/nanovg_base.vert` and `nanovg_base.frag` contain the same text with the GLES2 header prepended; nothing in Java loads them. **Confirmed** (strings vs asset), and the assets are leftovers ([10 §1.3](10-other-assets.md)).

### 4.2 Textures

`renderCreateTexture` (@0x123cdc) matches upstream GLES2: power-of-two check (non-POT drops `REPEATX/REPEATY` and `GENERATE_MIPMAPS` with printed warnings `"Repeat X/Y is not supported for non power-of-two textures (%d x %d)"`, `"Mip-maps is not support for non power-of-two textures (%d x %d)"`), `GL_UNPACK_ALIGNMENT` 1 then 4, `NVG_TEXTURE_RGBA` → `GL_RGBA` else `GL_LUMINANCE`, `GL_UNSIGNED_BYTE`; filters `LINEAR`/`LINEAR_MIPMAP_LINEAR`, or `NEAREST` with `NVG_IMAGE_NEAREST` (0x20); wrap `REPEAT` or `CLAMP_TO_EDGE`. `NVG_IMAGE_NODELETE` (bit 16) textures are skipped on delete. The Java side never creates NanoVG images. **Confirmed.**

### 4.3 Flush, fills and strokes (stencil-then-cover)

`renderFlush` (@0x124130) sets up state as upstream, then **adds `glClear(GL_DEPTH_BUFFER_BIT)`**:

```
useProgram; enable CULL_FACE; cullFace(BACK); frontFace(CCW); enable BLEND
glClear(GL_DEPTH_BUFFER_BIT)                 // Alight addition
disable DEPTH_TEST, SCISSOR_TEST; colorMask(1,1,1,1)
stencilMask(0xffffffff); stencilOp(KEEP,KEEP,KEEP); stencilFunc(ALWAYS,0,0xffffffff)
activeTexture(0); bindTexture(0); reset cached stencil/blend state
upload all vertices (GL_STREAM_DRAW); attrib 0 = xy, attrib 1 = uv (stride 16)
uniform tex=0, viewSize
for each call: glBlendFuncSeparate(call blend) if changed; dispatch by type
disable attribs, CULL_FACE; unbind VBO, program, texture
```

Call types: 1 `FILL`, 2 `CONVEXFILL`, 3 `STROKE`, 4 `TRIANGLES` (same as upstream). Per-call blend factors are converted from NVG factor bits to GL enums at call creation (`glnvg__convertBlendFuncFactor` @0x12600c; any invalid factor → upstream fallback). **Confirmed.**

The stencil logic is where Alight diverges. Upstream uses the whole 8-bit stencil for winding counts and leaves it zero after each draw. Alight confines winding to the **low nibble** and leaves a **0x20 mark in the high nibble** where shapes were filled:

| Draw | Upstream `nanovg_gl.h` | `libalight-nanovg.so` (decompiled @0x124130) |
|---|---|---|
| Fill, stencil pass | `stencilMask(0xff)`, `stencilFunc(ALWAYS, 0, 0xff)`, colour off, `stencilOpSeparate(FRONT, KEEP, KEEP, INCR_WRAP)`, `(BACK, …, DECR_WRAP)`, cull off, draw fans | `stencilMask(0x0f)`, `stencilFunc(ALWAYS, 0, 0x0f)`, same ops and fans |
| Fill, AA fringe | `stencilFunc(EQUAL, 0, 0xff)`, `stencilOp(KEEP×3)`, draw strips | `stencilFunc(EQUAL, 0, 0x0f)`, `stencilOp(KEEP×3)`, draw strips |
| Fill, cover | `stencilFunc(NOTEQUAL, 0, 0xff)`, `stencilOp(ZERO, ZERO, ZERO)`, draw bounding quad | `stencilFunc(NOTEQUAL, 0x20, 0x0f)` (i.e. low nibble ≠ 0), `stencilMask(0xff)`, `stencilOp(ZERO, REPLACE, REPLACE)`: covered pixels become **0x20** |
| Convex fill | no stencil; draw fans and fringes | `enable STENCIL_TEST`, `stencilFunc(ALWAYS, 0x20, 0xf0)`, `stencilMask(0xf0)`, `stencilOp(REPLACE×3)`, draw fans and fringes: covered pixels get high nibble **2** |
| Stroke (stencil strokes) | mask 0xff; pass 1 `EQUAL 0`, `INCR`; pass 2 AA `EQUAL 0`, `KEEP`; pass 3 colour off, `ALWAYS`, `ZERO` | identical sequence with mask/func mask **0x0f** |
| Stroke (simple) / triangles | no stencil | unchanged |

Constants decoded from the calls and their debug strings (`"glnvg__stencilMask: 0x%02x"`, `"glnvg__stencilFunc: func=%d ref=0x%02x mask=0x%02x"`, each followed by an `"… APPLIED"` variant when the cached state changes). `func` values printed are GL enums (0x202 EQUAL, 0x205 NOTEQUAL, 0x207 ALWAYS). **Confirmed.**

Why: the Java compositor implements path clipping by drawing a path with NanoVG with colour writes off and then testing `stencilFunc(EQUAL, 0x20, 0xF0)` (`WzY/C3473P.java:1236-1269`; [16 §5.4](16-rendering-pipeline.md)). The 0x20 mark is that clip mask. Winding counts in 4 bits wrap at 16 overlaps, which slightly changes nonzero-fill results for paths with more than 15 overlapping windings. **Confirmed** (mechanism), **Inferred** (rationale).

### 4.4 Blend modes

`nvgGlobalCompositeOperation(op)` (@0x120708) writes `(src, dst)` pairs from two 11-entry tables at 0x1140a0/0x1140f8 into both the RGB and alpha factors of the current state; out-of-range ops use `ONE, ZERO`. The tables equal upstream:

| op | Name | src | dst |
|---|---|---|---|
| 0 | `NVG_SOURCE_OVER` | ONE | ONE_MINUS_SRC_ALPHA |
| 1 | `NVG_SOURCE_IN` | DST_ALPHA | ZERO |
| 2 | `NVG_SOURCE_OUT` | ONE_MINUS_DST_ALPHA | ZERO |
| 3 | `NVG_ATOP` | DST_ALPHA | ONE_MINUS_SRC_ALPHA |
| 4 | `NVG_DESTINATION_OVER` | ONE_MINUS_DST_ALPHA | ONE |
| 5 | `NVG_DESTINATION_IN` | ZERO | SRC_ALPHA |
| 6 | `NVG_DESTINATION_OUT` | ZERO | ONE_MINUS_SRC_ALPHA |
| 7 | `NVG_DESTINATION_ATOP` | ONE_MINUS_DST_ALPHA | SRC_ALPHA |
| 8 | `NVG_LIGHTER` | ONE | ONE |
| 9 | `NVG_COPY` | ONE | ZERO |
| 10 | `NVG_XOR` | ONE_MINUS_DST_ALPHA | ONE_MINUS_SRC_ALPHA |

`nvgGlobalCompositeBlendFunc(s, d)` and `nvgGlobalCompositeBlendFuncSeparate(sRGB, dRGB, sA, dA)` store raw NVG factor bits (upstream API). The Java side uses only ops 0 and 8 (§5). **Confirmed.**

### 4.5 Other differences from upstream

| Difference | Evidence | Impact |
|---|---|---|
| Debug logging through `__android_log_print(DEBUG, "NanoVG_GL", …)` in `renderFlush` for every call type (`"glnvg__fill"`, `"glnvg__convexFill"`, `"glnvg__stroke"`, `"glnvg__triangles"`) and for every stencil state check | strings and calls in @0x124130 | Per-draw logging overhead in release builds |
| JNI logging of every `beginPath` and `beginFrame` | @0x12362c, @0x12366c | same |
| `glClear(GL_DEPTH_BUFFER_BIT)` at the start of every flush | @0x124130 | harmless; depth is unused by the renderer |
| Stencil nibble split and 0x20 cover mark | §4.3 | required by the app's clip implementation |
| Text and fontstash removed | no symbols/strings | glyphs are produced as paths on the Java side |
| `glGetError` checks compiled in but gated by `NVG_DEBUG` (flag 4), which is never set | `"Error %08x after %s"` checks behind `flags>>2 & 1` | none |

No other functional changes were found in the C API functions sampled (composite tables, transforms, path commands, texture creation, shader sources). The tessellator (`nvg__flattenPaths`, `nvg__expandFill`, `nvg__expandStroke`, inside `nvgFill` @0x1216f4 and `nvgStroke` @0x1222b8) was not diffed line by line. **Inferred** (unchanged).

---

## 5. How Java drives NanoVG per frame

### 5.1 Ownership

* One NanoVG instance per GL context: created inside `OffscreenGLContextFactory.m4901n` while the new context is current (`p087IB/AbstractC1389w6.java:105`), stored in `GLResources (p087IB/C1390z)` (`C1390z.java:249-254`), exposed as `gctx.mo4940ck()`, and freed in `C1390z.m4929FX()` when the context is released (`:509-521`). **Confirmed.**
* All calls happen on the context's render thread (`RenderThread[<tag>]`); the facade has no locking.

### 5.2 Frame protocol

```mermaid
sequenceDiagram
  participant RW as renderWithGpu
  participant CV as C3473P canvas
  participant VG as C3476QJ / NanoVG
  participant GL as GL (quads, FBOs)
  RW->>VG: beginFrame(targetW, targetH, 1.0)
  loop elements
    CV->>VG: beginPath, moveTo/lineTo/bezierTo/quadTo, pathWinding, closePath
    CV->>VG: lineCap, lineJoin, globalCompositeOperation(0|8)
    CV->>VG: fillColor + fill and/or strokeColor + strokeWidth + stroke
    Note over CV,VG: commands are only recorded
    CV->>VG: endFrame (suspend) before any raw GL draw or FBO change
    CV->>GL: textured quad / layer push-pop / clip / effect pass
    CV->>VG: beginFrame(newTargetW, newTargetH, 1.0) + resetTransform + transform(canvas matrix)
  end
  RW->>VG: endFrame (final flush)
```

* **Window size** is always the size of the current render target (top of the FBO stack or the surface), and `devicePixelRatio` is always 1.0 (`C3473P.java:1395-1401`, `SceneRenderingKt.java:254`). NanoVG therefore works in target pixels.
* **Transform**: the canvas matrix (an `android.graphics.Matrix`, view scale × layer matrix) is applied with `resetTransform` then `transform(m[0], m[3], m[1], m[4], m[2], m[5])` (`C3473P.UhV`, `:891-896`). Path points are additionally pre-transformed on the CPU by the path's own matrix and the draw matrix (`WzY/C3501z.m12968GR`, `:156-163`).
* **Suspend/resume**: because NanoVG batches until `endFrame`, the compositor calls `endFrame` before every raw GL operation and `beginFrame` after it (`C3473P.mo12872o/mo12862az`, `:1757-1763`, `:1395-1401`). A frame typically contains many small NanoVG frames.
* **Save/restore** is used together with the compositor's layer state (`C3473P.java:1289-1297`, `:1690-1700`, `:1550`).
* **Paint mapping** (`WzY/C3500yg.m12954J2`, `:162-213`): `SCREEN` paint blend → `globalCompositeOperation(8)` (NVG_LIGHTER), else 0; caps BUTT/ROUND/SQUARE → 0/1/2; joins BEVEL/ROUND/MITER → 3/1/4; fill then stroke; stroke width × stroke scale; colours are straight (non-premultiplied) floats, which NanoVG premultiplies.
* **Path mapping** (`WzY/C3501z.mo12934rl`, `:848-1140`): command codes 1/2/3/4 → moveTo/lineTo/bezierTo/quadTo; circles and ovals → four cubic Béziers with κ = 0.55191505; rects → line loops; round rects throw (`"Round rectangle not implemented for NanoVG yet"`); closes with auto winding from the signed area, or forced solid (1) / hole (2). The native `circle`, `rect` entry points are used only by `C3473P` primitives (`:1377-1386`, `:1438-1449`).
* **Clip masks**: `clipPath` draws with an alpha-0 paint while colour writes are off, relying on §4.3 to mark the stencil with 0x20 (`C3473P.java:1253-1255`).

### 5.3 Which elements use it

| Consumer | What is rasterised | Evidence |
|---|---|---|
| Text (`TextElementTypeImpl`) | glyph outlines (`TextElementKt.getTextPath`) filled/stroked; gradient text = clip + gradient quad | `TextElementTypeImpl.java:589-1070` |
| Shapes (`ShapeElementTypeImpl`, `ShapeElementKt`, live shapes) | fill and stroke paths; media/gradient fills via clip | `ShapeElementTypeImpl.java:301-392` |
| Media fill (`MediaFillKt`) | clip path for image/video fills | `MediaFillKt.java:34-56` |
| Strokes (`StrokeKt`) | stroke outlines | `StrokeKt` (13 path draws) |
| Drawing elements | outlines and helpers; brush strokes use point sprites, not NanoVG | `DrawingElementTypeImpl` |
| Editor overlays | selection boxes, handles, motion paths, snap guides, lasso, matte, frame outline | `WzY/SPz.java`, `SceneRenderingKt.java:927-962` |

Bitmaps, video, gradients, effects and nested scenes are drawn with the app's own GL programs ([16 §5.8](16-rendering-pipeline.md)). **Confirmed.**

---

## Rebuild notes

* Upstream NanoVG with the GLES2/GLES3 backend reproduces this library if you apply two patches: (1) restrict winding stencil to the low nibble (`stencilMask`/`func mask` 0x0f) and (2) on fill cover use `stencilFunc(NOTEQUAL, 0x20, 0x0f)` with `stencilMask(0xff)` and `stencilOp(ZERO, REPLACE, REPLACE)`, and on convex fill write 0x20 into the high nibble. Drop the debug logging and the depth clear.
* Expose only what the app uses: context create/delete, begin/end frame, path commands, winding, fill/stroke colour, width, cap, join, composite op, save/restore, transform/reset. Text is done by converting glyphs to paths in the host language.
* Any replacement rasterizer (Skia, Vello, a custom stencil-then-cover renderer, or an analytic-coverage path renderer) must: produce premultiplied anti-aliased fills and strokes; support nonzero winding with explicit hole/solid subpath overrides; batch commands but flush on demand; and be able to emit a clip mask into the stencil (or an equivalent mask texture) that the compositor can test against.
* Keep κ = 0.55191505 for circle approximation and the cap/join mapping to match stroke geometry.

## Open questions

1. The tessellation code (`nvg__flattenPaths`, `nvg__expandStroke`, `nvg__expandFill`) was not compared instruction by instruction with a specific upstream commit; tolerance constants (`tessTol`, `distTol`, `fringeWidth` derived from ratio 1.0) are assumed to be upstream defaults.
2. The exact upstream commit cannot be pinned; `int` window sizes in `nvgBeginFrame` suggest a pre-2019 base.
3. Why 23 JNI functions exist without Java declarations (an older or debug wrapper, or R8 removal of unused natives) is unknown.
