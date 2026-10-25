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
    return backend;
  }

  Future<void> reveal(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  testWidgets('a slider drag is one undo step', (tester) async {
    final backend = await editor(tester);
    await addFromDock(tester, 'add-camera', inspect: false);
    await openPage(tester, 'camera');
    await reveal(tester, find.byKey(const Key('cameraFog')));
    await tester.tap(find.byKey(const Key('cameraFog')));
    await tester.pumpAndSettle();
    final slider = find.byKey(const Key('cameraFogFar'));
    await reveal(tester, slider);
    backend.calls.clear();
    await tester.drag(slider, const Offset(120, 0));
    await tester.pumpAndSettle();
    final styles = backend.calls.where((c) => c.startsWith('setStyle'));
    expect(styles, isNotEmpty);
    expect(styles, everyElement(endsWith(' gesture')));
    expect(backend.calls.last, 'endGesture');
  });

  testWidgets('text fields follow undo', (tester) async {
    final backend = await editor(tester);
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byKey(const Key('textEditor')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, 'Hello world');
    await tester.pumpAndSettle();
    // The engine's undo restores the old text.
    final e = backend.p.elements.last;
    expect(e.text, 'Hello world');
    e.text = 'Text';
    backend.p.history.add([...backend.p.elements]);
    await tester.tap(find.byKey(const Key('undo')));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).controller.text, 'Text');
  });

  testWidgets('undoing the drawing layer leaves draw mode', (tester) async {
    final backend = await editor(tester);
    await tester.tap(find.byKey(const Key('add-drawing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawingDone')), findsOneWidget);
    expect(backend.calls, contains('addDrawing'));
    await tester.tap(find.byKey(const Key('undo')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('drawingDone')), findsNothing);
    expect(find.byKey(const Key('addDock')), findsOneWidget);
  });

  testWidgets('the keypad adds no step for an unchanged value', (tester) async {
    final backend = await editor(tester);
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await openPage(tester, 'transform');
    final value = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('value-opacity'),
    );
    await reveal(tester, value.first);
    Future<void> keypad(List<String> keys) async {
      await tester.tap(value.first);
      await tester.pumpAndSettle();
      for (final k in keys) {
        await tester.tap(find.byKey(Key('keypad-$k')));
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('keypad-✓')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('keypad-✓')));
      await tester.pumpAndSettle();
    }

    backend.calls.clear();
    await keypad(const []);
    expect(
      backend.calls.where((c) => c.startsWith('set ') || c == 'undo'),
      isEmpty,
      reason: 'OK on an untouched value changes nothing',
    );
    await keypad(const ['⌫', '⌫', '⌫', '⌫', '⌫', '0', '.', '5']);
    expect(backend.calls.where((c) => c == 'undo'), isEmpty);
    expect(backend.calls.last, 'endGesture');
  });
}
