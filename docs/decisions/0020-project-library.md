# ADR-0020: Project library: groups, elements, thumbnails and recents

Status: accepted (2026-10-24)

## Context
The P15 redesign (PLAN.md §4 P15) needs four things the store does not have:
- groups of projects on the Projects tab;
- Elements: reusable pieces kept next to projects and inserted into them;
- thumbnail covers on project cards;
- a "recent" order based on when a project was last opened.

The old P15 text ruled out engine changes. These are small, additive and keep every existing
document and package readable, so they are made here rather than faked in the UI.

## Decision
- **Kind.** `Header.kind` is `project` (the default, also for every older document) or
  `element`. It is a document property, so an element stays an element inside a `.mzp` package.
- **Groups** live in a local library index, `<userRoot>/library.json`: groups (UUID, name,
  created time) and a project → group map. It is written crash-safely through `mz-format::fsio`.
  Deleting a group leaves its projects ungrouped. Groups are an organising aid on this device
  only: packages do not carry them and `StoreSync` (ADR-0018) does not sync them yet.
- **Summaries** gain `kind`, `group`, `opened_at` and `bytes` (project folder plus the media it
  references). Opening a project updates `opened_at` in `summary.json` only: no revision bump,
  so sync does not treat a look as an edit.
- **Thumbnails** are rendered by the engine at `Header.thumbnail_at` (else a third of the way
  in), with the same headless-GPU worker as effect thumbnails, and cached under
  `<cache>/thumbnails/projects/<id>-<revision>.png`. A new revision means a new file; old ones
  are pruned. The cache is disposable like every other cache.
- **Inserting an element** copies its root scene into the open project as a nested scene
  (ADR-0016), with fresh element ids. Media are content-addressed in the same store, so nothing
  is copied. It is one undoable edit.

## Consequences
- Old documents load unchanged (`kind` defaults); an older app reading a newer document ignores
  `kind`, so an element opens there as an ordinary project.
- An inserted element is a copy: later edits to the element do not reach projects that use it.
  Live links would need cross-document references and are out of scope.
- Group sync waits for a backend, together with the rest of ADR-0018's remote work.
