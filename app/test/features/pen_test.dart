import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/drawing/drawing_overlay.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/pen/pen_overlay.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  test('paths round-trip through a rotated, scaled layer', () {
    Offset toLocal(Offset s) => sceneToLocal(
      s,
      position: const Offset(300, 200),
      scaleX: 2,
      scaleY: 0.5,
      rotationDeg: 30,
    );
    Offset toScene(Offset l) => localToScene(
      l,
      position: const Offset(300, 200),
      scaleX: 2,
      scaleY: 0.5,
      rotationDeg: 30,
    );
    final pts = [
      PenPoint(const Offset(100, 100)),
      PenPoint(
        const Offset(250, 120),
        handleIn: const Offset(-30, 10),
        handleOut: const Offset(30, -10),
      ),
      PenPoint(const Offset(180, 260)),
    ];
    final g = pathGeometry(pts, true, toLocal);
    final (back, closed) = penPointsOf(g, toScene)!;
    expect(closed, isTrue);
    for (var i = 0; i < pts.length; i++) {
      expect((back[i].pos - pts[i].pos).distance, lessThan(1e-6));
    }
    expect((back[1].handleOut! - pts[1].handleOut!).distance, lessThan(1e-6));
    expect(back[0].handleIn, isNull);
  });

  testWidgets('the pen draws a closed curved path and edits its points', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1080,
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
    await addFromDock(tester, 'add-pen');
    final overlay = find.byKey(const Key('penOverlay'));
    final box = tester.getRect(overlay);
    Offset at(double fx, double fy) =>
        box.topLeft + Offset(box.width * fx, box.height * fy);

    // Three corners, one curved point (drag), then tap the first point to close.
    await tester.tapAt(at(0.2, 0.2));
    await tester.tapAt(at(0.8, 0.2));
    final g = await tester.startGesture(at(0.8, 0.8));
    await g.moveBy(const Offset(-30, 20));
    await g.up();
    await tester.tapAt(at(0.2, 0.8));
    await tester.tapAt(at(0.2, 0.2));
    await tester.pump();
    await tester.tap(find.byKey(const Key('penDone')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addPath 4 true'));
    final geometry = backend.patches.isEmpty
        ? backend.p.elements.last.style['geometry'] as Map<String, Object?>
        : null;
    final points =
        ((geometry!['contours'] as List).first as Map)['points'] as List;
    expect((points[2] as Map).containsKey('handle_out'), isTrue);
    expect((points[0] as Map).containsKey('handle_out'), isFalse);
    // Points are relative to the canvas centre: the first sits up and to the left.
    final p0 = ((points[0] as Map)['pos'] as Map)['value'] as Map;
    expect((p0['x'] as num) < 0 && (p0['y'] as num) < 0, isTrue);

    // Edit: drag the second point; the geometry is patched.
    await tester.ensureVisible(find.byKey(const Key('tool-path')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tool-path')));
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(at(0.8, 0.2));
    await drag.moveBy(const Offset(0, 40));
    await drag.up();
    await tester.pumpAndSettle();
    expect(backend.patches.last.keys, ['geometry']);

    // A nudge on the precision pad is one undo step.
    backend.calls.clear();
    final pad = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('precisionPad'))),
    );
    for (var i = 0; i < 5; i++) {
      await pad.moveBy(const Offset(8, 0));
    }
    await pad.up();
    await tester.pumpAndSettle();
    final nudges = backend.calls.where((c) => c.startsWith('setStyle'));
    expect(nudges.length, greaterThan(1));
    expect(nudges, everyElement(endsWith(' gesture')));
    expect(backend.calls.last, 'endGesture');
    await tester.tap(find.byKey(const Key('penDone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('penOverlay')), findsNothing);
  });

  testWidgets('undoing a point reopens a closed path', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1080,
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
    await addFromDock(tester, 'add-pen');
    final box = tester.getRect(find.byKey(const Key('penOverlay')));
    Offset at(double fx, double fy) =>
        box.topLeft + Offset(box.width * fx, box.height * fy);
    await tester.tapAt(at(0.2, 0.2));
    await tester.tapAt(at(0.8, 0.2));
    await tester.tapAt(at(0.8, 0.8));
    await tester.tapAt(at(0.2, 0.2)); // closes the path
    await tester.pump();
    await tester.tap(find.byKey(const Key('penUndoPoint')));
    await tester.pump();
    await tester.tapAt(at(0.5, 0.9));
    await tester.pump();
    await tester.tap(find.byKey(const Key('penDone')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addPath 3 false'));
  });
}
