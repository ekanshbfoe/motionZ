import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  testWidgets('effects are offered only on layers that can have them', (
    tester,
  ) async {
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
    final effects = find.byKey(const Key('prop-effects'));

    for (final kind in ['add-camera', 'add-null']) {
      await addFromDock(tester, kind, inspect: false);
      expect(effects, findsNothing, reason: kind);
      await openPage(tester);
      expect(find.byKey(const Key('addEffect')), findsNothing, reason: kind);
    }
    await addFromDock(tester, 'add-rectangle', inspect: false);
    expect(effects, findsOneWidget);
  });
}
