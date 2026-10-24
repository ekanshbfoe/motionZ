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
    await backend.create(
      title: 'Logo sting',
      width: 500,
      height: 500,
      fps: 30,
      durationMs: 3000,
      backgroundRgba: 0,
      kind: 'element',
    );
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

  testWidgets('My elements inserts an element as a layer', (tester) async {
    final backend = await editor(tester);
    await addFromDock(tester, 'add-elements', inspect: false);
    expect(find.text('Logo sting'), findsOneWidget);
    await tester.tap(find.text('Logo sting'));
    await tester.pumpAndSettle();
    expect(
      backend.calls.where((c) => c.startsWith('insertElement')),
      hasLength(1),
    );
    expect(backend.p.elements.single.name, 'Logo sting');
  });

  testWidgets('Media asks where the media comes from', (tester) async {
    await editor(tester);
    await tester.tap(find.byKey(const Key('add-media')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('media-photos')), findsOneWidget);
    expect(find.byKey(const Key('media-files')), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('media-photos')), findsNothing);
  });
}
