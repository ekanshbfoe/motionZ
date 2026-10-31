import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/app/settings_scope.dart';
import 'package:motionz/data/settings/app_settings.dart';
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

  Future<void> sheet(
    WidgetTester tester,
    String name, {
    MzDevice? device,
    bool light = false,
  }) async {
    device == null ? phoneView(tester) : deviceView(tester, device, text: 1.3);
    final b = FakeBackend();
    final id = await b.create(
      title: 'Summer promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0x000000ff,
    );
    await tester.pumpWidget(
      SettingsScope(
        settings: AppSettings(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: motionZTheme(light ? MzPalette.light : MzPalette.dark),
          builder: (_, child) => MzScaledApp(child: child!),
          home: EditorPage(
            backend: b,
            projectId: id,
            playback: FakePlayback(),
            showPreview: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await tester.tap(find.byKey(const Key('projectSettings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ps-aspect-16:9')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MzScaledApp),
      matchesGoldenFile('goldens/project_settings_$name.png'),
    );
  }

  testWidgets('project settings · phone', (t) => sheet(t, 'phone'));
  testWidgets(
    'project settings · light',
    (t) => sheet(t, 'light', light: true),
  );
  testWidgets(
    'project settings · small phone, large text',
    (t) => sheet(t, 'small', device: MzDevice.small),
  );
}
