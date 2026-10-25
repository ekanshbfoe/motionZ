import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/settings/app_settings.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/data/platform/incoming_files.dart';
import 'package:motionz/features/home/home_tab.dart';
import 'package:motionz/design/tokens.dart';
import 'package:motionz/features/projects/library.dart';
import 'package:motionz/features/projects/projects_tab.dart';
import 'package:motionz/features/shell/app_shell.dart';

import '../support/fake_backend.dart';
import '../support/shell_host.dart';

Future<FakeBackend> seeded() async {
  final b = FakeBackend();
  Future<String> make(String t, int ms, {String kind = 'project'}) => b.create(
    title: t,
    width: 1080,
    height: 1920,
    fps: 30,
    durationMs: ms,
    backgroundRgba: 0,
    kind: kind,
  );
  final a = await make('Summer promo', 10000);
  await make('Logo reveal', 6000);
  await make('Brand intro', 15000);
  await make('Sting', 3000, kind: 'element');
  final g = await b.createGroup('Client work');
  await b.assignGroup(a, g.id);
  return b;
}

void main() {
  testWidgets('filter, search and sort the projects', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final settings = AppSettings();
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        settings: settings,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Summer promo'), findsOneWidget);
    expect(
      find.text('Sting'),
      findsNothing,
      reason: 'elements have their own filter',
    );
    expect(find.text('EARLIER'), findsOneWidget);
    expect(
      find.textContaining('Client work'),
      findsOneWidget,
      reason: 'folder label',
    );

    // Searching: groups first, matches highlighted, scopes with counts.
    await tester.tap(find.byKey(const Key('projectsSearch')));
    await tester.pumpAndSettle();
    expect(
      find.text('Matches titles, group names and formats like 9:16.'),
      findsOneWidget,
    );
    await tester.enterText(find.byKey(const Key('projectsSearch')), 'logo');
    await tester.pump();
    expect(find.text('Logo reveal'), findsOneWidget);
    // The result's menu button has a name for screen readers.
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(find.text('Summer promo'), findsNothing);
    await tester.enterText(find.byKey(const Key('projectsSearch')), 'client');
    await tester.pump();
    expect(
      find.text('All 2'),
      findsOneWidget,
      reason: 'the group and its project',
    );
    expect(find.text('Client work'), findsOneWidget);
    expect(
      find.text('Summer promo'),
      findsOneWidget,
      reason: 'matched by its group',
    );
    await tester.tap(find.byKey(const Key('scope-groups')));
    await tester.pump();
    expect(find.text('Summer promo'), findsNothing);
    await tester.enterText(find.byKey(const Key('projectsSearch')), '9:16');
    await tester.tap(find.byKey(const Key('scope-projects')));
    await tester.pump();
    expect(find.text('Projects 3'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('projectsSearch')), 'zzz');
    await tester.pump();
    expect(find.text('Nothing matches “zzz”'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cancelSearch')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sort')), findsOneWidget);

    // Sort by name, then by length: the first card changes.
    await tester.tap(find.byKey(const Key('sort')));
    await tester.pumpAndSettle();
    expect(settings.projectsSort, 'name');
    expect(find.text('EARLIER'), findsNothing, reason: 'no date sections');
    await tester.tap(find.byKey(const Key('sort')));
    await tester.pumpAndSettle();
    expect(settings.projectsSort, 'length');

    await tester.tap(find.byKey(const Key('filter-elements')));
    await tester.pumpAndSettle();
    expect(find.text('Sting'), findsOneWidget);
    expect(settings.projectsFilter, 'elements');

    await tester.tap(find.byKey(const Key('filter-groups')));
    await tester.pumpAndSettle();
    expect(find.text('Client work'), findsOneWidget);
    expect(find.text('1'), findsOneWidget, reason: 'member count');
  });

  testWidgets('empty filters explain themselves', (tester) async {
    await tester.pumpWidget(
      shellApp({
        ShellTab.projects: (_) => const ProjectsTab(),
      }, initial: ShellTab.projects),
    );
    await tester.pumpAndSettle();
    expect(find.text('No projects yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-groups')));
    await tester.pumpAndSettle();
    expect(find.text('No groups yet'), findsOneWidget);
  });

  testWidgets('groups open in place, and projects move between groups', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();

    // Move "Logo reveal" into a new group from its card menu.
    final logo = backend.projects.values.firstWhere(
      (p) => p.title == 'Logo reveal',
    );
    await tester.tap(find.byKey(Key('menu-${logo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action-group')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nameField')), 'Reels');
    await tester.tap(find.byKey(const Key('saveName')));
    await tester.pumpAndSettle();
    expect(backend.groupList.map((g) => g.name), ['Client work', 'Reels']);
    expect(logo.group, backend.groupList.last.id);

    await tester.tap(find.byKey(const Key('filter-groups')));
    await tester.pumpAndSettle();
    final client = backend.groupList.first;
    await tester.tap(find.byKey(Key('group-${client.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('panel-${client.id}')), findsOneWidget);
    expect(find.byKey(const Key('newInGroup')), findsOneWidget);
    // Tapping the folder again closes it.
    await tester.tap(find.byKey(Key('group-${client.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('panel-${client.id}')), findsNothing);

    // Rename and delete a group from its menu.
    await tester.longPress(find.byKey(Key('group-${client.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nameField')), 'Clients');
    await tester.tap(find.byKey(const Key('saveName')));
    await tester.pumpAndSettle();
    expect(find.text('Clients'), findsOneWidget);
    await tester.longPress(find.byKey(Key('group-${client.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('group-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmDeleteGroup')));
    await tester.pumpAndSettle();
    expect(backend.groupList.map((g) => g.name), ['Reels']);

    await tester.tap(find.byKey(const Key('newGroup')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nameField')), 'School');
    await tester.tap(find.byKey(const Key('saveName')));
    await tester.pumpAndSettle();
    expect(find.text('School'), findsOneWidget);
  });

  test('search highlights survive characters that change length', () {
    final span = highlight('İstanbul promo', 'promo', MzPalette.dark);
    expect(span.children![1].toPlainText(), 'promo');
    expect(highlight('Logo', 'x', MzPalette.dark).toPlainText(), 'Logo');
  });

  test(
    'covers that failed are tried again; cleared ones are forgotten',
    () async {
      final backend = await seeded();
      final library = ProjectLibrary(backend: backend);
      await library.refresh();
      final p = library.projects.first;
      expect(await library.thumbnail(p), isNull);
      backend.thumbnailPath = '/cache/thumbnails/a.png';
      expect(await library.thumbnail(p), '/cache/thumbnails/a.png');
      expect(await library.thumbnail(p), '/cache/thumbnails/a.png');
      expect(backend.thumbnails, 2, reason: 'a cover that worked is kept');
      library.forgetThumbnails();
      await library.thumbnail(p);
      expect(backend.thumbnails, 3);
    },
  );

  testWidgets('View all on Home shows the projects whatever filter was left', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final settings = AppSettings()..setProjectsFilter('elements');
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {
          ShellTab.home: (_) => HomeTab(incoming: const NoIncomingFiles()),
          ShellTab.projects: (_) => const ProjectsTab(),
        },
        backend: backend,
        settings: settings,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('viewAll')));
    await tester.tap(find.byKey(const Key('viewAll')));
    await tester.pumpAndSettle();
    expect(find.text('Summer promo'), findsOneWidget);
    expect(find.text('Sting'), findsNothing);
  });

  testWidgets('a failed rename says so, not that packaging failed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    final logo = backend.projects.values.firstWhere(
      (p) => p.title == 'Logo reveal',
    );
    await tester.tap(find.byKey(Key('menu-${logo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action-rename')));
    await tester.pumpAndSettle();
    backend.listFails = true;
    await tester.enterText(find.byType(TextField).last, 'New name');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't do that: storage unreadable"), findsOneWidget);
  });

  testWidgets('a double tap opens one editor', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    final logo = backend.projects.values.firstWhere(
      (p) => p.title == 'Logo reveal',
    );
    // Two opens before the first editor is up, as a fast double tap or a file arriving does.
    final shell = ShellScope.of(
      tester.element(find.byKey(Key('project-${logo.id}'))),
    );
    unawaited(shell.openEditor(logo.id));
    unawaited(shell.openEditor(logo.id));
    await tester.pumpAndSettle();
    expect(find.byType(EditorPage, skipOffstage: false), findsOneWidget);
  });

  testWidgets('the library refreshes after the editor has saved', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    final logo = backend.projects.values.firstWhere(
      (p) => p.title == 'Logo reveal',
    );
    await tester.tap(find.byKey(Key('project-${logo.id}')));
    await tester.pumpAndSettle();
    final gate = backend.closeGate = Completer<void>();
    final before = backend.lists;
    await tester.tap(find.byKey(const Key('closeEditor')));
    await tester.pumpAndSettle();
    expect(backend.lists, before, reason: 'still saving');
    gate.complete();
    await tester.pumpAndSettle();
    expect(backend.calls.last, 'close');
    expect(backend.lists, before + 1);
  });

  testWidgets('a project saves as a template from its menu', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = await seeded();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    final logo = backend.projects.values.firstWhere(
      (p) => p.title == 'Logo reveal',
    );
    await tester.tap(find.byKey(Key('menu-${logo.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('action-template')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('saveAsTemplate ${logo.id}'));
    final t = backend.projects.values.singleWhere((p) => p.kind == 'template');
    expect(t.templateFrom, 'Logo reveal');
    expect(find.text('Logo reveal saved to your templates'), findsOneWidget);
    expect(logo.kind, 'project', reason: 'the project itself stays');

    // View opens Your templates with the new one in it.
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('importMzp')), findsOneWidget);
    expect(find.byKey(Key('yourTemplate-${t.id}')), findsOneWidget);
    await tester.tap(find.byKey(const Key('templatesBack')));
    await tester.pumpAndSettle();

    // The template is in the feed at once, first under Today, tagged.
    expect(find.text('TODAY'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(Key('project-${t.id}'))).dy,
      lessThan(tester.getTopLeft(find.byKey(Key('project-${logo.id}'))).dy),
    );
    expect(find.byKey(Key('templateTag-${t.id}')), findsOneWidget);
    expect(find.byKey(Key('templateTag-${logo.id}')), findsNothing);
    await tester.tap(find.byKey(Key('menu-${t.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('action-group')), findsOneWidget);
    expect(find.byKey(const Key('action-template')), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Elements have no Save as template.
    await tester.tap(find.byKey(const Key('filter-elements')));
    await tester.pumpAndSettle();
    final sting = backend.projects.values.firstWhere((p) => p.title == 'Sting');
    await tester.tap(find.byKey(Key('menu-${sting.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('action-duplicate')), findsOneWidget);
    expect(find.byKey(const Key('action-template')), findsNothing);
  });

  testWidgets('the Home search button opens the Projects search', (
    tester,
  ) async {
    late ShellScope scope;
    await tester.pumpWidget(
      shellApp({
        ShellTab.home: (_) => Builder(
          builder: (c) {
            scope = ShellScope.of(c);
            return const SizedBox();
          },
        ),
        ShellTab.projects: (_) => const ProjectsTab(),
      }),
    );
    await tester.pumpAndSettle();
    scope.goTo(ShellTab.projects, search: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cancelSearch')), findsOneWidget);
    // The field has the focus, so the keyboard comes up.
    final field = find.descendant(
      of: find.byKey(const Key('projectsSearch')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

    // Back closes the search first, then leaves the tab.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cancelSearch')), findsNothing);
    expect(find.byKey(const Key('projectsSearch')), findsOneWidget);
  });

  testWidgets('empty states offer New and Import; elements get created', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    await tester.pumpWidget(
      shellApp(
        {ShellTab.projects: (_) => const ProjectsTab()},
        backend: backend,
        initial: ShellTab.projects,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('emptyImport')), findsOneWidget);
    await tester.tap(find.byKey(const Key('emptyImport')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('importMzp')), findsOneWidget);
    await tester.tap(find.byKey(const Key('templatesBack')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter-elements')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('emptyNewElement')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('createProject')));
    await tester.pumpAndSettle();
    expect(backend.calls.last, contains('element'));
  });
}
