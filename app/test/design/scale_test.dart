import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/shell_host.dart';

void main() {
  Future<BuildContext> pump(
    WidgetTester tester, {
    required Size logical,
    double text = 1,
    double user = 1,
    VoidCallback? onTap,
  }) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = logical * 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => MzScaledApp(userScale: user, child: child!),
        home: Builder(
          builder: (c) {
            ctx = c;
            return Align(
              alignment: Alignment.topLeft,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: const SizedBox(key: Key('box'), width: 100, height: 100),
              ),
            );
          },
        ),
      ),
    );
    return ctx;
  }

  testWidgets('a small phone is laid out at the design width', (tester) async {
    final c = await pump(tester, logical: const Size(360, 800));
    expect(MediaQuery.sizeOf(c).width, closeTo(390, 0.01));
    expect(MzScale.of(c), closeTo(360 / 390, 1e-6));
    // Drawn at 92% on screen.
    expect(
      tester.getSize(find.byKey(const Key('box'))).width,
      closeTo(100, 0.01),
    );
    expect(
      tester.getBottomRight(find.byKey(const Key('box'))).dx,
      closeTo(100 * 360 / 390, 0.01),
    );
  });

  testWidgets('tablets and big phones grow by at most 10%', (tester) async {
    final c = await pump(tester, logical: const Size(800, 1280));
    expect(MzScale.of(c), closeTo(1.1, 1e-6));
  });

  testWidgets('the interface scale multiplies in and taps still land', (
    tester,
  ) async {
    var taps = 0;
    final c = await pump(
      tester,
      logical: const Size(390, 844),
      user: 1.25,
      onTap: () => taps++,
    );
    expect(MzScale.of(c), closeTo(1.25, 1e-6));
    expect(MediaQuery.sizeOf(c).width, closeTo(312, 0.01));
    // The box is drawn 125 dp wide on screen; a tap at 115 dp still hits it.
    await tester.tapAt(const Offset(115, 115));
    expect(taps, 1);
  });

  testWidgets('the phone font size is capped at 130%', (tester) async {
    final c = await pump(tester, logical: const Size(390, 844), text: 2);
    expect(MediaQuery.textScalerOf(c).scale(10), closeTo(13, 0.01));
  });

  testWidgets('the app follows the interface scale setting live', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    late BuildContext ctx;
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (c) {
          ctx = c;
          return const SizedBox();
        },
      }, settings: settings),
    );
    expect(MzScale.of(ctx), closeTo(1, 1e-9));
    await settings.setInterfaceScale(1.2);
    await tester.pumpAndSettle();
    expect(MzScale.of(ctx), closeTo(1.2, 1e-9));
    expect(MediaQuery.sizeOf(ctx).width, closeTo(325, 0.01));
  });
}
