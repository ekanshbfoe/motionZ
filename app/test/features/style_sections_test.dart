import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/fake_backend.dart';

Widget _app(Widget home) => MaterialApp(theme: motionZTheme(), home: home);

Future<(FakeBackend, Finder)> _editorWith(
  WidgetTester tester,
  String addKey,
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
    _app(
      EditorPage(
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
  await tester.tap(find.byKey(Key(addKey)));
  await tester.pumpAndSettle();
  // The inspector's list (text fields inside it have their own scrollables).
  final scroll = find
      .descendant(
        of: find.byKey(const Key('inspector')),
        matching: find.byType(Scrollable),
      )
      .first;
  return (backend, scroll);
}

Future<void> _tapIn(WidgetTester tester, Finder scroll, Finder target) async {
  await tester.scrollUntilVisible(target, 80, scrollable: scroll);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shape fill, outline and effects send style patches', (
    tester,
  ) async {
    final (backend, scroll) = await _editorWith(tester, 'add-rectangle');

    // Switch the fill to a radial gradient.
    await _tapIn(
      tester,
      scroll,
      find.descendant(
        of: find.byKey(const Key('fillKind')),
        matching: find.text('Radial'),
      ),
    );
    final fill = backend.patches.last['fill'] as Map<String, Object?>;
    expect(fill['type'], 'gradient');
    expect(fill['kind'], 'radial');
    expect(find.byKey(const Key('gradFrom-2')), findsOneWidget);

    // Turn the outline on, then make it an inside outline.
    await _tapIn(tester, scroll, find.byKey(const Key('strokeOn')));
    expect(backend.patches.last['stroke'], isA<Map<String, Object?>>());
    await _tapIn(
      tester,
      scroll,
      find.descendant(
        of: find.byKey(const Key('strokeAlign')),
        matching: find.text('Inside'),
      ),
    );
    final st = backend.patches.last['stroke'] as Map<String, Object?>;
    expect(st['align'], 'inside');
    expect(find.byKey(const Key('slider-strokeWidth-Width')), findsOneWidget);

    // Shadow on, then off (null removes it).
    await _tapIn(tester, scroll, find.byKey(const Key('shadowOn')));
    expect(backend.patches.last['shadow'], isNotNull);
    expect(find.byKey(const Key('slider-shadowBlur-Blur')), findsOneWidget);
    await _tapIn(tester, scroll, find.byKey(const Key('shadowOn')));
    expect(backend.patches.last.containsKey('shadow'), isTrue);
    expect(backend.patches.last['shadow'], isNull);

    // A border with a colour from the swatches.
    await _tapIn(tester, scroll, find.byKey(const Key('borderOn')));
    await _tapIn(tester, scroll, find.byKey(const Key('borderColour-3')));
    final borders = backend.patches.last['borders'] as List;
    final colour = (borders.single as Map)['color'] as Map;
    expect((colour['value'] as Map)['r'], closeTo(1.0, 1e-6));
  });

  testWidgets('text layers edit weight and alignment', (tester) async {
    final (backend, scroll) = await _editorWith(tester, 'add-text');
    await tester.scrollUntilVisible(
      find.byKey(const Key('fontName')),
      80,
      scrollable: scroll,
    );
    // Without a font in the style the row shows the bundled default.
    expect(find.text('Inter · 400'), findsOneWidget);
    await _tapIn(
      tester,
      scroll,
      find.descendant(
        of: find.byKey(const Key('textAlign')),
        matching: find.text('Centre'),
      ),
    );
    expect(backend.patches.last, {'align': 'center'});
    await _tapIn(
      tester,
      scroll,
      find.descendant(
        of: find.byKey(const Key('fontWeight')),
        matching: find.text('Bold'),
      ),
    );
    final font = backend.patches.last['font'] as Map<String, Object?>;
    expect(font['weight'], 700);
  });
}
