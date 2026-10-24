# ADR-0018: Guest migration and project sync, ready for a backend

Status: accepted (2026-10-24)

## Context
v1 has no backend (ADR-0010), but PLAN.md P13 asks for proof that sign-in, moving a guest's
work into an account, and syncing a project with its media can be added later without touching
the engine or the UI.

## Decision
- **Migration** (`GuestMigration`): on first sign-in, `users/local/` moves into
  `users/<account>/`. Media merge by file name (it is the SHA-256); a project present on both
  sides keeps the higher revision.
- **Sync** (`StoreSync`, implementing `SyncService`) works on the project store's own files:
  `project.json` and `summary.json` per project, and content-addressed media. A backend only
  implements `RemoteStore` (list revisions, upload/download a project, has/upload/download a
  media blob). Per project the newer side wins, by revision and then modification time; media
  upload once per account and download when a project needs them.
- Proven by a host test with an in-memory `AuthService` and `RemoteStore` across two devices.

## Consequences
- Concurrent edits of one project on two devices resolve last-writer-wins; merging or keeping
  both copies needs document-level work and waits for a real backend (a stop-and-ask item).
- Turning sync on is an app-root change in `AppServices` only.
