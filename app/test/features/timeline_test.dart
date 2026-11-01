import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge.dart' show Int64List;
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/projects/editor_backend.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_controller.dart';
import 'package:motionz/features/editor/timeline/timeline_layout.dart';
import 'package:motionz/features/editor/timeline/timeline_view.dart';

import '../support/fake_backend.dart';

void main() {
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
    await c.addText('Title');
    c.seek(1500);
    await c.importMedia('/x.mp4', 'clip.mp4');
    b.p.elements[0].keyframes.addAll([500, 2000]);
    b.p.elements[0].start = 0;
    b.p.elements[0].end = 6000;
    await c.addShape('ellipse');
    return c;
  }

  test(
    'the playhead reaches the end of media longer than the old length',
    () async {
      final b = FakeBackend()..mediaMs = 25000;
      final id = await b.create(
        title: 'T',
        width: 1080,
        height: 1920,
        fps: 30,
        durationMs: 10000,
        backgroundRgba: 0,
      );
      final c = EditorController(
        backend: b,
        projectId: id,
        playback: FakePlayback(),
      );
      await c.open();
      await c.importMedia('/long.mp4', 'long.mp4');
      expect(c.durationMs, 25000);
      c.seek(20000);
      expect(c.playheadMs, 20000);
      c.seek(40000);
      expect(
        c.playheadMs,
        closeTo(25000, 34),
        reason: 'clamped at the content end',
      );
    },
  );

  test('the playhead stays inside a project that got shorter', () async {
    final b = FakeBackend()..mediaMs = 25000;
    final id = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addText('Title');
    await c.importMedia('/long.mp4', 'long.mp4');
    expect(c.durationMs, 25000);
    c.seek(20000);
    await c.deleteSelected();
    expect(c.durationMs, lessThan(20000));
    expect(c.playheadMs, lessThan(c.durationMs));
    // New layers land inside the project.
    await c.addShape('rectangle');
    expect(c.elements.last.startMs, lessThan(c.durationMs));
    // Undo brings the length back; the playhead stays where it was put.
    final at = c.playheadMs;
    await c.undo();
    await c.undo();
    expect(c.playheadMs, at);
  });

  test('pausing lands the preview and the playhead on one frame', () async {
    final b = FakeBackend();
    final id = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    final playback = FakePlayback();
    final c = EditorController(backend: b, projectId: id, playback: playback);
    await c.open();
    c.play();
    playback.time = 1234.5;
    c.pause();
    expect(c.playheadMs, 1234, reason: 'the start of frame 37');
    expect(playback.time, c.playheadMs, reason: 'the preview shows that frame');
  });

  test('frame steps land on every frame at common rates', () async {
    for (final fps in [24.0, 25.0, 29.97, 30.0, 60.0]) {
      final b = FakeBackend();
      final id = await b.create(
        title: 'P',
        width: 1080,
        height: 1920,
        fps: fps,
        durationMs: 10000,
        backgroundRgba: 0,
      );
      final c = EditorController(
        backend: b,
        projectId: id,
        playback: FakePlayback(),
      );
      await c.open();
      int frame() => (c.playheadMs * fps / 1000).floor();
      for (var i = 1; i <= 90; i++) {
        c.stepFrames(1);
        expect(frame(), i, reason: '$fps fps, step $i');
      }
      for (var i = 89; i >= 80; i--) {
        c.stepFrames(-1);
        expect(frame(), i, reason: '$fps fps, back to $i');
      }
    }
  });

  testWidgets('timeline paints clips, selection, keyframes and the playhead', (
    tester,
  ) async {
    final c = await tester.runAsync(controller);
    addTearDown(c!.dispose);
    c.seek(2500);
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 260,
            child: TimelineView(controller: c),
          ),
        ),
      ),
    );
    // Waveforms arrive after the first frame.
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(TimelineView),
      matchesGoldenFile('goldens/timeline.png'),
    );
  });

  testWidgets('dragging a clip moves it by whole frames and ends one gesture', (
    tester,
  ) async {
    final c = await tester.runAsync(controller);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 260,
            child: TimelineView(controller: c!),
          ),
        ),
      ),
    );
    final b = c.backend as FakeBackend;
    // The top row is the last-added ellipse, starting at the playhead (1500 ms), which sits in
    // the middle of the clips: grab its body to the right of the trim edge.
    final clips = tester.getRect(find.byKey(const Key('timeline')));
    final start =
        clips.topCenter + const Offset(60, TimelineLayout.rulerHeight + 20);
    final g = await tester.startGesture(start);
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(30, 0));
    await g.up();
    await tester.pump();
    // Let the controller's async edits finish and its autosave timer fire.
    await tester.pumpAndSettle(const Duration(milliseconds: 10));
    await tester.pump(const Duration(seconds: 2));
    final moves = b.calls
        .where((x) => x.startsWith('move'))
        .map((x) => int.parse(x.split(' ')[1]))
        .toList();
    expect(moves, isNotEmpty);
    expect(
      moves.reduce((a, b) => a + b),
      500,
      reason: '60 px at 120 px/s = 500 ms',
    );
    // The drag ends as one gesture after its last move (autosave may follow).
    expect(
      b.calls.lastIndexOf('endGesture'),
      greaterThan(b.calls.lastIndexWhere((x) => x.startsWith('move'))),
    );
  });

  testWidgets('rows past the third scroll into reach', (tester) async {
    final c = await tester.runAsync(() async {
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
      for (var i = 0; i < 5; i++) {
        await c.addShape('rectangle');
      }
      c.select(const []);
      return c;
    });
    addTearDown(c!.dispose);
    const height = TimelineLayout.rulerHeight + 3 * TimelineLayout.rowHeight;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: height,
              child: TimelineView(controller: c),
            ),
          ),
        ),
      ),
    );
    final first = c.elements.first.id; // the bottom row
    final bottomRow =
        tester.getTopLeft(find.byKey(const Key('timeline'))) +
        const Offset(220, height - 8);
    // Before scrolling, the bottom of the timeline is the third row.
    await tester.tapAt(bottomRow);
    await tester.pumpAndSettle();
    expect(c.single?.id, isNot(first));
    c.select(const []);
    await tester.pumpAndSettle();

    // A vertical drag scrolls the rows; the fifth is then at the bottom.
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(const Key('timeline'))) +
          const Offset(220, 90),
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(bottomRow);
    await tester.pumpAndSettle();
    expect(c.single?.id, first);
    c.select(const []);
    await tester.pumpAndSettle();

    // Selecting a layer elsewhere scrolls its row into view.
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(const Key('timeline'))) +
          const Offset(220, 60),
      const Offset(0, 200),
    );
    await tester.pumpAndSettle();
    c.select([first]);
    await tester.pumpAndSettle();
    c.select(const []);
    await tester.tapAt(bottomRow);
    await tester.pumpAndSettle();
    expect(c.single?.id, first);
  });

  testWidgets('the selected row stays above a panel that opens over it', (
    tester,
  ) async {
    final c = await tester.runAsync(() async {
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
      for (var i = 0; i < 6; i++) {
        await c.addShape('rectangle');
      }
      return c;
    });
    addTearDown(c!.dispose);
    const height = TimelineLayout.rulerHeight + 6 * TimelineLayout.rowHeight;
    const covered = 3 * TimelineLayout.rowHeight;
    final cover = ValueNotifier<double>(0);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: height,
              child: ValueListenableBuilder<double>(
                valueListenable: cover,
                builder: (_, v, _) =>
                    TimelineView(controller: c, coveredBottom: v),
              ),
            ),
          ),
        ),
      ),
    );
    final first = c.elements.first.id; // the bottom row
    c.select([first]);
    await tester.pumpAndSettle();
    final row = find.byKey(Key('layerGrip-$first'));
    // Every row fits: nothing scrolls yet, the row is at the very bottom.
    expect(tester.getBottomLeft(row).dy, closeTo(height, 1));

    cover.value = covered;
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(row).dy,
      lessThanOrEqualTo(height - covered + 0.5),
    );

    // Closing the panel lets the rows settle back.
    cover.value = 0;
    await tester.pumpAndSettle();
    c.select(const []);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(row).dy, closeTo(height, 1));
  });

  test('pieces of a split clip share a row and each can be hit', () {
    ElementInfo piece(
      String id,
      int start,
      int end,
      String lane, {
      bool sel = false,
    }) => ElementInfo(
      id: id,
      name: id,
      kind: 'media',
      startMs: start,
      endMs: end,
      hidden: false,
      locked: false,
      selected: sel,
      keyframesMs: Int64List.fromList(const []),
      lane: lane,
    );
    // Bottom to top: a title alone, then two halves of one clip.
    final l = TimelineLayout(
      elements: [
        piece('t', 0, 4000, 't'),
        piece('a', 0, 2000, 'a'),
        piece('b', 2000, 5000, 'a', sel: true),
      ],
      pxPerSecond: 100,
      scroll: 0,
      width: 600,
    );
    expect(l.lanes.map((r) => r.map((e) => e.id).toList()), [
      ['b', 'a'],
      ['t'],
    ]);
    expect(l.rows.map((e) => e.id), [
      'b',
      't',
    ], reason: 'header = selected piece');
    expect(l.rowOf('a'), 0);
    final y = l.rowTop(0) + 20;
    expect(l.hit(l.x(1000), y).element!.id, 'a');
    expect(l.hit(l.x(3500), y).element!.id, 'b');
    expect(l.hit(l.x(2000) + 2, y).region, TimelineRegion.startEdge);
  });

  test('trim edges snap to nearby targets only', () {
    // 100 px per second: 10 px = 100 ms.
    expect(snapToTargets(1040, [1000, 3000], 100), (1000, true));
    expect(snapToTargets(1150, [1000, 3000], 100), (1150, false));
    expect(snapToTargets(2930, [1000, 3000, 2900], 100), (2900, true));
  });

  test('very narrow clips can still be hit', () {
    final e = ElementInfo(
      id: 'a',
      name: 'a',
      kind: 'shape',
      startMs: 1000,
      endMs: 1030,
      hidden: false,
      locked: false,
      selected: false,
      keyframesMs: Int64List.fromList(const []),
      lane: 'a',
    );
    final l = TimelineLayout(
      elements: [e],
      pxPerSecond: 120,
      scroll: 0,
      width: 400,
    );
    final x = l.x(1015);
    final hit = l.hit(x, TimelineLayout.rulerHeight + 10);
    expect(hit.element?.id, 'a');
  });

  testWidgets('scrubbing while playing pauses and follows the finger', (
    tester,
  ) async {
    final c = await tester.runAsync(controller);
    addTearDown(c!.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 260,
            child: TimelineView(controller: c),
          ),
        ),
      ),
    );
    c.seek(3000);
    c.play();
    // Below the rows: empty timeline.
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(const Key('timeline'))) +
          const Offset(300, 240),
      const Offset(-120, 0),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.playing, isFalse);
    expect(c.playheadMs, closeTo(4000, 40), reason: '120 px at 120 px/s');
  });

  test('ruler steps stay readable', () {
    expect(rulerStepMs(120), 1000);
    expect(rulerStepMs(1000), 100);
    expect(rulerStepMs(10), 10000);
    expect(snapToFrame(50, 30), 34);
    expect(formatTime(65500), '1:05.5');
    expect(formatTimecode(2500, 30), '0:02.15');
    expect(formatTimecode(65500, 30, frames: false), '1:05');
  });

  Future<EditorController> pumpRows(WidgetTester tester) async {
    final c = await tester.runAsync(controller);
    addTearDown(c!.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 260,
            child: TimelineView(controller: c),
          ),
        ),
      ),
    );
    return c;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle(const Duration(milliseconds: 10));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the eye hides and shows a layer', (tester) async {
    final c = await pumpRows(tester);
    final top = c.elements.last.id;
    await tester.tap(find.byKey(Key('layerEye-$top')));
    await settle(tester);
    expect(c.elements.last.hidden, isTrue);
    await tester.tap(find.byKey(Key('layerEye-$top')));
    await settle(tester);
    expect(c.elements.last.hidden, isFalse);
  });

  testWidgets('dragging a grip down moves the layer back', (tester) async {
    final c = await pumpRows(tester);
    final top = c.elements.last.id;
    final b = c.backend as FakeBackend;
    // Two rows down: from the front (index 3) to index 1.
    await tester.drag(
      find.byKey(Key('layerGrip-$top')),
      const Offset(0, TimelineLayout.rowHeight * 2 + 4),
    );
    await settle(tester);
    expect(b.calls, contains('reorder $top 1'));
    expect(c.elements[1].id, top);
    // The undo bar goes away by itself instead of covering the toolbar.
    expect(find.text('Layer moved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Layer moved'), findsNothing);
  });

  testWidgets('tapping a name selects; long-press renames', (tester) async {
    final c = await pumpRows(tester);
    final first = c.elements.first.id;
    await tester.tap(find.byKey(Key('layerName-$first')));
    await settle(tester);
    expect(c.single?.id, first);
    await tester.longPress(find.byKey(Key('layerName-$first')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('layer-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nameField')), 'Logo');
    await tester.tap(find.byKey(const Key('saveName')));
    await settle(tester);
    expect(c.elements.first.name, 'Logo');
  });

  testWidgets('tapping a keyframe goes to it', (tester) async {
    final c = await pumpRows(tester);
    // The bottom row (media, keyframes at 500 and 2000 ms) is the fourth.
    c.seek(1500);
    await tester.pump();
    final clips = tester.getRect(find.byKey(const Key('timeline')));
    final y = TimelineLayout.rulerHeight + TimelineLayout.rowHeight * 3.5;
    // 2000 ms is 500 ms (60 px) right of the playhead in the middle.
    await tester.tapAt(clips.topCenter + Offset(60, y));
    await settle(tester);
    expect(c.playheadMs, 2000);
    expect(c.single?.id, c.elements.first.id);
  });

  testWidgets('dragging a picked clip\'s keyframe slides it along the clip', (
    tester,
  ) async {
    final c = await pumpRows(tester);
    final b = c.backend as FakeBackend;
    final media = c.elements.first.id;
    c.select([media]);
    c.seek(2000);
    await tester.pump();
    final clips = tester.getRect(find.byKey(const Key('timeline')));
    final y = TimelineLayout.rulerHeight + TimelineLayout.rowHeight * 3.5;
    // The 2000 ms keyframe sits under the playhead; 60 px right is 500 ms later.
    final g = await tester.startGesture(clips.topCenter + Offset(0, y));
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(10, 0));
      await tester.pump();
    }
    await g.up();
    await settle(tester);
    expect(c.elements.first.keyframesMs.map((k) => k.toInt()), [500, 2500]);
    expect(c.elements.first.startMs, 0, reason: 'the clip stays put');
    final moves = b.calls.where((x) => x.startsWith('moveKeyframes'));
    expect(
      b.calls.lastIndexOf('endGesture'),
      greaterThan(b.calls.lastIndexOf(moves.last)),
      reason: 'one undo step for the whole drag',
    );
  });
}
