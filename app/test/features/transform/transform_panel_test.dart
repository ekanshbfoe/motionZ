import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/transform/transform_panel.dart';

import '../../support/editor_helpers.dart';
import '../../support/fake_backend.dart';

void main() {
  Future<FakeBackend> editor(WidgetTester tester) async {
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
    await addFromDock(tester, 'add-rectangle', inspect: false);
    TransformPanel.lastTab = TransformTab.move;
    await tester.tap(find.byKey(const Key('prop-transform')));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> tab(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(Key('trTab-$name')));
    await tester.pumpAndSettle();
  }

  List<String> sets(FakeBackend b, String name) =>
      b.calls.where((c) => c.startsWith('set $name ')).toList();

  testWidgets('Move: the pad moves the layer, the strip changes depth', (
    tester,
  ) async {
    final b = await editor(tester);
    expect(find.byKey(const Key('tr-movePad')), findsOneWidget);
    await tester.drag(find.byKey(const Key('tr-movePad')), const Offset(60, 0));
    await tester.pumpAndSettle();
    final moves = sets(b, 'position');
    expect(moves, isNotEmpty);
    final last = moves.last.split(' ')[2].split(',').map(double.parse);
    expect(last.first, greaterThan(500), reason: 'moved right from x = 500');
    expect(last.last, closeTo(500, 1));
    await tester.drag(find.byKey(const Key('tr-depth')), const Offset(0, -40));
    expect(sets(b, 'depth'), isNotEmpty);
  });

  testWidgets('Rotate, Scale, Skew and 3D each set their property', (
    tester,
  ) async {
    final b = await editor(tester);
    await tab(tester, 'rotate');
    await tester.tap(find.text('+90°'));
    await tester.pumpAndSettle();
    expect(sets(b, 'rotation').last, 'set rotation 90.00');

    await tab(tester, 'scale');
    await tester.tap(find.text('150%'));
    await tester.pumpAndSettle();
    expect(sets(b, 'scale').last, 'set scale 1.50,1.50');
    await tester.ensureVisible(find.byKey(const Key('tr-flip')));
    await tester.tap(find.byKey(const Key('tr-flip')));
    await tester.pumpAndSettle();
    expect(sets(b, 'scale').last, 'set scale -1.50,1.50');

    await tab(tester, 'skew');
    await tester.drag(
      find.byKey(const Key('tr-skewRulerX')),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    expect(sets(b, 'skew').last, startsWith('set skew -'));

    await tab(tester, 'threeD');
    await tester.drag(find.byKey(const Key('tr-tiltPad')), const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(sets(b, 'tilt'), isNotEmpty);
    await tester.tap(find.byKey(const Key('tr-flat')));
    await tester.pumpAndSettle();
    expect(sets(b, 'tilt').last, 'set tilt 0.00,0.00');
  });

  testWidgets('Ease edits the easing into a keyframe, preset, family, mirror', (
    tester,
  ) async {
    final b = await editor(tester);
    b.p.elements.last.keyframes.addAll([0, 1000, 2000]);
    await tab(tester, 'rotate');
    await tab(tester, 'move');
    await tester.tap(find.byKey(const Key('tr-ease')));
    await tester.pumpAndSettle();
    expect(find.text('Into keyframe 2 of 3'), findsOneWidget);
    List<String> eases() =>
        b.calls.where((c) => c.startsWith('easing ')).toList();

    await tester.tap(find.byKey(const Key('ease-preset-1')));
    await tester.pumpAndSettle();
    expect(eases().last, contains('position 1000'));
    expect(eases().last, contains('"x1":0.42'));

    await tester.tap(find.byKey(const Key('ease-next')));
    await tester.pumpAndSettle();
    expect(find.text('Into keyframe 3 of 3'), findsOneWidget);
    // The playhead landing on a keyframe (a ◆ tapped on the timeline, or ⏮) picks it.
    await tester.tap(find.byKey(const Key('prevKey')));
    await tester.pumpAndSettle();
    expect(find.text('Into keyframe 2 of 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ease-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ease-family-spring')));
    await tester.pumpAndSettle();
    expect(eases().last, startsWith('easing position 2000 {"type":"bounce"'));
    expect(find.byKey(const Key('ease-param-bounces')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ease-kind-elastic')));
    await tester.pumpAndSettle();
    expect(eases().last, contains('"type":"elastic"'));

    await tester.tap(find.byKey(const Key('ease-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ease-mirror')));
    await tester.pumpAndSettle();
    expect(eases().last, contains('"type":"reverse"'));
    expect(find.byKey(const Key('ease-kind-elastic')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ease-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ease-all')));
    await tester.pumpAndSettle();
    expect(eases().last, endsWith(' all'));

    await tester.tap(find.byKey(const Key('ease-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tr-movePad')), findsOneWidget);
  });

  testWidgets('dragging a Bézier handle reshapes the curve as one gesture', (
    tester,
  ) async {
    final b = await editor(tester);
    b.p.elements.last.keyframes.addAll([0, 1000]);
    // Keys added behind the editor's back: switch tabs to read them.
    await tab(tester, 'rotate');
    await tab(tester, 'move');
    await tester.tap(find.byKey(const Key('tr-ease')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('ease-preset-3')));
    await tester.tap(find.byKey(const Key('ease-preset-3')));
    await tester.pumpAndSettle();
    final graph = tester.getRect(find.byKey(const Key('ease-graph')));
    // The second handle of ease in-out sits near (0.58, 1).
    final from = Offset(
      graph.left + graph.width * 0.58,
      graph.top + graph.height * 0.1,
    );
    await tester.dragFrom(from, const Offset(-60, 30));
    await tester.pumpAndSettle();
    final last = b.calls.where((c) => c.startsWith('easing ')).last;
    expect(last, contains('"type":"cubicBezier"'));
    expect(last, isNot(contains('"x2":0.58')));
  });

  testWidgets('the ◆ keys the tab property; Sliders keeps every slider', (
    tester,
  ) async {
    final b = await editor(tester);
    await tab(tester, 'rotate');
    await tester.tap(find.byKey(const Key('tr-key')));
    await tester.pumpAndSettle();
    expect(b.p.elements.last.keyframes, contains(0));
    await tab(tester, 'sliders');
    // The keyed position row now carries an Ease chip, which pushes Opacity down.
    expect(find.byKey(const Key('ease-position')), findsOneWidget);
    expect(
      find.byKey(const Key('slider-opacity-Opacity'), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.byKey(const Key('tr-movePad')), findsNothing);
  });
}
