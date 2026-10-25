import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';

import 'support/devices.dart';
import 'support/fake_backend.dart';
import 'support/shell_host.dart';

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

    testWidgets('templates fit a ${device.name} phone', (tester) async {
      deviceView(tester, device, text: 1.3);
      await tester.pumpWidget(
        shellApp(tabs, backend: await seeded(), initial: ShellTab.templates),
      );
      await tester.pumpAndSettle();
    });
  }
}
