import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/editor_controller.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  Future<EditorController> open() async {
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: backend,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rect');
    await c.addText('Hi');
    await c.addShape('ellipse');
    return c;
  }

  List<String> names(EditorController c) =>
      c.elements.map((e) => e.name).toList();

  test('layers move one step, to the front and to the back', () async {
    final c = await open();
    final [a, b, cc] = c.elements.map((e) => e.id).toList();
    expect(c.elements.last.id, cc, reason: 'the newest layer is in front');
    await c.stepLayer(a, 1);
    expect(c.elements.map((e) => e.id), [b, a, cc]);
    await c.layerToFront(b);
    expect(c.elements.map((e) => e.id), [a, cc, b]);
    await c.layerToBack(b);
    expect(c.elements.map((e) => e.id), [b, a, cc]);
    // Already at the back: nothing to do, no undo step.
    final steps = c.view!.revision;
    await c.stepLayer(b, -1);
    expect(c.view!.revision, steps);
    await c.undo();
    expect(c.elements.map((e) => e.id), [a, cc, b]);
  });

  test('rename ignores blank names; hide keeps the layer listed', () async {
    final c = await open();
    final id = c.elements.first.id;
    await c.renameLayer(id, '  Logo ');
    expect(names(c).first, 'Logo');
    await c.renameLayer(id, '   ');
    expect(names(c).first, 'Logo');
    await c.setHidden(id, true);
    expect(c.elements.first.hidden, isTrue);
    expect(c.elements, hasLength(3));
    await c.setHidden(id, false);
    expect(c.elements.first.hidden, isFalse);
  });

  testWidgets('the Layer sheet moves, hides and renames a layer', (
    tester,
  ) async {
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
    await addFromDock(tester, 'add-ellipse', inspect: false);
    final back = backend.p.elements.first.id;
    await tester.tap(find.byKey(Key('layerName-$back')));
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
    }

    await tester.ensureVisible(find.byKey(const Key('tool-layer')));
    await tester.pumpAndSettle();
    await tap('tool-layer');
    // At the back already: only the forward moves are offered.
    expect(
      tester.widget<ListTile>(find.byKey(const Key('layer-back'))).enabled,
      isFalse,
    );
    await tap('layer-front');
    expect(backend.calls, contains('reorder $back 1'));
    expect(backend.p.elements.last.id, back);
    await tap('layer-show');
    expect(backend.p.elements.last.hidden, isTrue);
    await tap('layer-rename');
    await tester.enterText(find.byKey(const Key('nameField')), 'Card');
    await tap('saveName');
    expect(backend.p.elements.last.name, 'Card');
  });
}
