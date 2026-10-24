import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/create/build_sheet.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

Widget _app(Widget home) => MaterialApp(theme: motionZTheme(), home: home);

void main() {
  testWidgets('create a project from the empty home screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    await tester.pumpWidget(
      shellApp({ShellTab.home: (_) => const HomeTab()}, backend: backend),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('noProjects')), findsOneWidget);
    expect(find.text('9:16 · 1080p · 30 fps'), findsOneWidget);

    await tester.tap(find.byKey(const Key('newProject')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('aspect-16:9')));
    await tester.pump();
    expect(
      find.text('1920 × 1080 · 30 fps · black · no group'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('newProjectTitle')), 'Trailer');
    await tester.tap(find.byKey(const Key('createProject')));
    await tester.pumpAndSettle();

    expect(backend.calls, contains('create Trailer 1920x1080 30'));
    expect(find.byType(EditorPage), findsOneWidget);
    expect(find.text('Trailer'), findsOneWidget);

    // Back on Home: the slab remembers the format, and Recent lists the project.
    await tester.tap(find.byKey(const Key('closeEditor')));
    await tester.pumpAndSettle();
    expect(find.text('16:9 · 1080p · 30 fps'), findsOneWidget);
    expect(find.text('Trailer'), findsOneWidget);
    await tester.tap(find.byKey(const Key('viewAll')));
    await tester.pumpAndSettle();
    expect(
      find.text('Projects'),
      findsOneWidget,
      reason: 'the Projects tab is active',
    );
  });

  testWidgets('add, select, edit, undo and delete a layer in the editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    await tester.pumpWidget(
      _app(
        EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Select a layer'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tool-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-rectangle')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addShape rectangle 0'));
    expect(find.byKey(const Key('inspector')), findsOneWidget);

    // Scroll the inspector to the opacity slider and drag it to the left end.
    final slider = find.byKey(const Key('slider-opacity-Opacity'));
    final inspectorScroll = find.descendant(
      of: find.byKey(const Key('inspector')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(slider, 60, scrollable: inspectorScroll);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(backend.calls.where((c) => c.startsWith('set opacity')), isNotEmpty);
    expect(backend.calls, contains('endGesture'));

    // Auto-key writes keyframes.
    await tester.scrollUntilVisible(
      find.byKey(const Key('autoKey')),
      -60,
      scrollable: inspectorScroll,
    );
    await tester.ensureVisible(find.byKey(const Key('autoKey')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('autoKey')));
    await tester.pump();
    final x = find.byKey(const Key('slider-position-X'));
    await tester.scrollUntilVisible(x, -60, scrollable: inspectorScroll);
    await tester.ensureVisible(x);
    await tester.pumpAndSettle();
    await tester.drag(x, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(
      backend.calls.any(
        (c) => c.startsWith('set position') && c.endsWith(' key'),
      ),
      isTrue,
    );

    await tester.tap(find.byKey(const Key('undo')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('undo'));

    await tester.tap(find.byKey(const Key('tool-delete')));
    await tester.pumpAndSettle();
    expect(backend.p.elements, isEmpty);
    expect(find.text('Select a layer'), findsOneWidget);
  });

  test('canvas sizes are even and keep the aspect', () {
    expect(canvasSize(9, 16, 1080), (1080, 1920));
    expect(canvasSize(21, 9, 720), (1680, 720));
    expect(canvasSize(4, 5, 1080), (1080, 1350));
  });
}
