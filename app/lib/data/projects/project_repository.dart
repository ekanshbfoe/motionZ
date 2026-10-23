/// Lightweight listing entry for the home screen. The full document lives in the engine.
class ProjectSummary {
  const ProjectSummary({
    required this.id,
    required this.title,
    required this.modifiedAt,
    required this.revision,
    this.thumbnailPath,
  });

  final String id;
  final String title;
  final DateTime modifiedAt;

  /// Monotonic per project; the basis for later sync conflict detection.
  final int revision;
  final String? thumbnailPath;
}

/// Project persistence. v1 is the local, per-user implementation; a syncing
/// implementation can wrap it later without UI changes (ADR-0010).
abstract interface class ProjectRepository {
  Stream<List<ProjectSummary>> watchAll();
  Future<ProjectSummary?> get(String id);
  Future<void> delete(String id);
  Future<ProjectSummary> duplicate(String id);
  Future<void> rename(String id, String title);
}
