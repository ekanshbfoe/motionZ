# 10. Other assets: shaders, live shapes, fonts, device data, resampler tables, resources

## Scope & sources

This doc covers every bundled asset except the effect XMLs, which are in [09-effects-xml-format.md](09-effects-xml-format.md). That doc also has the GLSL effect preamble. For each asset family it gives the file format, the code that loads it, and how the runtime uses it.

| Asset family | Location (under `apktool/`) | Main loader |
|---|---|---|
| Core GL shaders (26 files) | `assets/shaders/*.vert`, `*.frag` | `ShaderSourceLoader (p484z/C18091n)` -> `ShaderProgram (p484z/l3D)` subclasses, cached by `GLResources (p087IB/C1390z)` |
| Live shapes (20 XML files) | `assets/shapes/*.xml` | `LiveShapeKt.initLiveShapes` -> `LiveShapeParserKt.liveShapeFromXml` |
| Font thumbnails (232 WebP files) | `assets/fontthumb/` | font browser adapter `FontListAdapter (com/alightcreative/app/motion/activities/C7977zP)` |
| Font catalog | `res/raw/fontdb.json` | `FontManager (com/alightcreative/app/motion/fonts/CN3)` |
| Device capability DB | `assets/data/device_capabilities.csv` | `DeviceCapsDbLookup (p358j/C15139Xo)` |
| Resampler coefficient tables | `unknown/{low,mid,high}_qual_coeffs.txt` (APK root) | `SincCoeffTable (Mgn/I28)` |
| Misc | `assets/hometab/beta_anim.xml`, `assets/crisper/mnt.js`, `assets/almo_jump.gif`, `assets/dexopt/*`, `res/raw/*.json` | see section 6 |
| Android resources | `res/` | AAPT/R |

The mod renamed the names of many resources. `apktool` shows them as `APKTOOL_RENAMED_0x7f…`, and `R.java` in jadx shows them as offensive garbage strings. This doc refers to them by resource id or calls them "mod-renamed". It never reproduces those names.

---

## 1. Core GL shaders (`assets/shaders`)

### 1.1 Loading pipeline

```mermaid
flowchart LR
  A[AbstractC1389w6.m4901n<br/>create offscreen EGL ctx] --> B[C18091n<br/>AssetShaderSourceLoader root=shaders]
  A --> C[C1390z GLResources]
  C -->|mUb KClass| D{program cache<br/>Map KClass->l3D}
  D -->|miss| E[new ProgramSubclass loader]
  E --> F[l3D ctor: getSource tag.vert / tag.frag]
  F --> B
  B --> G[C18708.m88045 asset hook<br/>pass-through for non-effects]
  F --> H[compile C18083h vert + C18061Pl frag, link]
```

- **EGL context factory**: `OffscreenGLContextFactory (p087IB/AbstractC1389w6)`. The function is `m4901n(context, tag, recordable, shadersAssetPath)` at `jadx/sources/p087IB/AbstractC1389w6.java:72`. The default path is `"shaders"`, set by the synthetic overload `m4903rl` at `:131`. **Confirmed.**
  - EGL config attempts are tried in order, `jadx/sources/p087IB/AbstractC1389w6.java:46`:

    | Attribute (decimal) | EGL name | Value |
    |---|---|---|
    | 12352 | `EGL_RENDERABLE_TYPE` | 4 (ES2) |
    | 12339 | `EGL_SURFACE_TYPE` | 4 (PBUFFER) |
    | 12321 to 12324 | `ALPHA`, `BLUE`, `GREEN`, `RED` sizes | 8 each |
    | 12325 | `EGL_DEPTH_SIZE` | 24, then a fallback config with 16 |
    | 12326 | `EGL_STENCIL_SIZE` | 8 |
    | 12610 | `EGL_RECORDABLE_ANDROID` | 1, only when `recordable=true` (used by export) |

  - The context uses `EGL_CONTEXT_CLIENT_VERSION=2` (12440). The pbuffer is 1x1 (12375 and 12374). **Confirmed.**
  - The factory queries `GL_MAX_TEXTURE_SIZE`, clamped to at least 1024, and the `GL_EXTENSIONS` string. It records whether `GL_OES_packed_depth_stencil` is present and passes all of this to `GLResources (p087IB/C1390z)`. **Confirmed** (`:107-113`).
  - Callers and their context tags:

    | Tag | Caller | Recordable |
    |---|---|---|
    | `"sceneExporterVideo"` | `jadx/sources/p017C6/RzR.java:547` | true |
    | `"videoThumbs"` | `p017C6/C0275mz.java:617` and `p249aO/AbstractC3870z.java:154` | false |
    | the thumbnail maker's own tag | `SceneThumbnailMaker.java:709` | false |
    | generic | `o7R/C16137j.java:78` | caller's choice |

- **Source loader**: `AssetShaderSourceLoader (p484z/C18091n)` implements `com.alightcreative.gl.ShaderSourceLoader`. `getSource(name)` appends `/` to the root when needed, opens `root/name` through the mod asset hook `C18708.m88045`, and reads the file as UTF-8 text (`jadx/sources/p484z/C18091n.java:34-42`). **Confirmed.** The hook only changes `effects/*.xml` files. Everything else passes straight through to `AssetManager.open` (`jadx/sources/p438s/C18708.java:25`). **Confirmed.**
- **Program base class**: `ShaderProgram (p484z/l3D)`. It has three constructors:
  - `(loader, tag)` loads `tag.vert` and `tag.frag`.
  - `(loader, vertexTag, fragmentTag)` loads `vertexTag.vert` and `fragmentTag.frag`. Its tag is `"v/f"`.
  - `(VertexShader C18083h, FragmentShader C18061Pl, tag)`.

  The class links the program and throws `ShaderCompileError("Error linking shader program '<tag>': …")` on failure. It provides `attrib(name)` (throws if the attribute is missing), `optionalAttrib`, `uniform`, `optionalUniform`, `useProgram` and `release`. Attribute and uniform locations are cached in maps (`jadx/sources/p484z/l3D.java:30-125`). **Confirmed.**
- **Program cache**: `GLResources.mUb(KClass)` (`jadx/sources/p087IB/C1390z.java:649-701`) lazily creates one instance per program class and context. It knows 20 classes and throws `UnsupportedOperationException` for any other class. The effect programs (`EffectShaderProgram (p484z/C18072Y5)`) are separate. They are built from `VisualEffect` sources and covered in doc 09 and doc 16. **Confirmed.**
- Accessor helpers are in `ProgramAccessors (p484z/AbstractC18055Mf)`:

  | Method | Program |
  |---|---|
  | `m85573n` | checker |
  | `m85574nr` | external-OES |
  | `m85575rl` | grid |
  | `m85576t` | plain textured quad |

### 1.2 Program classes and the files they use

| Program class (obf) | Role | Vertex file | Fragment file | Uniforms and attributes set from Java | Call sites |
|---|---|---|---|---|---|
| `SolidProgram (p484z/o7q)` | Flat color | solid | solid | `transform` (mat4), color; attribute `position` | Registered only; no direct `mUb` caller found (**Inferred**: used through the interface or dead code) |
| `CheckerProgram (p484z/C18056Ml)` | Transparency checkerboard | solid | checker | `transform`, `color_a`, `color_b`, `oneOverCheckSize` (1/size), `offsetScale` (vec4); attribute `position` | `AbstractC18055Mf.m85573n` |
| `GridProgram (p484z/C18086iF)` | Editor grid overlay | tex2d | grid | `color`, `grid_spacing`, `grid_offset`, `line_width`, `pixel_scale`; attributes `position`, `texcoord` | `AbstractC18055Mf.m85575rl` |
| `PointsProgram (p484z/C18058O)` | Round point sprites | points | points | `transform` (optional), `color`; attributes `position`, `pointSize` | `WzY/C3473P.java:1008` (layer drawer, point overlays) |
| `TexProgram (p484z/kO4)` | Textured quad with alpha | tex2d | tex2d | `texture`=0, `alpha` | `AbstractC18055Mf.m85576t`, `WzY/C3473P.java:1142`, export and thumbnails |
| `ExternalTexProgram (p484z/C18084hQ)` | Video frames from `SurfaceTexture` | tex2d_ext | tex2d_ext | `texture`, `alpha`, `texTransform` (the SurfaceTexture matrix) | `AbstractC18055Mf.m85574nr` (video decode, doc 19) |
| `CheckerInProgram (p484z/C18046Fl)` | Composites content over the scene background plus a checker | tex2d | tex2d_checker_in | `texture`, `alpha`, `color` (background), `color_a`, `color_b`, `oneOverCheckSize` | `WzY/C3473P.java:1589`, check size 25 |
| `CheckerOutProgram (p484z/C18065R6)` | Paints the background and checker only where the content is transparent | tex2d | tex2d_checker_out | same as checker-in | `WzY/C3473P.java:1579`, used when the target has no alpha |
| `TexSolidProgram (p484z/C18041B)` | Tints a bitmap or mask with a solid color | tex2d | tex2d_solid | `texture`, `alpha`, `color` | `WzY/C3473P.java:1144`, `NestedSceneElementTypeImpl.java:392` |
| `GradientProgram (p484z/AbstractC18060P)`, abstract: `C18106yg` linear, `LEl` radial, `QaP` sweep | Gradient fill with no source texture | tex2d | grad_linear / grad_radial / grad_sweep | `color_start`, `color_end`, `start`, `end` | `WzY/C3473P.java:1825-1832` (shape gradient fill). Colors are premultiplied and multiplied by opacity in Java. |
| `TexGradientProgram (p484z/AbstractC18089m)`, abstract: `C18094pO` linear, `gnv` radial, `FKk` sweep | Gradient applied "atop" a texture | tex2d | tex2d_grad_linear / _radial / _sweep | `texture`, `alpha`, `color_start`, `color_end`, `start`, `end` | `WzY/C3473P.java:1128-1135` (bitmap layers with gradient fill) |
| `TexGradLinear (p484z/RzR)`, `TexGradRadial (p484z/C18095pq)`, `TexGradSweep (p484z/xuv)` | The same three fragment shaders as standalone classes | tex2d | tex2d_grad_* | same as above | `NestedSceneElementTypeImpl.java:379-386` (gradient fill of a nested scene) |
| `TexInvertProgram (p484z/qYU)` | RGB invert, alpha forced to 1 | tex2d | tex2d_invert | `texture` | No caller found (**Inferred**: unused) |
| `TexMaskProgram (p484z/RGN)` | Outputs `color * tex.a` | tex2d | tex2d_mask | `texture`, `color` | No caller found (**Inferred**: unused) |

All rows are **Confirmed** from the constructor `super(loader, …)` calls (for example `jadx/sources/p484z/C18056Ml.java:16`, `C18086iF.java:18`, `C18084hQ.java:17`) and from the registry in `C1390z.mUb`. They are not confirmed from string references in the shaders.

### 1.3 Per-file reference (26 files)

Every file starts with `#version 100` (GLSL ES 1.00). Fragment shaders use `mediump`, except `grid.frag`, which uses `highp`.

| File | Kind | Inputs | Behavior | Used by |
|---|---|---|---|---|
| `solid.vert` | vertex | attribute `position` (vec4); uniform `transform` (mat4) | `gl_Position = position * transform`. This is row-vector order: the matrix is uploaded untransposed and multiplied on the right. | o7q, C18056Ml |
| `solid.frag` | fragment | uniform `color` | Outputs `color`. | o7q |
| `checker.frag` | fragment | `color_a`, `color_b`, `oneOverCheckSize`, `offsetScale` (xy offset, zw scale) | Builds a checker cell index from `gl_FragCoord` plus offset, times 1/size, times scale. Mixes between the two colors. | C18056Ml |
| `points.vert` | vertex | attributes `position`, `pointSize`; uniform `transform` | Same transform as `solid.vert`. Sets `gl_PointSize`. | C18058O |
| `points.frag` | fragment | `color` | Soft round dot: radial falloff from `gl_PointCoord` through `smoothstep(0, 0.3, …)`. | C18058O |
| `tex2d.vert` | vertex | attributes `position`, `texcoord`; varying `st` | Pass-through. There is no matrix; the geometry is transformed on the CPU first (`p484z/UGc.m85609gh` in `WzY/C3473P.java:1124`). **Inferred.** | most programs |
| `tex2d.frag` | fragment | `texture`, `alpha`, `st` | `texture2D * alpha` (premultiplied). | kO4 |
| `tex2d_ext.vert` | vertex | attributes `position`, `texcoord`; uniform `texTransform` | `st = (texcoord, 0, 1) * texTransform`. | C18084hQ |
| `tex2d_ext.frag` | fragment | `samplerExternalOES texture`, `alpha` | Requires `GL_OES_EGL_image_external`. Output is the sample times `alpha`. | C18084hQ |
| `tex2d_solid.frag` | fragment | `texture`, `alpha`, `color` | Source-atop: `(src*dst.a + dst*(1-src.a)*(1,1,1,dst.a))*alpha`, where src is the color and dst is the texture. | C18041B |
| `tex2d_mask.frag` | fragment | `texture`, `color` | `color * tex.a`. | RGN |
| `tex2d_invert.frag` | fragment | `texture` | `(1-r, 1-g, 1-b, 1)`. | qYU |
| `tex2d_checker_in.frag` | fragment | `texture`, `alpha`, `color`, `color_a`, `color_b`, `oneOverCheckSize` | Checker from screen coordinates. src = `color + checker*(1-color.a)`, then the same source-atop as `tex2d_solid`. | C18046Fl |
| `tex2d_checker_out.frag` | fragment | same as checker-in | The same src, composited with inverted dst alpha. It fills only where the content is transparent. | C18065R6 |
| `grid.frag` | fragment | `color`, `grid_spacing`, `grid_offset`, `pixel_scale`, `line_width`, `st` | Distance to the nearest grid line from `fract`. Coverage is `clamp(1-(t-lw/spacing)/(pixel_scale/spacing))`, which gives anti-aliased lines about one pixel wide. Earlier versions are left commented out in the file. | C18086iF |
| `grad_linear.frag` | fragment | `color_start`, `color_end`, `start`, `end`, `st` | Projects `st` onto the segment start to end, clamped to [0,1]. `f = smoothstep(0,1,t)`, so the ramp is eased, not linear. | C18106yg |
| `grad_radial.frag` | fragment | same | `f = smoothstep(0,1, dist(st,start)/dist(end,start))`. | LEl |
| `grad_sweep.frag` | fragment | same | `f = mod((atan(xy)-atan(end-start)) + 6.28, 6.28)/6.28`. Angles use `atan(x,y)`, with x and y swapped. | QaP |
| `tex2d_grad_linear.frag` | fragment | texture, alpha, gradient uniforms | Linear gradient color, then source-atop over the texture. | C18094pO, RzR |
| `tex2d_grad_radial.frag` | fragment | same | Radial version of the above. | gnv, C18095pq |
| `tex2d_grad_sweep.frag` | fragment | same | Sweep version, but the mapping is `f = ((a-b)+3.14)/6.28` with no `mod`. This is a 180 degree phase difference from `grad_sweep.frag`. | FKk, xuv |
| `grad_tex2d_linear.frag` | fragment | gradient uniforms, `texture`, `alpha` | Same math as `tex2d_grad_linear`. | **None.** No class refers to `grad_tex2d*`. |
| `grad_tex2d_radial.frag` | fragment | gradient uniforms; uses `texture` and `alpha` without declaring them | Would not compile on a strict GLSL ES compiler. | **None** (orphan) |
| `grad_tex2d_sweep.frag` | fragment | same defect | Orphan. | **None** |
| `nanovg_base.vert` | vertex | uniform `viewSize`; attributes `vertex`, `tcoord`; varyings `ftcoord`, `fpos` | NanoVG GL2 vertex shader: pixel space to NDC with a Y flip. | Not loaded from Java |
| `nanovg_base.frag` | fragment | `frag[11]` vec4 uniform array (scissor and paint matrices, inner and outer colors, extent, radius, feather, stroke mult and threshold, texType, type), `tex` | Stock NanoVG fragment shader with four paint types: 0 gradient (rounded-box SDF), 1 image, 2 stencil fill, 3 textured triangles. Includes the scissor mask and an optional `EDGE_AA` stroke mask. | Not loaded from Java |

- About the `nanovg_base` files: `NanoVGWrapper.newInstance()` takes no shader source (`jadx/sources/com/alightcreative/nanovg/NanoVGWrapper.java:46`). `libalight-nanovg.so` contains the strings `viewSize` and `Shader %s/%s error:`, which suggests it compiles a shader it carries inside the library. The asset copies look like reference copies or leftovers. **Inferred.** See doc 17.
- Mod hook: `p438s/C16854` sets extra optional uniforms on programs right before textured draws. The decoded names are `acUltraSrcKind`, `acUltraSrc`, `acUltraBufToQuad`, `acUltraQuadToSrc` and `acUltraSrcAlpha` (`jadx/sources/p438s/C16854.java:179-215`). The hook is called just before `kO4.render` (`WzY/C3473P.java:1141`). None of the 26 stock shaders declare these uniforms, so `optionalUniform` returns -1 for them. They target mod effect shaders. **Confirmed** for the call; the purpose is covered in doc 24.

---

## 2. Live shapes (`assets/shapes`)

### 2.1 Load flow

```mermaid
sequenceDiagram
  participant Caller
  participant LSK as LiveShapeKt
  participant T as thread "liveShapesLoader"
  participant P as LiveShapeParserKt
  participant V8 as LiveShapeScriptKt (V8)
  Caller->>LSK: getLiveShapes() / liveShapeById(id)
  LSK->>T: initLiveShapes(ctx,"shapes") (once, AtomicBoolean)
  T->>T: assets.list("shapes"), each *.xml via C18708.m88045
  T->>P: liveShapeFromXml(text)
  T->>T: duplicate-id check, @am:string/ validation via getIdentifier
  T->>LSK: loadedLiveShapes[id]=shape; latch.countDown()
  T->>V8: getShapeOutline(shape) for each (warm cache)
  LSK-->>Caller: await latch, sorted by liveShapeSortOrder (unknown ids = 1000)
```

- `initLiveShapes` (`jadx/sources/com/alightcreative/app/motion/scene/liveshape/LiveShapeKt.java:98`) starts the `liveShapesLoader` thread. `loadLiveShapes` (`:141`) does the following. **Confirmed.**
  - It parses every `*.xml` file in `assets/shapes`.
  - A repeated id throws `Duplicate LiveShape id`.
  - It collects strings from the shape `name`, any `StaticText` params, the param labels and the selector choice labels. Every string that starts with `@am:string/` (`APP_STRING_PREFIX`, `:42`) must resolve through `Resources.getIdentifier(name.drop(11), "string", pkg)`. Otherwise it throws `Missing strings in shape …` (`:215`).
  - After loading, it precomputes each shape's outline with `getShapeOutline`.
- The display order is the `liveShapeSortOrder` list (`:46`): circle, pie, rect, roundrect, poly, star, plus, multifoil, line, arc, arrow, wideline, triangle, quad, penta, callout.roundrect. The `line` entry is stored as a mod-obfuscated constant that `com/pairip/StartupLauncher.java:708` sets to `com.alightcreative.shapes.line`. Shapes that are not in the list (moon, teardrop, stamp, testshape) get index 1000 and sort after the others. **Confirmed.**

### 2.2 XML schema

Parsed by `LiveShapeParserKt` (`jadx/sources/com/alightcreative/app/motion/scene/liveshape/LiveShapeParserKt.java:89-691`). The result is `LiveShape(id, name, params, strings, scripts, handles, deprecated)`. **Confirmed.**

| Element | Attributes | Rules |
|---|---|---|
| `<shape>` (root) | `id` (required; reverse-DNS such as `com.alightcreative.shapes.star`), `name` (defaults to `id`; usually `@am:string/shape_*`), `deprecated` (bool, default false) | A missing `id` throws `<shape> element missing 'id' attribute`. |
| `<params>` | n/a | At most one. Its children are parsed by the shared `UserParamParserKt.readUserParams` (`:657`), the same parameter grammar as effects (doc 09). Shapes use `slider`, `spinner`, `point` and `switch`. |
| `<strings>` | n/a | Optional; at most one. It is a localized string table parsed by `StringsBlockParser (p092Iy/AbstractC1501w6).m5647O` (`:120`). The default is an empty table. No shipped shape uses it. |
| `<handle>` | `id` (required), `param` (required; the param it edits), `type` (required: `x`, `y`, `xy`, `radius`, `angle`, `axis`), `invert` (a string that contains `x` and/or `y`), `lock-ratio` (bool), `style` (`round` default, or `square`), `icon` (`none` default, `dot`, `grip`, `arrow`, `hollow-arrow`, `hollow-dot`) | Errors: `<handle> must have 'id'`, `must have target 'param'`, `must have 'type'`. The error text for `type` lists only five values, but `axis` is also accepted. |
| `<script lang="js">` | `lang` | Zero or more. Each is parsed by `ACScriptParserKt.readACScript` (`:664`). The body is CDATA JavaScript that runs in V8 (Javet). |
| Anything else | n/a | Skipped. |

Enums:

| Enum | Values | Source |
|---|---|---|
| `ShapeHandleType` | X, Y, XY, Angle, Radius, Axis | `ShapeHandleType.java` |
| `ShapeHandleStyle` | Round, Square | `ShapeHandleStyle.java` |
| `ShapeHandleIcon` | None, Dot, HollowDot, Grip, HollowArrow, Arrow | `ShapeHandleIcon.java` |

`isDirectional` is true for X, Y and XY (`LiveShapeKt.java:127`). **Confirmed.**

**Script contract.** `LiveShapeScriptKt` calls these global functions. **Confirmed**; doc 15 has the details.

- `getPath(params)` (`LiveShapeScriptKt.java:572`, `:616`) returns an array of path nodes. Each node is one of:
  - `[x, y]`, a corner point;
  - `{p:[x,y], in:[x,y], out:[x,y]}`, a point with optional Bezier control points (`in` and `out` are absolute positions);
  - `{closed: bool}`, a flag that closes the path.

  The result becomes a `CompoundCubicBSpline`. Coordinates are relative to the shape center, with y pointing down.
- `getHandles(params)` (`:285`, `:433`) returns an object keyed by handle id. Each value is either `[x,y]`, a `{x,y}` point object, or `{x, y, axis:[dx,dy]}` for `axis` handles, where `axis` is the drag direction.
- `params` holds the user parameter values at the current time. Points are `{x,y}` objects. The global `AM` object is installed in the script environment (`:700`).
- Helper functions can be defined freely; for example, `arc` and `pie` define `createArc`, `createSmallArc` and `posMod`. `arc.xml` includes an arc-to-Bezier routine with a CC-BY 3.0 attribution comment.

### 2.3 Shape inventory (20 files)

Parameter notation: `kind:id(default; min..max)`. "Std box handles" means the eight handles e/w/n/s/se/ne/sw/nw on `size`: X or Y types for the edges, XY with `lock-ratio` for the corners, and `invert` set by quadrant.

| File | id (`com.alightcreative.shapes.` + …) | Name string | Params | Handles | Script functions |
|---|---|---|---|---|---|
| arc.xml | `arc` | `shape_arc` | spinner:startAngle(0; ±3600, angle), spinner:endAngle(90; ±3600, angle), spinner:radius(100; 0..2000), switch:closed(false) | r→radius/radius; s→startAngle/angle/square; e→endAngle/angle/square | getHandles, getPath, createArc, createSmallArc, posMod |
| arrow.xml | `arrow` | `shape_arrow` | point:start(0,0), point:end(250,-250), spinner:lineWidth(40), headWidth(120), headLength(130) (0..2000) | s,e→xy; lw,hw,hl→axis/square | getHandles, getPath |
| calloutrr.xml | `callout.roundrect` | `shape_callout` | point:size(100,100; min 1,1, type size), point:tail(-50,150; offset), spinner:cornerRadius(25), tailWidth(40) | r→cornerRadius/x/square; std box handles; t→tail/xy; tw→tailWidth/axis/square | getHandles, getPath |
| circle.xml | `circle` | `shape_circle` | point:size(100,100; size) | std box handles | getHandles, getPath |
| line.xml | `line` | `shape_line` | point:p1(-100,100), point:p2(100,-100) | p1, p2 → xy | getHandles, getPath |
| moon.xml | `moon` | `shape_moon` | spinner:radius(100), spinner:offset(250; 0..1000) | r→radius/radius; o→offset/x/square | getHandles, getPath |
| multifoil.xml | `multifoil` | `shape_multifoil` | slider:pointCount(5; 3..32, integer), spinner:outerRadius(100), innerRadius(50), offsetAngle(0; angle) | in, out → radius; a → angle | getHandles, getPath |
| penta.xml | `penta` | `shape_penta` | point:p1..p5, switch:closed(true) | p1..p5 → xy | getHandles, getPath |
| pie.xml | `pie` | `shape_pie` | spinner:startAngle(45), endAngle(90), radius(100) | r→radius/radius/round; s, e → angle/square | getHandles, getPath, createArc, createSmallArc, posMod |
| plus.xml | `plus` | `shape_plus` | point:size(100,100), spinner:stemSize(50) | std box handles; ss→stemSize/x/square | getHandles, getPath |
| poly.xml | `poly` | `shape_poly` | slider:sideCount(6; 3..32), spinner:radius(100), offsetAngle(0) | r→radius; a→angle | getHandles, getPath |
| quad.xml | `quad` | `shape_quad` | point:p1..p4, switch:closed(true) | p1..p4 → xy | getHandles, getPath |
| rect.xml | `rect` | `shape_rect` | point:size(100,100) | std box handles | getHandles, getPath |
| roundrect.xml | `roundrect` | `shape_roundrect` | point:size(100,100), spinner:cornerRadius(25) | r→cornerRadius/x/square; std box handles | getHandles, getPath |
| stamp.xml | `stamp` | `shape_stamp` | point:size(150,150), spinner:cornerRadius(5), perforationSize(40; 0..500), perforationSpacing(20; 0..500) | r→cornerRadius/x/square; std box handles | getHandles, getPath |
| star.xml | `star` | `shape_star` | slider:pointCount(5; 3..32), spinner:outerRadius(100), innerRadius(50), offsetAngle(0) | in, out → radius; a → angle (icon grip) | getHandles, getPath |
| teardrop.xml | `teardrop` | `shape_teardrop` | spinner:radius(100), tail(200; 0..5000), squeeze(2.5; 1..10), tailWidth(0; 0..100) | radius→x; tail→y (invert y) | getHandles, getPath |
| testshape.xml | `testshape` | (none; `deprecated="true"`) | point:size(100,100), switch:test(false) (literal label "TEST") | sizeHandle→xy; e→x; s→y | getHandles, getPath |
| triangle.xml | `triangle` | `shape_triangle` | point:p1(-100,100), p2(0,-100), p3(100,100), switch:closed(true) | p1..p3 → xy | getHandles, getPath |
| wideline.xml | `wideline` | `shape_wideline` | point:start(0,0), point:end(250,-250), spinner:lineWidth(40) | s, e → xy; lw → axis/square | getHandles, getPath |

All 20 files have exactly one `<script lang="js">`. None has `<strings>`. Parameter labels use `@am:string/effect_param_*`; for example, the arc's closed switch uses `effect_param_closed`. Round corners use the Bezier constant 0.552228474 (`roundrect.xml`). **Confirmed** from `apktool/assets/shapes/*.xml`.

---

## 3. Fonts

### 3.1 Font catalog `res/raw/fontdb.json` (raw id 0x7f13000b, 67 KB)

Structure: `{"fonts": { "<Family Name>": { "c": int, "s": [int], "v": [int], "f"?: {"<variantCode>": "<url>"} } }}`

| Key | Meaning | Value domain (counted) |
|---|---|---|
| (map key) | Google Fonts family name | 884 families, starting with Roboto, Open Sans, Lato, Montserrat… |
| `c` | Category, matched against `FontCategory (p347gP/EnumC14577w6)` ids | 1 sans-serif (255), 2 serif (181), 3 display (296), 4 handwriting (135), 5 monospace (17). The enum also has imported=100 and favorite=110, which are runtime-only. |
| `s` | Script subsets, matched against `FontSubset (p347gP/EnumC14570Xo)` ids | 1 latin (859), 2 latin-ext (524), 12 sinhala, 13 greek, 14 hebrew, 15 cyrillic-ext, 16 cyrillic, 17 greek-ext, 18 vietnamese, 19 devanagari, 20 arabic, 21 khmer, 22 tamil, 23 thai, 24 bengali, 25 gujarati, 26 oriya, 27 malayalam, 28 gurmukhi, 29 kannada, 30 telugu, 31 korean, 32 japanese, 33 myanmar. Each subset has a mod-renamed display string, 0x7f1407a7 to 0x7f1407be. |
| `v` | Variant codes | `weight = (v % 10) * 100`, `italic = v > 9`. For example 4 is Regular 400, 14 is Italic 400, 7 is Bold 700. The most common codes are 4 (878 families), 7 (283) and 14 (142). |
| `f` | Optional map from variant code to a direct TTF URL | Present for 83 families, mostly ones the Downloadable Fonts provider did not serve, such as Roboto Condensed, Nanum Gothic and M PLUS 1p. URLs are `http://fonts.gstatic.com/s/<family>/v<N>/<hash>.ttf`. |

The parser is `FontManager.m51635g` (`jadx/sources/com/alightcreative/app/motion/fonts/CN3.java:486-570`). It reads the file with Moshi into `FontDbJson (fonts/C7983n)` and `FontDbEntry (fonts/C7982j)` and maps each family to `AMFontInfo (p347gP/C14573j)(family, category, subsets, variants, source=GoogleFontsSource (p347gP/C14576qz))`. Each variant becomes `FontVariant (p347gP/C14572eO)(weight, italic, downloadUri?)`. Lookups are strict: an unknown `c` or `s` id throws "Array contains no element matching". It then scans imported fonts and counts down the latch. **Confirmed.**

### 3.2 Typeface resolution and the font CDN

```mermaid
flowchart TD
  R[AMTypeface string] -->|googlefonts?name=F&weight=W&italic=1<br/>or com.google.android.gms.fonts?...| G
  R -->|imported?name=file.ttf| I[userfonts/ dir]
  R -->|systemfonts?name=...| S[system font]
  G{variant.downloadUri?} -->|yes, from fontdb 'f'| D[Volley GET -> files/dlfonts/Family_Weight[_Italic].ttf<br/>Typeface.createFromFile]
  G -->|no| P[FontsContractCompat FontRequest<br/>authority com.google.android.gms.fonts<br/>query name=F&weight=W[&italic=1]&besteffort=true]
```

- `AMTypeface (fonts/C7984w6)` is a font plus a variant. Its string form is `googlefonts?name=<F>&weight=<W>[&italic=1]` or `imported?name=<file>` (`C7984w6.java:320-328`). The parser also accepts the prefixes `com.google.android.gms.fonts`, `systemfonts` and `imported`. A missing weight defaults to 400 (a borrowed `Sdk…CONCURRENT_PLAYBACK_UNSUPPORTED_VALUE` constant equal to 400, `com/vungle/ads/internal/protos/Sdk.java:1234`). The default typeface is the non-imported Roboto entry (`CN3.java:690`). **Confirmed.**
- Loading (`CN3.m51634fD`, `:406`):
  1. If the variant has a URL, download it with `FontDownloadRequest (fonts/Wre)` (Volley) into `files/dlfonts/` (`HI0/afx.java:67`). The file name is the display name with spaces replaced by `_`, plus `.ttf`. Typefaces are cached in a `WeakReference` map.
  2. Otherwise, if the source is Google Fonts, send a `FontRequest` to the `com.google.android.gms.fonts` provider (package `com.google.android.gms`, certificates `R.array.com_google_android_gms_fonts_certs`) on a "Typeface Loader" handler thread.
  3. Imported fonts load from `files/userfonts/<file>` (`HI0/afx.java:346`). Only `.ttf` and `.otf` extensions are listed (`CN3.java:286`).

  Errors are `AMTypefaceError` subclasses: "Network error", "Imported font missing", "Imported font not valid TTF or OTF file", "Google API returned FONT_NOT_FOUND / …", and `AMMissingTypefaceError`. **Confirmed.**
- Display name: `CN3.m51631az(family, weight, italic)` (`:367`) maps weights to names:

  | Weight | Name |
  |---|---|
  | 100 | Thin |
  | 200 | Extra Light |
  | 300 | Light |
  | 400 | Regular |
  | 500 | Medium |
  | 600 | Semi Bold |
  | 700 | Bold |
  | 800 | Extra Bold |
  | 900 | Black |

  Italic variants get an `" Italic"` suffix. This name is also the thumbnail key.
- `network_security_config.xml` allows cleartext traffic only to `fonts.gstatic.com`, because the `f` URLs use `http://`. **Confirmed** (`apktool/res/xml/network_security_config.xml`).
- `com/alightcreative/ttfparser/` contains only `MalformedFontFileException`. The parser classes were inlined or merged by R8. **Inferred.** Imported-font validation shows up only as `Typeface.createFromFile` failing.

### 3.3 Font thumbnails (`assets/fontthumb`, 232 WebP files, about 940 KB)

- File name: `<Display Name>.webp`, for example "Montserrat Bold Italic.webp". The images are VP8 WebP, about 347x79, a rendering of the family name in that face. They cover 27 popular families: Arimo, Fira Sans, Lato, Lora, Merriweather, Montserrat, Muli, Nanum Gothic, Noto Sans, Nunito, Open Sans, Open Sans Condensed, Oswald, PT Sans, PT Sans Narrow, PT Serif, Playfair Display, Poppins, Raleway, Roboto, Roboto Condensed, Roboto Mono, Roboto Slab, Slabo 27px, Source Sans Pro, Titillium Web, Ubuntu. **Confirmed.**
- Lookup, in the font browser row binder (`jadx/sources/com/alightcreative/app/motion/activities/C7977zP.java:379-382`):
  1. Try to open `fontthumb/<name>.webp`. If that works, use `asset:///fontthumb/<name>.webp`.
  2. On `IOException`, fall back to the CDN at `https://alight-fonts.firebaseapp.com/appdata/fontthumbs/20180905A/webp/<name>.webp`. The image loads through Fresco `SimpleDraweeView`.
  3. Imported fonts get no thumbnail. The row renders the name with the real typeface instead.

  **Confirmed.**

### 3.4 Bundled UI fonts (`res/font`, 17 TTF files)

Hind (bold, light, medium, regular, semibold), Roboto (bold, medium, medium_numbers, regular), Source Serif Pro (bold, regular, semibold) and Space Grotesk (bold, light, medium, regular, semibold). These are app UI typography for Compose and XML, not user-selectable text fonts. **Inferred.**

---

## 4. Device capability DB (`assets/data/device_capabilities.csv`)

| Property | Value |
|---|---|
| Rows | 3474. No header row. All keys are unique. |
| Columns (positional, names from code) | `device_hash, maxLayers720, maxLayers1080, maxLayers1440, maxLayers2160, maxRes` (`jadx/sources/p358j/C15139Xo.java:82`; the `maxLayers1440` name is a pairip constant, `com/pairip/StartupLauncher.java:629`) |
| `device_hash` | 7 lowercase hex characters |
| `maxLayers*` | -1, 0, 1, 2, 3 or 4. This is how many simultaneous video layers the device can decode at that resolution. -1 means unsupported. Distribution for 720: 4 (2767), 3 (524), 2 (83), 1 (56), 0 (39), -1 (5). For 2160: -1 (2239), 4 (739), others smaller. |
| `maxRes` | 720 (8 rows), 1080 (1582), 1440 (649), 2160 (1235) |

**Key hash** (`C15139Xo.m76213n`, `:17-52`), **Confirmed**:

```text
key = lower(hex(SHA1(UTF8(upper_ROOT(replace(Build.PRODUCT + ":" + Build.BOARD, ',', '-'))))))[0:7]
```

`SHA1` is `HashUtils.m4505az (HI0/gnv)` (`jadx/sources/HI0/gnv.java:121`). The lookup is a linear scan of the lines. On a malformed row it logs `CapabilityCheck: Capability DB issue at line=…` and keeps going.

**Use** (`p358j/C15139Xo.m76216rl`, `p358j/C15137Ml.mo76211n`), **Confirmed**:

1. A database hit only counts if the current time is after `1647600000000` ms (2022-03-18). A hit writes these preferences in `persist/C7987j`:
   - `maxLayers720/1080/1440/2160` and `maxRes`;
   - `maxResWithVideo`, derived as the highest resolution with `maxLayers > 0` (2160, 1440, 1080, 720, else 540) by `DeviceCapsRecord (p358j/C15145qz).m76230J2`;
   - `deviceCapsCheckSource="Database"`, `deviceCapsCheckVer=4`, plus Crashlytics custom keys.
2. On a miss, `CodecCapabilityTest (p358j/C15140aC)` runs a codec benchmark with a progress dialog, on a background thread. It probes AVC and HEVC encoder and decoder max heights and decodes N layers at each resolution, then logs the `device_caps_check` analytics. It allows at most 3 attempts.
3. After 3 failed attempts it falls back to a guess: 720 gets 1 layer, 1080 gets 0, 1440 and 2160 get -1, `maxRes=1080`, `maxResWithVideo=720`, and it logs the `device_caps_check_bypass` event.

Codec-test internals live in `p017C6/` (doc 19 and doc 20).

---

## 5. Resampler coefficient tables (`unknown/*_qual_coeffs.txt`)

| File | Lines | First line (increment) | Coefficients | libsamplerate table |
|---|---|---|---|---|
| `low_qual_coeffs.txt` | 2464 | 128 | 2463 | `fastest_coeffs` (SRC_SINC_FASTEST) |
| `mid_qual_coeffs.txt` | 22438 | 491 | 22437 | `mid_qual_coeffs` (SRC_SINC_MEDIUM_QUALITY) |
| `high_qual_coeffs.txt` | 340239 | 2381 | 340238 | `high_qual_coeffs` (SRC_SINC_BEST_QUALITY) |

- Format: line 1 is the integer `increment`. Each following line is one float, the half of a windowed-sinc filter starting at about 0.83, 0.92 or 0.97 and decaying to `0.0`. **Confirmed.** These match libsamplerate's `fastest_coeffs.h`, `mid_qual_coeffs.h` and `high_qual_coeffs.h` (BSD-2), including the increments 128, 491 and 2381. **Inferred** from the shape and counts.
- The files sit at the APK root, outside `assets/`, which is why apktool put them in `unknown/`. They load through `ClassLoader.getResource(name)` (`jadx/sources/Mgn/I28.java:66-80`, `SincCoeffTable.Companion.m7878O`). Each of the three tables is lazily loaded into `I28(increment, float[])` (`:30-50`, `:106-117`). **Confirmed.**
- They are used by the Kotlin port of libsamplerate (`com/libsamplerate_kotlin`, obfuscated to `Mgn/`). `SincResampler (Mgn/AbstractC2245qz)` has `sinc_mono/stereo/quad/hex_vari_process` and `sinc_copy`. The converter types are `Mgn/EnumC2244o`:

  | Value | Id |
  |---|---|
  | SRC_SINC_BEST_QUALITY | 0 |
  | SRC_SINC_MEDIUM_QUALITY | 1 |
  | SRC_SINC_FASTEST | 2 |
  | SRC_ZERO_ORDER_HOLD | 3 |
  | SRC_LINEAR | 4 |

  The user-facing choice is `AudioResamplerType (Mgn/EnumC2242j)` with values Neighbor, Linear, SincLow, SincMid and SincHigh. It is stored in the `audioResamplerType` preference (dev settings, `res/xml/dev_preferences.xml`) and used by the audio decoder: `p029Di/C0530vd.java:306` builds `Mgn/C2247s4` from it. **Confirmed.** Doc 19 covers the rest.

---

## 6. Miscellaneous assets

| Asset | Format | Used by | Notes |
|---|---|---|---|
| `assets/hometab/beta_anim.xml` (10.8 KB) | Alight Motion project XML (`<scene>`), exported 2018-05-22 from a DEV build. 1920x1080, 30 fps, 10.8 s. It contains `shape`, `text`, `embedScene`, `effect`, `gradient`, `kf` (with `cubicBezier` easing) and `path d="…"` elements. | **No reference found** in Java, strings or native libraries. | A legacy home-tab demo animation. It is a useful old-format sample for the importer (doc 07). **Inferred:** orphaned. |
| `assets/crisper/mnt.js` (30.6 KB) | Minified JS. `scriptVersion()` returns `"8.10.0"`. It defines a flow DSL with types paywall, ad, survey, popup, unlock_pro_features and navigate. | `CrisperBootstrap (td9/I28)`: if remote config gives no script, it loads `crisper/mnt.js` through `AssetTextReader (xAo/iwV)` (`jadx/sources/td9/I28.java:138`). It then posts a JSON context (`session_number`, `install_date_timestamp`, `settings`, …). | Monetization flow engine. Doc 22 has the deep dive. |
| `assets/almo_jump.gif` (600x600 GIF89a, 166 KB) | Animated mascot | `TemplateUtils.m51963S` (`jadx/sources/com/alightcreative/app/motion/templates/AbstractC8193Ml.java:153-158`) returns `file:///android_asset/almo_jump.gif` as the thumbnail for the template tag `"For You"` (`Template.java:58`). | **Confirmed.** |
| `assets/dexopt/baseline.prof` (15 KB, magic `pro\0` version `010`) and `baseline.profm` (magic `prm\0` version `002`) | ART baseline profile and its metadata | ProfileInstaller (AndroidX) at install | Build artifact. A rebuild should generate its own. |
| `res/raw/fontdb.json` | see section 3.1 | `CN3` | |
| `res/raw/confetti.json` | Lottie v4.8.0, 60 fps, 120 frames, 375x550 | `PaywallCompose (Zd1/AbstractC3779Z)` | Paywall celebration |
| `res/raw/playful_d_paywall_star.json` | Lottie 5.12.1, 1500x1500, 360 frames | `Zd1/AbstractC3779Z` | Paywall mascot star |
| `res/raw/playful_b_entrance_star.json`, `playful_b_shuffle_star.json`, `playful_c_opening_star_{c,l,r}.json` | Lottie 5.12.1, 1500x1500, 60 fps, 240 to 360 frames | `PlayfulStarAnimations (p165R5/I28)`, used by `OnboardingActivity` and `p165R5/AbstractC2823Ml` | Onboarding and intro star animations |
| `res/raw/lottie_loading_spinner.json` | Lottie 5.5.5, 300x150 | `p022D/I28` (Compose), `Dj7/AbstractC0595u` | Loading indicator |
| `res/raw/preset_star.json`, `preset_import_complete_popup.json` | Lottie 4.8.0 | No `R.raw` reference found outside `R.java` | **Inferred:** unused, or referenced through a mod-hidden constant |
| `res/raw/omsdk_v1_5_3.js`, `omsdk_v1_5_7.js`, `omid_session_client_v1_5_7.js`, `applovin_consent_flow_unified_cmp.json`, `com_android_billingclient_*`, `firebase_*_keep.xml`, `keep.xml` | Third-party SDK files | Ad SDKs (IAB OM SDK), AppLovin CMP, Play Billing, Firebase | Not app logic |
| Raw videos: `am_50_slide_1..5`, `new_camera_01`, `new_layer_parenting_02`, `new_view_options_03`, `onboarding_{effects,focus,motion,transitions,users_light}_v01`, `t_{add,adjust,animation,export}_720`, `t_next_{blending,easingcurve_2,effect_2,element,masking}_720` (22 ids, 0x7f130000 to 0x7f130029) | `.mp4` and `.webm`, declared in `res/values/raws.xml` | What's-new pager (`p182TX/AbstractC3156Ml`), onboarding (`p178T/AbstractC3084n`), tutorials (`p103KC/nKK`, `p103KC/ys8`) | **The files are missing from the APK.** See Roadblocks. |
| `unknown/kotlin/*`, `unknown/META-INF/*` | Kotlin builtins and metadata | Kotlin reflection | Not app logic |

The code also refers to bundled assets that are not in this APK: `samplemedia/<name>.webp` and `samplemedia_thumbs/<name>.webp` (`jadx/sources/kPg/fuX.java:75`, `:131`). **Confirmed** missing.

---

## 7. Android resources (`res/`)

### 7.1 Inventory

| Type | Count (`public.xml`) | Files on disk | Notes |
|---|---|---|---|
| string | 3310 (default locale) | `values/strings.xml` | 2366 are mod-renamed (`APKTOOL_RENAMED_0x7f14xxxx`). 944 keep readable names; see 7.3. |
| layout | 442 | 441 in `layout/`, plus `layout-land` (4), `layout-sw600dp` (4), `layout-v26` (2), `layout-watch` (2), `layout-ldrtl` (1) | All names are mod-renamed. |
| drawable | 1659 | 2204 files across 31 `drawable*` folders. `drawable/` has 1318 files (1302 XML vectors or selectors, 8 PNG, 5 WebP, 2 GIF, 1 JPG). | All names are mod-renamed. |
| color | 1328 | `color/` 220, `color-night` 3, `color-v31` 32 | All names are mod-renamed. |
| id | 2303 | n/a | |
| style | 1367 | n/a | |
| attr | 1690 | n/a | |
| dimen | 1237 | n/a | |
| anim, animator, interpolator | 71, 44, 18 | | |
| menu | 8 | names kept: `audiobrowser_sidemenu`, `fontbrowser_sidemenu`, `mediabrowser_sidemenu`, `scenebrowser_sidemenu`, `project_list_sidemenu`, `menu_project_list`, plus two AppLovin debugger menus | |
| navigation | 1 | `nav_graph_secret_menu_lib` | |
| raw | 42 ids | 20 files present | 22 videos are missing (section 6) |
| font | 17 | section 3.4 | |
| xml | 8 | 7.4 | |
| plurals, arrays, integers, bools | 48, 21, 78, 9 | | |
| mipmap | 3 | launcher icons in 5 densities plus anydpi-v26 | |

### 7.2 Locales

There are 105 `values-*` folders. 73 of them are locale folders that contain `strings.xml`. The other 32 are configuration qualifiers: `h320dp-port`, `h360dp-land`, `h480dp-land`, `h550dp-port`, `h580dp`, `h650dp`, `h720dp`, `hdpi`, `land`, `large`, `ldrtl`, `long`, `night`, `port`, `small`, `sw360dp`, `sw380dp`, `sw600dp`, `v25` to `v31`, `v34`, `w320dp-land`, `w360dp-port`, `w400dp-port`, `w600dp-land`, `watch`, `xlarge`.

Locales, with their string counts. Locales with roughly 2700 to 3140 strings are full app translations. The rest are mostly SDK-only overlays.

| Group | Locales |
|---|---|
| Full app translations | ar 3131, in 3133 (with `id` 22), ms 3131, th 3130, vi 3130, es 3138, pt-rBR 3014, zh-rCN 3087, zh-rTW 3096, de-rDE 2681, fr-rFR 2681, it-rIT 2681, ja-rJP 2682, ko-rKR 2685, ru-rRU 2682, tr-rTR 2681, hi-rIN 2719 |
| SDK and partial overlays | b+es+419 164, b+zh+Hant+TW 38, de 458, de-rAT 89, de-rCH 89, en 8, en-rAU 268, en-rCA 218, en-rGB 387, en-rIE 89, en-rIN 268, en-rSG 89, en-rXC 128, en-rZA 89, es-rAR/BO/CL/CO/CR/DO/EC/GT/HN/MX/NI/PA/PE/PR/PY/SV/UY/VE 89 each, es-rES 23, es-rUS 383, et 294, fi 407, fr 458, fr-rCA 317, fr-rCH 89, hi 412, hu 406, it 450, ja 458, ko 458, nl 450, pl 407, pt 335, pt-rPT 406, ru 450, sv 407, tr 450, uk 397, zh 141, zh-rHK 414, zh-rMO 8 |

`res/xml/splits0.xml` lists the language config splits of the original App Bundle (`config.af`, `config.am`, …). The modded APK is a merged universal build. **Confirmed.**

### 7.3 String key groups (944 readable names)

| Prefix | Count | Purpose |
|---|---|---|
| `effect_param_*` | 479 | Labels for effect and shape parameters (`@am:string/effect_param_*` in XML) |
| `effect_section_*` | 13 | Section headers in the effect parameter panel |
| other `effect_*` | about 398 | Effect names and descriptions (for example `effect_chromatic*`, `effect_boxblur*`) |
| `shape_*` | 19 | Live-shape names; every shape except testshape |
| `fxcat_other` | 1 | The only effect-category string that kept its name. The other `fxcat_*` strings were renamed. **Inferred** from how few there are. |
| `common_google_play_services_*` | 15 | Google Play Services |
| other (`google_*`, `firebase_*`, `fui_*`, `gcm_*`, `default_*`, `project_*`, `quality_*`, `importing_*`, `angle_*`, crashlytics mapping ids) | about 18 | SDK and miscellaneous |

The `effect_*` and `shape_*` names had to survive because the effect and shape XMLs resolve them by name at runtime through `getIdentifier` (`LiveShapeKt.java:210`; doc 09). Strings looked up only through `R.string` ids were renamed. **Inferred.**

### 7.4 `res/xml`

| File | Content |
|---|---|
| `preferences.xml` | User settings screen with keys `com.alightcreative.motion.{controlpadAccel, grayTheme, lowQualityPreview, recentMediaSize, thumbBounds, watermark}` and the button `prefbutton.clearExportCache`. It uses 4 SwitchPreference, 2 ListPreference and 1 Preference. |
| `dev_preferences.xml` | 37 developer keys: `acDevMode`, `demoMode`, `experimentalEffects`, `experimentalFeatures`, `simulateUpload`, `stagingFeed`, `feedIgnorePubDate`, `acctTestMode`, `iaptest`, `iapSimulateBadToken`, `iapPrompt*`, `useTestAds`, `useInterstitialVideoTestAds`, `showDiagnosticInfo`, reset actions (privacy, review, element-new, one-time popups, app data), `reloadRemoteConfig`, `firebaseIID`, `disableRenderPerformanceTrace`, `testEEA`, `useFirebaseEmulator`/`firebaseEmulatorAddress`, `addInstall3_5`/`3_10_3`, `clearInstallHistory`, `audioResamplerType`, `exportEffectDocTemplates`. Some keys use the misspelled prefix `com.alightcretive.motion.` and a rebuild must keep that spelling. |
| `file_paths.xml` | FileProvider cache paths: `share/`, `export/`, `debug/` |
| `image_share_filepaths.xml` | `files/image_provider/` |
| `network_security_config.xml` | Cleartext allowed only for `fonts.gstatic.com` and its subdomains |
| `ad_services_config.xml`, `com_android_billingclient_phenotype.xml` | SDK configuration |
| `splits0.xml` | Language split map (7.2) |

### 7.5 XML layouts compared with Compose

- XML layouts make up most of the UI: 441 base layouts, bound through the ViewBinding package `SJ0/`. The most used widgets are TextView (579), LinearLayout (337), ImageButton (260), ImageView (254), ConstraintLayout (246), RecyclerView (59), Fresco `SimpleDraweeView` (29) and the custom `com.alightcreative.widget.ValueSpinner` (16). **Confirmed.**
- 5 layouts host a `ComposeView` (0x7f0d0022, 0x7f0d0033, 0x7f0d0036, 0x7f0d0194, 0x7f0d01ad). 16 non-AndroidX classes create a `ComposeView` in code, for example `D3C/C0398Ml` on the home screen and `Dj7/C0593s4`.
- Full-Compose activities, which call `setContent`: EditProfileActivity, SurveyActivity, QAsActivity, RedeemTokensActivity, CreatorRewardListActivity, ImportActivity, StackedOffersPaywallActivity, PaywallActivity and OnboardingActivity.
- XML activities and dialogs, which call `setContentView` (18 files): ExportPreviewActivity, DeviceMismatchNoticeActivity, ColorPickerActivity, SettingsActivity, DevSettingsActivity, FontBrowserActivity, AudioBrowserActivity, MediaBrowser, MainActivity, ManageAccountActivity, NewFeaturePagerActivity, SaveToStorageActivity, TutorialActivity, ElementDownloadActivity and others. EditActivity's setup is behind PairIP (doc 11).

  **Confirmed** by grep.

---

## Rebuild notes

- **Shaders**: keep the 20 program variants as small GLSL ES 1.00 or GLSL 3 programs. Keep:
  - the premultiplied-alpha convention;
  - the source-atop formula `(src*dst.a + dst*(1-src.a)*(1,1,1,dst.a))*alpha`;
  - the eased gradients: linear and radial apply `smoothstep`;
  - the two sweep conventions: the plain fill wraps with `mod` from the start-to-end angle, while the texture fill uses a +π offset with no wrap. Saved projects render differently if this is changed.

  Use `atan(x, y)` with the arguments swapped as the originals do. Checkerboard cells are 25 px in screen space. Drop the `grad_tex2d_*` orphans. A cache per context keyed by program type is enough. For a modern stack, consider one uber-shader or Skia/Impeller, but check the gradient math against the originals.
- **EGL**: an offscreen ES2 pbuffer context with RGBA8, depth 24 (fallback 16) and stencil 8. Export needs `EGL_RECORDABLE_ANDROID`.
- **Live shapes**: the XML plus JS contract (`getPath`, `getHandles`; node forms `[x,y]`, `{p,in,out}` and `{closed}`; handle types and `invert`/`lock-ratio`) is the persistence boundary. Projects store a shape id and parameter values (doc 07). Keep the ids and parameter ids exactly. A rebuild may evaluate the scripts with QuickJS or Hermes instead of V8. Keep the load-time validation that every `@am:string/` key exists.
- **Fonts**: projects store `googlefonts?name=…&weight=…[&italic=1]`. Keep that format and the code scheme (`weight/100 + 10*italic`). Ship an updated catalog; the 2018-era gstatic URLs in `f` may be stale. Prefer HTTPS and drop the cleartext exception. Thumbnails can be generated at build time instead of downloaded from the `alight-fonts.firebaseapp.com` CDN.
- **Device capabilities**: keep the key derivation (SHA-1 of `PRODUCT:BOARD`, upper-cased, commas replaced, first 7 hex characters) if the existing CSV is reused. Otherwise use the live codec benchmark with the same output fields, including the derived `maxResWithVideo`.
- **Audio resampling**: use upstream libsamplerate (BSD-2) or its tables directly instead of parsing text files.
- **Resources**: the original resource names are lost. Rebuild strings from the translated `values-*` content by id, and use the effect and shape string names that survived.

## Open questions

1. Is `nanovg_base.*` loaded by the native library at runtime, for example through `AAssetManager`? The strings suggest an embedded copy. A Ghidra pass on `libalight-nanovg.so` would settle this (doc 17).
2. Are `SolidProgram (o7q)`, `TexInvertProgram (qYU)` and `TexMaskProgram (RGN)` really unused, or are they reached through `InterfaceC18049KH` default methods or PairIP-stubbed code such as EditActivity?
3. Who consumes `hometab/beta_anim.xml`, `preset_star.json` and `preset_import_complete_popup.json`? Nothing in readable code does. They may be referenced from PairIP VM bytecode or mod-hidden constants.
4. Where were the 22 tutorial and onboarding videos and the `samplemedia/` assets in the original distribution: a Play asset pack, a removed split, or something the mod stripped?
5. What are the exact semantics of `maxLayers` = 0 compared with -1? The likely reading is 0 = still images only and -1 = resolution unsupported. **Inferred.**
6. What is the full original list of `fxcat_*` category strings? Only `fxcat_other` kept its name.
