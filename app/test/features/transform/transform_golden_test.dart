import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/transform/transform_panel.dart';

import '../../support/devices.dart';
import '../../support/editor_helpers.dart';
import '../../support/fake_backend.dart';
import '../../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  /// The editor with a keyed rectangle and the Transform panel open on `tab`.
  Future<FakeBackend> panel(
    WidgetTester tester,
    TransformTab tab, {
    MzDevice? device,
    bool light = false,
  }) async {
    device == null ? phoneView(tester) : deviceView(tester, device);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'Summer promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: motionZTheme(light ? MzPalette.light : MzPalette.dark),
        builder: (_, child) => MzScaledApp(child: child!),
        home: EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await addFromDock(tester, 'add-rectangle', inspect: false);
    final e = backend.p.elements.last;
    e.keyframes.addAll([0, 1000, 2000]);
    e.values['rotation'] = [405];
    e.values['scale'] = [1.2, 1.2];
    e.values['skew'] = [-21, 0];
    e.values['tilt'] = [44, -63];
    e.values['depth'] = [250];
    TransformPanel.lastTab = tab;
    await tester.tap(find.byKey(const Key('prop-transform')));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(MzScaledApp),
    matchesGoldenFile('goldens/transform_$name.png'),
  );

  for (final t in [
    TransformTab.move,
    TransformTab.rotate,
    TransformTab.scale,
    TransformTab.skew,
    TransformTab.threeD,
  ]) {
    testWidgets('transform · ${t.name}', (tester) async {
      await panel(tester, t);
      await shot(tester, t.name);
    });
  }

  testWidgets('transform · move · light', (tester) async {
    await panel(tester, TransformTab.move, light: true);
    await shot(tester, 'move_light');
  });

  testWidgets('transform · rotate · small phone', (tester) async {
    await panel(tester, TransformTab.rotate, device: MzDevice.small);
    await shot(tester, 'rotate_small');
  });

  testWidgets('transform · 3D · tablet', (tester) async {
    await panel(tester, TransformTab.threeD, device: MzDevice.tablet);
    await shot(tester, '3d_tablet');
  });

  testWidgets('easing · curve and spring', (tester) async {
    await panel(tester, TransformTab.move);
    await tester.tap(find.byKey(const Key('tr-ease')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ease-preset-3')));
    await tester.pumpAndSettle();
    await shot(tester, 'ease_curve');
    await tester.tap(find.byKey(const Key('ease-family-spring')));
    await tester.pumpAndSettle();
    await shot(tester, 'ease_spring');
  });

  testWidgets('easing · small phone, light', (tester) async {
    await panel(tester, TransformTab.move, device: MzDevice.small, light: true);
    await tester.tap(find.byKey(const Key('tr-ease')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ease-family-steps')));
    await tester.pumpAndSettle();
    await shot(tester, 'ease_steps_small_light');
  });
}
