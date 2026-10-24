# ADR-0015: Effects, blend modes and masks

Status: accepted (2026-10-24)

## Context
P10 adds the effect system and a library of 60+ original effects. The document already stores
`EffectInstance { effect, enabled, params }` per element, a `BlendMode` (29 modes),
`clip_to_below`, and `Adjustment` layers (spec 05 §6.3, §6.11). Effects must look the same in
preview and export, run on GLES 3.0 phones from Mali-G71 up, and degrade only in preview.

## Decision
- **Format.** Each effect is a TOML manifest in `engine/effects/<category>/<name>.toml`: id, name,
  category, parameters (float, int, bool, colour, point, choice, layer), an optional bounds
  margin, and an ordered list of passes. A pass is either a GLSL ES 3.0 fragment body run over
  the layer, or a built-in (`blur` today) that uses the engine's optimised passes. Shader bodies
  are written against an original prelude (`mz_sample`, `u_size`, `u_texel`, `u_time`, `u_lod`,
  one uniform `p_<name>` per parameter). Manifests are embedded at build time.
- **Validation.** Every shader is checked with `glslangValidator` (ES 3.00 profile) and compiled
  on Mesa's GLES 3 in host tests; every effect has a golden and a min/max parameter sweep that
  must render without GL errors or non-finite output.
- **Units.** Parameters marked `unit = "px"` are scene pixels and are scaled to output pixels
  at render time, so a half-resolution preview matches export. `u_lod` (1 in export, the
  policy's `effectLod` in preview) may only reduce sample counts, never change parameters.
- **Rendering.** An element with effects renders into a pooled layer (as decorations do); the
  chain runs on ping-pong targets; the result composites with the element's blend mode.
  Adjustment layers run their chain on a copy of everything below them. Fixed-function blend
  modes use the GPU blender; the rest read a copy of the backdrop in a shader. `clip_to_below`
  multiplies the element by the alpha of the element directly below it, rendered alone.
  Layer parameters (mattes, displacement sources) render the referenced element alone.

## Consequences
- Adding an effect is data plus GLSL, reviewed by tests, with no Rust change unless it needs a
  new built-in.
- Backdrop reads cost a copy per non-fixed-function blend; framebuffer fetch can replace it
  later where `Caps::framebuffer_fetch` is set.
- `glslang-tools` joins the build toolchain (free, Khronos licence).
