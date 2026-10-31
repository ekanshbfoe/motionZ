import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_controller.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/timeline/timeline_layout.dart';
import 'package:motionz/features/editor/timeline/timeline_view.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  /// Two rectangles 0–3 s; the playhead at 1 s.
  Future<EditorController> controller() async {
    final b = FakeBackend();
    final id = await b.create(
      title: 'T',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 8000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rectangle');
    await c.addShape('ellipse');
    for (final e in b.p.elements) {
      e.start = 0;
      e.end = 3000;
    }
    c.select(const []);
    c.seek(1000);
    return c;
  }

  Future<EditorController> timeline(
    WidgetTester tester, {
    VoidCallback? onSelectMode,
  }) async {
    final c = await tester.runAsync(controller);
    addTearDown(c!.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 300,
            child: TimelineView(controller: c, onSelectMode: onSelectMode),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  /// A point on row `row`, `ms` into the timeline (the playhead is in the middle).
  Offset at(WidgetTester tester, EditorController c, int row, int ms) {
    final t = tester.getRect(find.byKey(const Key('timeline')));
    return Offset(
      t.center.dx + (ms - c.playheadMs) * c.pxPerSecond / 1000,
      t.top +
          TimelineLayout.rulerHeight +
          TimelineLayout.rowHeight * (row + 0.5),
    );
  }

  int moved(FakeBackend b) => b.calls
      .where((x) => x.startsWith('move '))
      .map((x) => int.parse(x.split(' ')[1]))
      .fold(0, (a, b) => a + b);

  testWidgets('a slide on a clip that is not picked scrolls, never moves it', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    await tester.dragFrom(at(tester, c, 0, 1500), const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(moved(b), 0);
    expect(c.playheadMs, greaterThan(1000), reason: 'the timeline scrolled');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a picked clip slides in time, snapping to the playhead', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final top = c.elements.last;
    c.select([top.id]);
    await tester.pump();
    // 0.97 s right: the start lands 30 ms short of the playhead (1 s) and snaps onto it.
    final g = await tester.startGesture(at(tester, c, 0, 1500));
    await g.moveBy(const Offset(58, 0));
    await g.moveBy(const Offset(58.4, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(b.p.elements.last.start, 1000);
    expect(b.calls.last, 'endGesture');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('handles sit outside the picked clip; its edge still moves it', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final top = c.elements.last;
    c.select([top.id]);
    await tester.pump();
    // 6 px inside the end: a move, not a trim.
    await tester.dragFrom(
      at(tester, c, 0, 3000) - const Offset(9, 0),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(b.p.elements.last.end - b.p.elements.last.start, 3000);
    expect(moved(b), isNot(0));
    // The handle 12 px outside the end trims.
    final end = b.p.elements.last.end;
    await tester.dragFrom(
      at(tester, c, 0, end) + const Offset(12, 0),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(b.p.elements.last.end, greaterThan(end));
    expect(b.p.elements.last.start, end - 3000, reason: 'the start stayed');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('sliding a picked clip down a row puts it on that row', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final top = c.elements.last;
    c.select([top.id]);
    await tester.pump();
    await tester.dragFrom(
      at(tester, c, 0, 1500),
      const Offset(0, TimelineLayout.rowHeight),
    );
    await tester.pumpAndSettle();
    expect(b.calls, contains('reorder ${top.id} 0'));
    expect(b.p.elements.first.id, top.id, reason: 'now the bottom row');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('long-press: let go for select mode, or slide to move', (
    tester,
  ) async {
    var modes = 0;
    final c = await timeline(tester, onSelectMode: () => modes++);
    final b = c.backend as FakeBackend;
    await tester.longPressAt(at(tester, c, 1, 2000));
    await tester.pumpAndSettle();
    expect(modes, 1);
    expect(c.single?.id, c.elements.first.id);

    c.select(const []);
    final g = await tester.startGesture(at(tester, c, 0, 2000));
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(40, 0));
    await g.moveBy(const Offset(20, 0));
    await g.up();
    await tester.pumpAndSettle();
    expect(modes, 1, reason: 'a long-press that moves is not select mode');
    expect(moved(b), 500, reason: '60 px at 120 px/s');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('hold an empty part of a row and slide: the whole row moves', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final top = c.elements.last;
    // Right of the clips on the top row, then one row down.
    final g = await tester.startGesture(at(tester, c, 0, 3500));
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, TimelineLayout.rowHeight - 30));
    await tester.pump();
    expect(find.byKey(Key('rowGrip-${top.id}')), findsNothing);
    await g.up();
    await tester.pumpAndSettle();
    expect(b.calls, contains('reorder ${top.id} 0'));
    expect(b.p.elements.first.id, top.id, reason: 'now the bottom row');
    expect(find.byType(SnackBar), findsOneWidget);
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the ≡ grip and a held header both lift the row', (tester) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final bottom = c.elements.first.id;
    await tester.drag(
      find.byKey(Key('rowGrip-$bottom')),
      const Offset(0, -TimelineLayout.rowHeight),
    );
    await tester.pumpAndSettle();
    expect(b.calls, contains('reorder $bottom 1'));
    expect(b.p.elements.last.id, bottom);

    // Hold the header's icon and slide down: back to the bottom.
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(Key('layerName-$bottom'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(0, 20));
    await g.moveBy(const Offset(0, TimelineLayout.rowHeight - 20));
    await g.up();
    await tester.pumpAndSettle();
    expect(b.p.elements.first.id, bottom);
    expect(
      find.byKey(const Key('layer-rename')),
      findsNothing,
      reason: 'a held header that slides does not open the menu',
    );
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the scissors split; the right half is picked on the same row', (
    tester,
  ) async {
    final c = await timeline(tester);
    final b = c.backend as FakeBackend;
    final top = c.elements.last;
    c.select([top.id]);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('splitHere')));
    await tester.pumpAndSettle();
    expect(b.calls, contains('split 1000'));
    expect(c.single?.startMs, 1000);
    expect(c.single?.lane, top.lane);
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('the names button widens the header column', (tester) async {
    final c = await timeline(tester);
    final id = c.elements.first.id;
    double width() => tester.getSize(find.byKey(Key('layerName-$id'))).width;
    final compact = width();
    await tester.tap(find.byKey(const Key('timelineNames')));
    await tester.pumpAndSettle();
    expect(width(), greaterThan(compact));
    expect(c.timelineNames, isTrue);
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  test(
    'cut before and after the playhead, and line up starts and ends',
    () async {
      final c = await controller();
      final b = c.backend as FakeBackend;
      final [a, e] = c.elements;
      c.select([a.id]);
      expect(await c.cutAt(before: true), isTrue);
      expect(b.p.elements.first.start, 1000);
      c.seek(2000);
      await c.cutAt(before: false);
      expect(b.p.elements.first.end, 2000);
      c.seek(5000);
      expect(await c.cutAt(before: true), isFalse, reason: 'off the clip');

      c.select([a.id, e.id]);
      await c.alignTimes('start');
      expect(b.p.elements.map((x) => x.start), [0, 0]);
      await c.alignTimes('end');
      expect(b.p.elements.map((x) => x.end), [3000, 3000]);
      expect(b.calls.last, 'endGesture');
    },
  );

  test('split every layer here splits each clip under the playhead', () async {
    final c = await controller();
    final b = c.backend as FakeBackend;
    expect(await c.splitAllHere(), 2);
    expect(b.p.elements, hasLength(4));
  });

  testWidgets('Split off the clip says why; Go to clip moves the playhead in', (
    tester,
  ) async {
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
    await addFromDock(tester, 'add-rectangle', inspect: false);
    // The new clip starts at the playhead: Split explains instead of doing nothing.
    expect(find.byKey(const Key('quickBar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('quick-split')));
    await tester.pumpAndSettle();
    expect(b.calls.where((x) => x.startsWith('split ')), isEmpty);
    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-split')));
    await tester.pumpAndSettle();
    expect(b.calls.where((x) => x.startsWith('split ')), hasLength(1));
    expect(b.p.elements, hasLength(2));
    // Undo from the message.
    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    expect(b.p.elements, hasLength(1));
  });
}
