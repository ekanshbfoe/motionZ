import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/onboarding/onboarding_page.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/settings/settings_page.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';
import 'package:motionz/features/templates/your_templates_page.dart';

import 'support/devices.dart';
import 'support/editor_helpers.dart';
import 'support/fake_backend.dart';
import 'support/shell_host.dart';

class _Caches implements CacheInspector {
  @override
  Future<Map<String, int>> sizes() async => {
    'proxies': 812 * 1024 * 1024,
    'exports': 3 * 1024 * 1024 * 1024,
  };
  @override
  Future<void> clear(String key) async {}
}

/// Every screen at the stress size with a 130% phone font: an overflow anywhere fails the test.
void main() {
  Future<FakeBackend> seeded() async {
    final b = FakeBackend();
    for (final (t, w, h) in [
      ('A project with a rather long name that will not fit', 1080, 1920),
      ('Logo', 1080, 1080),
      ('Wide', 1920, 1080),
    ]) {
      final id = await b.create(
        title: t,
        width: w,
        height: h,
        fps: 30,
        durationMs: 4000,
        backgroundRgba: 0,
      );
      if (w == 1080 && h == 1920) {
        await b.assignGroup(id, (await b.createGroup('Client work')).id);
      }
    }
    return b;
  }

  final tabs = <ShellTab, WidgetBuilder>{
    ShellTab.home: (_) => const HomeTab(),
    ShellTab.projects: (_) => const ProjectsTab(),
    ShellTab.templates: (_) => const TemplatesTab(),
    ShellTab.settings: (_) => SettingsPage(
      settings: AppSettings(),
      caches: _Caches(),
      shareDiagnostics: () async {},
      replayIntro: () {},
    ),
  };

  for (final device in [MzDevice.tiny, MzDevice.small]) {
    testWidgets('home fits a ${device.name} phone at 130% text', (
      tester,
    ) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(shellApp(tabs, backend: await seeded()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('newProject')), findsOneWidget);
    });

    testWidgets('projects, groups and search fit a ${device.name} phone', (
      tester,
    ) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(
        shellApp(tabs, backend: await seeded(), initial: ShellTab.projects),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-groups')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-elements')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('projectsSearch')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('projectsSearch')), 'o');
      await tester.pumpAndSettle();
    });

    testWidgets('the build sheet fits a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(shellApp(tabs, backend: await seeded()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('newProject')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mode-element')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mode-project')));
      await tester.pumpAndSettle();
    });

    testWidgets('settings fits a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(
        shellApp(tabs, backend: await seeded(), initial: ShellTab.settings),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
    });

    testWidgets('the intro fits a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(
        MaterialApp(
          theme: motionZTheme(),
          builder: (_, child) => MzScaledApp(child: child!),
          home: OnboardingPage(onDone: () {}),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const Key('introStart')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('templates fit a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      final b = await seeded();
      await tester.pumpWidget(
        shellApp(tabs, backend: b, initial: ShellTab.templates),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('templatesEmptyImport')), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();

      // With templates the strip takes the empty card's place.
      await b.saveAsTemplate((await b.list()).first.id);
      await b.importTemplate('/x/A template with a long name.mzp');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        shellApp(tabs, backend: b, initial: ShellTab.templates),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('templatesViewAll')), findsOneWidget);
      expect(find.byKey(const Key('templatesEmptyImport')), findsNothing);
    });

    testWidgets('your templates fit a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      final b = await seeded();
      final first = (await b.list()).first.id;
      await b.saveAsTemplate(first);
      await b.importTemplate('/x/A template with a long name.mzp');
      await tester.pumpWidget(
        shellApp({
          ...tabs,
          ShellTab.home: (_) => Builder(
            builder: (c) => TextButton(
              key: const Key('open'),
              onPressed: () => openYourTemplates(c),
              child: const Text('open'),
            ),
          ),
        }, backend: b),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('importMzp')), findsOneWidget);
      await tester.tap(
        find.byKey(Key('templateMenu-${(await b.list()).last.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('templateAction-remove')), findsOneWidget);
    });
  }

  /// The editor on `device`; returns the canvas's share of the editor's height after `then`.
  Future<double> canvasShare(
    WidgetTester tester,
    MzDevice device, {
    double text = 1,
    Future<void> Function()? then,
  }) async {
    deviceView(tester, device, text: text);
    final b = FakeBackend();
    final id = await b.create(
      title: 'A project with a rather long name that will not fit',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    // A fresh editor each time, not the last one's state.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        builder: (_, child) => MzScaledApp(child: child!),
        home: EditorPage(
          backend: b,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await then?.call();
    await tester.pumpAndSettle();
    final stage = tester.getRect(find.byKey(const Key('stage')));
    final dock = tester.getRect(find.byKey(const Key('dock')));
    return stage.height / (dock.bottom - stage.top);
  }

  for (final device in [MzDevice.tiny, MzDevice.small, MzDevice.standard]) {
    group('the canvas keeps 45% of the editor on a ${device.name} phone', () {
      testWidgets('with the Add dock', (tester) async {
        expect(
          await canvasShare(tester, device, text: 1.3),
          greaterThanOrEqualTo(0.4499),
        );
      });
      testWidgets('with a layer selected', (tester) async {
        final share = await canvasShare(
          tester,
          device,
          text: 1.3,
          then: () => addFromDock(tester, 'add-rectangle', inspect: false),
        );
        expect(share, greaterThanOrEqualTo(0.4499));
      });
      testWidgets('with an inspector page, even shown in full', (tester) async {
        final share = await canvasShare(
          tester,
          device,
          text: 1.3,
          then: () => addFromDock(tester, 'add-rectangle'),
        );
        expect(share, greaterThanOrEqualTo(0.4499));
      });
      testWidgets('picker sheets fit at 130% text', (tester) async {
        for (final k in ['add-shape', 'add-media', 'add-elements']) {
          await canvasShare(
            tester,
            device,
            text: 1.3,
            then: () => addFromDock(tester, k, inspect: false),
          );
          expect(find.byType(BottomSheet), findsOneWidget, reason: k);
        }
      });
      testWidgets('with the pen, drawing and text panels', (tester) async {
        for (final k in ['add-pen', 'add-drawing']) {
          final share = await canvasShare(
            tester,
            device,
            then: () => addFromDock(tester, k, inspect: false),
          );
          expect(share, greaterThanOrEqualTo(0.4499), reason: k);
        }
        final share = await canvasShare(
          tester,
          device,
          then: () async {
            await tester.ensureVisible(find.byKey(const Key('add-text')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('add-text')));
          },
        );
        expect(share, greaterThanOrEqualTo(0.4499), reason: 'text');
      });
    });
  }
}
