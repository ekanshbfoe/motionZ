import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/export/export_page.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/onboarding/onboarding_page.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/settings/settings_page.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';

import 'support/fake_backend.dart';
import 'support/shell_host.dart';

class _Caches implements CacheInspector {
  @override
  Future<Map<String, int>> sizes() async => {'proxies': 1024 * 1024};
  @override
  Future<void> clear(String key) async {}
}

Future<void> _guidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

/// The editor's top bar and transport use 44 dp tap areas so the canvas gets the room.
const _editorTapTargets = MinimumTapTargetGuideline(
  size: Size(mzEditorTouch, mzEditorTouch),
  link: 'P15: 44 dp tap areas in the editor bars',
);

Future<void> _editorGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(_editorTapTargets));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

void main() {
  Future<FakeBackend> seeded() async {
    final b = FakeBackend();
    final id = await b.create(
      title: 'Promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 3000,
      backgroundRgba: 0,
    );
    await b.assignGroup(id, (await b.createGroup('Client')).id);
    return b;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  for (final tab in [
    ShellTab.home,
    ShellTab.projects,
    ShellTab.templates,
    ShellTab.settings,
  ]) {
    testWidgets('${tab.name} meets touch-target and label guidelines', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        shellApp(
          {
            ShellTab.home: (_) => const HomeTab(),
            ShellTab.projects: (_) => const ProjectsTab(),
            ShellTab.templates: (_) => const TemplatesTab(),
            ShellTab.settings: (_) => SettingsPage(
              settings: AppSettings(),
              caches: _Caches(),
              shareDiagnostics: () async {},
            ),
          },
          backend: await seeded(),
          initial: tab,
        ),
      );
      await tester.pumpAndSettle();
      await _guidelines(tester);
      handle.dispose();
    });
  }

  testWidgets('editor and export meet the guidelines', (tester) async {
    phone(tester);
    final handle = tester.ensureSemantics();
    final b = await seeded();
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: b,
          projectId: (await b.list()).first.id,
          playback: FakePlayback(),
          showPreview: false,
          exportPlatform: FakeExportPlatform(),
          exportsDir: () async => Directory.systemTemp,
          pendingExports: MemoryPendingExports(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _editorGuidelines(tester);
    await tester.tap(find.byKey(const Key('export')));
    await tester.pumpAndSettle();
    expect(find.byType(ExportPage), findsOneWidget);
    await _guidelines(tester);
    handle.dispose();
  });

  testWidgets('the intro meets the guidelines', (tester) async {
    phone(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: OnboardingPage(onDone: () {}),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await _guidelines(tester);
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
  });
}
