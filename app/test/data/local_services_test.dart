import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/auth/auth_service.dart';
import 'package:motionz/data/config/remote_config.dart';
import 'package:motionz/data/diagnostics/diagnostics.dart';
import 'package:motionz/data/entitlements/entitlement_service.dart';
import 'package:motionz/data/storage/storage_layout.dart';
import 'package:motionz/data/sync/sync_service.dart';

void main() {
  test('guest auth is permanent and cannot sign in', () async {
    final auth = LocalGuestAuth();
    expect(auth.currentUser.id, 'local');
    expect(auth.currentUser.isGuest, isTrue);
    expect(auth.canSignIn, isFalse);
    await expectLater(
      auth.signIn(const GoogleSignIn()),
      throwsA(isA<SignInUnavailable>()),
    );
    expect(await auth.userChanges.first, LocalGuestAuth.guest);
  });

  test('storage is namespaced per user and rejects unsafe ids', () {
    final layout = StorageLayout(
      root: Directory('/r'),
      cacheRoot: Directory('/c'),
    );
    expect(layout.projectsDir('local').path, '/r/users/local/projects');
    expect(layout.mediaDir('u_1').path, '/r/users/u_1/media');
    expect(layout.proxiesDir().path, '/c/proxies');
    expect(() => layout.userDir('../x'), throwsArgumentError);
    expect(() => layout.userDir(''), throwsArgumentError);
  });

  test('v1 entitlements unlock everything except cloud backup', () async {
    final e = AllFeaturesUnlocked();
    expect(e.isEnabled(Feature.export4k), isTrue);
    expect(e.isEnabled(Feature.cloudBackup), isFalse);
    expect((await e.enabledFeatures.first).contains(Feature.hdrExport), isTrue);
  });

  test('noop sync reports disabled', () async {
    expect(await NoopSync().state.first, SyncState.disabled);
  });

  test('local config falls back on missing or mistyped keys', () {
    const c = LocalDefaultsConfig({'a': true, 'n': 3});
    expect(c.flag('a'), isTrue);
    expect(c.flag('n'), isFalse);
    expect(c.integer('n', fallback: 0), 3);
    expect(c.string('a', fallback: 'x'), 'x');
  });

  test('crash reporter appends and rotates the local log', () {
    final dir = Directory.systemTemp.createTempSync('mz');
    addTearDown(() => dir.deleteSync(recursive: true));
    final log = File('${dir.path}/diag/crash.log');
    final r = LocalLogCrashReporter(log, maxBytes: 64);
    r.record(StateError('one'), StackTrace.empty);
    expect(log.readAsStringSync(), contains('ERROR Bad state: one'));
    r.record(StateError('two'), StackTrace.empty, fatal: true);
    r.record(StateError('three'), StackTrace.empty);
    expect(File('${log.path}.1').existsSync(), isTrue);
    expect(log.readAsStringSync(), contains('three'));
  });
}
