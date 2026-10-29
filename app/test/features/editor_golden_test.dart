import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/devices.dart';
import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';
import '../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  Future<FakeBackend> editor(
    WidgetTester tester, {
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
        // Light: the editor with "Keep editor dark" turned off.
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
    return backend;
  }

  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(MzScaledApp),
    matchesGoldenFile('goldens/editor_$name.png'),
  );

  testWidgets('editor · empty', (tester) async {
    await editor(tester);
    await shot(tester, 'empty');
  });

  testWidgets('editor · small phone', (tester) async {
    await editor(tester, device: MzDevice.small);
    await shot(tester, 'small');
  });

  testWidgets('editor · small phone, layer selected', (tester) async {
    await editor(tester, device: MzDevice.small);
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await shot(tester, 'small_selected');
  });

  testWidgets('editor · layer selected', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await addFromDock(tester, 'add-ellipse', inspect: false);
    await shot(tester, 'selected');
  });

  testWidgets('editor · inspector page', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-rectangle');
    await shot(tester, 'page');
  });

  testWidgets('editor · pen', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-pen', inspect: false);
    await shot(tester, 'pen');
  });

  testWidgets('editor · draw', (tester) async {
    await editor(tester);
    await addFromDock(tester, 'add-drawing', inspect: false);
    await shot(tester, 'draw');
  });

  testWidgets('editor · text', (tester) async {
    await editor(tester);
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pumpAndSettle();
    await shot(tester, 'text');
  });

  Future<void> layerSheet(WidgetTester tester) async {
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await tester.ensureVisible(find.byKey(const Key('tool-layer')));
    await tester.tap(find.byKey(const Key('tool-layer')));
    await tester.pumpAndSettle();
  }

  for (final (variant, device, light) in [
    ('tablet', MzDevice.tablet, false),
    ('light', null, true),
  ]) {
    testWidgets('editor · $variant · empty', (tester) async {
      await editor(tester, device: device, light: light);
      await shot(tester, '${variant}_empty');
    });

    testWidgets('editor · $variant · layer selected', (tester) async {
      await editor(tester, device: device, light: light);
      await addFromDock(tester, 'add-rectangle', inspect: false);
      await addFromDock(tester, 'add-ellipse', inspect: false);
      await shot(tester, '${variant}_selected');
    });

    testWidgets('editor · $variant · inspector page', (tester) async {
      await editor(tester, device: device, light: light);
      await addFromDock(tester, 'add-rectangle');
      await shot(tester, '${variant}_page');
    });

    testWidgets('editor · $variant · layer sheet', (tester) async {
      await editor(tester, device: device, light: light);
      await layerSheet(tester);
      await shot(tester, '${variant}_layer_sheet');
    });

    testWidgets('editor · $variant · text', (tester) async {
      await editor(tester, device: device, light: light);
      await tester.tap(find.byKey(const Key('add-text')));
      await tester.pumpAndSettle();
      await shot(tester, '${variant}_text');
    });
  }
}
