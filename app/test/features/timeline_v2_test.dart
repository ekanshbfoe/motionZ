import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  Future<FakeBackend> editor(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final b = FakeBackend();
    final id = await b.create(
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
          backend: b,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return b;
  }

  testWidgets(
    'Split here cuts the selected clip; both halves stay on one row',
    (tester) async {
      final b = await editor(tester);
      await addFromDock(tester, 'add-rectangle', inspect: false);
      // The playhead at 0 is the clip's start: no Split here yet.
      expect(find.byKey(const Key('splitHere')), findsNothing);
      final e = b.p.elements.last;
      // Tap the ruler half a second to the right of the playhead: the playhead moves there.
      final t = tester.getRect(find.byKey(const Key('timeline')));
      await tester.tapAt(Offset(t.center.dx + 60, t.top + 10));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('splitHere')), findsOneWidget);
      await tester.tap(find.byKey(const Key('splitHere')));
      await tester.pumpAndSettle();
      expect(b.calls.where((c) => c.startsWith('split ')), hasLength(1));
      expect(b.p.elements, hasLength(2));
      // One row header for the two halves.
      expect(
        find.byKey(Key('layerName-${e.id}')).evaluate().length +
            find
                .byKey(Key('layerName-${b.p.elements.last.id}'))
                .evaluate()
                .length,
        1,
      );
    },
  );

  testWidgets(
    'layers menu: select mode ticks rows, aligns, copies and pastes',
    (tester) async {
      final b = await editor(tester);
      await addFromDock(tester, 'add-rectangle', inspect: false);
      await addFromDock(tester, 'add-ellipse', inspect: false);
      await tester.tap(find.byKey(const Key('layersMenu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-select')));
      await tester.pumpAndSettle();
      final [a, e] = b.p.elements;
      e.x = 800;
      await tester.tap(find.byKey(Key('layerTick-${a.id}')));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.byKey(const Key('align-left')));
      await tester.pumpAndSettle();
      expect(b.calls.where((c) => c.startsWith('set position')), isNotEmpty);
      await tester.tap(find.byKey(const Key('selCopy')));
      await tester.pumpAndSettle();
      expect(b.calls, contains('copy 2'));
      await tester.tap(find.byKey(const Key('selectDone')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('layerTick-${e.id}')), findsNothing);
      await tester.tap(find.byKey(const Key('layersMenu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-paste')));
      await tester.pumpAndSettle();
      expect(b.p.elements, hasLength(4));
    },
  );

  testWidgets('canvas rail zooms, fits and toggles guides', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await tester.tap(find.byKey(const Key('canvasRail')));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    await tester.tap(find.byKey(const Key('canvasZoomOut')));
    await tester.pumpAndSettle();
    expect(find.text('80%'), findsOneWidget);
    await tester.tap(find.byKey(const Key('canvasGrid')));
    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsWidgets);
    await tester.tap(find.byKey(const Key('canvasFit')));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('Fit zooms the timeline to the project', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await tester.tap(find.byKey(const Key('timelineFit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('timelineFit')), findsOneWidget);
  });
}
