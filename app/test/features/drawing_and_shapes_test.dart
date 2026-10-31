import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/app/settings_scope.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/drawing/drawing_overlay.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

Future<FakeBackend> _editor(
  WidgetTester tester, {
  AppSettings? settings,
}) async {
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
  final app = MaterialApp(
    theme: motionZTheme(),
    home: EditorPage(
      backend: backend,
      projectId: id,
      playback: FakePlayback(),
      showPreview: false,
    ),
  );
  await tester.pumpWidget(
    settings == null ? app : SettingsScope(settings: settings, child: app),
  );
  await tester.pumpAndSettle();
  return backend;
}

void main() {
  test('scene points map into a transformed layer', () {
    // A layer at (100, 100), scaled 2× and rotated 90°: the scene point one unit right of it
    // is half a unit "up" in the layer.
    final p = sceneToLocal(
      const Offset(101, 100),
      position: const Offset(100, 100),
      scaleX: 2,
      scaleY: 2,
      rotationDeg: 90,
    );
    expect(p.dx, closeTo(0, 1e-9));
    expect(p.dy, closeTo(-0.5, 1e-9));
  });

  testWidgets('drawing mode adds strokes with the chosen tool', (tester) async {
    final backend = await _editor(tester);
    await addFromDock(tester, 'add-drawing');
    expect(backend.calls, contains('addDrawing'));
    expect(find.byKey(const Key('drawingOverlay')), findsOneWidget);
    expect(find.byKey(const Key('inspector')), findsNothing);

    await tester.tap(find.byKey(const Key('brush-marker')));
    await tester.pump();
    final overlay = find.byKey(const Key('drawingOverlay'));
    final g = await tester.startGesture(tester.getCenter(overlay));
    for (var i = 1; i <= 10; i++) {
      await g.moveBy(const Offset(8, 3));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    final added = backend.calls.where((c) => c.startsWith('addBrushStroke'));
    expect(added, hasLength(1));
    expect(int.parse(added.single.split(' ').last), greaterThan(5));
    final layer = backend.p.elements.last;
    expect(layer.strokes, 1);

    // Done leaves draw mode; the selected drawing offers Draw again.
    await tester.tap(find.byKey(const Key('drawingDone')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawingOverlay')), findsNothing);
    expect(find.byKey(const Key('tool-draw')), findsOneWidget);
  });

  testWidgets('library shapes come from the picker and expose parameters', (
    tester,
  ) async {
    final backend = await _editor(tester);
    await addFromDock(tester, 'add-shapes');
    expect(find.byKey(const Key('shapePicker')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shape-star')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addLibraryShape star'));
    await openPage(tester);

    final scroll = find
        .descendant(
          of: find.byKey(const Key('inspector')),
          matching: find.byType(Scrollable),
        )
        .first;
    final slider = find.byKey(const Key('shapeParam-points'));
    await tester.scrollUntilVisible(slider, 80, scrollable: scroll);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(300, 0));
    await tester.pumpAndSettle();
    final geometry = backend.patches.last['geometry'] as Map<String, Object?>;
    final points = (geometry['params'] as Map)['points'] as Map;
    expect(points['type'], 'float');
    expect(((points['v'] as Map)['value'] as num).toDouble(), greaterThan(5));
    expect(backend.calls, contains('endGesture'));
  });

  testWidgets('outline shapes come without a fill and with an outline', (
    tester,
  ) async {
    final backend = await _editor(tester);
    await addFromDock(tester, 'add-shapes');
    await tester.tap(find.byKey(const Key('shapesOutline')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-ellipse')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addShape ellipse 0'));
    expect(backend.patches.last['fill'], {'type': 'none'});
    expect(backend.patches.last['stroke'], isA<Map>());
  });

  testWidgets('shape groups, search and Recent', (tester) async {
    final settings = AppSettings();
    final backend = await _editor(tester, settings: settings);
    await addFromDock(tester, 'add-shapes');
    // Basic first: the rocket is under Objects.
    expect(find.byKey(const Key('shape-rocket')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('shapeGroup-objects')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shapeGroup-objects')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shape-rocket')), findsOneWidget);
    expect(find.byKey(const Key('shape-star')), findsNothing);

    // Search looks through every group, by name or search word.
    await tester.enterText(find.byKey(const Key('shapeSearch')), 'love');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shape-heart')), findsOneWidget);
    expect(find.byKey(const Key('shape-rocket')), findsNothing);
    await tester.enterText(find.byKey(const Key('shapeSearch')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shapeNoResults')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shapeSearch')), 'space');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shape-rocket')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('addLibraryShape rocket'));
    expect(settings.recentShapes, ['rocket']);

    // Next time Recent opens first, with the rocket in it.
    await addFromDock(tester, 'add-shapes');
    expect(find.byKey(const Key('shapeGroup-recent')), findsOneWidget);
    expect(find.byKey(const Key('shape-rocket')), findsOneWidget);
    expect(find.byKey(const Key('add-rectangle')), findsNothing);
  });

  testWidgets('dragging a shape dot on the canvas reshapes it', (tester) async {
    final backend = await _editor(tester);
    await addFromDock(tester, 'add-shapes');
    await tester.tap(find.byKey(const Key('shape-star')));
    await tester.pumpAndSettle();
    final dot = find.byKey(const Key('shapeHandle-inner'));
    expect(dot, findsOneWidget);
    await tester.drag(dot, const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('handle inner'));
    final geometry = backend.patches.last['geometry'] as Map<String, Object?>;
    final inner = (geometry['params'] as Map)['inner'] as Map;
    // Pulled further out than its 40 px start (0.4), clamped to the range.
    final v = ((inner['v'] as Map)['value'] as num).toDouble();
    expect(v, greaterThan(0.4));
    expect(v, lessThanOrEqualTo(1));
    expect(backend.calls.last, 'endGesture');
    // Lets the autosave timer fire.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Change shape swaps the shape; Points turns it into a path', (
    tester,
  ) async {
    final backend = await _editor(tester);
    await addFromDock(tester, 'add-shapes');
    await tester.tap(find.byKey(const Key('shape-star')));
    await tester.pumpAndSettle();
    final id = backend.p.elements.last.id;

    await tester.ensureVisible(find.byKey(const Key('tool-changeShape')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tool-changeShape')));
    await tester.pumpAndSettle();
    // The picker changes the layer instead of adding one.
    expect(find.byKey(const Key('shapesOutline')), findsNothing);
    await tester.tap(find.byKey(const Key('shape-heart')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('changeShape $id heart'));
    expect(backend.p.elements, hasLength(1));

    await tester.ensureVisible(find.byKey(const Key('tool-path')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tool-path')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('shapeToPath $id'));
    expect(find.byKey(const Key('penOverlay')), findsOneWidget);
    // Nudging a point edits the first outline and keeps the second (a hole).
    final pad = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('precisionPad'))),
    );
    await pad.moveBy(const Offset(8, 0));
    await pad.moveBy(const Offset(8, 0));
    await pad.up();
    await tester.pumpAndSettle();
    final geometry = backend.patches.last['geometry'] as Map<String, Object?>;
    expect(geometry['contours'] as List, hasLength(2));
    await tester.tap(find.byKey(const Key('penDone')));
    await tester.pumpAndSettle();
  });
}
