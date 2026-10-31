import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/effects/effect_browser_page.dart';

import 'dart:io';

import 'package:motionz/app/settings_scope.dart';
import 'package:motionz/data/settings/app_settings.dart';

import '../support/fake_backend.dart';

/// A library shaped like the real one: Gold Looks and categories next to our own effects.
class _GoldLibrary extends FakeBackend {
  @override
  List<Map<String, Object?>> effectsLibrary() => [
    ...super.effectsLibrary(),
    {
      'id': 'gm.deep',
      'name': 'GM Deep Glow',
      'category': 'glowUp',
      'passes': 8,
    },
    {'id': 'gm.soft', 'name': 'Soft Glow', 'category': 'glowUp'},
    {'id': 'gm.glitch', 'name': 'Glitch Blocks', 'category': 'glitchWorld'},
    {
      'id': 'com.alightcreative.effects.motion_wiggle',
      'name': '2D Camera Wiggle',
      'category': 'Move/Transform',
      'tags': ['camera'],
    },
  ];
}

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
    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effectCategory-blur')));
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

  testWidgets('Looks first; a Look opens; search finds shake via wiggle; '
      'stars and adds are remembered', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('mz-fx');
    addTearDown(() => dir.deleteSync(recursive: true));
    final settings = AppSettings(file: File('${dir.path}/s.json'));
    String? picked;
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: MaterialApp(
          theme: motionZTheme(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await EffectBrowser.show(
                context,
                backend: _GoldLibrary(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Popular shows the wiggle; Looks lists the two families.
    expect(find.text('2D Camera Wiggle'), findsOneWidget);
    expect(find.byKey(const Key('effectLook-glowUp')), findsOneWidget);
    expect(find.byKey(const Key('effectLook-glitchWorld')), findsOneWidget);
    await tester.tap(find.byKey(const Key('effectLook-glowUp')));
    await tester.pumpAndSettle();
    expect(
      find.text('Deep Glow'),
      findsOneWidget,
      reason: 'brand prefix dropped',
    );
    expect(find.text('Heavy'), findsOneWidget);
    expect(find.byKey(const Key('effect-gm.glitch')), findsNothing);
    await tester.tap(find.byKey(const Key('effectStar-gm.soft')));
    await tester.pumpAndSettle();
    expect(settings.favouriteEffects, ['gm.soft']);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('effectSearch')), 'shake');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 result '), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('effect-com.alightcreative.effects.motion_wiggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('effectAdd')));
    await tester.pumpAndSettle();
    expect(picked, 'com.alightcreative.effects.motion_wiggle');
    expect(settings.recentEffects, [
      'com.alightcreative.effects.motion_wiggle',
    ]);
  });
}
