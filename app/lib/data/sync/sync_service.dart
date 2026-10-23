enum SyncState { disabled, idle, syncing, error }

abstract interface class SyncService {
  Stream<SyncState> get state;

  /// Requests a sync of one project (or all when null). No-op when disabled.
  Future<void> requestSync({String? projectId});
}

/// v1: there is no backend, so nothing ever syncs.
class NoopSync implements SyncService {
  @override
  Stream<SyncState> get state => Stream.value(SyncState.disabled);

  @override
  Future<void> requestSync({String? projectId}) async {}
}
