import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../auth/auth_service.dart';
import '../storage/storage_layout.dart';
import 'sync_service.dart';

/// A project as the remote keeps it: the store's two files, unchanged.
class RemoteProject {
  const RemoteProject({
    required this.revision,
    required this.modifiedAt,
    required this.document,
    required this.summary,
  });
  final int revision;
  final int modifiedAt;
  final Uint8List document;
  final Uint8List summary;
}

/// Per-account cloud storage for projects and content-addressed media. A real backend
/// implements this; v1 has none (ADR-0010).
abstract interface class RemoteStore {
  /// Revision and modification time of every project the account has.
  Future<Map<String, (int, int)>> projects(String userId);
  Future<RemoteProject?> download(String userId, String projectId);
  Future<void> upload(String userId, String projectId, RemoteProject p);
  Future<bool> hasMedia(String userId, String sha256);
  Future<void> uploadMedia(String userId, String sha256, Uint8List bytes);
  Future<Uint8List?> downloadMedia(String userId, String sha256);
}

class SyncReport {
  int uploaded = 0, downloaded = 0, mediaUp = 0, mediaDown = 0;
}

/// Syncs a signed-in user's project directory with a [RemoteStore]: the newer side of each
/// project wins (by revision, then modification time), and media follow the projects that use
/// them. Works on the store's files only, so neither the engine nor the UI changes.
class StoreSync implements SyncService {
  StoreSync({required this.storage, required this.auth, required this.remote});

  final StorageLayout storage;
  final AuthService auth;
  final RemoteStore remote;
  final _state = StreamController<SyncState>.broadcast();
  var _current = SyncState.idle;

  @override
  Stream<SyncState> get state async* {
    yield auth.currentUser.isGuest ? SyncState.disabled : _current;
    yield* _state.stream;
  }

  void _set(SyncState s) {
    _current = s;
    _state.add(s);
  }

  @override
  Future<void> requestSync({String? projectId}) async {
    if (auth.currentUser.isGuest) return;
    await syncNow(only: projectId);
  }

  Future<SyncReport> syncNow({String? only}) async {
    final user = auth.currentUser;
    final report = SyncReport();
    if (user.isGuest) return report;
    _set(SyncState.syncing);
    try {
      final dir = storage.projectsDir(user.id);
      final local = <String, (int, int)>{};
      if (await dir.exists()) {
        await for (final d in dir.list()) {
          if (d is! Directory) continue;
          final id = d.uri.pathSegments.where((s) => s.isNotEmpty).last;
          final s = await _summary(d);
          if (s != null) local[id] = s;
        }
      }
      final remoteList = await remote.projects(user.id);
      for (final id in {...local.keys, ...remoteList.keys}) {
        if (only != null && id != only) continue;
        final l = local[id], r = remoteList[id];
        if (r == null || (l != null && _newer(l, r))) {
          await _upload(user.id, Directory('${dir.path}/$id'), id, report);
        } else if (l == null || _newer(r, l)) {
          await _download(user.id, Directory('${dir.path}/$id'), id, report);
        }
      }
      _set(SyncState.idle);
    } catch (_) {
      _set(SyncState.error);
      rethrow;
    }
    return report;
  }

  static bool _newer((int, int) a, (int, int) b) =>
      a.$1 > b.$1 || (a.$1 == b.$1 && a.$2 > b.$2);

  static Future<(int, int)?> _summary(Directory project) async {
    try {
      final j = jsonDecode(
        await File('${project.path}/summary.json').readAsString(),
      ) as Map;
      return (
        (j['revision'] as num).toInt(),
        (j['modified_at'] as num).toInt(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Media files the document uses: `media/<sha256>.<ext>`.
  static List<String> _mediaFiles(Uint8List document) {
    final j = jsonDecode(utf8.decode(document)) as Map;
    final media = (j['media'] as Map?) ?? const {};
    return [
      for (final m in media.values.cast<Map>())
        '${m['sha256']}.${_ext(m['name'] as String? ?? '')}',
    ];
  }

  static String _ext(String name) {
    final dot = name.lastIndexOf('.');
    return dot < 0 || dot == name.length - 1
        ? 'bin'
        : name.substring(dot + 1).toLowerCase();
  }

  Future<void> _upload(
    String user,
    Directory d,
    String id,
    SyncReport r,
  ) async {
    final doc = await File('${d.path}/project.json').readAsBytes();
    final summary = await File('${d.path}/summary.json').readAsBytes();
    for (final name in _mediaFiles(doc)) {
      final sha = name.split('.').first;
      if (await remote.hasMedia(user, sha)) continue;
      final f = File('${storage.mediaDir(user).path}/$name');
      if (!await f.exists()) continue;
      await remote.uploadMedia(user, sha, await f.readAsBytes());
      r.mediaUp++;
    }
    final s = await _summary(d);
    await remote.upload(
      user,
      id,
      RemoteProject(
        revision: s!.$1,
        modifiedAt: s.$2,
        document: doc,
        summary: summary,
      ),
    );
    r.uploaded++;
  }

  Future<void> _download(
    String user,
    Directory d,
    String id,
    SyncReport r,
  ) async {
    final p = await remote.download(user, id);
    if (p == null) return;
    final mediaDir = storage.mediaDir(user);
    await mediaDir.create(recursive: true);
    for (final name in _mediaFiles(p.document)) {
      final f = File('${mediaDir.path}/$name');
      if (await f.exists()) continue;
      final bytes = await remote.downloadMedia(user, name.split('.').first);
      if (bytes == null) continue;
      await _atomic(f, bytes);
      r.mediaDown++;
    }
    await d.create(recursive: true);
    // The document first, then the summary the home screen lists from.
    await _atomic(File('${d.path}/project.json'), p.document);
    await _atomic(File('${d.path}/summary.json'), p.summary);
    r.downloaded++;
  }

  static Future<void> _atomic(File f, Uint8List bytes) async {
    final tmp = File('${f.path}.sync');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }
}
