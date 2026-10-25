# ADR-0022: Your templates: an import library for .mzp packages

Status: accepted (2026-10-25)

## Context
Importing a project used to open the system file picker straight away and turn the chosen
package into a project. The approved redesign (design canvas, row 14) puts a "Your templates"
library in between: packages imported once stay there to be reused, users can save their own
projects into it, and the Templates tab shows it next to the starters.

## Decision
- **Kind.** `Header.kind` gains `template`. A template is a document in the project store like
  projects and elements, so it reuses thumbnails, packages and media de-duplication. The
  Elements list leaves templates out.
- **Workspace (amended 2026-10-25).** Templates are listed with projects in the Projects tab
  feed and the Home Recent strip, tagged "Template". Sorting by recency counts when a template
  was added as well as when it was opened or edited, so a new or edited template is first.
  Tapping one opens the template itself for editing; *Use* in Your templates still starts a
  copy. Templates can be moved into groups but not saved as templates again.
- **Index.** `library.json` (ADR-0020) gains `templates`: template id → where it came from
  (`imported`, or `saved` with the source project's title) and when it was added. Missing on
  older files, it reads as empty.
- **Operations.**
  - *Import into the library* reads a `.mzp` package and stores it as a template.
  - *Save as template* copies a project into the library as a template.
  - *Use* copies a template into a new project; the template itself never changes.
  - Deleting a template removes its index entry.
- **Packages.** A template shared as a package keeps its kind. Importing a package as a project
  ("Open with motionZ") turns a template into a project, so it opens in the editor as before.
- **Picking files.** The import button asks Android's document picker for the types a `.mzp`
  arrives as (`application/x-motionz`, `application/octet-stream`, `application/zip`), which
  greys out images, audio, text and documents. The picker cannot filter by an unknown
  extension, so the app checks the chosen file's name and the engine checks its contents, and a
  file that is not a `.mzp` package is refused with an explanation.
- **XML.** An "Upload XML file" button holds the place of a future XML to `.mzp` converter and
  only says it is coming soon. No XML is read.

## Consequences
- An older build cannot read a package made from a template, the same trade-off ADR-0020 made
  for elements.
- Imports no longer jump into the editor; the new template's snackbar offers "Use" instead.
