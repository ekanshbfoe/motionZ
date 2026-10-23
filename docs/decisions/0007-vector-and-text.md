# ADR-0007: Vector graphics and text

Status: accepted (2026-10-23)

## Decision
- Vector shapes are tessellated with `lyon` and rendered as GPU triangles, using MSAA or analytic anti-aliasing depending on the quality policy.
- Text is shaped with `rustybuzz`; glyph outlines from `ttf-parser` go through the same vector path. A glyph atlas serves small static text.
- Fonts are bundled OFL fonts, downloaded Google Fonts and user imports.
