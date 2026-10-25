import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
            height: 220,
            child: TimelineView(controller: c),
          ),
        ),
      ),
    );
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
            height: 220,
            child: TimelineView(controller: c!),
          ),
        ),
      ),
    );
    final b = c.backend as FakeBackend;
    // The top row is the last-added ellipse, starting at the playhead (1500 ms), which sits in
    // the middle (x = 400): grab its body to the right of the trim edge.
    final start =
        tester.getTopLeft(find.byType(TimelineView)) +
        const Offset(460, TimelineLayout.rulerHeight + 20);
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

  test('ruler steps stay readable', () {
    expect(rulerStepMs(120), 1000);
    expect(rulerStepMs(1000), 100);
    expect(rulerStepMs(10), 10000);
    expect(snapToFrame(50, 30), 34);
    expect(formatTime(65500), '1:05.5');
  });
}
