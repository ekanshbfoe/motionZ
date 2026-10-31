import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge.dart'
    show AnyhowException;
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_controller.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/timeline/timeline_layout.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  test('engine errors read as the engine wrote them', () {
    expect(
      EditorController.describeError(
        AnyhowException('split point must be inside the clip\n\nCaused by: x'),
      ),
      'split point must be inside the clip',
    );
    expect(EditorController.describeError(Exception('refused')), 'refused');
  });

  testWidgets('effects are offered only on layers that can have them', (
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
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final effects = find.byKey(const Key('prop-effects'));

    for (final kind in ['add-camera', 'add-null']) {
      await addFromDock(tester, kind, inspect: false);
      expect(effects, findsNothing, reason: kind);
      await openPage(tester);
      expect(find.byKey(const Key('addEffect')), findsNothing, reason: kind);
    }
    await addFromDock(tester, 'add-rectangle', inspect: false);
    expect(effects, findsOneWidget);
  });

  testWidgets('a preview that failed is never undone', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend()..refusedEffects.add('blur.gaussian');
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await openPage(tester, 'effects');
    await tester.tap(find.byKey(const Key('addEffect')));
    await tester.pumpAndSettle();
    // Searching lists effects from every category.
    await tester.enterText(find.byKey(const Key('effectSearch')), 'i');
    await tester.pumpAndSettle();
    backend.calls.clear();
    // The first preview fails; the second must not undo the user's last edit.
    await tester.tap(find.byKey(const Key('effect-blur.gaussian')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effect-color.invert')));
    await tester.pumpAndSettle();
    expect(backend.calls.where((c) => c == 'undo'), isEmpty);
    // The refusal says why instead of doing nothing.
    expect(find.text("Couldn't do that: refused"), findsOneWidget);
    // Closing the sheet undoes only the preview that worked.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(backend.calls.where((c) => c == 'undo'), hasLength(1));
  });

  testWidgets('selecting another layer closes the open page', (tester) async {
    // Tall enough for the second row to show above the page.
    tester.view.physicalSize = const Size(1080, 2700);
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
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await addFromDock(tester, 'add-text', inspect: false);
    await openPage(tester, 'text');
    expect(find.byKey(const Key('pageBack')), findsOneWidget);
    // The rectangle is the second row of the timeline.
    final timeline = find.byKey(const Key('timeline'));
    final at =
        tester.getTopLeft(timeline) +
        Offset(
          tester.getSize(timeline).width / 2 + 20,
          TimelineLayout.rulerHeight + TimelineLayout.rowHeight * 1.5,
        );
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pageBack')), findsNothing);
    expect(find.byKey(const Key('propRow')), findsOneWidget);
  });
}
