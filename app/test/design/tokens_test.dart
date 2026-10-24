import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';

void main() {
  testWidgets('themes carry their palette and motion can be reduced', (
    tester,
  ) async {
    late BuildContext ctx;
    Widget app(ThemeData t, {bool reduce = false, bool system = false}) =>
        MediaQuery(
          data: MediaQueryData(disableAnimations: system),
          child: MzReduceMotion(
            reduce: reduce,
            child: MaterialApp(
              theme: t,
              home: Builder(
                builder: (c) {
                  ctx = c;
                  return const SizedBox();
                },
              ),
            ),
          ),
        );

    await tester.pumpWidget(app(motionZTheme(MzPalette.light)));
    expect(MzPalette.of(ctx).background, const Color(0xFFF6F3EF));
    expect(Theme.of(ctx).colorScheme.primary, MzColors.accent);
    expect(MzMotion.of(ctx, MzMotion.medium), MzMotion.medium);

    await tester.pumpWidget(app(motionZTheme(), reduce: true));
    await tester.pumpAndSettle();
    expect(MzPalette.of(ctx).background, const Color(0xFF0B0A09));
    expect(MzMotion.of(ctx, MzMotion.medium), Duration.zero);

    await tester.pumpWidget(app(motionZTheme(), system: true));
    expect(MzMotion.reduced(ctx), isTrue);
  });

  test('display type is wide and heavy', () {
    final s = MzType.display(30);
    expect(s.fontFamily, 'Archivo');
    expect(s.fontVariations, contains(const FontVariation('wdth', 115)));
    expect(MzPalette.dark.lerp(MzPalette.light, 1).text, MzPalette.light.text);
  });
}
