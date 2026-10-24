import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/canvas/selection_overlay.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  test('points inside a turned quad', () {
    const q = [100.0, 0.0, 200.0, 100.0, 100.0, 200.0, 0.0, 100.0];
    expect(quadContains(q, const Offset(100, 100)), isTrue);
    expect(quadContains(q, const Offset(10, 10)), isFalse);
  });

  testWidgets('tap to select, drag to move, chips delete and duplicate', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1000,
      height: 1000,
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
    // Deselect, then tap the layer (at the canvas centre) to select it again.
    await tester.tap(find.byKey(const Key('deselect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chip-Delete')), findsNothing);
    final canvas = find.byKey(const Key('canvasTouch'));
    await tester.tap(canvas);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chip-Delete')), findsOneWidget);

    // Drag the layer: it moves and snaps back to the centre line near it.
    await tester.drag(canvas, const Offset(60, 3));
    await tester.pumpAndSettle();
    final moves = backend.calls.where((c) => c.startsWith('set position'));
    expect(moves, isNotEmpty);
    expect(backend.calls, contains('endGesture'));
    expect(backend.p.elements.single.y, 500, reason: 'snapped to the centre');

    await tester.tap(find.byKey(const Key('chip-Duplicate')));
    await tester.pumpAndSettle();
    expect(backend.p.elements, hasLength(2));
    await tester.tap(find.byKey(const Key('chip-Delete')));
    await tester.pumpAndSettle();
    expect(backend.p.elements, hasLength(1));
  });

  testWidgets('adding text opens text mode; typing edits the layer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1000,
      height: 1000,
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
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pumpAndSettle();
    expect(find.text('TEXT'), findsOneWidget, reason: 'the mode bar');
    await tester.enterText(find.byKey(const Key('textEditor')), 'Summer drop');
    await tester.pump();
    expect(backend.p.elements.single.text, 'Summer drop');
    await tester.tap(find.byKey(const Key('textAlignCycle')));
    await tester.pumpAndSettle();
    expect(backend.patches.last, {'align': 'center'});
    await tester.tap(find.byKey(const Key('textDone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('prop-text')), findsOneWidget);
  });
}
