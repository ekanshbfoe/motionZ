# ADR-0010: Account and cloud seams with local implementations

Status: accepted (2026-10-23)

## Context
v1 is offline at $0, but accounts and cloud features must be addable later without a rewrite (owner directive, PLAN.md §1.1).

## Decision
- **Engine:** the Rust engine never knows about users or networks.
- **Dart interfaces in `app/lib/data/`:** `AuthService`, `UserProfileRepository`, `ProjectRepository`, `MediaStore`, `SyncService`, `EntitlementService`, `RemoteConfig`, `Analytics`/`CrashReporter`, `TemplateSource` and `ContentPackSource`.
- **v1 implementations:** local ones (`LocalGuestAuth`, `NoopSync`, `AllFeaturesUnlocked`, …), injected at the app root. There are no global singletons.
- **Storage:** paths are namespaced per user (`users/<userId>/…`), and v1 uses `userId = local`.
- **Network:** only through one `HttpClient` abstraction, added with the first network feature.

## Consequences
- A backend is added by writing new implementations and a guest→user migration.
- P13 proves this with an in-memory fake backend.
