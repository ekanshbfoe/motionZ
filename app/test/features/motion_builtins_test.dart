import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/fake_backend.dart';

void main() {
  testWidgets('shake, follow a path and morph from the inspector', (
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
      durationMs: 5000,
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
    Future<void> add(String key) async {
      await tester.tap(find.byKey(const Key('tool-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    await add('add-ellipse');
    await add('add-rectangle');
    final scroll = find
        .descendant(
          of: find.byKey(const Key('inspector')),
          matching: find.byType(Scrollable),
        )
        .first;
    Future<void> reveal(Finder f) async {
      await tester.scrollUntilVisible(f, 80, scrollable: scroll);
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
    }

    await reveal(find.byKey(const Key('shake')));
    await tester.tap(find.byKey(const Key('shake')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('setShake 20.0 0.0 12.0 0.6'));
    expect(find.byKey(const Key('shakeStrength')), findsOneWidget);

    await reveal(find.byKey(const Key('followPath')));
    await tester.tap(find.byKey(const Key('followPath')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ellipse').last);
    await tester.pumpAndSettle();
    expect(
      backend.calls.any(
        (c) => c.startsWith('setFollow id-') && c.endsWith('true'),
      ),
      isTrue,
    );
    expect(find.byKey(const Key('followOrient')), findsOneWidget);
    expect(find.byKey(const Key('slider-follow-Along')), findsOneWidget);

    await reveal(find.byKey(const Key('morphInto')));
    await tester.tap(find.byKey(const Key('morphInto')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Star').last);
    await tester.pumpAndSettle();
    expect(backend.calls, contains('morphInto star'));
    expect(find.byKey(const Key('slider-morph-Morph')), findsOneWidget);
  });
}
