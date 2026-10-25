import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/platform/incoming_files.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/projects/library.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

class _Incoming implements IncomingFiles {
  final ctrl = StreamController<String>.broadcast();
  String? first;

  @override
  Future<String?> initial() async => first;

  @override
  Stream<String> get files => ctrl.stream;
}

void main() {
  Future<(FakeBackend, FakeExportPlatform, _Incoming)> home(
    WidgetTester tester, {
    String? launchedWith,
    String? picked,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final platform = FakeExportPlatform();
    final incoming = _Incoming()..first = launchedWith;
    await tester.pumpWidget(
      shellApp(
        {ShellTab.home: (_) => HomeTab(incoming: incoming)},
        library: ProjectLibrary(
          backend: backend,
          exportPlatform: platform,
          exportsDir: () async => Directory.systemTemp,
          pickPackage: () async => picked,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (backend, platform, incoming);
  }

  testWidgets('a template starts a new project in the editor', (tester) async {
    final (backend, _, _) = await home(tester);
    expect(find.byKey(const Key('noProjects')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('starter-story')));
    await tester.tap(find.byKey(const Key('starter-story')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('createStarter story'));
    expect(
      find.byKey(const Key('addDock')),
      findsOneWidget,
      reason: 'editor open',
    );
  });

  testWidgets('packages import from the picker and from other apps, and share', (
    tester,
  ) async {
    final (backend, platform, incoming) = await home(
      tester,
      launchedWith: '/cache/incoming/1-trip.mzp',
      picked: '/sdcard/Download/b.mzp',
    );
    // Launched with a package: imported and opened.
    expect(backend.calls, contains('importPackage /cache/incoming/1-trip.mzp'));
    expect(find.byKey(const Key('addDock')), findsOneWidget);
    await tester.tap(find.byKey(const Key('closeEditor')));
    await tester.pumpAndSettle();

    // The import button opens Your templates, where the picked package is kept.
    await tester.tap(find.byKey(const Key('importPackage')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('importMzp')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('importTemplate /sdcard/Download/b.mzp'));
    expect(find.text('b added to your templates'), findsOneWidget);
    await tester.tap(find.byKey(const Key('templatesBack')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // The template is first in Recent, tagged, and opens for editing.
    final b = backend.projects.values.singleWhere((p) => p.kind == 'template');
    final cards = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('project-'),
    );
    expect(tester.widget(cards.first).key, Key('project-${b.id}'));
    expect(find.byKey(Key('templateTag-${b.id}')), findsOneWidget);
    await tester.tap(find.byKey(Key('project-${b.id}')));
    await tester.pumpAndSettle();
    expect(backend.open_?.id, b.id, reason: 'the template itself is edited');
    expect(backend.calls.where((c) => c.startsWith('useTemplate')), isEmpty);
    await tester.tap(find.byKey(const Key('closeEditor')));
    await tester.pumpAndSettle();

    // Not a package: a message, no project.
    incoming.ctrl.add('/cache/incoming/2-notes.txt');
    await tester.pumpAndSettle();

    expect(find.text('That file is not a motionZ package'), findsOneWidget);

    // Share the first project as a package from its card menu.
    await tester.tap(find.byTooltip('Show menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action-package')));
    await tester.pumpAndSettle();
    expect(backend.packages.values.single, endsWith('b.mzp'));
    expect(platform.calls, contains('share application/x-motionz'));
  });

  testWidgets('a library that fails to load says so and can retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend()..listFails = true;
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (_) => HomeTab(incoming: _Incoming()),
      }, library: ProjectLibrary(backend: backend)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('libraryError')), findsOneWidget);
    expect(find.byKey(const Key('noProjects')), findsNothing);
    backend.listFails = false;
    await tester.tap(find.byKey(const Key('libraryRetry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('libraryError')), findsNothing);
    expect(find.byKey(const Key('noProjects')), findsOneWidget);
  });

  testWidgets('a starter that cannot be made says why', (tester) async {
    final (backend, _, _) = await home(tester);
    backend.listFails = true;
    await tester.ensureVisible(find.byKey(const Key('starter-story')));
    await tester.tap(find.byKey(const Key('starter-story')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('startFailed')), findsOneWidget);
    expect(find.text("Couldn't do that: storage unreadable"), findsOneWidget);
  });
}
