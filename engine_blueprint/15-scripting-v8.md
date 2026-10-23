# 15. Scripting on V8 (Javet): effect scripts, built-in scripts, live-shape scripts

## Scope & sources

This document specifies the scripting layer of the scene engine:

- the `<script>` model (`ACScript`, `ACScriptType`, `ACScriptParserKt`);
- the per-element script executor (`ScriptExecutorKt.runScripts`), its `ScriptGroup` passes, its caches and the `animate(env, el, p, pprev)` contract;
- the `AM` host object exposed to JavaScript;
- the four built-in ("external") scripts implemented in Kotlin (`scripting/builtin/`);
- the live-shape script contract (`getPath`, `getHandles`) in `LiveShapeScriptKt`;
- the Javet integration: one dedicated thread plus one `V8Runtime` per script owner (`JSWrapper (p085I/Dsr)`), the per-call value scope (`V8Scope (p085I/C1366n)`), timeouts, errors and memory.

It does not repeat the XML grammar of effects ([09 §7](09-effects-xml-format.md)) or live shapes ([10 §2.2](10-other-assets.md)), the `LiveShapeRef` model ([05 §6.10](05-scene-model.md)), or Javet loading at startup ([03](03-startup-and-di.md), native lib table). Crisper, the Bending Spoons JS rules engine (`CrisperImpl (kuA/C15851Ml)`), is documented in [22-account-iap-monetization.md](22-account-iap-monetization.md). §9 explains how it relates to scene scripting.

Paths are relative to `analysis/ultra-motion-6.6.6/`. Main sources:

| Area | Files |
|---|---|
| Script model and parser | `jadx/sources/com/alightcreative/app/motion/scene/scripting/{ACScript,ACScriptType,ACScriptParserKt,ScriptGroup,ScriptEnv,ScriptArguments}.java` |
| Executor and `AM` API | `jadx/sources/com/alightcreative/app/motion/scene/scripting/ScriptExecutorKt.java` |
| Built-ins | `jadx/sources/com/alightcreative/app/motion/scene/scripting/builtin/{GrowPartsKt,ShakePartsKt,MoveAlongPathKt,MorphPathKt}.java` |
| Live shapes | `jadx/sources/com/alightcreative/app/motion/scene/liveshape/{LiveShapeScriptKt,LiveShapeKt,LiveShapeParserKt,ShapeHandle,PositionedShapeHandle,HInfo,ShapeInstanceDesc}.java` |
| JS thread and helpers | `jadx/sources/p085I/{Dsr,C1366n,AbstractC1364aC}.java` |
| Callers | `jadx/sources/com/alightcreative/app/motion/scene/rendering/SceneElementRenderingKt.java`, `.../scene/{CameraElementKt,LayerParentingKt,SceneElementKt,SceneHolderImpl,ShapeElementTypeImpl}.java`, `jadx/sources/p482yc/{C17896Ew,C17909Ji}.java` |
| Javet | `jadx/sources/com/caoccao/javet/**`, `apktool/lib/{arm64-v8a,armeabi-v7a}/libjavet-v8-android.v.4.1.4.so` |
| Script assets | `apktool/assets/effects/*.xml` (43 plaintext effects with `<script>`), `apktool/assets/shapes/*.xml` (20 shapes) |

**PairIP stubs.** None of the files in scope declare `native` methods (grep over `scene/scripting/**`, `scene/liveshape/*`, `p085I/*`, `SimplexNoiseKt`). The only mod-level indirection is that the JS entry-point name `"animate"` is a string constant, `QiDPjiOCZHDS.WuptSDjtwVauTfC` (`jadx/sources/androidx/media3/exoplayer/hls/offline/Oqje/QiDPjiOCZHDS.java:30`). It is assigned in `com/pairip/StartupLauncher.java:1106`. **Confirmed.**

---

## 1. Architecture at a glance

```mermaid
flowchart LR
  subgraph XML["Asset XML"]
    FX["effects/*.xml &lt;script&gt;"]
    SH["shapes/*.xml &lt;script lang=js&gt;"]
  end
  FX -->|readACScript| ACS["ACScript(source,type)"]
  SH -->|readACScript| ACS
  ACS --> VE["VisualEffect.scripts"]
  ACS --> LS["LiveShape.scripts"]
  R["Renderer / hit-test / bounds / parenting"] -->|runScripts(el,t,...,group)| EX["ScriptExecutorKt"]
  EX -->|External| BI["builtin/*Kt (Kotlin)"]
  EX -->|JS| W1["JSWrapper 'effect:&lt;id&gt;'<br/>(thread + V8Runtime)"]
  SE["Shape render / handles / editor"] -->|getShapeOutline / getShapeHandles| LSS["LiveShapeScriptKt"]
  LSS --> W2["JSWrapper 'liveShape:&lt;id&gt;'<br/>(thread + V8Runtime)"]
  W1 & W2 --> V8H["V8Host.getV8Instance() → libjavet-v8-android 4.1.4"]
```

| Concept | Kotlin/Java | Role | Conf |
|---|---|---|---|
| `ACScript` | data class `(source: String, type: ACScriptType)` (`jadx/sources/com/alightcreative/app/motion/scene/scripting/ACScript.java:11-21`) | One `<script>` element. `source` holds the JS text for `JS`, or the full external id (`com.alightcreative.script.X`) for `External`. | C |
| `ACScriptType` | enum `JS`, `External` (`.../scripting/ACScriptType.java:9-11`) | | C |
| `ScriptGroup` | enum `All`, `BeforeRepeat`, `ShaderCoop`, `AfterRepeat` (`.../scripting/ScriptGroup.java:9-13`) | Selects which effects' scripts run in a pass (§4.2). | C |
| `ScriptEnv` | class (`.../scripting/ScriptEnv.java:14-86`) | Execution context handed to built-ins. | C |
| `ScriptArguments` | data class (`.../scripting/ScriptArguments.java:13-27`) | Memo key of `runScriptsCache`. | C |
| `JSWrapper (p085I/Dsr)` | `jadx/sources/p085I/Dsr.java:26-163` | Dedicated JS thread owning one `V8Runtime`. Used **only** by scene scripting. | C |
| `V8Scope (p085I/C1366n)` | `jadx/sources/p085I/C1366n.java:16-82` | Per-call factory for V8 objects/arrays that closes them all after the call. | C |
| `V8Convert (p085I/AbstractC1364aC)` | `jadx/sources/p085I/AbstractC1364aC.java:22-170` | Vector/color ↔ V8 object converters; global call counter. | C |

---

## 2. Script sources

### 2.1 Parsing `<script>` (`ACScriptParserKt.readACScript`)

`jadx/sources/com/alightcreative/app/motion/scene/scripting/ACScriptParserKt.java:16-35`. **Confirmed.**

1. `require(START_TAG, ns, "script")`.
2. If the `external` attribute is non-blank (`RedirectEvent.f93246h == "external"`, `jadx/sources/com/safedk/android/analytics/events/RedirectEvent.java:42`), skip the element body (`XmlHelpers (HI0/YzO).m4437J2`) and return `ACScript(external, External)`. `lang` is ignored.
3. Otherwise `lang` is required (`"<script> element missing 'lang' attribute"`). Only `"js"` is accepted, and the body text is read with `HI0/YzO.m4438O` (`jadx/sources/HI0/YzO.java:31-49`). Any other value throws `"Unrecognized <script> language, '<lang>'"`.
4. Text reading quirk: if the body has several text/CDATA chunks, they are joined with `" '"` (`YzO.java:43-45`). All shipped scripts use a single CDATA block, so this never triggers. **Confirmed.**

The parser is shared by effects (`VisualEffect.scripts`, [09 §7](09-effects-xml-format.md)) and live shapes (`LiveShapeParserKt.java:664`, [10 §2.2](10-other-assets.md)).

### 2.2 Inventory in assets

| Source | Count | Notes |
|---|---|---|
| Effects with `lang="js"` | 38 plaintext files (37 define `animate`) | Signatures: `animate(env,el,p)` (34), `animate(env,el,param)` (1), `animate(env,el,p,pprev)` (2: `textprogress.xml`, `textrand.xml`). Counted with `grep` over `apktool/assets/effects`. |
| Effects with `external=` | 6: `grow-parts`, `shake-parts`, `morph-path`, `move-along-path`, `move-along-path2`, `move-along-path3` | One built-in id each (§6). |
| Live shapes | 20 `apktool/assets/shapes/*.xml` | 20 `getPath` + 20 `getHandles`. |
| Encrypted effects | 510 (R2) | Their script content cannot be inspected statically. **Unknown.** |

`AM` usage across effect and shape assets: `AM.simplexNoise` 29×, `AM.log` 16×, `AM.triangle` 10×. `AM.hsvToRgb` and `AM.rgbToHsv` are never used by shipped plaintext assets. **Confirmed** (grep).

Representative scripts (paraphrased):

| Asset | What it shows |
|---|---|
| `apktool/assets/effects/oscillate.xml` | Reads `env.time * env.duration` (seconds into the clip), `p.freq`, `p.mag`, `p.angle`, `p.type`. Uses `Math.sin` or `AM.triangle`. Adds a delta to `el.transform.location.x/y`, then returns `el`. |
| `apktool/assets/effects/chromakey.xml` | Sets `el.shaderGroups = [1]` when `env.editMode == "eyedropper-drag" && env.selected`, else `[0]`. Switches which shader group renders while the user drags the eyedropper. |
| `apktool/assets/effects/textprogress.xml` | Uses the 4th argument `pprev` to detect whether the visible slice changed since the previous frame (cursor blink). Rewrites `el.text` with `slice()` plus a cursor glyph. |
| `apktool/assets/effects/shake.xml`, `timecode.xml` | Use `env.absTime`. `timecode`/`counter` write `el.text`. |
| `apktool/assets/shapes/star.xml` | `getPath(params)` pushes `[x,y]` corners for `pointCount` outer/inner points, then `{closed:true}`. `getHandles(params)` returns `{in:[x,y], out:[x,y], a:[x,y]}`. |

---

## 3. The `AM` host object

`registerAlightMotionScriptMethods(v8, AM, logtag)` (`jadx/sources/com/alightcreative/app/motion/scene/scripting/ScriptExecutorKt.java:164-225`) binds one anonymous Java object with `@V8Function` methods onto a fresh V8 object. The caller then sets it as global `AM` (`:807` for effects, `jadx/sources/com/alightcreative/app/motion/scene/liveshape/LiveShapeScriptKt.java:700` for shapes). The default `logtag` is `"userScript"` (`ScriptExecutorKt.java:227-232`), but both real callers pass the effect id or shape id. The table below is the **complete** surface. There are no properties. **Confirmed.**

| JS name | JS signature | Java implementation | Semantics |
|---|---|---|---|
| `AM.hsvToRgb` | `(hsv: {h,s,v,a}) → {r,g,b,a}` | `hsvToRgb` (`:171-176`) → `V8Convert.m4829gh` (`jadx/sources/p085I/AbstractC1364aC.java:86-104`) → `ColorKt.toRGB` (`jadx/sources/com/alightcreative/app/motion/scene/ColorKt.java:220-223`) | Missing keys default to `h=s=v=0`, `a=1`. `h` is in degrees (0..360) and `s`, `v` are in 0..1 (Android `Color.HSVToColor`). The output is quantised to 8 bits per channel and returned as floats 0..1. |
| `AM.rgbToHsv` | `(rgb: {r,g,b,a}) → {h,s,v,a}` | `rgbToHsv` (`:187-192`) → `V8Convert.mUb` (`AbstractC1364aC.java:106-124`) → `ColorKt.toHSV` (`ColorKt.java:139-144`) | Missing keys default to `r=g=b=0`, `a=1`. Uses `Color.colorToHSV` (8-bit quantised). |
| `AM.log` | `(s: string) → undefined` | `log` (`:180-183`) | `android.util.Log.i(logtag, s)`. The argument must be a JS string (`V8ValueString`). Other types fail Javet argument conversion. **Inferred.** |
| `AM.simplexNoise` | `(...nums) → number` | `simplexNoiseFun`, bound with `@V8Function(name="simplexNoise")` (`:194-215`) → `SimplexNoiseKt.simplexNoise` (`jadx/sources/com/alightcreative/app/motion/scene/SimplexNoiseKt.java:76`, `:129`, `:237`) | Arity 0 → `0`. Arity 1 → 2-D noise `(x, 0)`. Arity 2, 3, 4 → 2-D, 3-D, 4-D simplex noise. Arity 5 or more → `0`. The output range is about −1..1 (standard simplex). **Inferred.** |
| `AM.triangle` | `(x: number) → number` | `triangle` (`:217-223`) | `abs(((x + 0.75) % 1) − 0.5) * 4 − 1`. This is a triangle wave with period 1 and range −1..1, phased so that `triangle(0) = 0` and it is rising. It uses Java `%`, so for `x < −0.75` the remainder is negative and the result leaves the −1..1 range. A rebuild that wants identical output must keep the truncating modulo. |

The JS objects returned by `hsvToRgb`/`rgbToHsv` are created with `v8.createV8ValueObject()` directly, **not** through `V8Scope`. Their Java handles are therefore never closed explicitly; Javet frees them when the return value is converted or garbage collected. **Inferred.**

Standard ECMAScript built-ins (`Math`, `JSON`, `String.prototype.*`) are available because the runtime is plain V8. There is no Node.js, no `require`, no timers and no DOM. `V8Host.getV8Instance()` is the plain V8 mode, not Node (`jadx/sources/p085I/Dsr.java:125`). **Confirmed.**

---

## 4. Effect script execution (`runScripts`)

### 4.1 Entry points and parameters

| Overload | Lines | Behaviour |
|---|---|---|
| `runScripts(el, time, frame, fphs, scene, prevFrameTf, prevFrameTime=time, renderMode=null, editMode=0, selected=false, runGroup=All)` | `ScriptExecutorKt.java:234-251` (defaults `:264-281`) | Memoised (§4.5). Calls `runScriptsInternal`. |
| `runScripts(el, time, scene, renderMode=null, editMode=0, selected=false, runGroup=All)` | `:253-262` (defaults `:283-297`) | Derives the remaining inputs. `sceneMs = sceneTime(el, time)` (`SceneElementKt.java:1567-1570`). `frame = sceneMs * fphs / 100000`. `prevFrameTime = fractionalTime(el, sceneMs − 100000/fphs)`, which is one frame earlier in normalised time (`SceneElementKt.java:503-506`). `prevFrameTf = el.transform.valueAtTime(prevFrameTime)`. |

`time` is the element's **normalised local time** (0 at `startTime`, 1 at `endTime`). This follows from `absTime = startTime + duration * time` (`:522`) and from assets that use `env.time * env.duration` to get seconds. **Confirmed.**

`fphs` is frames per hundred seconds ([05](05-scene-model.md)). `editMode` is an Android view id of the current edit tool, or 0.

### 4.2 Pass structure: `ScriptGroup`

`runScriptsInternal` (`ScriptExecutorKt.java:303-435`) walks `SceneElementKt.getVisualEffectsInOrder(el)` (`SceneElementKt.java:1300`). It tracks `afterRepeat`, which becomes true at the first effect whose id is `com.alightcreative.effects.repeat` and stays true (`:319`). **Confirmed.**

| Rule (evaluated per effect ref) | Lines | Conf |
|---|---|---|
| If `afterRepeat` and group is `BeforeRepeat`, **return** the element as modified so far. | `:320-322` | C |
| Skip the effect if any of these hold: (group is `AfterRepeat` and not `afterRepeat`); `ref.hidden`; the effect id is unknown; `effect.scripts` is empty; the effect has shader groups and the group is not `ShaderCoop`/`All`; the effect has no shader groups and the group is `ShaderCoop`. | `:323-327` | **Confirmed (smali)**: every skip branches to `:goto_3` → `:goto_8`, which restores the loop registers and jumps back to the iterator head `:goto_0`. So the skip is a **`continue`**, not a `break`; the JADX `break; break;` is an artefact. The same holds for "no JS script in the effect" and for the end of the JS dispatch. Only the `BeforeRepeat` early exit jumps to `:goto_9` (return). `apktool/smali_classes6/com/alightcreative/app/motion/scene/scripting/ScriptExecutorKt.smali:682-761, 937, 1084-1121` |
| For each `External` script: dispatch on the id (§6) and replace the working element with the result. An unknown id throws `UnsupportedOperationException`. | `:328-382` | C |
| If any script of the effect is `JS`: get or create the `JSWrapper` `"effect:<effectId>"` (§7) and call `animate` **once** for this effect (§5). | `:384-423` | C |

Which group each effect kind runs in:

| Effect kind | `All` | `BeforeRepeat` | `ShaderCoop` | `AfterRepeat` |
|---|---|---|---|---|
| Script-only (no `<shader>`), before any `repeat` | ✓ | ✓ | – | – |
| Script-only, after a `repeat` | ✓ | – (pass stops) | – | ✓ |
| Script plus shader ("shader co-operating", e.g. `chromakey`, `motionblur*`, `gaussianblur`) | ✓ (if before `repeat`) | – | ✓ (if before `repeat`) | ✓ (if after `repeat`) |

### 4.3 When scripts run (callers × `RenderMode`)

`RenderMode` = `PLAY`, `PAUSE`, `EXPORT`, `THUMB`, `SCENE_THUMB` (`jadx/sources/com/alightcreative/app/motion/scene/rendering/RenderMode.java:10-14`). The executor never gates on `RenderMode`. Scripts run identically in edit/pause, playback, export and thumbnail renders; the mode is only *exposed* to JS as `env.renderMode` (§5.1). A `null` mode, which non-render callers pass, appears as `""`. **Confirmed.**

| Caller | Lines | Group | renderMode / editMode / selected |
|---|---|---|---|
| `renderWithEffectsNoReverseInterpolation`, previous-frame pass: scripts at `prevFrameTime`, `frame−1`, then `applyCameraAndParenting`. Produces the `prevFrameTf` used below. | `jadx/sources/com/alightcreative/app/motion/scene/rendering/SceneElementRenderingKt.java:576-587` | `BeforeRepeat` | from `RenderEnvironment`, real selection |
| Same function, current frame: `runScripts(BeforeRepeat)` → `runScripts(ShaderCoop)` → `renderWithEffectsInternal`. Taken only if the element has a script effect or the camera has `motionblur4` (`:569`, `includesScriptEffects` `:99-111`). | `SceneElementRenderingKt.java:590` | `BeforeRepeat` then `ShaderCoop` | from env. In the `BeforeRepeat` call `prevFrameTime` is defaulted (bit 32), so **`prevFrameTime == time` and `pprev == p`** there. **Confirmed.** |
| `renderWithPostRepeatScripts` (end of the repeat recursion) | `SceneElementRenderingKt.java:612-624`, called from `:727` | `AfterRepeat` | from env |
| Active camera baking | `jadx/sources/com/alightcreative/app/motion/scene/CameraElementKt.java:90` | `BeforeRepeat` (with env) or `All` (without) | env, or defaults |
| Layer parenting: parent at the child's time; docking; initial global position | `jadx/sources/com/alightcreative/app/motion/scene/LayerParentingKt.java:85`, `:471`, `:728` | `All` | `null` / 0 / false |
| `boundsAtTime`, `hitTestAtTime` | `jadx/sources/com/alightcreative/app/motion/scene/SceneElementKt.java:317`, `:1342` | `All` | `null` / 0 / false |
| GPU z-sort | `jadx/sources/com/alightcreative/app/motion/scene/rendering/SceneRenderingKt.java:1192` | `All` | `null` / 0 / false |

The repeat recursion and render order are in [16-rendering-pipeline.md](16-rendering-pipeline.md). Any effect with scripts is "naturally time dependent", which forces per-frame re-render ([09 §7](09-effects-xml-format.md)).

### 4.4 Built-in `ScriptEnv`

`ScriptEnv(scene, time, frame, fphs, prevFrameTf, prevFrameTime, renderMode, editMode, selected, runGroup)` (`ScriptEnv.java:27-44`) is built once per `runScriptsInternal` call (`ScriptExecutorKt.java:310`). Its defaults match `runScripts`. Built-ins read only `scene` and `time`. **Confirmed.**

### 4.5 Caches

| Cache | Key → value | Bound / eviction | Lines | Conf |
|---|---|---|---|---|
| `runScriptsCache` | `ScriptArguments(element, time, frame, fphs, scene, prevFrameTf, prevFrameTime, renderMode, editMode, selected, runGroup)` → resulting `SceneElement` | When size exceeds `RUN_SCRIPT_CACHE_MAX_SIZE = 5000` after an insert, the **whole map is cleared** | `ScriptExecutorKt.java:77-79`, `:239-250`; equality `ScriptArguments.java:152-160` | C |
| `scriptEnvCache` | effect id → `JSWrapper` | Never evicted | `:78`, `:398-410` | C |
| `effectParamsCache` (used to build `p`/`pprev`) | `(KeyableVisualEffectRef, time)` → `Map<String, UserParameterValue>` from `atTimeAccum` | `LruCache(100)` (`C18713.f114255 ^ -437 = 100`) | `jadx/sources/com/alightcreative/app/motion/scene/visualeffect/VisualEffectKt.java:98`, `:1512-1531` | C |

Consequences:

- Script output is **memoised by value**. A script that keeps global state or is otherwise non-deterministic produces the same result for identical inputs until the cache is cleared. Scripts must be pure functions of `(env, el, p, pprev)`. **Inferred.**
- Keys hold the full `Scene` and `SceneElement`. Hashing a key deep-hashes the scene (Kotlin data classes), and up to 5000 scene snapshots can be retained. **Inferred.**
- Both maps are plain `LinkedHashMap` with no synchronisation, yet they are reached from the render thread and from UI-thread callers (hit testing, bounds). This is a latent data race. **Inferred.**

---

## 5. The `animate` contract

Implemented by `runScriptsInternal$lambda$20` (`ScriptExecutorKt.java:468-743`), which runs on the effect's JS thread.

```js
// Called once per effect per runScripts pass:
el = animate(env, el, p, pprev)   // global function defined by the effect's <script>
```

Invocation: `v8.getGlobalObject().invoke("animate", env, el, p, pprev)` (`:558`). `p = userParamsAtTimeForScript(paramsAtTime(ref, time, duration))` and `pprev` is the same at `prevFrameTime`. Extra JS arguments are ignored by the 3-argument scripts.

### 5.1 `env` (read-only by convention; never read back)

Built at `:512-557`. **Confirmed.**

| Field | Type | Value |
|---|---|---|
| `time` | number | Normalised local time `t` (0..1). |
| `prevFrameTime` | number | Normalised time of the previous frame (equals `time` in the `BeforeRepeat` render pass, §4.3). |
| `duration` | number | `(endTime − startTime) / 1000` seconds of the element whose effects are running. |
| `startTime` | number | `el.startTime / 1000` (seconds, scene time). |
| `inTime` | number | `el.inTime / 1000` (seconds; media trim in-point, [05](05-scene-model.md)). |
| `endTime` | number | `el.endTime / 1000`. |
| `frame` | integer | Frame number passed by the caller (render: `overrideFrame`). |
| `fps` | number | `fphs / 100`. |
| `absTime` | number | `startTime/1000 + duration * time` (seconds, scene time). |
| `velocity` | `{x,y}` | `(tf.location − prevFrameTf.location).xy`. `tf` is the element's transform at `time` **before this effect's script ran**. `prevFrameTf` is the caller's previous-frame transform; in render it is post-script and post-camera/parenting. |
| `angularVelocity` | number | `tf.rotation − prevFrameTf.rotation` (degrees per frame). |
| `scaleVelocity` | number | `‖size ∘ tf.scale‖ − ‖size ∘ prevFrameTf.scale‖`, with `size = boundsInScene(el).size` measured before the call (`:411`, `:557`). |
| `editMode` | string | `"eyedropper"` (`R.id.editmode_spoid`), `"eyedropper-drag"` (`R.id.editmode_spoid_drag`), `"none"` (0), else `"other"`. A `null` editMode also maps to `"other"` (`:530-537`). |
| `selected` | boolean | Element directly selected in the editor. |
| `renderMode` | string | `""` (null), `"play"`, `"pause"`, `"export"`, `"thumb"`, `"sceneThumb"` (`:539-556`). |

### 5.2 `el` (input and output)

Built at `:496-511`. These are values **at `time`** of the current working element, after earlier effects in the same pass. **Confirmed.**

| Field | Type | Source | Written back? |
|---|---|---|---|
| `transform.location` | `{x,y,z}` | `tf.location` | Yes: `x,y,z` if all three are present, else `x,y` if both are present (z kept). |
| `transform.scale` | `{x,y}` | `tf.scale` | Yes, if both `x` and `y` are present. |
| `transform.angle` | number | `tf.rotation` (degrees) | Yes. |
| `alpha` | number | `tf.opacity` | Yes. |
| `fillColor` | `{r,g,b,a}` | `fillColor.valueAtTime(time)` | Yes. Missing keys default to `r=g=b=0, a=1`. |
| `text` | string | `el.text.text` | Yes (replaces `StyledText.text` only). |
| `shaderGroups` | `int[]` | Keys of the effect's `shaderGroups` minus the instance's `disabledRenderGroups` | Yes (§5.3). |

`pivot`, `skew`, `size`, `orientation`, the stroke, other effects' parameters and anything else are not exposed and cannot be changed.

### 5.3 Applying the return value (`:558-733`)

The return value is cast to `V8ValueObject`. Returning anything else (`undefined`, a number) raises `ClassCastException` on the JS thread (§7.4). Usually the script mutates and returns the same `el`. Fields are compared with the input and applied only when they differ:

1. Changes to `alpha` and `transform.*` are accumulated into a `Transform` that starts from `tf`. If anything changed, **`el.transform` is replaced by `asKeyable(newTf)`** (`:670-672`; `TransformKt.java:31-34`). Every transform channel then becomes a single static value at `time`, keyframes are dropped for that rendered copy, and `lockAspectRatio` is reset to `false`. The edited project is unaffected; this is a per-frame render copy.
2. `fillColor` → `el.fillColor = keyable(color)` (`:673-692`).
3. `text` → `el.text = text.copy(text = s)` (`:693-702`).
4. `shaderGroups` → `disabled = allShaderGroupKeys − returnedSet`. If this differs, the effect instance in `el.visualEffects[instanceId]` gets `disabledRenderGroups = disabled` (`:703-731`). The shader pipeline then skips those groups ([09](09-effects-xml-format.md), [16](16-rendering-pipeline.md)).

### 5.4 `p` / `pprev`: parameters at time (`userParamsAtTimeForScript`)

`ScriptExecutorKt.java:817-934`. Inputs: `parameterRefs`, which are the instance's values already evaluated by `UserParameterKt.atTimeAccum(values, t, duration, defs)` (`jadx/sources/com/alightcreative/app/motion/scene/userparam/UserParameterKt.java:182-192`), plus the effect's parameter definitions. `atTimeAccum` evaluates keyframes and **integrates `SliderType.RPM` spinners** over time: a constant value is `v * duration * t * 6` degrees, and keyed values are summed in steps (`UserParameterKt.java:1076-1106`). Keyframe evaluation itself is in [06](06-keyframes-easing-animators.md). **Confirmed.**

| `DataType` | JS value (instance value) | JS value when the instance lacks the key (definition default at `t`) |
|---|---|---|
| `FLOAT` | number | `default.floatValue.valueAtTime(t)` |
| `INT` | integer | default int |
| `SOLID_COLOR` | `{r,g,b,a}` | default color at `t` |
| `VEC2` | `{x,y}` | default at `t` |
| `VEC3` | `{x,y,z}` | default at `t` |
| `VEC4` | `{x,y,z,w}` | default at `t` |
| `BOOLEAN` | boolean | default |
| `TEXTURE` | URI string | default URI string or `""` |
| `QUAT`, `STRING`, `NONE` | *omitted* | *omitted* |

Keys are the parameter `id`s from the XML (`p.freq`, `p.mag`). `section`/`tip` parameters carry no value and do not appear.

---

## 6. Built-in ("external") scripts

Dispatch is on the full id string (`ScriptExecutorKt.java:334-380`). All six are plain Kotlin and use no V8. Parameters are read by id from `effectRef.parameters`, evaluated at `scriptEnv.time`; a missing value is 0, `false`, or `(0,0)`. **Confirmed.**

| External id | Effect XML (`apktool/assets/effects/`) | Kotlin | Params |
|---|---|---|---|
| `com.alightcreative.script.growparts` | `grow-parts.xml` | `GrowPartsKt.script_growParts` (`builtin/GrowPartsKt.java:21-53`) | `progress` (spinner), `depth` (slider) |
| `com.alightcreative.script.shakeparts` | `shake-parts.xml` | `ShakePartsKt.script_shakeParts` (`builtin/ShakePartsKt.java:21-53`) | `magnitude`, `evolution` |
| `com.alightcreative.script.movealongpath` | `move-along-path.xml` | `MoveAlongPathKt.script_moveAlongPath` (`builtin/MoveAlongPathKt.java:29-75`) | `progress`, `angle`, `tangent` (switch), `inset`, `offset` (point) |
| `com.alightcreative.script.movealongpath2` | `move-along-path2.xml` | `script_moveAlongPath2` (`:77-124`) | same |
| `com.alightcreative.script.movealongpath3` | `move-along-path3.xml` | `script_moveAlongPath3` (`:126-191`) | same |
| `com.alightcreative.script.morphpath` | `morph-path.xml` | `MorphPathKt.script_morphPath` (`builtin/MorphPathKt.java:37-140`) | `progress` |

The executor passes built-ins the **original** element of the `runScriptsInternal` call, not the working copy, and the result **replaces** the working copy (`objectRef.element`). **Confirmed (smali)**: every built-in call is `invoke-static {v4, v7, v1}` with `v4 = p0` (set at entry and re-set to `p0` on every loop iteration at `:goto_8`), and the result is `iput-object` into the `Ref.ObjectRef` (`apktool/smali_classes6/com/alightcreative/app/motion/scene/scripting/ScriptExecutorKt.smali:575, 900, 1101-1108`). Consequence: within one pass, any change made by an earlier JS effect or an earlier built-in is discarded when a later built-in runs; only the last built-in's result plus any later JS changes survive. The JS lambda, by contrast, reads the working copy (`objectRef`) for bounds and transform (`:1005-1082`), and also receives `p0` as a separate argument. This is real app behaviour, not a decompiler artifact; whether it was intended is **Unknown**.

### 6.1 `growparts`

For each descendant (via `mapChildrenWithDepth`, starting at depth 0) whose depth equals `round(depth)`:

```
s = smoothstep(edge0 = progress*1000, edge1 = (progress+0.1)*1000, x = child.location(t).y)
child.transform = child.transform.scaledBy(s, s)
```

`smoothstep` is `HI0/AbstractC1297vd.m4577rl` (`jadx/sources/HI0/AbstractC1297vd.java:14-17`): clamp, then `x²(3−2x)`. Children at a matching depth whose y lies above the moving band (y below `progress*1000`) collapse to scale 0. Children below the band keep full scale, with a 100-px soft band in between. Other depths are untouched. **Confirmed.**

### 6.2 `shakeparts`

For every descendant whose type has a transform (`ShakePartsKt.java:44-53`), with `loc = child.location(t)`, `k = child.id % 10000` and `d` = depth:

```
dx = simplex3(loc.x, loc.y, 1 + evolution + k) * magnitude
dy = simplex3(loc.x, loc.y, evolution + 812.3417 + k) * magnitude * (d / 10)
child.transform = translatedBy(dx, dy)
```

Vertical displacement scales with nesting depth and is zero at depth 0. This may be unintended, but it is what the code does. **Confirmed.**

### 6.3 `movealongpath` (v1)

1. The path source is the element **immediately before `el` in `scene.elements`** (index − 1). If `el` is first or not found, `el` is returned unchanged (`MoveAlongPathKt.java:53-66`).
2. `path = toPath(getShapeOutline(src, t))`, transformed by `src.transform.valueAtTime(t)`. Note that `t` is `el`'s normalised time, not converted to `src`'s timing. `PathMeasure(path, forceClosed=false)`.
3. `(pos, tan) = getPosTan(length * progress)`. With `n = perpCCw(normalize(tan))`:
   - translation `= (pos − el.location(t)) + n * inset + offset`;
   - rotation delta `= (tangent ? −atan2(tan.x, tan.y) * 57.2958 : 0) + angle`.
4. `el.transform = transform.translatedBy(translation).rotatedBy(rotationDelta)` (`:74`). **Confirmed.**

### 6.4 `movealongpath2`

Same as v1, but the tangent-alignment angle is computed from the normal: `−atan2(n.x, n.y) * 57.2958` (`:118-123`). The result is a 90° different orientation convention. **Confirmed.**

### 6.5 `movealongpath3`

- If `el.parent == null`, return `el` unchanged. The index search before the return is dead code (`:150-161`).
- Otherwise the path source is the **parent layer**, found by id. If the parent is itself an indirect child of `el` (cycle), return `el` (`:178`).
- Time is converted correctly: `sceneTimeFromLocalTime(el, t)` → `parentT = fractionalTime(parent, …)`. The parent is evaluated with `applyLayerParenting(parent, scene, parentT)` before its outline and transform are taken (`:177-182`).
- Translation additionally subtracts `el`'s pivot: `pos − loc − pivot + n*inset + offset`. Rotation as in v2 (`:188`). **Confirmed.**

### 6.6 `morphpath`

`MorphPathKt.java:37-140`. **Confirmed.**

1. The source is the element at index − 1 (as v1). If there is none, return `el`.
2. `A = getShapeOutline(prev, t)` and `B = getShapeOutline(el, t)`, each converted to a closed `PathMeasure`.
3. If `progress < 1e-5`, the outline is `B`. If `progress > 0.999999`, it is `A`. Otherwise:
   - Sample 301 points (`i = 0..300`, constant `C13381d.f93434a = 300`, `jadx/sources/com/safedk/android/internal/C13381d.java:108`) along each path at `i/300 * L`. **Bug:** both are sampled with the length of `A` (`length2 = pathMeasure.getLength()`, `:71`). Android clamps `getPosTan` distance to the path length, so a longer `B` is only partly sampled.
   - Rotate each list so that it starts at the point with the smallest `atan2(x, y)` (arguments swapped relative to the usual `atan2(y, x)`). Rotation is `HI0/rv6.m4567Uo` = `drop(i) + take(i)` (`jadx/sources/HI0/rv6.java:49-52`).
   - Zip the two lists, `mix(B_i, A_i, progress)`, and build one **open** `CubicBSpline` of corner knots.
4. Return `el` with `type = Shape`, `outline = keyable(result)`, and `liveShape = NONE` (the element is no longer a live shape). Coordinates are in each element's local space; transforms are not applied.

---

## 7. Javet runtime management

### 7.1 `JSWrapper (p085I/Dsr)`

`jadx/sources/p085I/Dsr.java`. **Confirmed** unless marked.

| Aspect | Behaviour | Lines |
|---|---|---|
| Construction | `Dsr(debugTag)` starts a non-daemon thread named `"JSWrapper:<tag>"` immediately. Tags are `effect:<effectId>` and `liveShape:<shapeId>`. | `:40-57` |
| Runtime | Lazily created on that thread: `V8Host.getV8Instance().createV8Runtime()` plus a no-op `IJavetPromiseRejectCallback`. The first call loads `libjavet-v8-android.v.4.1.4.so` ([03](03-startup-and-di.md)). | `:43-48`, `:124-133` |
| Work queue | `SynchronousQueue<Function0>`. The thread loops `take().invoke()` while `running`, then `v8.close(false)`. Logs `"[JS] New Runtime"` / `"[JS] Dispose Runtime"` through the lazy logger `XoT/AbstractC3559C`. | `:71-89` |
| Call (`xMQ(timeoutMs, action)`) | Increments a global call counter (`AbstractC1364aC.f5528n`). `put()`s a closure, then busy-waits on a `CountDownLatch` in 10 ms slices. After `timeoutMs` it records **one** `TimeoutException("Timeout awaiting JS (instance=…, tag=…, timeout=…)")` to Crashlytics and **keeps waiting**; there is no cancellation or `terminateExecution`. A `null` result throws `"Attempt to perform operation on terminated JS execution thread"`. | `:135-163` |
| Default timeout | 15000 ms (`mUb` default). `getShapeOutline(LiveShape)` uses 30000 ms. | `:111-116`; `LiveShapeScriptKt.java:536` |
| Per-call scope | The closure creates a `V8Scope(v8)`, runs `action(scope, v8)`, then `scope.close()` (`JavetResourceUtils.safeClose` on every tracked value) and counts down. | `:98-108` (`Dsr.gh`); close = `C1366n.java:52-61` (`nr`: `safeClose(tracked)`, debug log `"[JS] Freed <n> objects"` `:32-34`, `clear()`); tracked allocators `rl` (array) `:64-71`, `t` (object) `:74-81` |
| Shutdown | `running` (`f5524nr`) is never set to `false` anywhere. Wrappers, their threads and their V8 isolates live for the process lifetime. | field `:32`; no writer |

Callers block synchronously, so per effect id (and per shape id) all JS work is serialised on one thread. Different effects run on different threads and isolates, so they cannot share JS state. Because the global object persists, top-level `let`/`var` state survives between calls, but `runScriptsCache` makes relying on it unsafe (§4.5).

Thread count is bounded by the number of distinct scripted effects plus live shapes that have been used (≤ 38 plaintext JS effects + 20 shapes + any encrypted ones). **Inferred.**

### 7.2 Environment setup per effect

The first time an effect is used (`ScriptExecutorKt.java:401-410`, body `:801-815`):

1. Crashlytics breadcrumb `"ScriptExecutor: Set up environment for effect '<id>'"` (`XoT/AbstractC3559C.m13266nr`, `jadx/sources/XoT/AbstractC3559C.java:176-187`).
2. Create `AM` and register its methods (§3). `global.AM = AM`.
3. `executeVoidScript` each script source: `v8.execute(src, new byte[0], new V8ScriptOrigin(), false)` (`:158-162`). There is no code cache and no resource name. An `External` script inside a JS effect throws `NotImplementedError`.

The live-shape setup `makeScriptEnv` (`LiveShapeScriptKt.java:654-722`) is identical except for the tag and logger lines.

### 7.3 Value marshalling helpers (`V8Convert (p085I/AbstractC1364aC)`)

| Method | Direction | Shape |
|---|---|---|
| `m4831nr` / `m4827O` / `m4825J2` | Vector2D/3D/4D → obj | `{x,y}` / `{x,y,z}` / `{x,y,z,w}` |
| `m4832rl` / `mUb` | SolidColor ↔ obj | `{r,g,b,a}` (defaults 0,0,0,1 on read) |
| `m4833t` / `m4829gh` | SolidColorHSV ↔ obj | `{h,s,v,a}` |
| `xMQ` | predicate | Array of length 2 whose elements are both numbers (`V8ValueInteger`/`V8ValueDouble`) |
| `qie` | array → Vector2D | `[x,y]` |
| `m4828Uo` | predicate | `obj[key]` is an array |

(`jadx/sources/p085I/AbstractC1364aC.java:28-170`.)

### 7.4 Errors

| Failure | What happens | Conf |
|---|---|---|
| Syntax error in `<script>` during setup | `JavetCompilationException` thrown inside the JS thread's loop. | C (call path) |
| `animate` missing, throws, or returns a non-object | `JavetException`/`ClassCastException` on the JS thread. | C (no try/catch around `invoke` except `closeFinally`) |
| Any of the above | The exception escapes `Dsr`'s thread body. The thread dies, the latch is never counted down, and the default uncaught-exception handler (Crashlytics) receives it, which on Android normally kills the process. If the process survives, the caller waits forever, with one Crashlytics timeout report after 15 s. There is no user-visible error UI and no fallback rendering. | **Confirmed (smali)** for the code path; the process-kill outcome depends on the installed default handler. `apktool/smali_classes3/I/Dsr.smali` and `I/n.smali` contain **no** `.catch`/`.catchall` directives at all. The thread loop `Uo` (`Dsr.smali:120-164`) is `while (nr) take().invoke()` with no handler. The per-call closure `gh` (`:172-207`) runs `new n(v8)` → `action.invoke(scope, v8)` → store result → `scope.nr()` (close) → `latch.countDown()` straight-line, so a throw skips both the scope close (leaking every tracked `V8Value`) and the `countDown`. The thread is made with `kotlin.concurrent.thread(name="JSWrapper:<tag>")` (mask `0x17`: started, non-daemon, no per-thread handler; `:60-83`). The caller loop `xMQ` (`:283-360`) exits only when `nr` becomes false (never) or the latch fires, so after a JS failure it spins in 10 ms `await`s forever, recording one `TimeoutException` once `timeoutMs` has passed. The only try blocks on the effect path are the `.catchall` handlers in `runScriptsInternal$lambda$20` (`ScriptExecutorKt.smali:1190-3484`), and they are all Kotlin `use {}` `closeFinally` blocks that rethrow (e.g. `:goto_1c`: `throw`, then `AutoCloseableKt.closeFinally`, then `throw`). |
| Runaway script (infinite loop) | Caller blocks indefinitely. The timeout only reports and does not terminate V8. | C |
| Unhandled promise rejection | Swallowed (empty callback, `Dsr.java:93-94`). | C |
| `AM.log` | `Log.i(<effect or shape id>, msg)`; visible only in logcat. | C |

---

## 8. Live-shape scripts (`LiveShapeScriptKt`)

The `LiveShapeRef` model is in [05 §6.10](05-scene-model.md) and the XML in [10 §2.2](10-other-assets.md). This section is the runtime contract.

### 8.1 Public functions

| Function | Lines | Inputs | Output | Caching |
|---|---|---|---|---|
| `getShapeOutline(el, t)` | `LiveShapeScriptKt.java:502-515` | `el.liveShape.paramValues` evaluated by `atTimeAccum(values, t, durationSec, shape.paramsById)` | `CompoundCubicBSpline`. Falls back to `el.outline.valueAtTime(t)` when `liveShape.id == null` or the shape is unknown. | `outlineCache: LruCache<ShapeInstanceDesc(id, paramValuesAtTime), CompoundCubicBSpline>(128)` (`:59`, `:507`) |
| `getShapeOutline(shape)` | `:517-550` | Empty refs, so all definition defaults at t=0 | Default outline (thumbnails, shape picker) | Reads `shapeDefaultOutlineCache` (`:519`), but **nothing ever writes it**, so it is always a miss. Uses a 30 s timeout. |
| `getShapeHandles(el, t)` | `:368-427` | As `getShapeOutline(el, t)` | `List<PositionedShapeHandle>` in shape-local coordinates | None |
| `getDefaultHandles(shape)` | `:204-280` | Definition defaults at t=0 | `List<PositionedShapeHandle>` | Reads `defaultHandlesCache` (`:207`); never written, so always a miss. |

The JS calls happen at `:285` and `:433` (`getHandles`) and at `:572` and `:616` (`getPath`). `params` is built with the same `userParamsAtTimeForScript` as effects (§5.4), so shapes see `{x,y}` points, colors and so on in the same encoding. **Confirmed.**

### 8.2 `getPath(params)` result → `CompoundCubicBSpline`

`compoundCubicBSplineFromScriptResult` / `cubicBSplineFromScriptResult` (`:107-200`). The result must be an array and always yields **one contour**. Each element is handled as follows:

| Element | Effect |
|---|---|
| `[x, y]` (both numbers) | Corner knot `CBKnot(p)`. |
| `{p:[x,y], in?:[x,y], out?:[x,y]}` | Knot with optional in/out control points (`OptionalVector2D.NONE` if missing or malformed). |
| `{closed: bool}` (any object without an array `p`) | Sets the closed flag. **The default is `true`** (`:114`). |
| Anything else (wrong-length arrays, strings) | Ignored. |

### 8.3 `getHandles(params)` result → handles

The result is an object keyed by handle id (`:285-360`, `:433-495`). A value can be `[x,y]`, `{x,y}`, or `{x,y,axis:[dx,dy]}`; other values are ignored. Each `ShapeHandle` declared in the XML (fields `id, paramId, type, invertX, invertY, lockRatio, style, icon`, `jadx/sources/com/alightcreative/app/motion/scene/liveshape/ShapeHandle.java:13-22`) becomes `PositionedShapeHandle(handle, pos, axis)`. If the script returned no entry for the id, `pos = (0,0)`. Axis by type:

| `ShapeHandleType` | Drag axis vector |
|---|---|
| `X` | `(1,0)` |
| `Y` | `(0,1)` |
| `XY` | `(1,1)` |
| `Angle` | `perpCCw(normalize(pos))` (tangent around the origin) |
| `Radius` | `normalize(pos)` (radial) |
| `Axis` | `normalize(axis)` from the script |

(`:245-265`, `:395-415`.) `LiveShapeKt.times(handle, transform)` maps the position through the element matrix and rotates the axis (`LiveShapeKt.java:236-240`). Converting a drag back into a parameter value is editor code ([13](13-property-panels-and-tools.md)). **Inferred** location: `p482yc/C17909Ji`, which calls `getShapeHandles` at `:367` and `:712`.

### 8.4 Callers

| Caller | Purpose |
|---|---|
| `LiveShapeKt.initLiveShapes$lambda$3` (`LiveShapeKt.java:111-125`) | Warms every shape's runtime by calling `getShapeOutline(shape)` on the `liveShapesLoader` thread. This creates 20 JSWrapper threads at startup. |
| `ShapeElementTypeImpl.render` / `renderSelection` (`jadx/sources/com/alightcreative/app/motion/scene/ShapeElementTypeImpl.java:264`, `:446-469`, `:841`, `:871`) | Draw the outline and the handles. |
| `ShapeElementTypeImpl.unserializeElement` (`:1240`) | Computes the outline at t=0 after loading (logged). |
| `SceneHolderImpl.update` (`jadx/sources/com/alightcreative/app/motion/scene/SceneHolderImpl.java:493-498`) | When `liveShape.paramValues` changes, **bakes** `getShapeOutline(el, 0)` into `el.outline`, so the stored outline mirrors the live shape. |
| `SceneElementKt.hitTestAtTime` (`:1345`), built-ins (§6) | Geometry queries. |
| `EditActivity` (`:3229`), `C7627VS` (`:978`), `p482yc/C17896Ew` (`:154`) | Shape picker thumbnails, open/closed check, default handles. |

### 8.5 Live-shape evaluation sequence

```mermaid
sequenceDiagram
  participant R as ShapeElementTypeImpl.render
  participant L as LiveShapeScriptKt
  participant C as outlineCache (LRU 128)
  participant W as JSWrapper "liveShape:<id>"
  participant V as V8 isolate
  R->>L: getShapeOutline(el, t)
  L->>L: atTimeAccum(paramValues, t, dur, defs)
  L->>C: get(ShapeInstanceDesc(id, values))
  alt hit
    C-->>L: CompoundCubicBSpline
  else miss
    L->>W: xMQ(15000, {getPath})
    W->>V: global.getPath(params)
    V-->>W: [[x,y], {p,in,out}, ..., {closed}]
    W-->>L: CompoundCubicBSpline (1 contour)
    L->>C: put
  end
  L-->>R: outline → toPath → draw
```

---

## 9. Relationship to Crisper (shared runtime?)

Crisper creates its own runtime in `CrisperImpl (kuA/C15851Ml).m77520g` (`jadx/sources/kuA/C15851Ml.java:1427-1436`): `V8Host.getV8Instance().createV8Runtime()` plus a promise-reject callback. This mirrors `Dsr.qie`, but Crisper does **not** use `p085I/Dsr`, `C1366n` or `AbstractC1364aC`. A repo-wide grep finds `p085I` referenced only from `ScriptExecutorKt` and `LiveShapeScriptKt`. The only things shared are the process-wide `V8Host` singleton and the native library. **Confirmed.** The glossary groups `p085I/Dsr` with Crisper; it should be read as "scene-scripting JSWrapper". Crisper's threading and API are documented in [22](22-account-iap-monetization.md).

---

## 10. Native library

| File | Size | Version evidence |
|---|---|---|
| `apktool/lib/arm64-v8a/libjavet-v8-android.v.4.1.4.so` | 35,294,592 B | Javet `LIB_VERSION = "4.1.4"` (`jadx/sources/com/caoccao/javet/interop/loader/JavetLibLoader.java:40`). `strings` shows `12.1.285.26` twice, which is likely the embedded V8 version (**Inferred**), and `1.3.0.1-motley`, likely the bundled zlib or Chromium-zlib build tag (**Inferred**). |
| `apktool/lib/armeabi-v7a/libjavet-v8-android.v.4.1.4.so` | 25,023,868 B | Same Javet version. |

The library is stripped. Only its JNI exports are visible (R3). It is the non-i18n V8 flavour (`getV8Instance`, not `getV8I18nInstance`; `jadx/sources/com/caoccao/javet/interop/V8Host.java:255-280`), so `Intl` is presumably unavailable or reduced. **Inferred.**

---

## 11. End-to-end: one effect script evaluation

```mermaid
sequenceDiagram
  participant RE as SceneElementRenderingKt
  participant SX as ScriptExecutorKt.runScripts
  participant MC as runScriptsCache
  participant SI as runScriptsInternal
  participant JW as JSWrapper "effect:<id>" (thread)
  participant V8 as V8Runtime
  RE->>SX: runScripts(el, t, frame, fphs, scene, prevTf, prevT, mode, editMode, sel, group)
  SX->>MC: get(ScriptArguments(...))
  alt cached
    MC-->>SX: SceneElement
  else
    SX->>SI: runScriptsInternal(...)
    loop each visual effect in order (group filter, repeat boundary)
      alt External script
        SI->>SI: builtin/*Kt(el, ref, ScriptEnv) → el'
      else JS script
        opt first use of effect id
          SI->>JW: new Dsr("effect:id") — thread start
          SI->>JW: run(setup): AM=register..., execute(<script>)
          JW->>V8: createV8Runtime (lazy), execute sources
        end
        SI->>JW: xMQ(15000, animateCall) (blocks caller)
        JW->>V8: build env, el, p(t), pprev(prevT) via V8Scope
        JW->>V8: global.animate(env, el, p, pprev)
        V8-->>JW: returned el object
        JW->>JW: diff alpha/transform/fillColor/text/shaderGroups → el'
        JW->>JW: V8Scope.close() (free handles), latch.countDown()
        JW-->>SI: Unit (el' in ObjectRef)
      end
    end
    SI-->>SX: el'
    SX->>MC: put; clear() if size > 5000
  end
  SX-->>RE: el' (rendered with effects/shaders)
```

---

## Rebuild notes

Behaviour a reimplementation must preserve for project compatibility:

- **The JS API surface is frozen by the assets:** `animate(env, el, p, pprev)` with the exact field names and units in §5 (normalised `time`, seconds for `duration`/`absTime`, degrees for `angle`, 0..1 colors, `shaderGroups` as an int array). Also `getPath`/`getHandles` with the node grammar in §8.2–8.3, including **`closed` defaulting to true**, and `AM.{simplexNoise, triangle, log, hsvToRgb, rgbToHsv}` with the same arity rules and the truncating-modulo `triangle`. The simplex implementation must match `SimplexNoiseKt` bit-for-bit if shake/wiggle effects are to look identical.
- **Pass semantics:** `ScriptGroup` filtering, the `repeat` boundary, script+shader effects running in `ShaderCoop`, and `BeforeRepeat` receiving `prevFrameTime == time`. Script output applies to a per-frame copy, and transforms are flattened to static values.
- **Parameter evaluation:** `atTimeAccum`, including RPM integration and definition defaults for missing keys.
- **Built-ins:** reproduce the algorithms in §6, quirks included: the source is the element at index − 1 for v1/v2/morph; morph uses `A`'s length for both samplings, swapped `atan2`, and an open spline; the shake `dy` is scaled by depth/10. Fixing them changes the look of existing projects.

Suggested modern approach:

- Use one embedded engine (QuickJS or V8 via a thin binding) and a **pool of contexts keyed by script owner**, on a single worker or a small fixed pool. Use real timeouts (`TerminateExecution` or an interrupt handler) and catch exceptions per call. On failure, log once per effect, render the element unscripted, and surface a non-fatal badge in the editor.
- Precompile each script once and cache bytecode or code cache per asset hash.
- Replace the unsynchronised 5000-entry clear-all map with a bounded LRU keyed by a cheap hash (element id + revision + time + group + mode). Keep the "scripts must be pure" contract explicit.
- Close runtimes when projects close or under memory pressure. Do not spawn a permanent thread per effect id.
- Keep built-ins native (Kotlin/Rust), with path sampling done on the engine's own path type.

## Open questions

1. ~~Does the decompiled `break` in `runScriptsInternal` mean "continue"? Do built-ins receive the original element?~~ Resolved from smali: yes to both (§4.2, §6).
2. Do any of the 510 encrypted effects contain scripts, and do they use APIs or `env`/`el` fields beyond those listed? The executor exposes nothing more, so new fields are impossible, but external ids could differ (unknown ids throw).
3. What is the exact V8 version and build flags of `libjavet-v8-android.v.4.1.4.so`? Is `12.1.285.26` the engine version, and is `Intl` present?
4. Process behaviour on a JS exception: does the app install a custom uncaught-exception handler that keeps the process alive? If so, a broken script hangs the render thread forever.
5. `shapeDefaultOutlineCache` and `defaultHandlesCache` are read but never populated. Is that a regression in this build or an artifact of the mod?
6. Is the reverse mapping from a handle drag to a parameter value (invert, lockRatio, axis projection) in `p482yc/C17909Ji` or elsewhere? It is left to [13](13-property-panels-and-tools.md).
