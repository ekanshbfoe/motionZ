import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/fake_backend.dart';

void main() {
  testWidgets('an expression is written, checked live, applied and removed', (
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
    await tester.tap(find.byKey(const Key('tool-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-rectangle')));
    await tester.pumpAndSettle();

    final scroll = find
        .descendant(
          of: find.byKey(const Key('inspector')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('expr-rotation')),
      80,
      scrollable: scroll,
    );
    await tester.ensureVisible(find.byKey(const Key('expr-rotation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expr-rotation')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exprSource')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('exprSource')), 'wiggle(2,');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('unexpected end of input'), findsOneWidget);
    final apply = find.byKey(const Key('exprApply'));
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    await tester.tap(find.byKey(const Key('exprPreset-Spin')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
    await tester.enterText(find.byKey(const Key('exprSource')), 'value * 2');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('→ 0.00'), findsOneWidget);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(backend.calls, contains('setExpression rotation value * 2'));
    // The slider is computed now; the ƒ button reopens with the source, and Remove clears it.
    final rotation = tester.widget<Slider>(
      find.byKey(const Key('slider-rotation-Rotation')),
    );
    expect(rotation.onChanged, isNull);
    await tester.ensureVisible(find.byKey(const Key('expr-rotation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expr-rotation')));
    await tester.pumpAndSettle();
    expect(find.text('value * 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('exprRemove')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('setExpression rotation '));
  });
}
