# ADR-0008: Original JSON document format and .mzp packages

Status: accepted (2026-10-23)

## Decision
- The project format is an original, versioned JSON document (serde) with canonical output and step-wise migrations. A `.mzp` package is a zip holding a manifest, the document and its media.
- No Alight Motion XML writer. An AM importer is an owner/legal decision.
- Every entity has a stable UUID. Documents carry `revision`, `createdAt`, `modifiedAt`, `deviceId` and an optional `ownerId`.
- Media are referenced by SHA-256 content hash (sync-ready, see ADR-0010).
