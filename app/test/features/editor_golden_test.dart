import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/devices.dart';
import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';
import '../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  Future<FakeBackend> editor(WidgetTester tester, {MzDevice? device}) async {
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
        theme: motionZTheme(),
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
}
