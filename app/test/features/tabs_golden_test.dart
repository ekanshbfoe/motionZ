import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/features/create/build_sheet.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/shell/app_shell.dart';
import 'package:motionz/features/templates/templates_tab.dart';

import '../support/devices.dart';
import '../support/fake_backend.dart';
import '../support/golden_fonts.dart';
import '../support/shell_host.dart';

Future<FakeBackend> _seeded() async {
  final b = FakeBackend();
  Future<String> make(String t, int w, int h, int ms) => b.create(
    title: t,
    width: w,
    height: h,
    fps: 30,
    durationMs: ms,
    backgroundRgba: 0,
  );
  final a = await make('Summer promo', 1080, 1920, 10000);
  final c = await make('Brand intro', 1080, 1920, 15000);
  await make('Logo reveal', 1080, 1080, 6000);
  await make('Night drive', 1920, 1080, 30000);
  final g = await b.createGroup('Client work');
  await b.assignGroup(a, g.id);
  await b.assignGroup(c, g.id);
  await b.createGroup('Reels');
  return b;
}

final _tabs = <ShellTab, WidgetBuilder>{
  ShellTab.home: (_) => const HomeTab(),
  ShellTab.projects: (_) => const ProjectsTab(),
  ShellTab.templates: (_) => const TemplatesTab(),
};

void main() {
  setUpAll(loadGoldenFonts);

  Future<void> shot(
    WidgetTester tester,
    String name, {
    ShellTab tab = ShellTab.home,
    MzPalette palette = MzPalette.dark,
    bool tablet = false,
    MzDevice? device,
    Future<void> Function(FakeBackend b)? then,
  }) async {
    device == null
        ? phoneView(tester, tablet: tablet)
        : deviceView(tester, device);
    final b = await _seeded();
    await tester.pumpWidget(
      shellApp(_tabs, backend: b, initial: tab, palette: palette),
    );
    await tester.pumpAndSettle();
    if (then != null) {
      await then(b);
      await tester.pumpAndSettle();
    }
    await expectLater(
      find.byType(MzScaledApp),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets('home · dark', (t) => shot(t, 'home_dark'));
  testWidgets(
    'home · light',
    (t) => shot(t, 'home_light', palette: MzPalette.light),
  );
  testWidgets('home · tablet', (t) => shot(t, 'home_tablet', tablet: true));
  testWidgets(
    'home · small phone',
    (t) => shot(t, 'home_small', device: MzDevice.small),
  );
  testWidgets(
    'projects · dark',
    (t) => shot(t, 'projects_dark', tab: ShellTab.projects),
  );
  testWidgets(
    'build sheet · small phone',
    (t) => shot(
      t,
      'build_sheet_small',
      device: MzDevice.small,
      then: (_) {
        // The default title carries today's date.
        buildSheetNow = () => DateTime(2026, 10, 25);
        addTearDown(() => buildSheetNow = DateTime.now);
        return t.tap(find.byKey(const Key('newProject')));
      },
    ),
  );
  testWidgets(
    'projects · small phone',
    (t) => shot(
      t,
      'projects_small',
      tab: ShellTab.projects,
      device: MzDevice.small,
    ),
  );
  testWidgets(
    'projects · light',
    (t) => shot(
      t,
      'projects_light',
      tab: ShellTab.projects,
      palette: MzPalette.light,
    ),
  );
  testWidgets(
    'projects · group open',
    (t) => shot(
      t,
      'projects_group_open',
      tab: ShellTab.projects,
      then: (b) async {
        await t.tap(find.byKey(const Key('filter-groups')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key('group-${b.groupList.first.id}')));
      },
    ),
  );
  testWidgets(
    'projects · search',
    (t) => shot(
      t,
      'projects_search',
      tab: ShellTab.projects,
      then: (b) async {
        await t.tap(find.byKey(const Key('projectsSearch')));
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('projectsSearch')), 'r');
      },
    ),
  );
  testWidgets(
    'templates · dark',
    (t) => shot(t, 'templates_dark', tab: ShellTab.templates),
  );
}
