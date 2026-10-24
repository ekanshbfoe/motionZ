// Account readiness (PLAN.md P13.5): with an in-memory backend behind the existing seams, a
// guest signs in, their projects and media move to the account, sync up, and appear on a
// second device; an edit there flows back. No engine or UI code is involved.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/account/guest_migration.dart';
import 'package:motionz/data/auth/auth_service.dart';
import 'package:motionz/data/storage/storage_layout.dart';
import 'package:motionz/data/sync/store_sync.dart';
import 'package:motionz/data/sync/sync_service.dart';

class FakeAuth implements AuthService {
  AppUser _user = LocalGuestAuth.guest;
  final _changes = StreamController<AppUser>.broadcast();

  @override
  AppUser get currentUser => _user;

  @override
  Stream<AppUser> get userChanges => _changes.stream;

  @override
  bool get canSignIn => true;

  @override
  Future<AppUser> signIn(SignInMethod method) async {
    final email = (method as EmailLinkSignIn).email;
    _user = AppUser(
      id: 'u${email.hashCode.abs()}',
      isGuest: false,
      email: email,
    );
    _changes.add(_user);
    return _user;
  }

  @override
  Future<void> signOut() async {
    _user = LocalGuestAuth.guest;
    _changes.add(_user);
  }
}

class MemoryRemote implements RemoteStore {
  final projects_ = <String, Map<String, RemoteProject>>{};
  final media = <String, Map<String, Uint8List>>{};

  @override
  Future<Map<String, (int, int)>> projects(String userId) async => {
    for (final MapEntry(:key, :value) in (projects_[userId] ?? {}).entries)
      key: (value.revision, value.modifiedAt),
  };

  @override
  Future<RemoteProject?> download(String userId, String projectId) async =>
      projects_[userId]?[projectId];

  @override
  Future<void> upload(String userId, String projectId, RemoteProject p) async =>
      (projects_[userId] ??= {})[projectId] = p;

  @override
  Future<bool> hasMedia(String userId, String sha256) async =>
      media[userId]?.containsKey(sha256) ?? false;

  @override
  Future<void> uploadMedia(
    String userId,
    String sha256,
    Uint8List bytes,
  ) async => (media[userId] ??= {})[sha256] = bytes;

  @override
  Future<Uint8List?> downloadMedia(String userId, String sha256) async =>
      media[userId]?[sha256];
}

StorageLayout device(String name) {
  final d = Directory.systemTemp.createTempSync('mz-acct-$name-');
  addTearDown(() => d.deleteSync(recursive: true));
  return StorageLayout(
    root: Directory('${d.path}/files'),
    cacheRoot: Directory('${d.path}/cache'),
  );
}

final sha = 'ab' * 32;

/// Writes a project in the store's layout (as the engine would).
void writeProject(
  StorageLayout s,
  String user,
  String id, {
  required int revision,
  String title = 'Trip',
}) {
  final dir = Directory('${s.projectsDir(user).path}/$id')
    ..createSync(recursive: true);
  File('${dir.path}/project.json').writeAsStringSync(
    jsonEncode({
      'header': {'id': id, 'title': title, 'revision': revision},
      'root': {},
      'media': {
        'm1': {'sha256': sha, 'name': 'Beach.JPG'},
      },
    }),
  );
  File('${dir.path}/summary.json').writeAsStringSync(
    jsonEncode({
      'id': id,
      'title': title,
      'revision': revision,
      'modified_at': 1000 + revision,
    }),
  );
}

void main() {
  test('guest to account, sync up, sync down, edit flows back', () async {
    final a = device('a');
    writeProject(a, 'local', 'p1', revision: 3);
    (File(
      '${a.mediaDir('local').path}/$sha.jpg',
    )..createSync(recursive: true)).writeAsBytesSync([1, 2, 3, 4]);

    // Sign in on device A: the guest's work moves to the account.
    final authA = FakeAuth();
    final user = await authA.signIn(const EmailLinkSignIn('ada@example.com'));
    expect(
      await GuestMigration(a).migrate(fromUser: 'local', toUser: user.id),
      1,
    );
    expect(Directory(a.projectsDir('local').path).listSync(), isEmpty);
    expect(
      File('${a.projectsDir(user.id).path}/p1/project.json').existsSync(),
      isTrue,
    );
    expect(File('${a.mediaDir(user.id).path}/$sha.jpg').readAsBytesSync(), [
      1,
      2,
      3,
      4,
    ]);

    final remote = MemoryRemote();
    final syncA = StoreSync(storage: a, auth: authA, remote: remote);
    final states = <SyncState>[];
    final sub = syncA.state.listen(states.add);
    var r = await syncA.syncNow();
    expect((r.uploaded, r.mediaUp), (1, 1));
    expect(await remote.projects(user.id), {'p1': (3, 1003)});

    // Device B signs in as the same person and gets the project with its media.
    final b = device('b');
    final authB = FakeAuth();
    await authB.signIn(const EmailLinkSignIn('ada@example.com'));
    final syncB = StoreSync(storage: b, auth: authB, remote: remote);
    r = await syncB.syncNow();
    expect((r.downloaded, r.mediaDown), (1, 1));
    final docB = File('${b.projectsDir(user.id).path}/p1/project.json');
    expect(
      docB.readAsStringSync(),
      File('${a.projectsDir(user.id).path}/p1/project.json').readAsStringSync(),
    );
    expect(File('${b.mediaDir(user.id).path}/$sha.jpg').readAsBytesSync(), [
      1,
      2,
      3,
      4,
    ]);

    // An edit on B (newer revision) reaches A; nothing moves when both agree.
    writeProject(b, user.id, 'p1', revision: 4, title: 'Trip (edited)');
    expect((await syncB.syncNow()).uploaded, 1);
    expect((await syncA.syncNow()).downloaded, 1);
    expect(
      File('${a.projectsDir(user.id).path}/p1/summary.json').readAsStringSync(),
      contains('Trip (edited)'),
    );
    r = await syncA.syncNow();
    expect((r.uploaded, r.downloaded), (0, 0));
    expect(remote.media[user.id], hasLength(1), reason: 'media upload once');

    await Future<void>.delayed(Duration.zero);
    expect(states, containsAllInOrder([SyncState.syncing, SyncState.idle]));
    await sub.cancel();

    // A guest never syncs.
    await authA.signOut();
    expect((await syncA.syncNow()).uploaded, 0);
    expect(await syncA.state.first, SyncState.disabled);
  });

  test('migration keeps the newer copy of a project on both sides', () async {
    final s = device('m');
    writeProject(s, 'local', 'p1', revision: 2, title: 'Old');
    writeProject(s, 'u1', 'p1', revision: 5, title: 'Newer');
    writeProject(s, 'local', 'p2', revision: 9, title: 'Only guest');
    expect(await GuestMigration(s).migrate(fromUser: 'local', toUser: 'u1'), 1);
    expect(
      File('${s.projectsDir('u1').path}/p1/summary.json').readAsStringSync(),
      contains('Newer'),
    );
    expect(
      File('${s.projectsDir('u1').path}/p2/summary.json').existsSync(),
      isTrue,
    );
  });
}
