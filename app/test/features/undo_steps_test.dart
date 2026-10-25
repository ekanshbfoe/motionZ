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
}
