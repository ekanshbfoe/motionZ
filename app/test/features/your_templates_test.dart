import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/projects/library.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/your_templates_page.dart';

import '../support/devices.dart';
import '../support/fake_backend.dart';
import '../support/shell_host.dart';

void main() {
  /// Opens Your templates over a shell whose picker hands out `picks` in order.
  Future<FakeBackend> open(
    WidgetTester tester, {
    List<String?> picks = const [],
    FakeBackend? backend,
  }) async {
    deviceView(tester, MzDevice.small);
    final b = backend ?? FakeBackend();
    final queue = [...picks];
    final library = ProjectLibrary(
      backend: b,
      exportPlatform: FakeExportPlatform(),
      exportsDir: () async => Directory.systemTemp,
      pickPackage: () async => queue.isEmpty ? null : queue.removeAt(0),
    );
    await library.refresh();
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (_) => Builder(
          builder: (c) => Center(
            child: TextButton(
              key: const Key('openTemplates'),
              onPressed: () => openYourTemplates(c),
              child: const Text('open'),
            ),
          ),
        ),
      }, library: library),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openTemplates')));
    await tester.pumpAndSettle();
    return b;
  }

  testWidgets('empty library, and XML is only a promise', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('noTemplates')), findsOneWidget);
    await tester.tap(find.byKey(const Key('uploadXml')));
    await tester.pump();
    expect(find.byKey(const Key('xmlSoon')), findsOneWidget);
    expect(find.text('XML import is coming soon'), findsOneWidget);
  });

  testWidgets('an imported package lands first and starts new projects', (
    tester,
  ) async {
    final b = await open(tester, picks: ['/cache/incoming/17-neon.mzp']);
    await tester.tap(find.byKey(const Key('importMzp')));
    await tester.pumpAndSettle();
    expect(b.calls, contains('importTemplate /cache/incoming/17-neon.mzp'));
    final t = b.projects.values.singleWhere((p) => p.kind == 'template');
    expect(t.title, 'neon');
    expect(find.byKey(Key('yourTemplate-${t.id}')), findsOneWidget);
    expect(find.text('neon added to your templates'), findsOneWidget);
    expect(find.text('Imported · Just now'), findsOneWidget);

    await tester.tap(find.byKey(Key('yourTemplate-${t.id}')));
    await tester.pumpAndSettle();
    expect(b.calls, contains('useTemplate ${t.id}'));
    expect(find.byKey(const Key('addDock')), findsOneWidget, reason: 'editor');
    expect(t.kind, 'template', reason: 'the template is left as it was');
  });

  testWidgets('a file that is not a package is refused with a way out', (
    tester,
  ) async {
    final b = await open(
      tester,
      picks: ['/cache/incoming/18-preset_glow.xml', '/sdcard/b.mzp'],
    );
    await tester.tap(find.byKey(const Key('importMzp')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notMzp')), findsOneWidget);
    expect(find.textContaining('“preset_glow.xml”'), findsOneWidget);
    expect(b.calls.where((c) => c.startsWith('importTemplate')), isEmpty);

    // Choose another opens the picker again.
    await tester.tap(find.byKey(const Key('chooseAnother')));
    await tester.pumpAndSettle();
    expect(b.calls, contains('importTemplate /sdcard/b.mzp'));
    expect(find.byKey(const Key('notMzp')), findsNothing);
  });

  testWidgets('filter, sort, search and remove', (tester) async {
    final b = FakeBackend();
    final p = await b.create(
      title: 'Summer promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 8000,
      backgroundRgba: 0,
    );
    final saved = await b.saveAsTemplate(p);
    final imported = await b.importTemplate('/x/Glitch intro.mzp');
    await open(tester, backend: b);
    Finder card(String id) => find.byKey(Key('yourTemplate-$id'));

    expect(find.text('Saved · from Summer promo'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('templateFilter-saved')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('templateFilter-saved')));
    await tester.pumpAndSettle();
    expect(card(saved), findsOneWidget);
    expect(card(imported), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('templateFilter-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('templateFilter-all')));
    await tester.pumpAndSettle();

    // Newest first; by name puts Glitch before Summer either way, so check both exist.
    await tester.tap(find.byKey(const Key('templateSort')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(card(imported)).dx,
      lessThan(tester.getTopLeft(card(saved)).dx),
    );

    await tester.tap(find.byKey(const Key('templateSearchToggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('templateSearch')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches “zzz”'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('templateSearch')), 'summ');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('templatesNoMatch')), findsNothing);
    expect(card(saved), findsOneWidget);
    expect(card(imported), findsNothing);
    // Back closes the search, not the page.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('templateSearch')), findsNothing);
    expect(card(imported), findsOneWidget);

    await tester.tap(find.byKey(Key('templateMenu-$imported')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('templateAction-remove')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmRemoveTemplate')));
    await tester.pumpAndSettle();
    expect(b.projects.containsKey(imported), isFalse);
    expect(b.projects.containsKey(p), isTrue);
    expect(card(imported), findsNothing);
  });

  testWidgets('a full disk is not called a wrong file', (tester) async {
    final b = await open(
      tester,
      picks: ['/sdcard/a.mzp'],
      backend: FakeBackend()..listFails = true,
    );
    await tester.tap(find.byKey(const Key('importMzp')));
    await tester.pumpAndSettle();
    expect(b.calls, contains('importTemplate /sdcard/a.mzp'));
    expect(find.byKey(const Key('notMzp')), findsNothing);
    expect(find.textContaining('No space left'), findsOneWidget);
  });

  testWidgets('the incoming copy is removed once imported', (tester) async {
    final dir = Directory('${Directory.systemTemp.path}/mz-cache/incoming')
      ..createSync(recursive: true);
    final copy = File('${dir.path}/42-neon.mzp')..writeAsBytesSync([1]);
    addTearDown(() => dir.parent.deleteSync(recursive: true));
    await open(tester, picks: [copy.path]);
    await tester.tap(find.byKey(const Key('importMzp')));
    await tester.pumpAndSettle();
    expect(copy.existsSync(), isFalse);
  });
}
