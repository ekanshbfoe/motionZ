import 'package:flutter/material.dart';

import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/projects/library.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/settings/feedback_page.dart';
import 'package:motionz/features/settings/settings_page.dart';
import 'package:motionz/main.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

class _Caches implements CacheInspector {
  final sizes_ = {
    'proxies': 3 * 1024 * 1024,
    'thumbnails': 2048,
    'audio': 0,
    'exports': 0,
    'incoming': 0,
  };
  final cleared = <String>[];

  @override
  Future<Map<String, int>> sizes() async => Map.of(sizes_);

  @override
  Future<void> clear(String key) async {
    cleared.add(key);
    sizes_[key] = 0;
  }
}

void main() {
  testWidgets('preview preference, language, caches and diagnostics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final applied = <String>[];
    final settings = AppSettings(applyPreview: applied.add);
    final caches = _Caches();
    var shared = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: SettingsPage(
          settings: settings,
          caches: caches,
          shareDiagnostics: () async => shared++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('preview-smooth')));
    await tester.pumpAndSettle();
    expect(settings.preview, 'smooth');
    expect(applied, ['smooth']);

    Future<void> reveal(Key k, {bool up = false}) async {
      await tester.scrollUntilVisible(
        find.byKey(k),
        up ? -200 : 200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    await reveal(const Key('clear-proxies'));
    expect(find.text('3.0 MB'), findsOneWidget);
    await tester.tap(find.byKey(const Key('clear-proxies')));
    await tester.pumpAndSettle();
    expect(caches.cleared, ['proxies']);
    final audioClear = tester.widget<TextButton>(
      find.byKey(const Key('clear-audio')),
    );
    expect(audioClear.onPressed, isNull, reason: 'nothing to clear');

    await reveal(const Key('language'), up: true);
    await tester.tap(find.byKey(const Key('language')));
    await tester.pumpAndSettle();
    // The language in use is marked, and announced as selected.
    final system = tester.getSemantics(find.byKey(const Key('lang-system')));
    expect(system.flagsCollection.isSelected, Tristate.isTrue);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.byKey(const Key('lang-fr')));
    await tester.pumpAndSettle();
    expect(settings.language, 'fr');

    await reveal(const Key('shareDiagnostics'));
    await tester.tap(find.byKey(const Key('shareDiagnostics')));
    expect(shared, 1);
  });

  testWidgets('the app follows the chosen language', (tester) async {
    final settings = AppSettings();
    await tester.pumpWidget(
      MotionZApp(
        settings: settings,
        home: AppShell(
          library: ProjectLibrary(backend: FakeBackend()),
          playback: FakePlayback(),
          previewEnabled: false,
          tabs: {ShellTab.home: (_) => const HomeTab()},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NEW PROJECT'), findsOneWidget);
    await settings.setLanguage('es');
    await tester.pumpAndSettle();
    expect(find.text('NUEVO PROYECTO'), findsOneWidget);
    await settings.setLanguage('hi');
    await tester.pumpAndSettle();
    expect(find.text('नया प्रोजेक्ट'.toUpperCase()), findsOneWidget);
    await settings.setLanguage(null);
    await tester.pumpAndSettle();
    expect(find.text('NEW PROJECT'), findsOneWidget);
  });

  testWidgets('appearance, default format and the privacy reader', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: SettingsPage(
          settings: settings,
          caches: _Caches(),
          shareDiagnostics: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-light')));
    await tester.pumpAndSettle();
    expect(settings.theme, 'light');
    await tester.tap(find.byKey(const Key('reduceMotion')));
    await tester.pumpAndSettle();
    expect(settings.reduceMotion, isTrue);
    expect(
      find.byKey(const Key('feedback')),
      findsNothing,
      reason: 'hidden until an address is configured',
    );

    await tester.scrollUntilVisible(
      find.byKey(const Key('defaultFormat')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('defaultFormat')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('newProjectTitle')), findsNothing);
    await tester.tap(find.byKey(const Key('aspect-16:9')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('createProject')));
    await tester.pumpAndSettle();
    expect(settings.defaultFormat.width, 1920);
    expect(settings.defaultFormat.height, 1080);

    await tester.scrollUntilVisible(
      find.byKey(const Key('privacy')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('privacy')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('legalDraft')), findsOneWidget);
    expect(find.text('PRIVACY'), findsOneWidget);
    await tester.tap(find.byKey(const Key('doc-terms')));
    await tester.pumpAndSettle();
    expect(find.text('TERMS'), findsOneWidget);
  });

  test('feedback mail carries the kind, message and device details', () {
    final mail = feedbackMail(
      to: 'hi@example.com',
      kind: 'Bug',
      message: 'Export stops',
      device: 'SDK 34',
    );
    expect(mail.scheme, 'mailto');
    expect(mail.path, 'hi@example.com');
    expect(Uri.decodeComponent(mail.query), contains('subject=motionZ'));
    expect(Uri.decodeComponent(mail.query), contains('Export stops'));
    expect(Uri.decodeComponent(mail.query), contains('SDK 34'));
  });

  testWidgets(
    'interface scale: a live preview while dragging, applied on release',
    (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final settings = AppSettings();
      await tester.pumpWidget(
        shellApp(
          {
            ShellTab.settings: (_) => SettingsPage(
              settings: settings,
              caches: _Caches(),
              shareDiagnostics: () async {},
            ),
          },
          settings: settings,
          initial: ShellTab.settings,
        ),
      );
      await tester.pumpAndSettle();
      final slider = find.byKey(const Key('interfaceScale'));
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      double scale() => MzScale.of(tester.element(slider));
      String shown() => tester
          .widget<Text>(find.byKey(const Key('interfaceScaleValue')))
          .data!;
      expect(shown(), '100%');
      expect(find.byKey(const Key('interfaceScaleReset')), findsNothing);

      // Dragging previews without rescaling the app under the finger.
      final g = await tester.startGesture(tester.getCenter(slider));
      await g.moveBy(const Offset(60, 0));
      await tester.pump();
      expect(find.byKey(const Key('interfaceScalePreview')), findsOneWidget);
      expect(shown(), isNot('100%'));
      expect(scale(), 1);
      expect(settings.interfaceScale, 1);

      // Letting go applies it everywhere.
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('interfaceScalePreview')), findsNothing);
      expect(settings.interfaceScale, greaterThan(1.05));
      expect(scale(), settings.interfaceScale);
      expect(shown(), '${(settings.interfaceScale * 100).round()}%');

      // Reset returns to 100%.
      await tester.tap(find.byKey(const Key('interfaceScaleReset')));
      await tester.pumpAndSettle();
      expect(settings.interfaceScale, 1);
      expect(scale(), 1);

      // A value close to 100% lands on it: the middle of the track is 105%, so tap a
      // little past 100%.
      final r = tester.getRect(slider);
      final track = r.width - 48;
      await tester.tapAt(r.center - Offset(track * 0.038 / 0.5, 0));
      await tester.pumpAndSettle();
      expect(settings.interfaceScale, 1);
    },
  );

  testWidgets('storage is measured again each time Settings shows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    final caches = _Caches();
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (_) => const SizedBox(),
        ShellTab.settings: (_) => SettingsPage(
          settings: settings,
          caches: caches,
          shareDiagnostics: () async {},
        ),
      }, settings: settings),
    );
    await tester.pumpAndSettle();
    // An export lands while Settings is hidden.
    caches.sizes_['exports'] = 5 * 1024 * 1024;
    final shell = tester.state<AppShellState>(find.byType(AppShell));
    shell.goTo(ShellTab.settings);
    await tester.pumpAndSettle();
    expect(find.textContaining('5.0 MB', skipOffstage: false), findsWidgets);
  });

  testWidgets('the studio card counts templates on their own', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    final backend = FakeBackend();
    final p = await backend.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 1000,
      backgroundRgba: 0,
    );
    await backend.saveAsTemplate(p);
    await backend.importTemplate('/x/t.mzp');
    await tester.pumpWidget(
      shellApp(
        {
          ShellTab.settings: (_) => SettingsPage(
            settings: settings,
            caches: _Caches(),
            shareDiagnostics: () async {},
          ),
        },
        backend: backend,
        settings: settings,
        initial: ShellTab.settings,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 projects · 0 elements · 2 templates'), findsOneWidget);
  });
}
