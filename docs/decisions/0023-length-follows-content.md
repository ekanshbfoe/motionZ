# ADR-0023: A project's length follows its content

Status: accepted (2026-10-25)

## Context
A scene's `duration` was set once, when the project was created (10 s from the new-project
sheet, which has no length row), and nothing changed it afterwards. Adding a 25 s video gave a
25 s layer in a 10 s project: the timeline drew the clip past the end, while the player looped
at 10 s and export stopped there. There was no way to change the length at all.

## Decision
- A scene lasts exactly until the end of its last element. Adding, moving, trimming, splitting
  or deleting clips grows or shrinks it; there is no minimum (a 3 s text project is 3 s long).
- A new project keeps the length it was created with (10 s from the new-project sheet) until
  something is added, so it has a timeline to place things on. Deleting the last clip leaves a
  10 s empty project. An empty nested scene keeps its length.
- Nested scenes (groups, inserted elements) follow the same rule inside their own scene; the
  group's clip on the parent timeline is unchanged.
- The length is recomputed inside every edit transaction (`mz-edit`), so it is part of the
  same undo step and undo/redo restore it with the content.
- Documents saved before this decision are fitted when they are opened, so projects with
  clips past their old end play and export in full.
- Playback, the timeline and export keep reading `duration`; they need no change.

## Consequences
- `duration` is now derived data that is still stored, which keeps the file format unchanged
  and older readers working.
- A fixed length (for example a 15 s story) is not possible yet; a "Length" control that pins
  the duration would add an explicit override later.
