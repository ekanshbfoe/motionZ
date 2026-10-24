# ADR-0021: Design system v2: orange tokens, dark and light, Archivo, springs

Status: accepted (2026-10-24)

## Context
The first UI was a plain dark Material theme with a purple accent. The P15 redesign, approved
screen by screen on the design canvas, replaces it with a heavier, warmer look and adds a light
theme. Every screen is rebuilt, so the visual rules are fixed once here.

## Decision
- **Colours** come from one `MzPalette` theme extension with a dark and a light set; no screen
  names a colour directly (a test enforces it). Orange marks only what is selected, active or
  the main action.

  | Role | Dark | Light |
  |---|---|---|
  | Background | `#0B0A09` | `#F6F3EF` |
  | Surface / sheets | `#141210` | `#FFFFFF` |
  | Card / tile | `#1D1B18` | `#FFFFFF` |
  | Raised | `#272420` | `#EDE8E2` |
  | Line | `#2A2622` | `#E6E0D9` |
  | Text | `#F4EFE9` | `#1B1714` |
  | Muted text | `#A8A097` | `#6B635B` |
  | Accent fill | `#FF7A1A` | `#FF7A1A` |
  | Accent pressed | `#E5640A` | `#E5640A` |
  | Accent as text | `#FF9A4D` | `#C2410C` |
  | Text on accent | `#1B0D02` | `#1B0D02` |

  Timeline clip colours stay per element kind, except text, which moves from orange to gold
  (`#C9A227`) so that orange on the timeline always means "selected".
- **Theme mode** follows the system, or is set to light or dark in Settings. The editor stays
  dark unless "Keep editor dark" is turned off: colours are judged better on dark grey.
- **Type:** Archivo (OFL, bundled as a variable font) for display text in a wide, extra-bold,
  upper-case style; body text uses the same family at normal width.
- **Shape and space:** large radii (16–28 px), touch targets of at least 48 dp, one-tap
  controls (segmented pills, tiles, chips, swatches) instead of dropdowns.
- **Motion:** springs that overshoot slightly and settle. With the system's "Remove
  animations" or our Reduce motion setting, transitions are cut and physics is off.
- **Components** live in `app/lib/design/components/`: segmented pills, tiles, slab buttons,
  chips, swatch rows, toggles, the picker sheet, the property row, the number keypad and the
  shared colour picker. Screens are built from them.

## Consequences
- The whole app changes colour in one commit (old `MzColors` names point at the dark set) and
  screens then move to the components one at a time.
- Golden tests run in both themes for the screens the light theme covers (Home, Projects,
  Settings and the sheets opened from them).
