import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/effects/effect_browser_page.dart';

import '../support/fake_backend.dart';

void main() {
  testWidgets('previews swap live; closing without Add undoes them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    final previews = <String?>[];
    String? picked = 'unset';
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await EffectBrowser.show(
              context,
              backend: backend,
              onPreview: (id) async => previews.add(id),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effectCategory-Blur')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effect-blur.gaussian')));
    await tester.pumpAndSettle();
    expect(find.text('Gaussian Blur\npreviewing live'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('effectSearch')), 'invert');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effect-color.invert')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(previews, ['blur.gaussian', 'color.invert', null]);
    expect(picked, isNull);
  });
}
