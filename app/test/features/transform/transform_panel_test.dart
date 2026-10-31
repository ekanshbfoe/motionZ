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

  testWidgets('the ◆ keys the tab property; Sliders keeps every slider', (
    tester,
  ) async {
    final b = await editor(tester);
    await tab(tester, 'rotate');
    await tester.tap(find.byKey(const Key('tr-key')));
    await tester.pumpAndSettle();
    expect(b.p.elements.last.keyframes, contains(0));
    await tab(tester, 'sliders');
    expect(find.byKey(const Key('slider-opacity-Opacity')), findsOneWidget);
    expect(find.byKey(const Key('tr-movePad')), findsNothing);
  });
}
