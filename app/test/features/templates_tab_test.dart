import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

void main() {
  Future<void> pump(WidgetTester tester, FakeBackend backend) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      shellApp(
        {ShellTab.templates: (_) => const TemplatesTab()},
        backend: backend,
        initial: ShellTab.templates,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a starter starts a project in the editor', (tester) async {
    final backend = FakeBackend();
    await pump(tester, backend);
    expect(find.text('STARTERS'), findsOneWidget);
    expect(find.text('Title card'), findsOneWidget);
    expect(find.text('16:9 · 1080p'), findsOneWidget);
    await tester.tap(find.byKey(const Key('template-story')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('createStarter story'));
  });

  testWidgets('with no templates, one card leads to Your templates', (
    tester,
  ) async {
    await pump(tester, FakeBackend());
    expect(find.text('YOUR TEMPLATES'), findsOneWidget);
    expect(find.byKey(const Key('templatesEmptyImport')), findsOneWidget);
    await tester.tap(find.byKey(const Key('templatesEmptyImport')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('importMzp')), findsOneWidget);
    expect(find.byKey(const Key('noTemplates')), findsOneWidget);
  });

  testWidgets('your templates sit in a strip and start new projects', (
    tester,
  ) async {
    final backend = FakeBackend();
    final p = await backend.create(
      title: 'Summer promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 8000,
      backgroundRgba: 0,
    );
    await backend.saveAsTemplate(p);
    for (var i = 0; i < 9; i++) {
      await backend.importTemplate('/x/Pack $i.mzp');
    }
    await pump(tester, backend);
    expect(find.byKey(const Key('templatesEmptyImport')), findsNothing);
    final tiles = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('tabTemplate-'),
    );
    // Scroll the strip to its end, noting every tile it builds on the way.
    final strip = tester.getCenter(tiles.first);
    final seen = <String>{};
    for (var i = 0; i < 6; i++) {
      for (final e in tiles.evaluate()) {
        seen.add((e.widget.key! as ValueKey<String>).value);
      }
      await tester.dragFrom(strip, const Offset(-200, 0));
      await tester.pumpAndSettle();
    }
    expect(
      seen,
      hasLength(TemplatesTab.stripLength),
      reason: 'the strip stops at eight; View all has the rest',
    );

    await tester.tap(find.byKey(const Key('templatesViewAll')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('importMzp')), findsOneWidget);
    await tester.tap(find.byKey(const Key('templatesBack')));
    await tester.pumpAndSettle();

    await tester.dragFrom(strip, const Offset(2000, 0));
    await tester.pumpAndSettle();
    final first = tiles.first;
    final id = (tester.widget(first).key! as ValueKey<String>).value.substring(
      'tabTemplate-'.length,
    );
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(backend.calls, contains('useTemplate $id'));
    expect(backend.projects[id]!.kind, 'template', reason: 'left as it was');
    expect(find.byKey(const Key('addDock')), findsOneWidget, reason: 'editor');
  });
}
