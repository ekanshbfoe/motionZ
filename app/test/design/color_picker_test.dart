import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/components/components.dart';
import 'package:motionz/design/theme.dart';

void main() {
  test('hex values parse and print', () {
    expect(hexOf(const Color(0xFFFF7A1A)), '#FF7A1A');
    expect(parseHex('#ff7a1a'), const Color(0xFFFF7A1A));
    expect(parseHex('F00'), const Color(0xFFFF0000));
    expect(parseHex('#FF7A1A80'), const Color(0x80FF7A1A));
    expect(parseHex('#12'), isNull);
    expect(parseHex('zzzzzz'), isNull);
  });

  testWidgets('pick by hex, drag, save a swatch, then Done', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Color? result;
    final previews = <Color>[];
    final saved = <Color>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showMzColorPicker(
              context,
              initial: const Color(0xFF000000),
              projectColors: const [Color(0xFF3A7BD5)],
              onPreview: previews.add,
              onSave: saved.add,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('hex')), '#FF7A1A');
    await tester.pump();
    expect(previews.last, const Color(0xFFFF7A1A));
    await tester.tap(find.text('RGB'));
    await tester.pump();
    expect(find.text('255  122  26'), findsOneWidget);
    await tester.ensureVisible(find.bySemanticsLabel('#3A7BD5'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('#3A7BD5'));
    await tester.pump();
    expect(hexOf(previews.last), '#3A7BD5');
    await tester.ensureVisible(find.byKey(const Key('sv')));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const Key('sv')), const Offset(-40, 0));
    await tester.ensureVisible(find.byKey(const Key('save-colour')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-colour')));
    await tester.pump();
    expect(saved, hasLength(1));
    await tester.tap(find.byKey(const Key('colour-done')));
    await tester.pumpAndSettle();
    expect(result, saved.single);
  });
}
