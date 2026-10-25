import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';
import 'package:motionz/features/templates/your_templates_page.dart';

import '../support/devices.dart';
import '../support/fake_backend.dart';
import '../support/golden_fonts.dart';
import '../support/shell_host.dart';

/// Two projects saved as templates and three imported packages.
Future<FakeBackend> _withTemplates() async {
  final b = FakeBackend();
  Future<String> make(String t, int w, int h) => b.create(
    title: t,
    width: w,
    height: h,
    fps: 30,
    durationMs: 8000,
    backgroundRgba: 0,
  );
  await b.saveAsTemplate(await make('Summer promo', 1080, 1920));
  await b.importTemplate('/cache/incoming/17-Neon title pack.mzp');
  await b.saveAsTemplate(await make('Brand intro', 1920, 1080));
  await b.importTemplate('/sdcard/Download/Glitch intro.mzp');
  await b.importTemplate('/sdcard/Download/Lower thirds.mzp');
  // A millisecond apart, newest last, so the order never depends on the clock.
  final now = DateTime.now().millisecondsSinceEpoch;
  final added = b.projects.values.where((p) => p.kind == 'template').toList();
  for (final (i, t) in added.indexed) {
    t.addedAt = now - added.length + i;
  }
  return b;
}

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    required FakeBackend backend,
    MzPalette palette = MzPalette.dark,
    bool library = false,
  }) async {
    deviceView(tester, MzDevice.small);
    await tester.pumpWidget(
      shellApp(
        {
          ShellTab.home: (_) => Builder(
            builder: (c) => Center(
              child: TextButton(
                key: const Key('openTemplates'),
                onPressed: () => openYourTemplates(c),
                child: const Text('open'),
              ),
            ),
          ),
          ShellTab.templates: (_) => const TemplatesTab(),
        },
        backend: backend,
        palette: palette,
        initial: library ? ShellTab.home : ShellTab.templates,
      ),
    );
    await tester.pumpAndSettle();
    if (library) {
      await tester.tap(find.byKey(const Key('openTemplates')));
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(MzScaledApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'your templates · dark',
    (t) async => shot(
      t,
      'your_templates_dark',
      backend: await _withTemplates(),
      library: true,
    ),
  );
  testWidgets(
    'your templates · light',
    (t) async => shot(
      t,
      'your_templates_light',
      backend: await _withTemplates(),
      palette: MzPalette.light,
      library: true,
    ),
  );
  testWidgets(
    'your templates · empty',
    (t) =>
        shot(t, 'your_templates_empty', backend: FakeBackend(), library: true),
  );
  testWidgets(
    'templates tab with yours · dark',
    (t) async =>
        shot(t, 'templates_yours_dark', backend: await _withTemplates()),
  );
  testWidgets(
    'templates tab with yours · light',
    (t) async => shot(
      t,
      'templates_yours_light',
      backend: await _withTemplates(),
      palette: MzPalette.light,
    ),
  );
}
