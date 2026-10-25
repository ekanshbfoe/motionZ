import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/onboarding/onboarding_page.dart';
import 'package:motionz/l10n/generated/app_localizations.dart';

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

  testWidgets('pill labels fit their pills with large German text', (
    tester,
  ) async {
    phoneView(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnboardingPage(onDone: () {}),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    final pills = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_PillView',
    );
    expect(pills, findsWidgets);
    for (final e in pills.evaluate()) {
      final text = find.descendant(
        of: find.byWidget(e.widget),
        matching: find.byType(RichText),
      );
      final para = tester.renderObject<RenderParagraph>(text.first);
      final full = para.getMaxIntrinsicWidth(double.infinity);
      expect(para.size.width, greaterThanOrEqualTo(full - 0.5));
      expect(para.didExceedMaxLines, isFalse);
    }
  });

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
