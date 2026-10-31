# Effects library: plan

**Goal:** bring every effect users can see in Gold Motion 7.0.2 (1,455 effects) into motionZ.
- Each effect keeps the same settings as Gold Motion: names, defaults, ranges, steps, units, choices and order.
- A beginner can find and apply an effect in two taps. A pro gets every setting, keyframes, expressions and the effect stack.

**Source of truth:** `analysis/gold-motion-7.0.2/` (`effects.md`, `effects.json`, `effects.csv`), and the effect XMLs inside `apk/targets/gold-motion-7.0.2.apk` (`assets/effects*/`).

**Branch:** `feat/effects`, cut from `feat/editor-v3`. Merged only after you test a phone build.

## Ground rules

- **Atomic commits** with conventional messages. No AI attribution.
- **Commit gate:** a commit happens only when `tools/check.sh` exits 0, and pushes follow each commit.
- **Never commit the APK.** Converted effect files are committed; the extraction script reads the APK from `apk/targets/`.
- **Provenance:** every converted effect records its origin, the Gold id plus the XML file path. That makes any single effect easy to find, swap or remove later.
- **Test locally first.** The host renders effects with real OpenGL ES 3 through Mesa, so almost all checking needs no phone. Test Lab is kept for three checkpoints (see Testing).
- **Speed:** a converter does the bulk work. Sub-agents work in parallel on the hand-made groups (multi-pass fixes, text and drawing effects, scripts), each in its own commits.

## What has to match ("same settings")

For every effect, the generated manifest carries what the Gold XML defines:

| Gold XML | motionZ manifest |
|---|---|
| `id`, `name`, `desc`, `category`, tags | `id` (prefixed `gm.`), `name`, `description`, `category`, `tags`, `origin` |
| `localizedStrings` | `[l10n.<lang>]` names and labels |
| Slider `default min max step`, with types: float, integer, percent, relative %, angle, angle range, seconds, frames, Hz, RPM, Kelvin | float or int param with the same default, range and step, and a `display` unit. Percent shows as %, Kelvin as K, and so on. |
| Slider extras: `ticks`, `snap`, `logscale`, `multiplier`, `enabled` | same fields. `enabled` hides or greys a setting depending on another one. |
| Selector and Spinner (choice lists) | choice, with the same options in the same order |
| Switch | bool |
| Color, HueDisc, HueRing | colour; hue rings use the hue picker |
| Point (screen, layer, offset or size) | point, with the same coordinate space |
| Angle, Orientation, XYZ (R, T, S) | angle, 3-D vector |
| Texture param (content, comp, user, image, buffer) | layer, backdrop, bundled image or pass buffer |
| StaticText | a label row (headings and help inside the settings) |
| Keyframes and easing on every parameter | already in our model: every effect parameter is a Track |
| Presets (13 scenes, 267 presets) | effect presets, rescaled to the clip's length like Gold's `adjustForTiming` |

## Phases

Each phase lists its commits in order.

### E0. Branch and plan

1. `docs(plan): effects library plan` (this file, plus a P15.5 entry in PLAN.md).
2. `docs: ADR-0024 effect manifests v2 (Gold-compatible params, passes, scripts, provenance)`.

### E1. Engine: everything Gold's effects need (Rust, about 2–3 days)

Each piece is tested on the host with goldens.

3. `feat(effects): parameter kinds and display units for Gold-compatible settings`. Adds percent, angle range, seconds and frames, Hz and RPM, Kelvin, step, ticks, snap, logscale, `enabled` conditions, hue disc and ring, orientation, XYZ and static label rows.
4. `feat(effects): layer and screen coordinate uniforms`. Covers layer size, centre, layer↔screen matrix, screen size, preview size and pass index, matching `acLayerSize`, `acLayerCenter`, `acLayerToScreen`, `acScreenSize`, `acPreviewSize` and `acPass`.
5. `feat(render): per-layer motion uniforms`. Velocity, scale velocity and angular velocity, evaluated from the transform at t ± one frame (`acVelocity` and friends).
6. `feat(effects): passes into named buffers, with downsampling`. Covers `target="buffer"` and texture `srcType=buffer`.
7. `feat(effects): a pass can run another effect`. Gold's nested `effect=` passes, mostly Gaussian blur.
8. `feat(effects): iterations repeat the pass chain by a parameter`.
9. `feat(render): backdrop texture for effects`. The composition under the layer, for `srcType=comp`.
10. `feat(effects): bundled image textures`. Covers `srcType=image`, with images extracted to `engine/effects/gm/images/`.
11. `feat(effects): shader groups chosen per frame by a script`. Runs `animate(env, el, p)` in QuickJS (works on 32- and 64-bit) with the same `env` and `el` fields as Gold, inside our existing script time and memory budget.
12. `feat(effects): GLSL ES 2 compatibility prelude`. Provides `texture2DCv`, `acScreenNorm`, `acLayerNorm`, `acTime`, `acShowGuides`, `gl_FragColor` and `texture2D`, so most Gold shader bodies compile unchanged.

### E2. Converter and bulk import (about 2 days)

13. `build(tools): gm effect converter`. `tools/effects/gm_convert.py` reads the XMLs straight from the APK and writes one TOML per effect to `engine/effects/gm/<category>/`.
    - It reports anything it could not map, effect by effect.
    - It is deterministic, so re-running it gives byte-identical output.
14. `test(effects): every manifest compiles on the host`. Runs the GLSL compile check (Mesa GLES 3 plus glslang in mobile-strict mode) for all effects.
15. Bulk import, one commit per category group, so a bad batch is easy to revert:
    - `feat(effects): import colour effects (117)`
    - `feat(effects): import blur effects (68)`
    - … distort, procedural, stylize, matte, transform, 3D, lighting, transition, repeat, opacity, other …
    - one commit per themed family: Glitch World, Retro Wave, Movie Looks, Fire & Smoke, …
16. `feat(effects): import effect presets (267)`.
17. `feat(effects): internal passes`. The border and shadow passes, edge glow and the ray helpers that other effects call.

### E3. Hand work (parallel sub-agents, about 4–6 days)

18. Script effects (47): Motion Blur ae, Wiggle and Impact Shake, and the rest.
19. Native-script effects (6): Move Along Path, Echo Keyframes and the others, rewritten in Rust.
20. Text effects (12): GM Text Animator (13 curves; per letter, word or line), text spacing and text transform. These hook into our text range selectors.
21. Drawing effects (48): effects that draw strokes or shapes, not filter pixels.
22. Fixes for anything the converter flagged or the quality checks fail. Expect 10–20%.

### E4. Effect browser and settings UI (about 2 days)

This phase starts with **design-canvas mockups for your approval**. They cover the browser, the settings page, presets and the effect stack, alongside the existing editor screens. UI code starts only after you approve.

**For beginners:**
- **Looks first.** The browser opens on big animated thumbnails grouped as Popular, Glow, Glitch, Retro, Movie looks, Light and Fire.
- One tap previews the effect live on the selected layer, and a second tap keeps it.
- The defaults are Gold's, and they already look good.
- **Essentials:** each effect shows its 3–4 most-used settings first. They are picked automatically from the XML order and the slider importance, and can be adjusted by hand. "All settings" opens the rest.
- **Presets** as one-tap chips ("Soft glow", "Strong glow").
- Search accepts everyday words: "shake", "old film", "neon", "rain".
- Favourites ★ and Recent.

**For pros:**
- Every setting, exactly as in Gold, in the same order with the same units.
- Keyframe ◆ and expression ƒ on each setting.
- The effect stack: reorder, on/off, solo, duplicate, and copy/paste effects between layers.
- Save your own presets.
- A category tree mode showing all 27 Gold categories, plus a count per category.
- Filters: free/pro (all free here), single-pass/heavy, "works on text".

**Speed:**
- Thumbnails are pre-rendered on the host into an atlas shipped in the APK (about 3–5 MB), so no rendering happens while browsing.
- Live preview uses the effect's LOD on low-end phones.

Commits:
- 23. `feat(effects): thumbnail atlas built on the host`
- 24. `feat(pickers): effect browser v3`
- 25. `feat(inspector): effect settings with essentials, all settings and presets`
- 26. `feat(inspector): effect stack actions`
- 27. `feat(effects): favourites, recent and everyday-word search`
- 28. `test(app): goldens for the effect browser and settings (phone and tablet, dark and light)`

### E5. Translations (about 1–2 days)

29. `feat(l10n): effect names and labels`.
    - Names come from the XML `localizedStrings` wherever Gold has them.
    - Category and essentials labels are translated into all 7 of our languages.
    - The rest fall back to English and are filled in batches, one commit per language.

### E6. Finish

30. `perf(effects): LOD and cost tiers`.
    - Each effect is timed on the host and on low-end budgets.
    - Heavy effects get a "heavy" badge and a lower preview LOD.
31. `test(integration): apply, edit, keyframe and export with effects from each category`.
32. `docs(progress): effects library host gate`.
33. Phone build for you. Merge into the main line only after you test it.

## Testing (mostly local)

On the host, run by `tools/check.sh` or by `tools/effects/sweep.sh`:

| Check | What it catches |
|---|---|
| Converter report | Unmapped attributes, unknown built-ins, missing images |
| GLSL compile of all 1,455 (Mesa ES 3 + glslang mobile-strict) | Syntax and precision errors that only Mali or Adreno would hit |
| Render each effect on a test card at its defaults, plus min and max of each setting | Black or blank output, NaN or Inf pixels, crashes, timeouts |
| "Does something" check | An effect whose output equals its input at its defaults (the conversion probably broke) |
| Determinism | Same frame twice gives the same pixels |
| Keyframe check | Animating a setting changes the output over time |
| Cost | Milliseconds per effect at 1080p on the host; slow effects get a LOD tier |
| Contact sheets | One PNG per category with every effect's thumbnail and name, sent to you for a quick look |

**Goldens:** one engine golden per category (a grid of its effects), not 1,455 separate files, so the repo stays small.

**Test Lab (only 3 runs):**
1. After E2: one `smoke-min` run (API 26 emulator). Shader compiles on a real Android GL driver.
2. After E3: `gpu-spread` on the physical phones (Mali, Adreno and PowerVR), using a test that compiles every effect on the device and reports failures.
3. Before the phone build: the A10 low-end performance run.

## Risks

| Risk | Plan |
|---|---|
| Copyright: most shaders are Alight Motion's or from Shadertoy | Every effect carries its `origin`, so any effect can be replaced with our own shader later without changing its settings. Your decision, recorded in ADR-0024. |
| Some GLSL ES 2 code breaks on mobile drivers | glslang mobile-strict on the host, plus the on-device compile test in Test Lab run 2 |
| APK size | Manifests are text (about 6 MB, compressed to about 1 MB). Thumbnail atlas 3–5 MB. Bundled images are deduplicated. |
| Browser feels slow with 1,500 items | Lazy grid, a pre-rendered atlas and an indexed search |
| Low-end phones | LOD tiers and heavy badges; essentials keep sample counts sensible by default |
| Disk space on this VM (about 2 GB free) | Converter streams from the APK; build output is cleared between phases |

## Timeline

About 3–4 weeks in total:
- **About 1 week:** E1 and E2. That's about 1,100 effects working in the current effects screen.
- **About 2 weeks:** E4 done, after mockup approval, and you get the first phone build to try.
- **About 3–4 weeks:** E3, E5 and E6 done. All 1,455 effects in, checked and translated.
