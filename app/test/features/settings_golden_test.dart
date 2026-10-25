import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/settings/feedback_page.dart';
import 'package:motionz/features/settings/legal_page.dart';
import 'package:motionz/features/settings/settings_page.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/devices.dart';
import '../support/golden_fonts.dart';
import '../support/shell_host.dart';

class _Caches implements CacheInspector {
  @override
  Future<Map<String, int>> sizes() async => {
    'proxies': 420 * 1024 * 1024,
    'thumbnails': 18 * 1024 * 1024,
    'audio': 96 * 1024 * 1024,
    'exports': 210 * 1024 * 1024,
    'incoming': 0,
  };

  @override
  Future<void> clear(String key) async {}
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> settings(
    WidgetTester tester,
    String name,
    MzPalette palette, {
    Future<void> Function()? then,
  }) async {
    deviceView(tester, MzDevice.small);
    await tester.pumpWidget(
      shellApp(
        {
          ShellTab.settings: (_) => SettingsPage(
            settings: AppSettings(),
            caches: _Caches(),
            shareDiagnostics: () async {},
            replayIntro: () {},
          ),
        },
        initial: ShellTab.settings,
        palette: palette,
      ),
    );
    await tester.pumpAndSettle();
    await then?.call();
    await expectLater(
      find.byType(MzScaledApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'settings · interface scale preview',
    (t) => settings(
      t,
      'settings_scale_preview',
      MzPalette.dark,
      then: () async {
        final slider = find.byKey(const Key('interfaceScale'));
        await t.drag(find.byType(ListView).first, const Offset(0, -120));
        await t.pumpAndSettle();
        final g = await t.startGesture(t.getCenter(slider));
        await g.moveBy(const Offset(50, 0));
        await t.pumpAndSettle();
        addTearDown(g.up);
      },
    ),
  );
  testWidgets(
    'settings · dark',
    (t) => settings(t, 'settings_dark', MzPalette.dark),
  );
  testWidgets(
    'settings · light',
    (t) => settings(t, 'settings_light', MzPalette.light),
  );

  Future<void> page(WidgetTester tester, Widget child, String name) async {
    phoneView(tester);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: motionZTheme(),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byWidget(child),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('privacy', (t) => page(t, const LegalPage(), 'settings_privacy'));
  testWidgets(
    'feedback',
    (t) => page(
      t,
      const FeedbackPage(device: 'Android SDK 34 · 8192 MB RAM · Adreno 740'),
      'settings_feedback',
    ),
  );
}
