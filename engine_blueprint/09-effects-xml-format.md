# 09 · Visual effect XML format, parameters, shader contract and catalog

## Scope & sources

This document specifies the **visual effect definition format** (`assets/effects/*.xml`), how it is loaded, validated and gated, how every user parameter type is parsed and bound to GLSL, the GLSL contract (built-in uniforms, varyings and helper functions that the engine wraps around effect shaders), multi-pass and iteration semantics, scripts, presets, thumbnails, and a full catalog of the 301 plaintext effects. The 510 mod-encrypted effects are listed by name only.

Primary sources (paths relative to `analysis/ultra-motion-6.6.6/`):

| Area | Source |
|---|---|
| Effect XML parser | `jadx/sources/com/alightcreative/app/motion/scene/visualeffect/VisualEffectParserKt.java` |
| Loader, registry, presets, signature | `jadx/sources/com/alightcreative/app/motion/scene/visualeffect/VisualEffectKt.java` |
| Model classes | `visualeffect/{VisualEffect,ShaderInfo,ShaderGroup,ShaderType,ShaderPrecision,EffectRenderPass,EffectAffinity,EffectPreset,EffectPresetTiming,EffectType,PresetInfo,VisualEffectRef,KeyableVisualEffectRef,EffectDigestKt}.java` |
| Parameter parser | `jadx/sources/com/alightcreative/app/motion/scene/userparam/UserParamParserKt.java` |
| Parameter model / evaluation / serialization | `userparam/{UserParameter,UserParameterKt,UserParameterValue,KeyableUserParameterValue,ChoiceInfo,DataType,SliderType,PointType,TextureSrcType,XYZType,SelectorStyle,StaticTextStyle,HintType}.java` |
| Script element | `jadx/sources/com/alightcreative/app/motion/scene/scripting/ACScriptParserKt.java` |
| Localized strings | `jadx/sources/p092Iy/{AbstractC1501w6,C1500n}.java` |
| Shader source assembly | `jadx/sources/p484z/AbstractC18069V.java`, `jadx/sources/p438s/C16826.java` (fragment preamble) |
| Uniform binding | `jadx/sources/p484z/C18072Y5.java`, `jadx/sources/p438s/C16854.java` (mod "Ultra" uniforms) |
| Pass / buffer / iteration execution | `jadx/sources/WzY/C3473P.java` |
| Browser categories & tags | `jadx/sources/p482yc/{AbstractC17893DT,C17935S,EnumC17942V}.java` |
| IAP / gating | `jadx/sources/kgE/{fuX,AbstractC15412Md,EnumC15408K}.java`, `jadx/sources/com/alightcreative/account/C7428n.java`, `jadx/sources/p466wQ/AbstractC17607j.java` |
| Assets | `apktool/assets/effects/` (811 XML, `thumb/`, `presets/`, `textures/`, `resource/`, `testimg.webp`) |

**String obfuscation.** Many string literals in `VisualEffectKt`, `p484z/*`, `WzY/C3473P` and `p092Iy/AbstractC1501w6` are replaced by mod calls of the form `C187xx.m880yy(shortArray, offset, length, key)` (`p438s/C18709…C18715`, all `native`). Static analysis showed the scheme is a plain XOR: `char[i] = shortArray[offset+i] ^ key`, where `length` is an XOR of a class constant and a literal (e.g. `C18714.f114256 = 843`). All literals quoted in this document that come from such calls were recovered with a read-only Python decoder over the JADX sources. Examples: `"SHA-256"`, `"AMVESIG"`, `"file:///android_asset/"`, `"@am:string/"`, `"/presets"` (**Confirmed**: XOR output is coherent text that matches the surrounding code).

## 1. Asset layout

| Path | Count | Content |
|---|---|---|
| `assets/effects/*.xml` | 811 | 301 plaintext effect XMLs plus 510 mod-encrypted blobs. The encrypted blobs start with bytes `DC C5 A1 01` and are 873 to 45,029 bytes each, 3.66 MB in total |
| `assets/effects/presets/*.xml` | 13 | Ordinary project/scene XMLs (exported by AM 3.6.0 iOS and later). Each layer carries one effect, and the layer **name** encodes the preset metadata (§9) |
| `assets/effects/thumb/*.webp` | 184 + 184 `_bg` | Stock thumbnails named from the slugified English effect name (`box_blur.webp`, `box_blur_bg.webp`) |
| `assets/effects/thumb/<Category>/<Name>.webp` | 496 (+2 `.jpg`) in 12 folders | Mod thumbnails named after the encrypted file stem (`Color/3 Color Gradient+.webp`) |
| `assets/effects/textures/` | 22 png, 1 webp, `LUT/neutral-lut-grid.png` | Image textures. Plaintext effects reference only `textures/rgbanoise.webp`. The rest are presumably used by encrypted mod effects (**Inferred**) |
| `assets/effects/resource/` | 4 webp | `bumpmap_a/b`, `grunge_a/b`, referenced by `srcType="image"` textures |
| `assets/effects/testimg.webp` | 1 | Referenced by one internal test effect |

Detection of encrypted files is by magic only. The loader reads every `*.xml` through `s.C18708.m88045(AssetManager, path)` instead of `AssetManager.open`. This is the mod's asset hook, which decrypts the blobs natively (`VisualEffectKt.java:1367`; see [99-roadblocks R2](99-roadblocks.md)). **Confirmed** for the call; decryption internals are **Unknown**.

## 2. Loading pipeline

```mermaid
flowchart TD
  A["td9/fuX:59 initVisualEffects(ctx, 'effects', iapManager)"] --> B["thread 'visualEffectsLoader' (once, AtomicBoolean)"]
  B --> C["loadVisualEffects: list assets/effects, sorted by name, *.xml only"]
  C --> D["read via s.C18708.m88045 (mod decrypting asset hook)"]
  D --> E["SHA-256 update: 'AMVESIG' then each file's text"]
  D --> F["visualEffectFromXml(text, file:///android_asset/effects, iap)"]
  F --> G["fixTags (Raster / MembersOnly)"]
  G --> H{"duplicate id?"}
  H -- yes --> X["IllegalStateException"]
  H -- no --> I["check @am:string refs resolve; throw unless internal/experimental"]
  I --> J["loadedVisualEffects[id] = effect"]
  J --> K["visualEffectsLoaded.countDown()"]
  K --> L["initVisualEffectPresets(ctx, 'effects/presets') on thread 'visualEffectPresetLoader'"]
  C --> M["effectSig = hex(SHA-256)"]
```

* `initVisualEffects` runs `loadVisualEffects` on a named background thread exactly once (`visualEffectsInitState`) and then releases a `CountDownLatch` (`VisualEffectKt.java:621-665`). `getVisualEffects()` and `visualEffectById()` block on that latch. **Confirmed**
* The effect base URI is `file:///android_asset/` + asset dir, i.e. `file:///android_asset/effects` (`VisualEffectKt.java:1377`). **Confirmed**
* **Signature.** `MessageDigest("SHA-256")` is seeded with `"AMVESIG"` (UTF-8). Then the full text of every `*.xml` is appended in sorted filename order. The hex digest is stored in `VisualEffectKt.effectSig` (`:1355-1459`). The constant `EffectDigestKt.EXPECTED_EFFECT_DIGEST = D1231B77…FD7C` exists. A lambda in `MainActivity.java:613-615` sleeps a random 0 to 15 s and then throws `"Invalid sig. Got: <effectSig>"`. The comparison itself is inside the PairIP-protected `MainActivity` (R1), so it is **Inferred** that a digest mismatch triggers this delayed crash. Under the mod, the digest covers *decrypted* text.
* **String check.** The loader collects name, desc, every `<tip>`/`<section>` text, every param label and every selector choice label. Any value that starts with `@am:string/` must resolve to an app string resource (`getIdentifier(name,"string",pkg) != 0`). Otherwise it throws `"Missing strings in effect '…'"`, unless the effect is `internal`. Experimental effects only log (`:1420-1445`). **Confirmed**
* **Tag fix-up** (`loadVisualEffects$fixTags`, `:1463-1473`). The XML/parser `Raster` and `MembersOnly` tags are removed. `Raster` is re-added iff the effect has at least one shader group. `MembersOnly` is re-added iff the effect id is in the hard-coded member list `kgE/AbstractC15412Md.m77113n()` (§3.4). So both tags are **derived**, never trusted from XML. Debug strings (`"Tag mismatch in '…': 'Raster'/'MembersOnly'/'Text' prohibited|required"`) show that a debug build validated the XML tags against these rules. **Confirmed**
* A summary log prints `total, deprecated, internal, experimental, drawing, text, usable` counts (`:672-776`).

`visualEffectFromXml(xml, uri, iapManager)` (`VisualEffectParserKt.java:565`) uses an XmlPullParser with namespaces enabled. Errors become `MalformedXMLException("Malformed XML: <position>")`.

## 3. `<effect>` root element

Parsed in `readEffect` (`VisualEffectParserKt.java:100-342`).

| Attribute | Type / values | Default | Field / meaning | Conf. |
|---|---|---|---|---|
| `id` | string, unique | **required** (`"<effect> element missing 'id' attribute"`) | `VisualEffect.id`. Stored in projects | C |
| `name` | string or `@string/x` / `@am:string/x` | = `id` | display name, also used for the thumbnail slug | C |
| `desc` | string/ref | `""` | description | C |
| `tags` | comma list, trimmed, blanks dropped | `""` | mapped to `EnumC17942V` by tag id (case-sensitive match on the id string). Unknown tags are dropped | C |
| `affinity` | comma list of `type[!]` | `""` | `Set<EffectAffinity>` (§3.2) | C |
| `category` | string | `""` | `categoryId` (`distort`, `color`, `procedural`, `blur`, `transform`, `drawing`, `matte`, `3d`, `opacity`, `repeat`, `text`, `other`) | C |
| `thumb` | relative or absolute URI | none | fallback thumbnail (§10) | C |
| `deprecated` | bool | false | hidden from the browser, still renders in old projects. Presets on deprecated effects log errors | C |
| `internal` | bool | false | engine-only effect (blend modes, helpers). Skips the string check | C |
| `experimental` | bool | false | only logs missing strings. Shown in the "Experimental" category (500) | C / I |
| `auto-transform` | bool | false | makes the layer count as `TransformAnimation` for affinity (§3.2) | C |
| `overdraw` | bool | false | `hasOverdaw`. The renderer expands the render bounds for layers carrying such effects | C |
| `max-overdraw` (alias `maxOverdraw`) | float | 0.0 | expansion fraction used with `overdraw` (`SceneRenderingKt.java:323-345`) | C |
| `type` | `shader` / `drawing` / `text` (case-insensitive) | `SHADER` (also for unknown values) | `EffectType` | C |
| `afxver`, `compat` | e.g. `afxver="2"`, `compat="acScreenNorm-y"` | — | **not read** by this build (present in 3 and 4 files respectively) | C |

Child elements are dispatched by name. Unknown children are skipped (`YzO.m4437J2` = skip subtree). JADX shows broken switch fall-through, but the intended mapping is clear from error strings and called readers:

| Child | Multiplicity | Reader | Notes |
|---|---|---|---|
| `<strings>` | at most 1 (`"More than one <strings> element found"`) | `AbstractC1501w6` readStrings → `C1500n(localeMap, true)` | §8 |
| `<params>` | at most 1 | `UserParamParserKt.readUserParams(parser, ns, effectId)` | §4 |
| `<shader>` | any; at most one per (group, type) (`"More than  one <TYPE> shader in group N"`) | `readShader` | §5 |
| `<passes>` | at most 1; if present must contain ≥1 `<pass>` | `readPasses` | §6 |
| `<iterations count="N" param="id"/>` | last wins | inline | §6.3 |
| `<script>` | any (list) | `ACScriptParserKt.readACScript` | §7 |
| `<presets>` | at most 1 | `readPresets(parser, ns, effectId)` | §9 |

Defaults after parsing: no `<passes>` → one implicit pass `EffectRenderPass(target="-", blend="normal", effect="none", src="-")`. No `<strings>` → an empty string table. Iteration count = 1.

### 3.1 Implicit tags (renderer classification)

Before the XML `tags` are merged, `readEffect` derives one tag (`:231-254`):

| Condition (first match) | Tag |
|---|---|
| id starts with `com.alightcreative.effects.repeat.` | `Repeat` |
| at least one `<shader>` | `Raster` |
| id ∈ {`…effects.drawing.progress`, `…drawing.strokecolor`, `…drawing.stroketaper`} | `Vector` |
| no scripts | none |
| first script is `lang="js"` | `PropAdjust` |
| first script is `external="com.alightcreative.script.movealongpath"` | `PropAdjust` |
| other external script | none |

The derived tag is appended to the XML tags if it is not already present. All 66 tag ids (`EnumC17942V`, `p482yc/EnumC17942V.java`) are: `auto bend blending block blur channel classic color colorGrading compositing contour camera drawing distortion edge energy essentials fractal frame fun geometric glitch gradient greenscreen key kinetic lighting line lumaMap mask matte membersOnly neon noise opacity outline parenting particle path pattern procedural progress propAdjust random raster raymarch repeat retro rhythmic shake shape sharpen stroke stylish text texture 3d 360 time transform utility vr vector visibility warp`. Each has a string resource label. The mod renamed the resource *names*, so only the ids are meaningful.

### 3.2 Affinity

`EffectAffinity.Companion.fromString` (`EffectAffinity.java:38-55`) works per comma item. It trims the item, and a trailing `!` gives `Strength.Required`, otherwise `Recommended`. The remainder must equal a `Type.id`: `text`, `freehand`, `stroke`, `transform-animation`, `animation`, `media`. Unknown items are dropped.

The layer's affinity set (`getAffinityTypes(SceneElement)`, `VisualEffectKt.java:377`) contains:

| Type | Condition |
|---|---|
| `Text` | element type has text |
| `Media` | fill type MEDIA with an image or video |
| `Freehand` | element is `Drawing` |
| `Stroke` | type has stroke and the stroke is enabled |
| `Animation` | any keyable property is keyed |
| `TransformAnimation` | location, scale or rotation is keyed, **or** any applied effect has `auto-transform="true"` |

`affinityFor(effect, layerTypes)` (`:349`) returns 2 when the effect declares no affinity. It returns **0** (incompatible) if any `Required` type is missing from the layer. It returns 2 if any declared type matches, and 1 otherwise. The browser uses this as a sort/eligibility score (**Inferred**).

### 3.3 Categories (effect browser)

After parsing, `readEffect` filters the static category list `AbstractC17893DT.m85025E2()` with each category's predicate `(VisualEffect, SceneElement?=null, iap.mo49881rl())` (`VisualEffectParserKt.java:334-341`). The matching categories are stored in `VisualEffect.categories`. The predicates are **PairIP native stubs** (`AbstractC17893DT.java`, about 30 `native` methods), so membership rules are **Inferred** from the XML `category` attribute and tags.

| Cat. id (`C17935S.n`) | Label (resolved from strings.xml) | Likely XML `category` |
|---|---|---|
| 1 | Recently Used | (history) |
| 500 | Experimental | `experimental="true"` |
| 103 | Color & Light | `color` |
| 102 | Drawing & Edge | `drawing` |
| 104 | Blur | `blur` |
| 106 | Distortion/Warp | `distort` (`getHasWarpEffects` tests id 106, `VisualEffectKt.java:439`) |
| 105 | Procedural | `procedural` |
| 112 | 3D | `3d` |
| 107 | Move/Transform | `transform` |
| 111 | Repeat | `repeat` |
| 108 | Matte/Mask/Key | `matte` |
| 109 | Opacity/Visibility | `opacity` |
| 101 | Text | `text` |
| 0 | Other | `other` / fallback |

### 3.4 Gating (IAP and staff)

* **`kgE.fuX.mo49881rl()`** is passed as the third predicate argument (`VisualEffectParserKt.java:337`). Its implementation `C7428n.mo49881rl()` (`account/C7428n.java:4195`) returns a field. The field is initialised `true` (`:2948`) and later set to `AbstractC17607j.m84199n(auth)` (`:4035`). That helper is true only for a signed-in Firebase user whose flag `mo66901rl()` is set (likely *email verified*, **Inferred**) and whose email ends in `@alightmotion.com`, `@alightcreative.com` or `@bendingspoons.com` (`p466wQ/AbstractC17607j.java`). So the flag means **"is staff"**. It most likely reveals Experimental/internal categories, not paid content (**Inferred**). Note that it is `true` until auth initialises.
* **Paid effects** are not marked in XML. A hard-coded list of 81 effect ids, `kgE/AbstractC15412Md.f102833n` ("member effects"), drives the premium badge in the browser (`p226Y/C3607iF.java:109`, `C3577K`, `C3599Zs`) and in the effect list (`f0P/C13991SF.java:114`). It also drives the export-time check that produces `EnumC15408K.MemberEffects` (bit 4) blockers (`xhQ/I28.java:161`). 72 of those ids are plaintext effects. The other 9 (`plus`, `ellipsoid`, `cube`, `cube2`, `starpoly`, `heart`, `heart2`, `hollowbox`, `turbulentdisplace3`) live in encrypted files (`s3d-*.xml`, `cube*.xml`). **Confirmed**
* The XML tag `membersOnly` is ignored: `fixTags` replaces it with `MembersOnly` derived from the same 81-id list (`VisualEffectKt.java:1472`). **Confirmed**
* The full entitlement model is in [22-account-iap-monetization.md](22-account-iap-monetization.md).

## 4. `<params>`: user parameter types

`readUserParams` (`UserParamParserKt.java:2661`) dispatches on element name. Unknown elements are skipped. Every element below except `section`/`tip` requires `id`, otherwise it throws `"element missing 'id' attribute"`. `enabled` (default `true`) sets `enabledByDefault` and is parsed with `AbstractC1194j.m4254n`. The parameter `id` is also the **GLSL uniform name** and the key in project `<property name=…>`.

### 4.1 Per-type schema

| Element | Class | DataType → GLSL decl | Attributes (default) | Conf. |
|---|---|---|---|---|
| `slider` | `Slider` | FLOAT → `uniform float id;` | `label`(""), `type`(float), `min`(0), `max`(10 if integer, else 1), `default`(0), `step`(given, else 1 for integer, else (max−min)/100), `logscale`(1.0), `originValue`(0), `ticks`(comma floats), `snap`(comma floats) | C (`UserParamParserKt.java:398-1290`; `DataType.java:11` FLOAT) |
| `spinner` | `Spinner` | FLOAT → `float` | `label`, `type`(float), `min`(0), `max`(10 int / 1), `default`(0), `step` (see below), `multiplier`(1.0), `originValue`(0), `ticks`. **`snap`, `logscale`, `valueOrigin` appear in XML but are ignored** | C (`UserParamParserKt.java:1291-2487`; `DataType.java:11` FLOAT) |
| `switch` | `Switch` | BOOLEAN → `uniform bool id;` | `label`, `default` `true`/`false` (default **true**; other values throw), `enableTargets` (comma ids) | C (`UserParamParserKt.java:2523-2569`; `DataType.java:18` BOOLEAN) |
| `selector` | `Selector` | INT → `uniform int id;` | `label`, `default` (int, default = first choice value), `style` `dropdown`/`radio` (default radio if ≤3 choices, else dropdown). Children `<choice value=int label="" enableTargets="a,b"/>`. Needs ≥1 choice; duplicate values throw | C (`UserParamParserKt.java:288-397`; `DataType.java:12` INT) |
| `color` | `Color` | SOLID_COLOR → `uniform vec4 id;` | `label`, `default` color string (black if absent or invalid), `alpha` `true`/`false` (default false; shows an alpha channel in the UI) | C (`UserParamParserKt.java:63-101`; `DataType.java:13` SOLID_COLOR) |
| `point` | `Point` | VEC2 → `uniform vec2 id;` | `label`, `default` "x,y" (0,0), `min` (−9999,−9999), `max` (9999,9999), `step`(1.0), `type` `layer`/`screen`/`offset`/`size` (default `layer`) | C (`UserParamParserKt.java:196-287`; `DataType.java VEC2 :14`) |
| `xyz` | `XYZ` | VEC3 → `uniform vec3 id;` | `label`, `default` (0,0,0), `min` (−9999³), `max` (9999³), `type` `translate`/`rotate`/`scale` (default translate). **`step`, `ticks` ignored** | C (`UserParamParserKt.java:2726-2800`; `DataType.java VEC3 :15`) |
| `orient` | `Orientation` | QUAT → `uniform mat4 id;` | `label`, `default` quaternion (identity), `invert` bool (false) | C (`UserParamParserKt.java:165-195`; `DataType.java:17` QUAT) |
| `hue-disc` | `HueDisc` | VEC3 → `vec3` | `label`, `default` vec3 (0), `bias` bool (false) | C (`UserParamParserKt.java:115-142`; `DataType.java VEC3 :15`) |
| `hue-ring` | `HueRing` | FLOAT → `float` | `label`, `default` float (0) | C (`UserParamParserKt.java:143-164`; `DataType.java:11` FLOAT) |
| `float` | `FloatValue` | FLOAT → `float` | `value` (0). Constant, no UI (`getHasUI` false) | C (`UserParamParserKt.java:102-114`; `DataType.java:11` FLOAT) |
| `texture` | `Texture` | TEXTURE → `uniform AC_ImageInfo id;` (fragment only) | `label`, `srcType` `content`/`comp`/`buffer`/`image`/`user` (default `image` if `src` is given, else `user`), `src` (path relative to the effect URI), `downsample` int (1) | C (`UserParamParserKt.java:2570-2660`; `DataType.java:19` TEXTURE) |
| `section` | `StaticText(SECTION)` | NONE (no uniform) | `id` (default `__staticText<line>`), `label`, `text`, `hintType="editFirst"` | C (`UserParamParserKt.java:2488-2522, dispatch :2710`; `DataType.java:21` NONE) |
| `tip` | `StaticText(TIP)` | NONE | same as section | C (`UserParamParserKt.java:2488-2522, dispatch :2686`; `DataType.java:21` NONE) |
| *(class only)* | `Angle` | FLOAT | min/max/default. There is no XML element for it in this parser | C (`UserParameter.java:25-36 (`Angle`)`; `DataType.java:11` FLOAT) |

Slider and spinner `type` (`SliderType`) values are `float`, `integer`, `percent`, `relative-percent`, `relative-float`, `angle`, `angle-range` (spinner only in the parser), `seconds`, `frames`, `hz`, `rpm`, `kelvin`. Any other value throws `"expected 'float', 'integer', or 'percent'"`. Display formatting (`UserParameterKt.format`, `:375`):

| Type | Display | Stored ↔ shown |
|---|---|---|
| percent | `round(v*100)%` | ×100 |
| relative-percent | `±round(v*100)%` | ×100 |
| kelvin | `round(v*1000)K` | ×1000 |
| float | `%.2f` | — |
| relative-float | `±%.2f` | — |
| angle | `%.2fº` (degrees) | — |
| angle-range | `±%.2fº` | — |
| rpm | integer | accumulated (§4.3) |
| hz | `%.2fHz` | accumulated (§4.3) |
| integer | integer | — |
| seconds | `%.2fs` | — |
| frames | not implemented (throws) | — |

**Spinner default step** (`:1366-1384`): s = 10^floor(log10((max−min)/100)). If min > 0, s = min(s, 10^floor(log10(min))). Integer spinners use 1. A missing `step` that differs from (max−min)/100 is logged as `"Changed Spinner Default Step"`.

**Selector/switch dependencies.** A parameter with `enabled="false"` is shown and active only if some *enabled* switch lists its id in `enableTargets` and is on, or some enabled selector's current choice lists it in its `enableTargets`. The check is recursive with cycle protection (`UserParameterKt.isEnabledByEffectSetting`, `:626-688`). **Confirmed**

**Other helpers.** `isDraggable` is true for `point` and `orient` (on-canvas handles). `isEditFirstHintedSection` is true for a section with `hintType=editFirst`. `getDefaultKeyableUserParameterValue` returns `null` for texture and static text.

### 4.2 Uniform binding (per draw)

`C18072Y5.render(geometry, content, contentResolver, gctx, layerBounds, layerTransform, layerPrevTransform, sceneSize, projectSize, viewSize, passIndex, parameters, buffers, compTexture, showGuides, transMatrix)` (`p484z/C18072Y5.java:103-364`) iterates the effect's parameters in declaration order. A value missing from the evaluated map falls back to the param default. `optionalUniform` tolerates uniforms that the compiler optimized out.

| Param | GL call |
|---|---|
| texture (k-th texture param, k = 0..7) | `glActiveTexture(GL_TEXTURE0+k)`, bind (see srcType below), `uniform1i(id + ".texture", k)`, `uniform2f(id + ".size", w, h)` (0,0 if no texture). More than 8 texture params → `RuntimeException("Too many textures")` |
| selector | `uniform1i(id, value)` |
| switch | `uniform1i(id, bool)` |
| slider / spinner / hue-ring / float | `uniform1f(id, value)` |
| point | `uniform2f(id, x, y)` |
| xyz / hue-disc | `uniform3f(id, x, y, z)` |
| orient | `uniformMatrix4fv(id, quaternion.toMat4())` |
| color | `uniform4f(id, r, g, b, a)` |

Texture `srcType` resolution:

| srcType | Bound texture |
|---|---|
| `content` | the layer's rendered content for this effect (input image) |
| `buffer` | the named intermediate buffer (§6), allocated at layer size / `downsample` |
| `comp` | snapshot of the composition below the layer (rendered into a temporary `conpBuf` when any comp texture exists, `WzY/C3473P.java:665-681`) |
| `image` | bitmap loaded from `effectUri + "/" + src`, cached and bound with `repeat` wrap |
| `user` | throws `NotImplementedError("Not implemented USER")` in this renderer. Not used by any plaintext effect |

### 4.3 Time evaluation of parameter values

`paramsAtTime(ref, fractionalTime, durationSeconds)` (`VisualEffectKt.java:1512`, LRU cache keyed by (ref, time)) uses `UserParameterKt.atTimeAccum` (`:182`, `valueAtTimeAccum` `:1076`). Each keyable value is interpolated at the layer-fraction time (see [06-keyframes-easing-animators.md](06-keyframes-easing-animators.md)). Exceptions:

* **Spinner `type="rpm"`**: if not keyed, the value is `v × (duration × t) × 6`, i.e. degrees after elapsed seconds. If keyed, it is a numeric integral over 120 samples per second with Σ v(tᵢ)/20. The shader receives an accumulated **angle in degrees**.
* **Spinner `type="hz"`**: if not keyed, `v × elapsedSeconds`. If keyed, Σ v(tᵢ)/120. The shader receives an accumulated **cycle count (phase)**.
* int, bool, texture and string values are not interpolated.

## 5. `<shader>` and the GLSL contract

### 5.1 Element

| Attribute | Values | Default | Conf. |
|---|---|---|---|
| `type` | `fragment` / `vertex` | **required**; anything else throws | C |
| `precision` | `low` / `medium` / `high` | `high` | C |
| `group` | int | 0 (non-integer → 0) | C |
| `fastMath` | `false` seen in 4 files | **ignored** | C |

The body text (normally CDATA) is the GLSL source (`YzO.m4438O` = read text). Shaders are grouped into `ShaderGroup(id, enabledByDefault=true, {VERTEX?, FRAGMENT?})` keyed by `group`. Each group is a separate program, and all groups render in ascending id order (§6.4). `VisualEffectRef.disabledRenderGroups` lets a project switch groups off.

### 5.2 Vertex program assembly

`AbstractC18069V.m85621XQ(effect, group)` (`p484z/AbstractC18069V.java:108-135`) builds the vertex program as: built-in prefix, then `"\n"`, then one `uniform <glsl> <id>;` line per **non-texture** param, then `"\n\n"`, then the user vertex source. When the group has no vertex shader, the user source defaults to a `main` that only calls `vertShaderInit()`. The program is named `<effectId>` plus a suffix. The built-in prefix (decoded) declares:

* `#version 100`
* `attribute vec4 ac_internal_position; attribute vec2 ac_internal_texcoord;`
* `varying vec2 acScreenNorm; varying vec2 acLayerNorm;`
* `uniform mat4 acTransform; uniform mat4 acScreenToLayer;`
* `void vertShaderInit()`, which sets `gl_Position = ac_internal_position`, `acScreenNorm = (vec4(texcoord,0,1) * acTransform).xy` and `acLayerNorm = (vec4(acScreenNorm,0,1) * acScreenToLayer).xy`.

Note the row-vector multiplication `vec * mat` convention (matrices are uploaded transposed).

### 5.3 Fragment program assembly

`AbstractC18069V.xMQ(effect, group)` (`:245-335`) builds the fragment program as: `trimIndent(preamble(0) + precisionWord + preamble(1))`, then `"\n"`, then a `uniform <glsl> <id>;` line for **all** params with a GLSL type (textures included, as `AC_ImageInfo`), then `"\n"`, then the user fragment source. When there is no fragment shader, the default is `gl_FragColor = vec4(0.5,0.5,0.5,1.0)`. The precision word is `lowp`/`mediump`/`highp` from the group's fragment `precision`, and is `mediump` if the group has no fragment shader.

The preamble (`p438s/C16826.m81064`, mod-relocated) begins `#version 100` / `precision <p> float;` and then declares (uniform names at the bind sites are XOR-obfuscated literals, decoded as described in the Scope section; line numbers below are the `glUniform*` calls):

| Built-in | GLSL type | Value bound by `C18072Y5.render` | Conf. |
|---|---|---|---|
| `acProjectSize` | vec2 | project (export) size | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:298`) |
| `acScreenSize` | vec2 | scene render size (`sceneSize`) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:300`) |
| `acPreviewSize` | vec2 | viewport size (`viewSize`) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:296`) |
| `acLayerScale` | vec2 | `transform.scale` | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:310`) |
| `acLayerCenter` | vec2 | `transform.location.xy` (pixels) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:302`) |
| `acLayerCenterNorm` | vec2 | (loc.x / screen.x, (screen.y − loc.y) / screen.y), Y flipped | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:304`) |
| `acLayerPivot` | vec2 | `transform.pivot` | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:306`) |
| `acLayerSize` | vec2 | layer bounds size (pixels, unscaled) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:308`) |
| `acLayerSizeNorm` | vec2 | bounds size / screen size | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:312`) |
| `acVelocity` | vec2 | invertY(location − previousFrameLocation) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:322`) |
| `acAngularVelocity` | float | rotation − previous rotation | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:324`) |
| `acScaleVelocity` | float | length(size×scale) − previous | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:326`) |
| `acTime` | float | `gctx.S().nr()`: current time (seconds, **Inferred**) | C/I (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:314`) |
| `acStartTime`, `acEndTime` | float | layer start/end time from the render environment | C/I (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:316,318`) |
| `acPass` | int | 0-based pass index (§6) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:320`) |
| `acIter` | int | 0-based iteration index, or **−1** when the effect has no iteration param | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:336-348`) |
| `acLayerTransform` | mat3 | the layer `android.graphics.Matrix` values | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:350`) |
| `acScreenToLayer` | mat4 | transposed screen→layer matrix (`m85632ty`; handles pivot, rotation, scale, skew) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:352`) |
| `acLayerToScreen` | mat4 | transposed inverse (`qie`) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:354`) |
| `acVtoRSpace` | mat4 | inverse of `transMatrix` (view space → render-texture space) | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:360`) |
| `acShowGuides` | bool | editor guide display flag | C (decl `p438s/C16826.java:18`; bound `p484z/C18072Y5.java:328`) |
| `acTransform` (vertex) | mat4 | `transMatrix` | C (decl in the vertex prefix, `p484z/AbstractC18069V.java:108-135`, §5.2; bound `p484z/C18072Y5.java:356`) |
| varyings | `acScreenNorm`, `acLayerNorm` | 0..1 screen and layer coordinates | C (`p438s/C16826.java:18`) |
| `struct AC_ImageInfo { sampler2D texture; vec2 size; }` | — | type of every texture param | C (`p438s/C16826.java:18`) |
| `vec4 texture2DCv(sampler2D, vec2)` | fn | samples at `(vec4(p,0,1) * acVtoRSpace).xy`. Effects must use this, not `texture2D`, so that they work with cropped or offset render textures | C (`p438s/C16826.java:18`) |
| `vec2 getTexSize(vec2)` | fn | maps a size through `acVtoRSpace` | C (`p438s/C16826.java:18`) |
| `acUltraSrcKind`, `acUltraSrc`, `acUltraBufToQuad`, `acUltraQuadToSrc`, `acUltraSrcAlpha` | mod | **mod-only.** `texture2DCv` returns `c` when kind=0. When kind=1 it blends in an external source outside the layer quad. When kind=2 it returns `c × inside` (clips to [0,1]²). Set by `p438s/C16854.m81206` (`C18072Y5.java:361`) | C (code) / I (purpose) (decl and `texture2DCv` body `p438s/C16826.java:18`) |

**Compile fallback.** The program is first compiled without helpers. On `ShaderCompileError` it is recompiled with a helper block inserted before the uniforms: `int max/min/abs/clamp(int…)` overloads plus `saturate(float|vec2|vec3|vec4)`. If that also fails, the helper version is kept only when the error mentions `'clamp'`, `'abs'`, `'min'` or `'max'`. Otherwise the original error stands (`AbstractC18069V.java:296-334`). A rebuild should always provide `saturate` and integer overloads.

The vertex shader receives the same param uniforms minus textures. Both stages see the same names, so a uniform used in both must have one declaration type. **Confirmed**

## 6. Passes, buffers and iterations

### 6.1 `<passes>` / `<pass>`

| Attribute | Default | Meaning | Conf. |
|---|---|---|---|
| `target` | `-` | `-` means render to the effect output. Otherwise it must be a valid GLSL identifier naming a `texture srcType="buffer"` param, or it throws `"Illegal target name"` | C |
| `src` | `-` | input bound to the `content` texture: `-` is the effect input, otherwise a buffer name | C |
| `effect` | `none` | `none` runs this effect's own shader group. Otherwise the id of another effect, which is applied to the src (e.g. `com.alightcreative.effects.gaussianblur`, used 13×) with the current ref's parameters | C |
| `blend` | `normal` | parsed and stored (`overwrite` is used 5×). **Not consulted by the pass loop in `WzY/C3473P`**: blending is enabled (premultiplied `ONE, ONE_MINUS_SRC_ALPHA`) when target=`-` and disabled when writing to a buffer | C (parse) / I (no effect) |

### 6.2 Execution (`WzY/C3473P.m12820FX`, `:606-805`)

```mermaid
sequenceDiagram
  participant R as Layer renderer
  participant B as Buffers
  participant P as Effect program
  R->>B: for each texture srcType=buffer: alloc layerSize/downsample, clear 0
  R->>B: if any srcType=comp: render backdrop into conpBuf
  loop pass i (acPass=i)
    R->>P: bind target buffer (or effect output)
    alt effect == none
      P->>P: render(group program, src=content or buffer[src], buffers minus target)
    else effect id
      R->>R: recursively apply that effect to src
    end
  end
  R->>B: release buffers
```

* If this is the **last effect** of the layer chain, passes with target `-` composite directly with blending onto the current output. Otherwise all passes render into a fresh cleared layer-sized texture, which becomes the next effect's input.
* Pass i sees every buffer except its own target, so ping-pong uses two buffers. Buffers persist across passes of one application and start cleared (transparent).
* An unknown effect id draws the input unchanged and logs `"Warning: Effect '…' not found."`.

### 6.3 `<iterations>`

`count` (int, default 1) and `param` (a param id). At render time the iteration count is the value of `param` if it is present in the ref's parameters: an INT is used directly and a FLOAT is rounded (other types throw). Otherwise `count` is used (`WzY/C3473P.java:1620-1655`). The effect is expanded into `iterCount × enabledGroups` sequential applications. Each application gets an `acIter` parameter = 0..N−1 (`:1660-1668`). Each application's output feeds the next. In the plaintext set, only `param="iter"` is used (5 effects: `boxblur`, `boxblur2`, `fastboxblur`, `feather`, `innerblur`).

### 6.4 Render groups

Groups are sorted by id. A ref whose `renderGroup` equals the group id is used as is. Otherwise a copy with `renderGroup = group.id` is made, and groups listed in `disabledRenderGroups` are skipped (`:1657`). Ten plaintext effects have more than one group: `chromakey`, `chromakey-advanced`, `motionblur`…`motionblur4`, `replacecolor`, `spotcolor`, `spotcolor2`, `voronoi2`.

## 7. `<script>`

| Form | Result |
|---|---|
| `<script external="com.alightcreative.script.X"/>` | `ACScript(source=X, External)`. Built-ins: `growparts`, `shakeparts`, `movealongpath`, `movealongpath2`, `movealongpath3`, `morphpath` (`ScriptExecutorKt.java:337-372`, implementations in `scripting/builtin/`) |
| `<script lang="js">…source…</script>` | `ACScript(source, JS)`. Any other `lang` throws. A missing `lang` (with no `external`) throws |

An effect with any script is "naturally time dependent" (`isNaturallyTimeDependent`, `VisualEffectKt.java:802`), which forces re-render every frame. Scripts adjust layer properties (PropAdjust) instead of pixels. The runtime is V8 via Javet; see [15-scripting-v8.md](15-scripting-v8.md). In the plaintext set, 38 effects use JS and 6 use external scripts.

## 8. `<strings>` and string references

```xml
<strings><locale lang="en"><string name="key">Text</string>…</locale>…</strings>
```

* `lang` is required on each locale (`"<locale> element missing 'lang' attribute"`). Duplicate languages and duplicate names throw.
* Resolution (`AbstractC1501w6.m5648n`): `@am:string/<res>` resolves to an Android string resource (if it is missing, the result is `"?" + res`). `@string/<key>` looks up the effect's own table in this order: exact language tag, then a prefix match (`pt-br` → `pt`), then `en`, then any locale, then `"?" + key`. Plain text is returned as is.
* The **English context** (`XoT.fuX.m13284az`) is used for slugs and preset codes, so thumbnails and codes are locale-independent.
* 30 plaintext effects embed `<strings>` (95 strings, all `en`). The rest use `@am:string/…` app resources (see the `effect_*` groups in [10-other-assets.md](10-other-assets.md)).

## 9. Presets

There are two sources, both producing `EffectPreset(id, label, shortCode, timescale, timing, properties, effectId, parseErrors, presetSource)`.

### 9.1 Inline `<presets>` (packaged)

```xml
<presets><preset id=".." label=".." timescale="ms" timing=".." short-code="ABC"><property name="p" type="float" value="1"/>…</preset></presets>
```

| Attr | Default | Notes |
|---|---|---|
| `id` | required | |
| `label` | = id | |
| `timescale` | 0 | preset duration in ms |
| `timing` | `stretch` | `stretch`, `extend`, `extend-match`, `split`, `start`, `end` |
| `short-code` | first 3 chars of (uppercase letters of label + alphanumerics of label + label + id), uppercased | |

`<property>` children use the same serialization as project effect properties (`UserParameterKt.unserializeUserParameterValue`): `type` ∈ `float`, `int`, `color`, `vec2`, `vec3`, `vec4`, `quat`, `bool`, `uri`, `string`, with `value` or `<kf t v/>` keyframes. These presets are stored in `VisualEffect.packagedPresets`. Only `wavewarp2.xml` has them (2 presets).

### 9.2 Preset projects (`assets/effects/presets/*.xml`)

`loadVisualEffectPresets(ctx, "effects/presets")` (`VisualEffectKt.java:823-1237`) works through every scene XML:

1. Each element must not be Audio or Scene. It must carry at most one non-hidden effect, and that effect id must exist.
2. **Layer label grammar**: `Name; key: value, key: value`. The text is split on `;` and then `,` outside double quotes. Keys are trimmed. A pair without exactly one `:` logs `"Layer name format incorrect"`. When there is no `;`, a label containing `:` is treated as all-metadata. Keys used by the loader:
   * `label`: display label. Default `@am:string/effectpreset_<slug>`, where slug = lowercase name with spaces → `_` and `[^A-Za-z0-9_]` removed. If that resource does not resolve (`"?"` prefix), the raw name is used.
   * `id`: preset id. Default = the slug. Neither present → `"Missing ID"`.
   * `t`: timing (case-insensitive): `stretch` (default), `extend`, `extend-match`, `split`, `start`, `end`.
   * `c`: present in 154 assets but **not read** by this loader. Codes are regenerated (§9.3).
3. `timescale` = element end − start (ms). `properties` = the effect ref's keyable parameters. A deprecated or internal target effect is logged as an error.
4. Duplicate labels per effect are logged.

Over all 13 asset files there are 267 labelled elements. Errors accumulate in `presetLoadErrors`.

### 9.3 Short codes

For each effect, the labels are converted to English uppercase words. Stop words `TO THEN AND OR OF FROM` are dropped. A coroutine sequence (`VisualEffectKt$loadVisualEffectPresets$2$3`) generates candidate code sets: the first letters of the first N words, or the first N letters of the first word (`updateCodes`, `:1292`). The first set in which all codes are unique and none is the forbidden `"FU"` is chosen. **Confirmed** (exact candidate order **Inferred**).

### 9.4 Applying timing (`adjustForTiming`, `VisualEffectKt.java:150-347`)

Let P = preset duration (ms) and L = layer duration (ms). Only keyed values change.

| Timing | Behaviour |
|---|---|
| `stretch` | keyframe fractions kept (animation stretches to the layer) |
| `extend`, `extend-match` | value mapped through a constant factor L/P (**Inferred**: speed-type values compensate for the duration change) |
| `split` | keyframes before 0.45 keep their absolute ms from the start, keyframes after 0.55 keep their absolute ms from the end, keyframes in between move to 0.5 |
| `start` | all keyframes keep absolute ms from the start |
| `end` | all keyframes keep absolute ms from the end |

For `split`/`start`/`end`, if L ≤ 1.1 × (P − endHold + startHold), the timing degrades to `stretch`. The result is clamped by a snap tolerance of 10 ms / L (`toLayerFraction`).

## 10. Thumbnails

`readEffect` computes a slug (`VisualEffectParserKt.java:259-281`): take the English-resolved `name`, replace `[^A-Za-z0-9]` with `-`, collapse `-{2,}`, trim `-`, lowercase, then replace `-` with `_`. It then checks for `thumb/<slug>.webp` and `thumb/<slug>_bg.webp` under the effect URI (`C1272Q.m4430O` = asset exists).

* `thumbnail` = `<slug>.webp` if it exists, else the `thumb` attribute (absolute URI or relative to the effect dir), else null.
* `backgroundImage` = `<slug>_bg.webp` if it exists, else `thumbnail`.

Stock layout: 184 slug pairs at `thumb/` root. Only 31 of the 153 distinct `thumb=` attribute paths exist, so the slug path is the effective mechanism. The mod layout is `thumb/<Category>/<File stem>.webp`, with 12 category folders. That layout does not match the slug rule, so the mod presumably resolves these through its asset hook (**Inferred**).

## 11. Effects implemented natively (no shader)

46 plaintext effects have no `<shader>`. 32 of them are script-driven (JS/external). The other 14 (`drawing-progress`, `echo-keyframe`, `parenthelper`, `repeat*` ×6, `stroke-color`, `stroke-taper`, `text-spacing`, `text-transform`, `timequant`) are pure markers whose ids engine code interprets. Shader effects can also be special-cased (e.g. `motionblur4`, `gaussianblur`):

| Effect id | Implemented in | Behaviour |
|---|---|---|
| `effects.repeat`, `repeat.grid`, `repeat.line`, `repeat.path`, `repeat.radial`, `repeat.scatter`, `repeat.echokf` | `rendering/SceneElementRenderingKt.java:96, 739-1075` | instance the layer N times with per-copy transforms |
| `effects.timequant` | `SceneElementRenderingKt.java:288` | wraps the render environment in `RenderEnvironmentTimeQuant(stepsPerSecond)` |
| `effects.motionblur4` | `SceneElementRenderingKt.java:562`, `CameraElementKt.java:100` | camera/layer motion blur (sub-frame accumulation) |
| `effects.drawing.strokecolor`, `.progress`, `.stroketaper` | `DrawingElementTypeImpl.java:299-326`, `StrokeKt.java:146`, `ShapeElementTypeImpl.java:256`, `TextElementTypeImpl.java:485` | vector stroke color, path trim progress, taper (tag `Vector`) |
| `effects.textspacing`, `effects.texttransform` | `StyleParams.java:53`, `TextElementTypeImpl.java:500` | letter spacing, per-character transform |
| `effects.bendwarp`, `effects.parenthelper` | `LayerParentingKt.java:106-733` | parenting-aware bend and parent helper |
| `effects.gaussianblur` | `CameraElementKt.java:148` | camera depth blur reuses the shader effect |

Details are in [14-element-types-deep-dive.md](14-element-types-deep-dive.md) and [16-rendering-pipeline.md](16-rendering-pipeline.md).

## 12. Model summary

| Class | Fields (constructor order) |
|---|---|
| `VisualEffect` (`VisualEffect.java:65`) | id, name, desc, parameters, localizedStrings (`C1500n`), shaderGroups `Map<Int,ShaderGroup>`, scripts, passes, uri, type, internal, deprecated, experimental, packagedPresets, categoryId, tags `List<EnumC17942V>`, affinity `Set<EffectAffinity>`, categories `List<C17935S>`, thumbnail, backgroundImage, iterCount, iterParam, hasOverdaw, maxOverdraw, autoTransform. `paramsById` is lazy |
| `ShaderInfo` | type, source, precision, groupId |
| `ShaderGroup` | id, enabledByDefault (always true), shaders |
| `EffectRenderPass` | target, blend, innerEffect, src |
| `EffectPreset` | id, label, shortCode, timescale, timing, properties, effectId, parseErrors, presetSource |
| `PresetInfo` | preset, code, words |
| `VisualEffectRef` | id, parameters (evaluated), renderGroup, disabledRenderGroups |
| `KeyableVisualEffectRef` | id, instanceId (from `nextEID`), parameters (keyable), renderGroup, hidden, locallyApplied, disabledRenderGroups. Serialized as `<effect id hidden locallyApplied>` + `<property>`; see [07-project-xml-format.md](07-project-xml-format.md) |
| `UserParameterValue` | dataType + one of float/int/color/vec2/vec3/vec4/quat/bool/texture Uri/string |

## 13. Catalog statistics (plaintext, 301 files)

| Metric | Value |
|---|---|
| Files / parse errors | 301 / 0 |
| `type` | shader 294, text 6, drawing 1 |
| `category` | distort 45, color 44, procedural 39, blur 30, transform 25, drawing 18, matte 16, 3d 13, opacity 11, repeat 7, text 6, other 3, *(none)* 44 (mostly internal blend modes) |
| Flags | deprecated 84, internal 33, experimental 14 |
| With `<shader>` / no shader | 255 / 46 |
| Multi-group | 10 |
| With `<passes>` | 49 (66 `target` attributes; buffers like `hblur`, `xDistBuf`, `blurBuf`, `downImg`) |
| With `<iterations>` | 5 |
| Scripts | 43 effects (38 JS, 6 external elements); 11 also have shaders |
| `<strings>` inline | 30 |
| Param elements | spinner 1033, texture 370, slider 210, switch 202, color 196, selector 163 (646 choices), point 152, section 107, tip 18, xyz 16, hue-disc 13, orient 11, float 3 |
| Texture `srcType` | content 255, buffer 64, comp 43, image 6 |
| Spinner `type` | percent 215, angle 121, hz 8, relative-percent 8, seconds 2, kelvin 1, angle-range 1, rpm 1 |
| Affinity used | media 7, text! 6, transform-animation! 2, stroke! 1, freehand! 1, animation! 1 |
| In premium list (`AbstractC15412Md`) | 72 |

## 14. Plaintext effect catalog

Columns: **#P** = parameters excluding `section`/`tip`. **param types** abbreviations: tex, sel, spin, sld, sw, sec, col, pt, hdisc, ori, xyz, float, tip (`x2` = count). **grp** = shader groups. **pass** = `<pass>` count (0 = implicit single pass). **iter** = `<iterations>` (`/param`). **script**: `js` or `ext:<builtin>`. **flags**: dep = deprecated, int = internal, exp = experimental, MO = `membersOnly` tag, P = in the premium list, preN = inline presets. Generated by a read-only script (`python3 -I`, ElementTree) over `apktool/assets/effects/*.xml`.

| # | File | id (prefix `com.alightcreative.`) | cat | type | affinity | #P | param types | grp | pass | iter | script | flags |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 360-reorient-sphere.xml | effects.360-reorient-sphere | distort | shader |  | 3 | ori,tex,xyz | 1 | 0 |  |  | MO,P |
| 2 | bend.xml | effects.bendwarp | distort | shader |  | 7 | sec,selx2,spinx4,tex | 1 | 0 |  |  | MO,P |
| 3 | blend-color-burn.xml | blend.colorburn |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 4 | blend-color-dodge.xml | blend.colordodge |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 5 | blend-color-multiply.xml | blend.colormultiply |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 6 | blend-color.xml | blend.color |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 7 | blend-darken.xml | blend.darken |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 8 | blend-darker-color.xml | blend.darkercolor |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 9 | blend-diff.xml | blend.diff |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 10 | blend-divide.xml | blend.divide |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 11 | blend-exclusion.xml | blend.exclusion |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 12 | blend-hard-light.xml | blend.hardlight |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 13 | blend-hue.xml | blend.hue |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 14 | blend-lighten.xml | blend.lighten |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 15 | blend-lighter-color.xml | blend.lightercolor |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 16 | blend-linear-burn.xml | blend.linearburn |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 17 | blend-linear-dodge.xml | blend.lineardodge |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 18 | blend-linear-light.xml | blend.linearlight |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 19 | blend-luminance.xml | blend.luminance |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 20 | blend-overlay.xml | blend.overlay |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 21 | blend-pin-light.xml | blend.pinlight |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 22 | blend-saturation.xml | blend.saturation |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 23 | blend-soft-light.xml | blend.softlight |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 24 | blend-soft-overlay.xml | blend.softoverlay |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 25 | blend-subtract.xml | blend.subtract |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 26 | blend-vivid-light.xml | blend.vividlight |  | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 27 | blink.xml | effects.blink | opacity | shader |  | 1 | spin | 0 | 0 |  | js | dep |
| 28 | blink2.xml | effects.blink2 | opacity | shader |  | 1 | spin | 0 | 0 |  | js |  |
| 29 | blocknoise.xml | effects.blocknoise | procedural | shader |  | 9 | pt,sld,spinx3,swx3,tex | 1 | 0 |  |  | dep |
| 30 | blocknoise2.xml | effects.blocknoise2 | procedural | shader |  | 10 | ptx2,sld,spinx3,swx3,tex | 1 | 0 |  |  |  |
| 31 | boxblur.xml | effects.boxblur | blur | shader |  | 4 | sldx2,texx2 | 1 | 2 | /iter |  | dep |
| 32 | boxblur2.xml | effects.boxblur2 | blur | shader |  | 4 | sld,spin,texx2,tip | 1 | 2 | /iter |  | dep |
| 33 | boxblur3.xml | effects.boxblur3 | blur | shader |  | 4 | spin,texx3,tip | 1 | 3 |  |  |  |
| 34 | brightness-contrast-2.xml | effects.brightcont2 | color | shader | media | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 35 | brightness-contrast.xml | effects.brightcont | color | shader |  | 3 | spinx2,tex | 1 | 0 |  |  | dep |
| 36 | bumpmap.xml | effects.bumpmap | color | shader |  | 24 | colx3,ptx2,secx2,selx3,spinx11,sw,texx4 | 1 | 0 |  |  | dep,MO,P |
| 37 | bumpmap2.xml | effects.bumpmap2 | color | shader |  | 24 | colx3,ptx3,secx2,selx3,spinx10,sw,texx4 | 1 | 0 |  |  | MO,P |
| 38 | cartoon.xml | effects.cartoon | color | shader |  | 3 | col,sld,tex | 1 | 0 |  |  | exp |
| 39 | channelmap.xml | effects.channelmap |  | shader |  | 5 | selx4,tex | 1 | 0 |  |  |  |
| 40 | channelmaphsv.xml | effects.channelmaphsv |  | shader |  | 5 | selx4,tex | 1 | 0 |  |  | MO,P |
| 41 | checker.xml | effects.checker | procedural | shader |  | 8 | col,pt,spinx3,swx2,tex | 1 | 0 |  |  | dep |
| 42 | checker2.xml | effects.checker2 | procedural | shader |  | 8 | col,ptx2,spinx2,swx2,tex | 1 | 0 |  |  |  |
| 43 | checkerdissolve.xml | effects.checkerdissolve | opacity | shader |  | 7 | pt,spinx5,tex | 1 | 0 |  |  | dep,MO,P |
| 44 | checkerdissolve2.xml | effects.checkerdissolve2 | opacity | shader |  | 7 | ptx2,spinx4,tex | 1 | 0 |  |  | MO,P |
| 45 | chromakey-advanced.xml | effects.chromakey-adv | matte | shader |  | 26 | colx4,secx5,selx4,spinx12,swx5,tex | 2 | 1 |  | js |  |
| 46 | chromakey.xml | effects.chromakey | matte | shader |  | 6 | col,spinx2,swx2,tex | 2 | 0 |  | js |  |
| 47 | chromatic-vortexblur.xml | effects.chromaticvortexblur | blur | shader |  | 7 | pt,selx2,spinx3,tex | 1 | 0 |  |  | exp |
| 48 | chromatic-zoomblur.xml | effects.chromaticzoomblur | blur | shader |  | 4 | pt,spin,sw,tex | 1 | 0 |  |  | MO |
| 49 | circularripple.xml | effects.circularripple | distort | shader |  | 7 | pt,spinx5,tex | 1 | 0 |  |  | dep |
| 50 | circularripple2.xml | effects.circularripple2 | distort | shader |  | 7 | pt,spinx5,tex | 1 | 0 |  |  |  |
| 51 | clouds.xml | effects.clouds | procedural | shader |  | 10 | colx2,sldx7,tex | 1 | 0 |  |  | dep,P |
| 52 | clouds2.xml | effects.clouds2 | procedural | shader |  | 10 | colx2,ptx2,sld,spinx4,tex | 1 | 0 |  |  | dep,MO,P |
| 53 | clouds3.xml | effects.clouds3 | procedural | shader |  | 10 | colx2,ptx3,sld,spinx3,tex | 1 | 0 |  |  | MO,P |
| 54 | coloradj.xml | effects.coloradj | color | shader |  | 5 | sldx4,tex | 1 | 0 |  |  | dep |
| 55 | colorbalance.xml | effects.colorbalance | color | shader |  | 11 | secx4,sldx9,sw,tex | 1 | 0 |  |  |  |
| 56 | colorhot.xml | effects.colorhot | color | shader |  | 3 | hdiscx2,tex | 1 | 0 |  |  |  |
| 57 | colorhot2.xml | effects.colorhot2 | color | shader |  | 2 | hdisc,tex | 1 | 0 |  |  | dep |
| 58 | colorize.xml | effects.colorize | color | shader |  | 2 | hdisc,tex | 1 | 0 |  |  |  |
| 59 | colortemperature.xml | effects.colortemperature | color | shader | media | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 60 | colortint.xml | effects.colortint | color | shader |  | 2 | hdisc,tex | 1 | 0 |  |  | dep |
| 61 | colortune.xml | effects.colortune | color | shader | media | 5 | hdiscx4,tex | 1 | 0 |  |  | dep,P |
| 62 | colortune2.xml | effects.colortune2 | color | shader | media | 5 | hdiscx4,tex | 1 | 0 |  |  | MO,P |
| 63 | contour-grad.xml | contourgrad | drawing | shader |  | 9 | colx2,spinx4,sw,texx2 | 1 | 2 |  |  | MO |
| 64 | contour.xml | contour | drawing | shader |  | 10 | col,spinx6,sw,texx2 | 1 | 2 |  |  |  |
| 65 | contourstrips.xml | effects.contourstrips | procedural | shader | media | 16 | colx4,float,sel,spinx6,swx2,texx2 | 1 | 2 |  |  |  |
| 66 | counter.xml | effects.counter | text | text | text! | 2 | spinx2 | 0 | 0 |  | js |  |
| 67 | curl.xml | effects.curl | distort | shader |  | 6 | selx2,spinx3,tex | 1 | 0 |  |  | MO,P |
| 68 | darkglow.xml | effects.darkglow | color | shader |  | 9 | col,sld,spinx3,texx4 | 1 | 4 |  |  |  |
| 69 | dblur.xml | effects.dblur | blur | shader |  | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 70 | difference-matte.xml | effects.differencematte | matte | shader |  | 8 | selx2,spinx4,texx2 | 1 | 0 |  |  | dep,exp |
| 71 | difference.xml | effects.diff | color | shader |  | 2 | texx2 | 1 | 0 |  |  | int |
| 72 | displacemap-radial.xml | effects.displacemaprad | distort | shader |  | 10 | pt,selx3,spinx2,swx2,texx2 | 1 | 0 |  |  | MO,P |
| 73 | displacemap.xml | effects.displacemap | distort | shader |  | 7 | pt,selx2,swx2,texx2 | 1 | 0 |  |  | dep,P |
| 74 | displacemap2.xml | effects.displacemap2 | distort | shader |  | 8 | pt,selx3,swx2,texx2 | 1 | 0 |  |  | dep,MO,P |
| 75 | displacemap3.xml | effects.displacemap3 | distort | shader |  | 8 | pt,selx3,swx2,texx2 | 1 | 0 |  |  | MO,P |
| 76 | dissolve.xml | effects.dissolve | opacity | shader |  | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 77 | dots.xml | effects.dots | procedural | shader |  | 11 | colx2,pt,sld,spinx6,tex | 1 | 0 |  |  | dep |
| 78 | dots2.xml | effects.dots2 | procedural | shader |  | 14 | colx2,pt,sel,sld,spinx8,tex | 1 | 0 |  |  |  |
| 79 | drawing-progress.xml | effects.drawing.progress | drawing | shader |  | 2 | spinx2 | 0 | 0 |  |  |  |
| 80 | echo-keyframe.xml | effects.repeat.echokf | other | shader |  | 4 | sel,spinx3,tip | 0 | 0 |  |  |  |
| 81 | edgeglow.xml | effects.edgeglow | drawing | shader |  | 14 | colx2,sld,spinx7,sw,texx3 | 1 | 3 |  |  | P |
| 82 | electricedges.xml | effects.electricedges | drawing | shader |  | 24 | colx3,float,secx2,spinx16,sw,texx3 | 1 | 2 |  |  | P |
| 83 | energybeam.xml | effects.energybeam | procedural | shader |  | 22 | colx3,ptx2,secx2,sel,spinx15,tex | 1 | 0 |  |  | MO |
| 84 | exposure.xml | effects.exposure | color | shader | media | 4 | spinx3,tex | 1 | 0 |  |  |  |
| 85 | facemotion.xml | effects.facemotion | transform | shader |  | 0 |  | 0 | 0 |  | js | dep |
| 86 | fade.xml | effects.fade | opacity | shader |  | 2 | spinx2 | 0 | 0 |  | js |  |
| 87 | fastboxblur.xml | effects.fastboxblur | blur | shader |  | 6 | sld,spin,texx4,tip | 1 | 4 | /iter |  | dep |
| 88 | feather.xml | effects.feather | opacity | shader |  | 6 | sld,spin,texx4,tip | 1 | 4 | /iter |  |  |
| 89 | fillbehind.xml | effects.fillbehind | other | shader |  | 19 | colx2,ptx2,spinx13,texx2 | 1 | 2 |  |  |  |
| 90 | findedges-edgeglow.xml | effects.findedges-edgeglow | drawing | shader |  | 4 | spinx2,sw,tex | 1 | 0 |  |  | int |
| 91 | findedges.xml | effects.findedges | drawing | shader |  | 4 | spinx2,sw,tex | 1 | 0 |  |  |  |
| 92 | flicker.xml | effects.flicker | opacity | shader |  | 4 | sel,spinx3 | 0 | 0 |  | js | dep |
| 93 | flicker2.xml | effects.flicker2 | opacity | shader |  | 4 | sel,spinx3 | 0 | 0 |  | js |  |
| 94 | flip.xml | effects.flip | 3d | shader |  | 10 | col,sec,spinx7,sw,tex | 1 | 0 |  |  | dep |
| 95 | flip2.xml | effects.flip2 | 3d | shader |  | 13 | colx2,secx2,spinx8,swx2,tex | 1 | 0 |  |  | dep |
| 96 | flip3.xml | effects.flip3 | 3d | shader |  | 17 | colx2,ptx2,secx2,spinx10,swx2,tex | 1 | 0 |  |  |  |
| 97 | fourcolorgradient.xml | fourcolorgradient | color | shader |  | 12 | colx4,ptx4,sel,sld,spin,tex | 1 | 0 |  |  | MO |
| 98 | fractalwarp.xml | effects.fractalwarp | distort | shader |  | 7 | sldx6,tex | 1 | 0 |  |  | dep,P |
| 99 | fractalwarp2.xml | effects.fractalwarp2 | distort | shader |  | 10 | sldx8,sw,tex | 1 | 0 |  |  | dep,P |
| 100 | fractalwarp3.xml | effects.fractalwarp3 | distort | shader |  | 8 | ptx2,sld,spinx3,sw,tex | 1 | 0 |  |  | dep,P |
| 101 | fractalwarp4.xml | effects.fractalwarp4 | distort | shader |  | 8 | ptx2,sld,spinx3,sw,tex | 1 | 0 |  |  | P |
| 102 | gaussianblur.xml | effects.gaussianblur | blur | shader |  | 5 | spin,texx4 | 1 | 4 |  | js |  |
| 103 | glass.xml | effect.glass | distort | shader |  | 15 | colx2,sldx10,texx3 | 1 | 2 |  |  | dep |
| 104 | glass2.xml | effect.glass2 | distort | shader |  | 13 | colx2,secx2,spinx8,texx3 | 1 | 2 |  |  | MO |
| 105 | glow-inner.xml | inner-glow | drawing | shader |  | 7 | col,sel,spinx3,texx2 | 1 | 2 |  |  |  |
| 106 | glow.xml | glow | drawing | shader |  | 8 | col,sel,spinx3,texx3 | 1 | 2 |  |  |  |
| 107 | glowscan.xml | effects.glowscan | drawing | shader |  | 10 | col,sld,spinx6,texx2 | 1 | 2 |  |  | MO,P |
| 108 | gradientdisplace.xml | effects.gradientdisplace | distort | shader |  | 4 | spinx2,texx2 | 1 | 0 |  |  | exp |
| 109 | gradientmap.xml | gradientmap | color | shader |  | 3 | colx2,tex | 1 | 0 |  |  | MO |
| 110 | gradientoverlay.xml | gradientoverlay | color | shader |  | 9 | colx2,pt,selx2,spinx3,tex | 1 | 0 |  |  | dep |
| 111 | gradientoverlay2.xml | gradientoverlay2 | color | shader |  | 9 | colx2,pt,selx2,spinx3,tex | 1 | 0 |  |  |  |
| 112 | grid.xml | effects.grid | procedural | shader |  | 8 | col,pt,spinx3,swx2,tex | 1 | 0 |  |  | dep |
| 113 | grid2.xml | effects.grid2 | procedural | shader |  | 8 | col,pt,spinx3,swx2,tex | 1 | 0 |  |  |  |
| 114 | grow-parts.xml | effect.growparts | transform | shader |  | 2 | sld,spin | 0 | 0 |  | ext:growparts | exp |
| 115 | grunge.xml | effects.grunge | procedural | shader |  | 164 | colx9,ptx12,secx11,selx18,sldx11,spinx81,swx29,texx4 | 1 | 2 |  |  |  |
| 116 | halftonecmyk.xml | effects.halftonedotscmyk | drawing | shader |  | 6 | spinx5,tex | 1 | 0 |  |  |  |
| 117 | halftonedots.xml | effects.halftonedots | drawing | shader |  | 7 | colx2,spinx4,tex | 1 | 0 |  |  |  |
| 118 | halftonelines.xml | effects.halftonelines | drawing | shader |  | 7 | colx2,spinx4,tex | 1 | 0 |  |  |  |
| 119 | hexarray.xml | effects.hexarray | procedural | shader |  | 16 | colx3,pt,selx2,spinx6,swx3,tex | 1 | 0 |  |  |  |
| 120 | hexrotate.xml | effects.hexrotate | distort | shader |  | 11 | ptx2,sec,spinx6,swx2,tex | 1 | 0 |  |  |  |
| 121 | hexshift.xml | effects.hexshift | distort | shader |  | 9 | ptx2,spinx4,swx2,tex | 1 | 0 |  |  |  |
| 122 | hextile.xml | effects.hextile | distort | shader |  | 12 | pt,sel,spinx7,swx2,tex | 1 | 0 |  |  |  |
| 123 | highlight-shadow.xml | effects.highlightshadow | color | shader |  | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 124 | hueshift.xml | effects.hueshift | color | shader |  | 2 | spin,tex | 1 | 0 |  |  |  |
| 125 | innerblur.xml | effects.innerblur | blur | shader |  | 4 | sld,spin,texx2,tip | 1 | 2 | /iter |  |  |
| 126 | internal-border-center.xml | internal.border-center |  | shader |  | 4 | col,sld,texx2 | 1 | 2 |  |  | int |
| 127 | internal-border-inside.xml | internal.border-inside |  | shader |  | 4 | col,sld,texx2 | 1 | 2 |  |  | int |
| 128 | internal-border-outside.xml | internal.border-outside |  | shader |  | 4 | col,sld,texx2 | 1 | 2 |  |  | int |
| 129 | internal-border-three.xml | internal.border-three |  | shader |  | 12 | colx3,selx3,sldx4,texx2 | 1 | 2 |  |  | int |
| 130 | internal-border-two.xml | internal.border-two |  | shader |  | 9 | colx2,selx2,sldx3,texx2 | 1 | 2 |  |  | int |
| 131 | internal-border.xml | internal.border |  | shader |  | 30 | colx9,selx9,sldx10,texx2 | 1 | 2 |  |  | int |
| 132 | internal-shadow.xml | internal.shadow |  | shader |  | 8 | col,sldx2,spinx2,texx3 | 1 | 3 |  |  | int |
| 133 | invert.xml | effects.invert | color | shader |  | 4 | swx3,tex | 1 | 0 |  |  |  |
| 134 | irridescence.xml | effects.irridescence | procedural | shader |  | 7 | sldx6,tex | 1 | 0 |  |  | dep |
| 135 | irridescence2.xml | effects.irridescence2 | procedural | shader |  | 7 | pt,spinx5,tex | 1 | 0 |  |  |  |
| 136 | jitter.xml | effects.jitter | transform | shader |  | 6 | sld,spinx5 | 0 | 0 |  | js |  |
| 137 | kaleidoscope.xml | effects.kaleidoscope | distort | shader |  | 5 | pt,sld,spin,sw,tex | 1 | 0 |  |  |  |
| 138 | layernormtest.xml | effects.layernormtest | color | shader |  | 3 | sldx2,tex | 1 | 0 |  |  | dep |
| 139 | lensblur.xml | effects.lensblur | blur | shader |  | 5 | sldx4,tex | 1 | 0 |  |  | dep,P |
| 140 | lensblur2.xml | effects.lensblur2 | blur | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  | MO,P |
| 141 | lensflare.xml | effects.lensflare | procedural | shader |  | 9 | col,pt,sel,sld,spinx4,tex | 1 | 0 |  |  | MO,P |
| 142 | lift.xml | effects.lift |  | shader |  | 3 | spin,texx2,tip | 1 | 0 |  |  |  |
| 143 | lightglow.xml | effects.lightglow | color | shader |  | 11 | col,sld,spinx5,texx4 | 1 | 4 |  |  |  |
| 144 | lightning.xml | effects.lightning | procedural | shader |  | 17 | colx3,ptx2,sel,sldx2,spinx7,sw,tex | 1 | 0 |  |  | MO,P |
| 145 | longshadow.xml | effects.longshadow | color | shader |  | 9 | col,sel,spinx6,tex | 1 | 0 |  |  | dep |
| 146 | longshadow2.xml | effects.longshadow2 | color | shader |  | 9 | col,sel,spinx6,tex | 1 | 0 |  |  |  |
| 147 | lumakey.xml | effects.lumakey | matte | shader |  | 4 | sldx2,sw,tex | 1 | 2 |  |  | dep,P |
| 148 | lumakey2.xml | effects.lumakey2 | matte | shader |  | 6 | sld,spinx2,swx2,tex | 1 | 2 |  |  | dep,MO,P |
| 149 | lumakey3.xml | effects.lumakey3 | matte | shader |  | 6 | spinx3,swx2,tex | 1 | 0 |  |  | MO,P |
| 150 | lumastamper.xml | effects.lumastamper | matte | shader |  | 6 | col,spinx3,sw,tex | 1 | 0 |  |  | P |
| 151 | magnify-background.xml | effects.magnifybg | other | shader |  | 5 | sel,spin,sw,texx2 | 1 | 0 |  |  |  |
| 152 | maskblur.xml | effects.maskblur | blur | shader |  | 5 | sel,spin,texx3 | 1 | 2 |  |  |  |
| 153 | mattechoke.xml | mattechoke | matte | shader |  | 5 | spinx2,sw,texx2 | 1 | 2 |  |  | dep |
| 154 | mattechoke2.xml | effects.mattechoke | matte | shader |  | 5 | spinx2,sw,texx2 | 1 | 2 |  |  |  |
| 155 | mattefringe.xml | effects.mattefringe | matte | shader |  | 11 | colx3,secx3,spinx5,texx3 | 1 | 2 |  |  |  |
| 156 | mirror.xml | effects.mirror | distort | shader |  | 5 | selx2,spinx2,tex | 1 | 0 |  |  |  |
| 157 | morph-path.xml | effect.morphpath | transform | shader |  | 1 | spin | 0 | 0 |  | ext:morphpath | exp |
| 158 | mosaic.xml | effects.mosaic | blur | shader |  | 4 | pt,spin,texx2 | 1 | 2 |  |  |  |
| 159 | motionblur.xml | effects.motionblur | blur | shader |  | 5 | sld,swx3,tex,tip | 3 | 0 |  | js | dep |
| 160 | motionblur2.xml | effects.motionblur2 | blur | shader |  | 5 | sld,swx3,tex,tip | 3 | 0 |  | js | dep |
| 161 | motionblur3.xml | effects.motionblur3 | blur | shader | transform-animation! | 5 | sld,swx3,tex,tip | 3 | 0 |  | js | dep |
| 162 | motionblur4.xml | effects.motionblur4 | blur | shader | transform-animation! | 5 | sld,swx3,tex,tip | 3 | 0 |  | js |  |
| 163 | move-along-path.xml | effect.movealongpath | transform | shader |  | 5 | pt,spinx3,sw | 0 | 0 |  | ext:movealongpath | dep |
| 164 | move-along-path2.xml | effect.movealongpath2 | transform | shader |  | 5 | pt,spinx3,sw | 0 | 0 |  | ext:movealongpath2 | dep,MO |
| 165 | move-along-path3.xml | effect.movealongpath3 | transform | shader |  | 5 | pt,spinx3,sw | 0 | 0 |  | ext:movealongpath3 | MO |
| 166 | noise.xml | effects.noise | procedural | shader |  | 8 | sldx4,swx3,tex | 1 | 0 |  |  | dep,P |
| 167 | noise2.xml | effects.noise2 | procedural | shader |  | 7 | pt,sld,spin,swx3,tex | 1 | 0 |  |  | dep,MO,P |
| 168 | noise3.xml | effects.noise3 | procedural | shader |  | 7 | pt,sld,spin,swx3,tex | 1 | 0 |  |  | MO,P |
| 169 | offset.xml | effects.offset | transform | shader |  | 4 | pt,spin,sw,tex | 1 | 0 |  |  |  |
| 170 | omino-diffusion.xml | effects.ominodiff | procedural | shader |  | 15 | colx6,sec,selx2,spinx6,tex | 1 | 0 |  |  | P |
| 171 | omino-glass.xml | effects.ominoglass | distort | shader |  | 24 | colx2,pt,secx2,sel,sldx2,spinx13,sw,texx4 | 1 | 3 |  |  | P |
| 172 | oscillate.xml | effects.oscillate | transform | shader |  | 4 | sel,sld,spinx2 | 0 | 0 |  | js | dep |
| 173 | oscillate2.xml | effects.oscillate2 | transform | shader |  | 5 | sel,spinx4 | 0 | 0 |  | js | dep |
| 174 | oscillate3.xml | effects.oscillate3 | transform | shader |  | 6 | selx2,spinx4 | 0 | 0 |  | js |  |
| 175 | outline-bad.xml | effects.outlinebad |  | shader |  | 3 | sld,texx2 | 1 | 2 |  |  | dep |
| 176 | outline-basic.xml | effects.outlinebasic |  | shader |  | 3 | sld,texx2 | 1 | 2 |  |  | dep |
| 177 | outline.xml | effects.outline |  | shader |  | 3 | sld,texx2 | 1 | 2 |  |  | dep |
| 178 | pagecurl.xml | effects.pagecurl | 3d | shader |  | 20 | colx4,secx4,selx3,spinx10,sw,texx2 | 1 | 2 |  |  | P |
| 179 | palette-map.xml | effects.palettemap | color | shader |  | 12 | colx8,sec,sel,spin,sw,tex | 1 | 0 |  |  |  |
| 180 | parenthelper.xml | effects.parenthelper |  | shader |  | 6 | selx3,spinx3,tip | 0 | 0 |  |  |  |
| 181 | perlindisplace.xml | effects.perlindisplace | transform | shader |  | 4 | sel,sldx2,spin | 0 | 0 |  | js | dep |
| 182 | pinchbulge.xml | effects.pinchbulge | distort | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  | dep |
| 183 | pinchbulge2.xml | effects.pinchbulge2 | distort | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  |  |
| 184 | pinchbulgeinside.xml | effects.pinchbulgeinside | distort | shader |  | 6 | pt,spinx3,sw,tex | 1 | 0 |  |  | MO,P |
| 185 | pixelate.xml | effects.pixelate | distort | shader |  | 9 | pt,sec,spinx6,sw,tex | 1 | 0 |  |  | dep |
| 186 | pixelate2.xml | effects.pixelate2 | distort | shader |  | 9 | ptx2,sec,spinx5,sw,tex | 1 | 0 |  |  |  |
| 187 | polar.xml | effects.polar | distort | shader |  | 11 | pt,sld,spinx6,swx2,tex | 1 | 0 |  |  | MO,P |
| 188 | posterize.xml | effects.posterize | color | shader |  | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 189 | pulsate.xml | effects.pulsate | transform | shader |  | 5 | sel,spinx4 | 0 | 0 |  | js | dep |
| 190 | pulsate2.xml | effects.pulsate2 | transform | shader |  | 5 | sel,spinx4 | 0 | 0 |  | js |  |
| 191 | pulse-opacity.xml | effects.pulseopacity | opacity | shader |  | 4 | sel,sld,spinx2 | 0 | 0 |  | js | dep |
| 192 | pulse_opacity2.xml | effects.pulseopacity2 | opacity | shader |  | 4 | sel,spinx3 | 0 | 0 |  | js |  |
| 193 | radial_rays.xml | effects.radialrays | procedural | shader |  | 15 | col,pt,secx4,sel,sld,spinx10,tex | 1 | 0 |  |  |  |
| 194 | radialshadow.xml | effects.radialshadow | color | shader |  | 12 | colx2,pt,sel,spinx7,tex | 1 | 0 |  |  | dep,P |
| 195 | radialshadow2.xml | effects.radialshadow2 | color | shader |  | 10 | col,pt,sel,sld,spinx5,tex | 1 | 0 |  |  | MO,P |
| 196 | radialwipe.xml | effects.radialwipe | matte | shader |  | 7 | pt,sel,sld,spinx3,tex | 1 | 0 |  |  |  |
| 197 | randomdisplace.xml | effects.randomdisplace | transform | shader |  | 4 | spinx4 | 0 | 0 |  | js |  |
| 198 | rays.xml | effects.rays | color | shader |  | 9 | colx2,pt,sldx2,spinx3,tex | 1 | 0 |  |  |  |
| 199 | repeat-grid.xml | effects.repeat.grid | repeat | shader |  | 20 | col,ptx2,secx5,sel,sldx3,spinx10,swx3 | 0 | 0 |  |  | MO,P |
| 200 | repeat-line.xml | effects.repeat.line | repeat | shader |  | 19 | col,ptx2,secx5,sel,sldx3,spinx9,swx3 | 0 | 0 |  |  | MO,P |
| 201 | repeat-path.xml | effects.repeat.path | repeat | shader |  | 22 | col,pt,secx5,sel,sldx3,spinx12,swx4 | 0 | 0 |  |  | MO,P |
| 202 | repeat-radial.xml | effects.repeat.radial | repeat | shader |  | 23 | col,pt,secx5,sel,sldx3,spinx14,swx3 | 0 | 0 |  |  |  |
| 203 | repeat-scatter.xml | effects.repeat.scatter | repeat | shader |  | 21 | col,pt,secx5,sel,sldx3,spinx12,swx3 | 0 | 0 |  |  | MO,P |
| 204 | repeat.xml | effects.repeat | repeat | shader |  | 6 | pt,spinx5 | 0 | 0 |  |  |  |
| 205 | replacecolor.xml | replacecolor | color | shader |  | 7 | colx2,spinx3,sw,tex | 2 | 0 |  | js |  |
| 206 | rgb-gamma.xml | effects.rgb-gamma | color | shader |  | 4 | spinx3,tex | 1 | 0 |  |  | exp |
| 207 | rgb-mixer.xml | effects.rgb-mixer | color | shader |  | 6 | colx3,spinx2,tex | 1 | 0 |  |  | exp |
| 208 | rgbsep.xml | effects.rgbsep | color | shader |  | 5 | selx2,spinx2,tex | 1 | 0 |  |  |  |
| 209 | ribbon.xml | effects.ribbon | procedural | shader |  | 12 | colx2,sld,spinx7,sw,tex | 1 | 0 |  |  | MO,P |
| 210 | ridges.xml | effects.ridges | procedural | shader |  | 11 | colx2,ptx2,sld,spinx5,tex | 1 | 0 |  |  | dep,MO,P |
| 211 | ridges2.xml | effects.ridges2 | procedural | shader |  | 11 | colx2,ptx3,sld,spinx4,tex | 1 | 0 |  |  | MO,P |
| 212 | roughenedges.xml | effects.roughenedges | drawing | shader |  | 6 | sld,spinx4,tex | 1 | 0 |  |  |  |
| 213 | s3d-box.xml | effects.box | 3d | shader |  | 26 | col,ori,ptx2,secx3,sel,sld,spinx15,swx2,tex,tip,xyzx2 | 1 | 0 |  |  | MO,P |
| 214 | s3d-extrude.xml | effects.extrude | 3d | shader |  | 23 | colx3,float,ori,pt,secx3,sel,sldx3,spinx9,texx2,tip,xyzx2 | 1 | 2 |  |  | MO,P |
| 215 | s3d-octahedron.xml | effects.octahedron | 3d | shader |  | 25 | col,ori,ptx2,secx3,sel,sld,spinx15,sw,tex,tip,xyzx2 | 1 | 0 |  |  | MO,P |
| 216 | s3d-pyramid.xml | effects.pyramid | 3d | shader |  | 25 | col,ori,ptx2,secx3,sel,sld,spinx15,sw,tex,tip,xyzx2 | 1 | 0 |  |  | MO,P |
| 217 | s3d-torus.xml | effects.torus | 3d | shader |  | 23 | col,ori,ptx2,secx3,sel,sld,spinx13,sw,tex,tip,xyzx2 | 1 | 0 |  |  | MO,P |
| 218 | s3d-triprism.xml | effects.triprism | 3d | shader |  | 21 | col,ori,ptx2,secx2,sel,spinx14,sw,tex | 1 | 0 |  |  | dep,exp |
| 219 | s3d-triprism2.xml | effects.triprism2 | 3d | shader |  | 21 | col,ori,ptx3,secx2,sel,spinx13,sw,tex | 1 | 0 |  |  | exp |
| 220 | scaleassist.xml | effects.scaleassist | transform | shader |  | 3 | sel,spinx2 | 0 | 0 |  | js |  |
| 221 | shadow.xml | effects.shadow |  | shader |  | 5 | sldx3,texx2 | 1 | 2 |  |  | dep |
| 222 | shake-parts.xml | effect.shakeparts | transform | shader |  | 2 | spinx2 | 0 | 0 |  | ext:shakeparts | exp |
| 223 | shake.xml | effects.shake | transform | shader |  | 6 | spinx6 | 0 | 0 |  | js | dep |
| 224 | shake2.xml | effects.shake2 | transform | shader |  | 7 | spinx7 | 0 | 0 |  | js |  |
| 225 | shapefield.xml | effects.shapefield | repeat | shader |  | 22 | colx3,selx2,sld,spinx11,swx3,tex,xyz | 1 | 0 |  |  |  |
| 226 | sharpen.xml | effects.sharpen | blur | shader |  | 3 | spinx2,tex | 1 | 0 |  |  |  |
| 227 | simplestars.xml | effects.simplestars | procedural | shader |  | 10 | col,pt,sel,sld,spinx5,tex | 1 | 0 |  |  | dep |
| 228 | simplestars2.xml | effects.simplestars2 | procedural | shader |  | 10 | col,sel,sld,spinx5,tex,xyz | 1 | 0 |  |  |  |
| 229 | smoothbevel.xml | internal.smoothbevel | drawing | shader |  | 12 | colx2,sldx8,texx2 | 1 | 2 |  |  | MO |
| 230 | smoothedges.xml | effects.smoothedges | drawing | shader |  | 6 | spin,sw,texx4 | 1 | 4 |  |  |  |
| 231 | softglow.xml | effects.softglow | color | shader |  | 11 | col,sld,spinx6,texx3 | 1 | 2 |  |  | P |
| 232 | solidcolor.xml | solidcolor | color | shader |  | 4 | col,sel,spin,tex | 1 | 0 |  |  |  |
| 233 | solidmatte.xml | solidmatte | matte | shader |  | 5 | col,spin,swx2,tex | 1 | 0 |  |  |  |
| 234 | spectralmap.xml | spectralmap | color | shader |  | 11 | colx3,spinx5,swx2,tex | 1 | 0 |  |  |  |
| 235 | spherize.xml | effects.spherize | 3d | shader |  | 11 | col,ori,pt,sec,spinx5,swx2,tex | 1 | 0 |  |  | dep |
| 236 | spill-cleaner.xml | effects.spill-cleanup | matte | shader |  | 5 | spin,texx4 | 1 | 4 |  |  |  |
| 237 | spin.xml | effects.spin | transform | shader |  | 1 | spin | 0 | 0 |  | js |  |
| 238 | spinblur.xml | effects.spinblur | blur | shader |  | 4 | sldx2,spin,tex | 1 | 0 |  |  | dep,P |
| 239 | spinblur2.xml | effects.spinblur2 | blur | shader |  | 3 | pt,spin,tex | 1 | 0 |  |  | MO,P |
| 240 | spotcolor.xml | spotcolor | color | shader |  | 5 | col,spinx3,tex | 2 | 0 |  | js | dep |
| 241 | spotcolor2.xml | spotcolor2 | color | shader |  | 6 | col,spinx4,tex | 2 | 0 |  | js |  |
| 242 | squeeze.xml | effects.squeeze | distort | shader |  | 2 | spin,tex | 1 | 0 |  |  |  |
| 243 | star.xml | effects.star | procedural | shader |  | 9 | col,pt,sel,sld,spinx4,tex | 1 | 0 |  |  |  |
| 244 | starfield.xml | effects.starfield | procedural | shader |  | 5 | sldx4,tex | 1 | 0 |  |  | dep |
| 245 | starfield2.xml | effects.starfield2 | procedural | shader |  | 5 | pt,spinx3,tex | 1 | 0 |  |  | dep |
| 246 | starfield3.xml | effects.starfield3 | procedural | shader |  | 5 | pt,spinx3,tex | 1 | 0 |  |  |  |
| 247 | streaks-linear.xml | effects.streaks | blur | shader |  | 9 | selx4,spinx4,tex | 1 | 0 |  |  |  |
| 248 | streaks-spin.xml | effects.streaks-spin | blur | shader |  | 9 | pt,selx4,spinx3,tex | 1 | 0 |  |  | MO,P |
| 249 | streaks-zoom.xml | effects.streaks-zoom | blur | shader |  | 10 | pt,selx4,spinx3,sw,tex | 1 | 0 |  |  | MO,P |
| 250 | streakstrips.xml | effects.streakstrips | blur | shader | media | 6 | spinx4,sw,tex | 1 | 0 |  |  |  |
| 251 | stretch.xml | effects.stretch | transform | shader |  | 4 | spinx2,sw,tex | 1 | 0 |  |  | dep |
| 252 | stretch2.xml | effects.stretch2 | transform | shader |  | 4 | spinx2,sw,tex | 1 | 0 |  |  |  |
| 253 | stretchsegment.xml | effects.stretchsegment | distort | shader |  | 5 | spinx4,tex | 1 | 0 |  |  | MO,P |
| 254 | stripes.xml | effects.stripes | procedural | shader |  | 9 | col,spinx5,swx2,tex | 1 | 0 |  |  |  |
| 255 | stroke-color.xml | effects.drawing.strokecolor | drawing | shader | stroke! | 1 | col | 0 | 0 |  |  |  |
| 256 | stroke-taper.xml | effects.drawing.stroketaper | drawing | drawing | freehand! | 3 | spinx3 | 0 | 0 |  |  |  |
| 257 | swing.xml | effects.swing | transform | shader |  | 5 | sel,spinx4 | 0 | 0 |  | js | dep |
| 258 | swing2.xml | effects.swing2 | transform | shader |  | 5 | sel,spinx4 | 0 | 0 |  | js |  |
| 259 | swirl.xml | effects.swirl | distort | shader |  | 3 | sldx2,tex | 1 | 0 |  |  | dep |
| 260 | swirl2.xml | effects.swirl2 | distort | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  | dep |
| 261 | swirl3.xml | effects.swirl3 | distort | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  | dep |
| 262 | swirl4.xml | effects.swirl4 | distort | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  |  |
| 263 | test.xml | effects.test |  | shader |  | 2 | sld,tex | 1 | 0 |  |  | dep |
| 264 | test2.xml | effects.test2 |  | shader |  | 2 | texx2 | 1 | 0 |  |  | dep |
| 265 | test3.xml | effects.test3 |  | shader |  | 1 | tex | 1 | 0 |  |  | dep |
| 266 | testblur.xml | effects.testblur |  | shader |  | 3 | sld,texx2 | 1 | 2 |  |  | dep |
| 267 | text-spacing.xml | effects.textspacing | text | text | text! | 2 | spinx2 | 0 | 0 |  |  | MO,P |
| 268 | text-transform.xml | effects.texttransform | text | text | text! | 18 | col,pt,secx5,selx3,sldx2,spinx9,swx2 | 0 | 0 |  |  | MO,P |
| 269 | textprogress.xml | effects.textprogress | text | text | text! | 4 | sel,spinx2,sw | 0 | 0 |  | js |  |
| 270 | textrand.xml | effects.textrand | text | text | text! | 7 | sel,spinx5,sw | 0 | 0 |  | js |  |
| 271 | threshold.xml | effects.threshold | color | shader |  | 5 | sel,spinx2,sw,tex | 1 | 0 |  |  |  |
| 272 | tile.xml | effects.tile | distort | shader |  | 6 | spinx3,swx2,tex | 1 | 0 |  |  |  |
| 273 | tilerotate.xml | effects.tilerotate | distort | shader |  | 9 | pt,sec,spinx6,sw,tex | 1 | 0 |  |  | dep |
| 274 | tilerotate2.xml | effects.tilerotate2 | distort | shader |  | 9 | ptx2,sec,spinx5,sw,tex | 1 | 0 |  |  |  |
| 275 | tileshift.xml | effects.tileshift | distort | shader |  | 8 | pt,spinx5,sw,tex | 1 | 0 |  |  | dep |
| 276 | tileshift2.xml | effects.tileshift2 | distort | shader |  | 8 | ptx2,spinx4,sw,tex | 1 | 0 |  |  |  |
| 277 | timecode.xml | effects.timecode | text | text | text! | 2 | swx2 | 0 | 0 |  | js |  |
| 278 | timequant.xml | effects.timequant |  | shader | animation! | 1 | spin | 0 | 0 |  |  | MO,P |
| 279 | transform.xml | effects.transform | transform | shader |  | 8 | pt,sel,spinx4,sw,tex | 1 | 0 |  |  |  |
| 280 | tunnel.xml | effects.tunnel | 3d | shader |  | 9 | col,spinx6,sw,tex | 1 | 0 |  |  |  |
| 281 | turbulence.xml | effects.turbulence | procedural | shader |  | 11 | colx2,ptx2,sld,spinx5,tex | 1 | 0 |  |  | dep,MO,P |
| 282 | turbulence2.xml | effects.turbulence2 | procedural | shader |  | 14 | colx2,ptx3,sel,sld,spinx6,tex | 1 | 0 |  |  | MO,P |
| 283 | turbulentdisplace.xml | effects.turbulentdisplace | distort | shader |  | 12 | ptx2,sel,sld,spinx6,sw,tex | 1 | 0 |  |  | dep,P |
| 284 | turbulentdisplace2.xml | effects.turbulentdisplace2 | distort | shader |  | 13 | ptx2,sel,sld,spinx6,swx2,tex | 1 | 0 |  |  | dep,MO,P |
| 285 | unsharpmask.xml | effects.unsharpmask | blur | shader |  | 6 | spinx3,sw,texx2 | 1 | 2 |  |  |  |
| 286 | vibrance-saturation.xml | effects.satvib | color | shader |  | 3 | spinx2,tex,tip | 1 | 0 |  |  |  |
| 287 | vignette.xml | effects.vignette | matte | shader |  | 8 | col,spinx5,sw,tex | 1 | 0 |  |  |  |
| 288 | volumetric-clouds.xml | effects.volumetricclouds | procedural | shader |  | 8 | colx2,spinx3,texx2,xyz | 1 | 0 |  |  | exp |
| 289 | voronoi.xml | effects.voronoi | procedural | shader |  | 8 | colx3,spinx4,tex | 1 | 0 |  |  | dep |
| 290 | voronoi2.xml | effects.voronoi2 | procedural | shader |  | 8 | colx3,spinx4,tex | 2 | 0 |  | js |  |
| 291 | vortexblur.xml | effects.vortexblur | blur | shader |  | 4 | pt,spinx2,tex | 1 | 0 |  |  | exp |
| 292 | vr-combined.xml | effects.vrcombined | distort | shader |  | 7 | ori,spinx3,sw,tex,xyz | 1 | 0 |  |  | exp |
| 293 | vr-player.xml | effects.vrplayer | distort | shader |  | 6 | ori,sel,spinx2,tex,xyz | 1 | 0 |  |  | MO,P |
| 294 | warpblur.xml | effects.warpblur | blur | shader |  | 13 | ptx3,sel,sld,spinx5,swx2,tex | 1 | 0 |  |  |  |
| 295 | wavewarp.xml | effects.wavewarp | distort | shader |  | 6 | sldx5,tex | 1 | 0 |  |  | dep |
| 296 | wavewarp2.xml | effects.wavewarp2 | distort | shader |  | 10 | sec,spinx8,sw,tex | 1 | 0 |  |  | MO,P,pre2 |
| 297 | wipe.xml | effects.wipe | matte | shader |  | 5 | spinx4,tex | 1 | 0 |  |  | dep |
| 298 | wipe2.xml | effects.wipe2 | matte | shader |  | 5 | spinx4,tex | 1 | 0 |  |  |  |
| 299 | zoomblur.xml | effects.zoomblur | blur | shader |  | 5 | sldx3,sw,tex | 1 | 0 |  |  | dep,P |
| 300 | zoomblur2.xml | effects.zoomblur2 | blur | shader |  | 4 | pt,spin,sw,tex | 1 | 0 |  |  | dep,P |
| 301 | zoomblur3.xml | effects.zoomblur3 | blur | shader |  | 4 | pt,spin,sw,tex | 1 | 0 |  |  | MO,P |

## 15. Encrypted (mod) effects: names only

510 files in `assets/effects/` begin with the magic `DC C5 A1 01` and cannot be parsed statically (roadblock R2). They are grouped below by the mod thumbnail folder that holds `thumb/<Category>/<stem>.webp`. 16 files have no mod thumbnail. Those are stock-named effects the mod encrypted (`cube`, `cube2`, `s3d-*`, `mirror-flip`, `mosaic-pixel`, `spherize2`, `turbulentdisplace3`), and they include 9 ids from the premium list. Two thumbnails (`Mirror`, `Mosaic`) have no matching XML. File stems are given without `.xml`.

**Procedural** (130): 2D Grass, 2D Tunnel, 2D Tunnel V2, 360° Floor Grid, 3D Ball, 3D Cube Lattice, 3D Meteor (Unfinished), 3D Seascape, 3D Tunnel, Audio Spectrum (Transparent), Aurora, Bioscanner 3D, Bokeh Parallax, Bonfire, Bubble, Cheap Stars, Chromatic Lens Flare, Circular Tail, Clouds 2D, Color Blobs, Color Grid, Colorful Lines Tunnel, ColorGrid V2, Comet, Constellation, Cosine Flow Plasma, Cosine Web, Cosine Web 2 (Filaments), Cosmic Nebula, Cosmic Starfield, Depth Particles, DNA, Dots Field, Dots Spinner, Eclipse, Electric Arc, Electric Rough, Feather Falls, Fiery Border, Fingerprint, Firework Particle, Fireworks, Flame, Floating Rings, Flux Texture, Fractal Texture, Galaxy, Glitch Random Pattern, Glitch Scatter, Glow Fibers, Glow Ribbon+, Glow Tunnels, Gradient Flow, Heat Flames, HighTech Tunnel, Hyperspace 3D, Ink Splash, Isoline, Jelly Cubes, Light Particle, Light Speed, Light Sweep, Lightning (Procedural), Lightning Flash, Lightning Sky, Linescape, Matrix Code, Metal Texture+, Meteor, Neon Fractal Rings, Neon Grid, New Lensflare, New Startrails, Noise Isolines, Noise Tunnel Blue, Perlin Noise (HSV), Pixel Explosion, Plasma, Plasma Wave, Plexus Particle+, Plexus Triangle, Point Tunnel, Polygon Tunnel Arrow, Pro Lens Flare, Procedural Plasma Isolines, Radial Spike Lines, Rain, Rainbow Flares, Raindrops, Rainy Dew+, Random Terrain Map, Retro Grid 3D, Retro Grid and Sun, Retro Grid V2, RGB Strips, Rocks Terrain, Rotating Tiled Boxes Glow, Shaded Light, Shape Voronoi, Simple Grid, Sky Clouds, Smoke Noise, Snow, Snow Falling, Snowflake, Sparks, Spiral Tunnel, Split Cubes Raymarch, Star Trails, Starburst, StarGlow Particle V2, StarGlow Particles, Sunset, Swirl Particles, Synthwave, Truchet Checkerboard, TV Analogue, VCR Noise Overlay, VHS Noise, VHS Tape Noise, Visualizer Bars, Vortex Dust, Voxel Tunnel, Warp Texture+, Warped Grid, Warped Noise Field, Water Ripple Rings, Wings Line, Wireframe Stellations, Wobble Rail Streaks

**Distort and Warp** (82): 3D Cube, 3D Cylinder, 3D Flip, 3D Fold, 3D Glass, 3D Rotate, 3D Shatter, 3D Sphere, 3D Tilt, 3D Water, 3D Wave Sheet, Black Hole, Block Glitch, Chromatic Aberration, Dead GPU Glitch (Beta), Directional Skew, Directional Smear, Distort RGB, Dolly Zoom, Drowned, FBM Time Displace Fade, Fisheye Anti-Fisheye, Fisheye Dome, Fluid Distortion (Curl Noise), Fluid Warp, Ghost, Glass Surface, Glitch Blocks, Glitch Noise, Glitch Noise Lines, Glitch Offset, Glitch Pixel, Glitch RGB, Glitch Slice, Glitch VHS, Height Displace, Lens Distortion, Lens Distortion+, Lens Orb, Liquid Wave, Meltings Screen, NTSC Signal Emulation, Optic Compensation, Page Curl, Parallax 3D, Perfect Slice, Pinch, Pixel Polly, Pixel Sort Glitch, Polar Coordinates, Precision Glitch, Puddle, Raindrops Floor, Rainy Screen, Refraction Warp, Ring Distortion Fade, Ripple (Radial Light), Ripple Water, Shatter, Shatter Break, Shockwave, Smear, Square Break 3D, Surface Waterwave, Sway, Swirl+, Texture Displace, Turbulent Displace, Twist, VHS Distortion, VHS Suite, VR Combined, Warp, Warp Distortion, Warp Magnify, Warp Puff, Warp Waves 2, Warp+, Water Droplets, Water Waves, Wobble, Zig Zag

**Stylize** (66): 3D Bevel, 3D Chrome, 3D Relief, 8-Bit, Anaglyph 3D, Bad Signal, Bayer Dithering, Bloom, Brush Sketch, Bump Map Pro, Clean CRT, Cosmic Burn, Cross Hatch, CRT Emulator, CRT Monitor, Crystallize, Deep Bloom, Dithering, Dreamy Glow, Drop Shadow, Drop Shadow (Gaussian), Edge Glow, Edge Outline, Emboss, Fencing Wire+, Film Damage Dots, Film Glow, Film Grain, Glass Balls, Glitch MaskLines, Halftone, Halftone Dots, Halftone Dots (2), Halftone Plus, Hand Drawn, Heatmap, Hologram, Holomatrix II, JPEG Compression, LED Grid, Light Streak (Horizontal), Low Poly Triangulate, Money Filter, Neural Activity Fade, Neural Network, Normal Map, Oil Painting, Old Film, Ordered Dither, Paper Burn, Pencil Sketch, Pixel Sort, Pro Diffusion, PsykoBlobs, Psykostripes, RGB Motion Split (Beta), SpeedLines+, Toon Shade, TV Damage + Scanlines, VCR Glitch, VHS, VHS Retro, VHS Scanline, VHS Signal, Vignette Pro, Waveloq

**Color** (61): 3 Color Gradient+, 4 Color Gradient+, Advanced Color Adjust, Advanced Color Grading, Advanced Color Grading (2), Advanced Invert, BCC Mixed Colors, Bleach Bypass, CC Glow, CC Toner, Cinematic Color Grade, Cinematic Filters, Color Balance (Legacy), Color Balance HSL, Color Grading Suite, Color Splash, Color Transfer, Colorista, Cross Process, Deep Glow 2, Dream Bloom, Duotone, Fake HDR (Local Contrast), Fast Adjust++, Flicker (Brightness and RGB), Gradient Exposure, Gradient Map, Gradient Map (5-Stop), Gradient Map+, Gradient Overlay+, Gradient Shadow+, HSL Mixer, HSL Secondary, Long Shadow+, Luminance Fog, LUT Stealer, Mojo, Multi-Scale Sharpen, Negative, New Colorize, New ColorTemp, Night Vision, Orange and Teal Tint, Orbiting Gradient Lights, Quad Tones, Quality Enhancer, Rainbow Shift, RGB Channel Levels, RGB Curves Pro, RGB Gamma and Contrast, RGB Split+, Sepia, Solarize, Solid Color Wipe, Solid Color+, Split Tone, Spot Exposure, Thermal Vision, Three Tones, Tone Curve, Tritone

**3D** (58): 3D Background Room, 3D Book, 3D City (Raymarched), 3D Donut, 3D Extrude Flat, 3D Extrude PointLight, 3D Monitor Scene (Raymarched), 3D Particles, 3D Particles (Beta), 3D Point Cloud, Anvil, Arrow, Barrel, Bowl, Bullet, Capsule, Chain Link, Coin, Cone, Crystal, Cube Frame, Cube Skybox, Diamond, Dome, Dumbbell, Egg, Frustum, Gem, Half Torus, Heptagon Prism, Hex Nut, Lens, Mushroom, Obelisk, Octagon Prism, Pentagon Prism, Round Cross, Round Plus, Rounded Box, Rounded Cone, Rounded Cylinder, Rounded Hex Prism, Rounded Pyramid, Rounded Triangular Prism, Saucer, Snowman, Sphere, Spinning Top, Spool, Square Tube, Star Burst, Star Tunnel, Starry Planes, Tablet, Teardrop, Tetrahedron, Tube, Wedge

**Blur and Sharpen** (27): BCC Blur V, Bokeh Blur, Bokeh Lens Blur, Circular Mask Gaussian Blur, Denoise + Sharpen, Directional Blur H (Gaussian), Directional Blur V (Gaussian), Directional Blur V (Gaussian, Wide), Directional Blur++, Edge Blur, Frequency Sharpen, Frosted, Frosted Blur, Frosted Glass, Gaussian Blur + Exposure, Hexagon Blur, Horizontal Blur (BoxGaussian), Horizontal Gaussian Blur (Wide), Minimax, Motion Blur+, Multi-Scale Sharpen (2), Rays Generate, Sharpen (High-Pass), Sharpen V3, Smooth Chromatic, Twitch, Zoom Blur Trails

**Move and Transform** (16): 2D Camera Shake (Wiggle), 3D Perspective Rotation (Beta), Advanced Shake, Corner Pin (Beta), Corner Pin (Fixed), Dissolve Shake, Dissolve Shake (2), Impact Shake, Manual Shake, Manual Shake 2, Motion Transform (Tile Shift + Blur), Object Evolution, S_Pos Shake, S_Shake Ultra, Sine Shake (Transform), Transform Offset

**Drawing** (16): 3D Pop Out, Cartoon Outline, Drop Shadow+, Edge Colorize, Edge Line, Glow (Classic), Light Rays, Neon Edges, Saber, Simple Stroke, Smooth Bevel+, Soft Border, Sparkle, Star Glint, Stars Glint V2, Stroke+

**(no thumb)** (16): cube, cube2, mirror-flip, mosaic-pixel, s3d-cylinder, s3d-ellipsoid, s3d-heart, s3d-heart2, s3d-hexprism, s3d-hollowbox, s3d-plus, s3d-ring, s3d-starpoly, s3d-starprism, spherize2, turbulentdisplace3

**Light and Glow** (13): 3D Normal Light, Bevel + Light Sweep, Chromatic Glow, Deep Glow+, DeepGlow Enhanced, Edge Rays, Film Halation, Lens Flare, Lens Flare (Anamorphic), Ripple Lighting, S_GlowAura, Scan Wave, Spotlight

**Matte and Mask** (12): BlackBar Maker+, Circle Wipe Mask, Color-Luma Key, Eye Split, Fade Noise, Glint (Luma Threshold), Luma Stamper+, Rays Edge Detect, Rounded Edge Mask, Shatter (Voronoi MP), Unmult, Wipe+

**Transition** (9): Break Transition (Beta), Burning Wipe+, Checkerboard Wipe, Liquid Wipe, Particle Dissolve, Pixelate Wipe, Time Slice Mask, Time Slice Wipe, Wipe Plasma

**Other** (4): Adjustment Layer, Color Palette Presets, Noise Reduction, Quality Group Fixer

## Rebuild notes

* **Keep the XML schema byte-compatible.** Effect ids, param ids (which are also uniform names and project property keys), `srcType` strings (`comp`, not `composition`) and the defaults in §3 to §5 are part of the project file contract. Old projects reference deprecated effects, so keep loading them, and hide them only in the browser.
* **Reproduce the GLSL wrapper exactly.** Effect sources assume the built-ins in §5.3, `texture2DCv`, the `AC_ImageInfo` struct, row-vector matrix multiplication with transposed uploads, Y-up normalized `acScreenNorm`, and the helper fallback (`saturate`, int `min/max/abs/clamp`). A modern port (Vulkan/Metal/WebGPU) can transpile GLSL ES 1.00 with the same prelude. Bind built-ins through a uniform block, and keep the names for source compatibility.
* **Parameter evaluation.** Keep the accumulation semantics for `rpm`/`hz` spinners (integrate at 120 Hz), and keep `acIter` = −1 when an effect has no iteration param.
* **Passes and buffers.** Allocate buffer textures per application at layer size / `downsample`, cleared to transparent. A pass may not sample its own target. Implement `blend` as documented (`normal`/`overwrite`), even though this build ignores it, because effect authors set it intentionally.
* **Iterations × groups expansion** happens before the layer effect chain. Each expansion step consumes the previous output.
* **Preset loading** depends on the layer-label grammar (§9.2) and on English string resources for slugs and codes. Precompute presets at build time instead of parsing scene XMLs on device.
* **Gating.** Store the "member effects" list as data (a remote config or a manifest field) instead of a hard-coded list. Keep the staff/experimental flag separate from purchase state.
* **Integrity.** The original hashes all effect XML into `effectSig` and arms a delayed crash. A rebuild should sign the effect bundle (e.g. a manifest of SHA-256 sums with a signature) and fail closed at load, not later.
* **Thumbnails.** Generate them offline from the slug rule (§10) and ship `<slug>.webp` plus `<slug>_bg.webp`.
* The 510 encrypted mod effects are third-party content. Do not depend on them. The 301 plaintext files are a complete reference for the schema.

## Open questions

* Exact membership predicates of the 14 browser categories, which are PairIP native stubs in `p482yc/AbstractC17893DT` (R1). The mapping in §3.3 is inferred from `category` attributes.
* Which UI uses the derived `MembersOnly` tag, beyond the badge and the export check that read the id list directly.
* Where `EXPECTED_EFFECT_DIGEST` is compared with `effectSig`. The comparison is likely in PairIP-protected `MainActivity` code; under the mod the digest would not match unless patched.
* The exact semantics of `extend`/`extend-match` timing. `copyAdjustingValue` is applied with the constant L/P, and the purpose of the value mapping is unclear.
* `acTime`/`acStartTime`/`acEndTime` units. They come from `gctx.S()` getters (`nr`, `t`, `rl`) and are assumed to be seconds.
* How the mod resolves thumbnails in `thumb/<Category>/` and decrypts `DC C5 A1 01` blobs (native `s.C18708.m88045`). See [24-protection-and-mod.md](24-protection-and-mod.md).
* The meaning of `afxver="2"` and `compat="acScreenNorm-y"`. They are ignored here, which suggests a newer upstream parser handles a Y-flip compatibility mode.
* `srcType="user"` textures throw in this renderer. It is unknown whether a different code path (e.g. a media-picker binding in the editor) substitutes them before rendering.
