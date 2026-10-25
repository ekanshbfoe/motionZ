import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/features/create/build_sheet.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

/// Scrolls the sheet's main list until `f` is built and visible.
Future<void> reveal(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    150,
    scrollable: find
        .descendant(
          of: find.byType(BuildSheet),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

void main() {
  Future<FakeBackend> open(WidgetTester tester, {AppSettings? settings}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    await backend.createGroup('Reels');
    await tester.pumpWidget(
      shellApp(
        {
          ShellTab.home: (_) => const HomeTab(),
          ShellTab.projects: (_) => const ProjectsTab(),
        },
        backend: backend,
        settings: settings,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newProject')));
    await tester.pumpAndSettle();
    return backend;
  }

  testWidgets('custom size, frame rate, background and a new group', (
    tester,
  ) async {
    final settings = AppSettings();
    final backend = await open(tester, settings: settings);
    expect(
      find.text('1080 × 1920 · 30 fps · black · no group'),
      findsOneWidget,
    );

    final aspects = tester.element(
      find
          .ancestor(
            of: find.byKey(const Key('aspect-9:16')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('aspect-custom')),
      200,
      scrollable: find.byElementPredicate((e) => e == aspects),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aspect-custom')));
    await tester.pump();
    expect(find.byKey(const Key('customSize')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('customW')), '2049');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    // Locked ratio: 9:16 at an even width.
    expect(
      find.text('2048 × 3640 · 30 fps · black · no group'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('swapSize')));
    await tester.pump();
    expect(find.textContaining('3640 × 2048'), findsWidgets);
    // A resolution keeps the custom shape and changes its size.
    await reveal(tester, find.byKey(const Key('res-1080p')));
    await tester.tap(find.byKey(const Key('res-1080p')));
    await tester.pump();
    expect(find.textContaining('1920 × 1080'), findsWidgets);
    expect(find.byKey(const Key('customSize')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('customW')), '3640');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    await reveal(tester, find.byKey(const Key('fps-60')));
    await tester.tap(find.byKey(const Key('fps-60')));
    await reveal(tester, find.bySemanticsLabel('Transparent'));
    await tester.tap(find.bySemanticsLabel('Transparent'));
    await reveal(tester, find.byKey(const Key('chip-newgroup')));
    await tester.tap(find.byKey(const Key('chip-newgroup')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('newGroupField')),
      'Motion tests',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(
      find.text('3640 × 2048 · 60 fps · transparent · → Motion tests (new)'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('createProject')));
    await tester.pumpAndSettle();
    expect(
      backend.calls.firstWhere((c) => c.startsWith('create ')),
      endsWith('3640x2048 60'),
    );
    expect(backend.groupList.map((g) => g.name), ['Reels', 'Motion tests']);
    expect(backend.projects.values.single.group, backend.groupList.last.id);
    expect(settings.nextFormat.width, 3640, reason: 'remembered for next time');
  });

  testWidgets('the keyboard does not cover the Create button', (tester) async {
    await open(tester);
    // A 300 dp keyboard comes up.
    tester.view.viewInsets = const FakeViewPadding(bottom: 750);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final create = tester.getRect(find.byKey(const Key('createProject')));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(create.bottom, lessThanOrEqualTo(screen.height - 300));
  });

  testWidgets('element mode defaults to square and transparent', (
    tester,
  ) async {
    final backend = await open(tester);
    await tester.tap(find.byKey(const Key('mode-element')));
    await tester.pump();
    expect(
      find.text('1080 × 1080 · 30 fps · transparent · 5 s'),
      findsOneWidget,
    );
    expect(find.text('Element 1'), findsOneWidget);
    expect(find.byKey(const Key('chip-nogroup')), findsNothing);
    await tester.tap(find.byKey(const Key('createProject')));
    await tester.pumpAndSettle();
    expect(backend.projects.values.single.kind, 'element');
  });

  test('canvas sizes stay even', () {
    expect(canvasSize(9, 16, 1080), (1080, 1920));
    expect(canvasSize(21, 9, 720), (1680, 720));
    expect(colorRgba(rgbaColor(0xff7a1aff)), 0xff7a1aff);
  });
}
