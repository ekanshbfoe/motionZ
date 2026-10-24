# ADR-0016: Groups, 3D camera, retime and text animators

Status: accepted (2026-10-24)

## Context
P11 adds composition depth (spec 05 §6.6–6.8, spec 06 §8–9). The document already stored
`GroupContent` (nested scene, precompose, retime, clip timing), `CameraSettings` (projection,
field of view, fog, focus), a 3D transform (position z, tilt) and `ClipTiming` speed ramps.
Rendering must stay GLES 3.0 and keep preview and export identical.

## Decision
- **Groups.** Scenes render recursively with an explicit target. `Precompose::Off` draws the
  children straight into the parent (their blend modes reach the backdrop); `Dynamic` isolates
  them in a layer at on-screen scale; `Fixed` renders at the nested scene's own size and is
  transformed like an image. Fixed images are cached per element while the scene `Arc` and the
  nested time are unchanged, except for scenes with media (frames arrive asynchronously).
  `GroupContent::time_at` maps clip time to nested time for every retime method.
- **3D.** There is no depth buffer. A scene with an active camera, or with any tilted or
  off-plane layer (then a default 60° camera), draws each visual element flat into a layer in
  its own space, then through a homography (layer → plane in world space → camera → screen),
  with perspective-correct texturing. Elements are sorted back to front by the depth of their
  centre within runs between adjustment layers. Fog mixes by centre depth; depth of field blurs
  each layer by its distance from the focus band. Parenting moves a plane within x, y.
  Intersecting planes do not split (a known limit shared with layer-based editors).
- **Retime.** Clips gain a freeze frame (`hold`) and a time remap (a track of media ms keyed
  over the clip's lifespan like every other track), which override speed, loop and reversal.
  Trim and split keep remap keys at the same timeline time.
- **Text animators.** A range selector (characters, words or lines; start, end, offset,
  six shapes, seeded random order, amount) weights per-glyph offset, scale, rotation, opacity,
  fill and tracking. Animated text draws glyph by glyph; plain text keeps the single-mesh path.
- **Repeat.** A time-pass effect draws stepped copies (offset, scale, rotation, fade, delay).

## Consequences
- 3D layers skip decorations and blend modes (effects still apply, before projection).
- Deep nesting costs one layer per isolated level; the low-end device gate measures it.
