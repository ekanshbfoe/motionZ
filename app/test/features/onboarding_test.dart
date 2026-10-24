import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/onboarding/onboarding_page.dart';

import '../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  Widget host(VoidCallback done, {bool reduce = false}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: motionZTheme(),
    builder: (_, child) => MzReduceMotion(reduce: reduce, child: child!),
    home: OnboardingPage(onDone: done),
  );

  testWidgets(
    'pills fall and settle; Skip shows after a moment; Start ends it',
    (tester) async {
      phoneView(tester);
      var done = 0;
      await tester.pumpWidget(host(() => done++));
      final skip = find.byKey(const Key('introSkip'));
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.ancestor(of: skip, matching: find.byType(AnimatedOpacity)),
            )
            .opacity,
        0,
      );
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.ancestor(of: skip, matching: find.byType(AnimatedOpacity)),
            )
            .opacity,
        1,
      );
      // Every pill has landed inside the play area.
      final start = tester.getRect(find.byKey(const Key('introStart')));
      for (final e in find.text('Keyframes').evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        expect(r.bottom, lessThan(start.top));
      }
      await tester.tap(find.byKey(const Key('introStart')));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(done, 1);
    },
  );

  testWidgets('a pill can be flicked', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(host(() {}));
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final pill = find.text('Effects');
    final before = tester.getCenter(pill);
    await tester.fling(pill, const Offset(0, -200), 3000);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.getCenter(pill).dy, lessThan(before.dy - 40));
  });

  testWidgets('intro · golden', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(host(() {}));
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await expectLater(
      find.byType(OnboardingPage),
      matchesGoldenFile('goldens/onboarding.png'),
    );
  });

  testWidgets('intro · reduced motion stands still', (tester) async {
    phoneView(tester);
    await tester.pumpWidget(host(() {}, reduce: true));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await expectLater(
      find.byType(OnboardingPage),
      matchesGoldenFile('goldens/onboarding_still.png'),
    );
  });
}
