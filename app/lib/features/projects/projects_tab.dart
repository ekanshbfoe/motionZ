import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../shell/app_shell.dart';
import '../templates/your_templates_page.dart';
import 'create_flow.dart';
import 'formats.dart';
import 'library.dart';
import 'library_error.dart';
import 'project_actions.dart';
import 'project_card.dart';
import 'time_ago.dart';

/// The Projects workspace (P15): Import, search, the Projects · Groups · Elements filter, sort
/// and a feed of every project, newest first.
class ProjectsTab extends StatefulWidget {
  const ProjectsTab({super.key});

  @override
  State<ProjectsTab> createState() => ProjectsTabState();
}

class ProjectsTabState extends State<ProjectsTab> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  String _filter = 'projects';
  String _sort = 'recent';
  bool _loaded = false;

  /// The search screen: title collapsed, scopes and result rows.
  bool _searching = false;
  String _scope = 'all';
  ValueListenable<int>? _requests;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus && !_searching) setState(() => _searching = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      final s = SettingsScope.maybeOf(context);
      if (s != null) {
        // Settings files from older builds may hold any string here.
        const filters = {'projects', 'groups', 'elements'};
        const sorts = {'recent', 'name', 'length'};
        if (filters.contains(s.projectsFilter)) _filter = s.projectsFilter;
        if (sorts.contains(s.projectsSort)) _sort = s.projectsSort;
      }
    }
    final shell = ShellScope.of(context);
    final r = shell.searchRequests;
    if (r != _requests) {
      _requests?.removeListener(_openSearch);
      _requests = r..addListener(_openSearch);
    }
    if (shell.backHandlers != _backHandlers) {
      _backHandlers?.remove(_onBack);
      _backHandlers = shell.backHandlers?..add(_onBack);
    }
    final all = shell.allProjectsRequests;
    if (all != _allRequests) {
      _allRequests?.removeListener(_showAll);
      _allRequests = all?..addListener(_showAll);
    }
  }

  ValueListenable<int>? _allRequests;
  List<bool Function()>? _backHandlers;

  /// Back closes the search before it leaves the tab.
  bool _onBack() {
    if (!_searching) return false;
    _closeSearch();
    return true;
  }

  /// Home's View all lists the projects its Recent strip shows, whatever filter was left on.
  void _showAll() {
    if (_searching) _closeSearch();
    if (_filter != 'projects') _setFilter('projects');
  }

  @override
  void dispose() {
    _requests?.removeListener(_openSearch);
    _allRequests?.removeListener(_showAll);
    _backHandlers?.remove(_onBack);
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searching = true);
    // Asked from another tab, this one is still hidden (and unfocusable) in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _closeSearch() {
    _query.clear();
    _focus.unfocus();
    setState(() {
      _searching = false;
      _scope = 'all';
    });
  }

  void _setFilter(String f) {
    setState(() => _filter = f);
    SettingsScope.maybeOf(context)?.setProjectsFilter(f);
  }

  void _nextSort() {
    const order = ['recent', 'name', 'length'];
    final s = order[(order.indexOf(_sort) + 1) % order.length];
    setState(() => _sort = s);
    SettingsScope.maybeOf(context)?.setProjectsSort(s);
  }

  Future<void> _import() => openYourTemplates(context);

  String _sortLabel(String s) => switch (s) {
    'name' => context.l10n.sortName,
    'length' => context.l10n.sortLength,
    _ => context.l10n.sortRecent,
  };

  List<ProjectInfo> _sorted(List<ProjectInfo> l) {
    final out = [...l];
    switch (_sort) {
      case 'name':
        out.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case 'length':
        out.sort((a, b) => b.durationMs.compareTo(a.durationMs));
      default:
        out.sort(
          (a, b) =>
              ProjectLibrary.lastTouched(b)
                  .compareTo(ProjectLibrary.lastTouched(a)),
        );
    }
    return out;
  }

  String get _q => _query.text.trim().toLowerCase();

  bool _projectMatches(ProjectLibrary library, ProjectInfo p) {
    final q = _q;
    return q.isEmpty ||
        p.title.toLowerCase().contains(q) ||
        aspectLabel(p.width, p.height).contains(q) ||
        (library.groupOf(p)?.name.toLowerCase().contains(q) ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final shell = ShellScope.of(context);
    final library = shell.library;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) {
            if (_searching) return _searchView(context, library);
            final projects = _sorted(library.projects);
            final elements = _sorted(library.elements);
            final groups = library.groups;
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: PageTitle(
                    l.navProjects,
                    trailing: [_ImportButton(onTap: _import)],
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: MzSearchField(
                      key: const Key('projectsSearch'),
                      hint: l.searchProjects,
                      controller: _query,
                      focusNode: _focus,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: MzSegmented<String>(
                            dense: true,
                            segments: [
                              MzSegment(
                                'projects',
                                l.navProjects,
                                key: const Key('filter-projects'),
                              ),
                              MzSegment(
                                'groups',
                                l.groups,
                                key: const Key('filter-groups'),
                              ),
                              MzSegment(
                                'elements',
                                l.elements,
                                key: const Key('filter-elements'),
                              ),
                            ],
                            selected: _filter,
                            onChanged: _setFilter,
                          ),
                        ),
                        MzIconButton(
                          key: const Key('sort'),
                          icon: Icons.swap_vert,
                          tooltip: l.sortBy(_sortLabel(_sort)),
                          size: MzSize.regular,
                          onPressed: _nextSort,
                        ),
                      ],
                    ),
                  ),
                ),
                ...switch (_filter) {
                  'groups' => _groupSlivers(context, library, groups),
                  'elements' => [
                    ..._feed(context, library, elements, dated: false),
                    if (elements.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          child: _DashedTile(
                            key: const Key('newElement'),
                            icon: Icons.widgets_outlined,
                            label: l.newElement,
                            height: 48,
                            onTap: () =>
                                createProjectFlow(context, kind: 'element'),
                          ),
                        ),
                      ),
                  ],
                  _ => _feed(
                    context,
                    library,
                    projects,
                    dated: _sort == 'recent',
                  ),
                },
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + 24,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _searchView(BuildContext context, ProjectLibrary library) {
    final l = context.l10n;
    final p = MzPalette.of(context);
    final q = _q;
    final groups = q.isEmpty
        ? <GroupInfo>[]
        : [
            for (final g in library.groups)
              if (g.name.toLowerCase().contains(q)) g,
          ];
    final projects = q.isEmpty
        ? <ProjectInfo>[]
        : _sorted([
            for (final x in library.projects)
              if (_projectMatches(library, x)) x,
          ]);
    final elements = q.isEmpty
        ? <ProjectInfo>[]
        : _sorted([
            for (final x in library.elements)
              if (_projectMatches(library, x)) x,
          ]);
    final showGroups = _scope == 'all' || _scope == 'groups';
    final showProjects = _scope == 'all' || _scope == 'projects';
    final showElements = _scope == 'all' || _scope == 'elements';
    Widget label(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(t.toUpperCase(), style: MzType.label(color: p.textMuted)),
    );
    final nothing =
        q.isNotEmpty &&
        (!showGroups || groups.isEmpty) &&
        (!showProjects || projects.isEmpty) &&
        (!showElements || elements.isEmpty);
    return ListView(
      key: const Key('searchResults'),
      padding: EdgeInsets.only(
        bottom: MediaQuery.paddingOf(context).bottom + 24,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: MzSearchField(
                  key: const Key('projectsSearch'),
                  hint: l.searchProjects,
                  controller: _query,
                  focusNode: _focus,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              TextButton(
                key: const Key('cancelSearch'),
                onPressed: _closeSearch,
                child: Text(
                  l.cancel,
                  style: MzType.body(color: p.text, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: mzMinTouch,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final (k, t, n) in [
                (
                  'all',
                  l.all,
                  groups.length + projects.length + elements.length,
                ),
                ('projects', l.navProjects, projects.length),
                ('groups', l.groups, groups.length),
                ('elements', l.elements, elements.length),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: MzChip(
                    key: Key('scope-$k'),
                    label: q.isEmpty ? t : '$t $n',
                    selected: _scope == k,
                    onTap: () => setState(() => _scope = k),
                  ),
                ),
            ],
          ),
        ),
        if (q.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(l.searchHint, style: MzType.body(color: p.textMuted)),
          ),
        if (nothing)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Text(
              l.noMatches(_query.text.trim()),
              style: MzType.body(color: p.textMuted),
            ),
          ),
        if (showGroups && groups.isNotEmpty) ...[
          label(l.groups),
          for (final g in groups)
            _ResultRow(
              key: Key('result-group-${g.id}'),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.raised,
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                ),
                child: Icon(Icons.folder, size: MzSize.iconM, color: p.accent),
              ),
              title: highlight(g.name, q, p),
              subtitle: l.projectsInGroup(library.inGroup(g.id).length),
              trailing: Icons.chevron_right,
              onTap: () {
                _closeSearch();
                _setFilter('groups');
                setState(() => _openGroup = g.id);
              },
            ),
        ],
        for (final (show, title, list) in [
          (showProjects, l.navProjects, projects),
          (showElements, l.elements, elements),
        ])
          if (show && list.isNotEmpty) ...[
            label(title),
            for (final pr in list)
              _ResultRow(
                key: Key('result-${pr.id}'),
                leading: SizedBox(
                  width: 36,
                  height: 48,
                  child: ProjectCover(
                    project: pr,
                    library: library,
                    radius: 10,
                    chips: false,
                  ),
                ),
                title: highlight(pr.title, q, p),
                subtitle: [
                  aspectLabel(pr.width, pr.height),
                  durationLabel(pr.durationMs),
                  timeAgo(l, ProjectLibrary.lastTouched(pr)),
                  if (library.groupOf(pr) case final g?) g.name,
                ].join(' · '),
                trailing: Icons.more_horiz,
                onTap: () => ShellScope.of(context).openEditor(pr.id),
                onTrailing: () => showProjectActions(context, library, pr),
              ),
          ],
      ],
    );
  }

  /// A grid of cards, split into Today / This week / Earlier when `dated`.
  List<Widget> _feed(
    BuildContext context,
    ProjectLibrary library,
    List<ProjectInfo> items, {
    required bool dated,
  }) {
    final l = context.l10n;
    final p = MzPalette.of(context);
    final elementsView = _filter == 'elements';
    if (items.isEmpty && library.error != null) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(child: LibraryErrorNote(library: library)),
        ),
      ];
    }
    if (items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyNote(
            key: const Key('feedEmpty'),
            title: elementsView ? l.noElements : l.noProjects,
            hint: elementsView ? l.noElementsHint : l.noProjectsHint,
            actions: [
              FilledButton.icon(
                key: Key(elementsView ? 'emptyNewElement' : 'emptyNewProject'),
                onPressed: () => createProjectFlow(
                  context,
                  kind: elementsView ? 'element' : 'project',
                ),
                icon: const Icon(Icons.add),
                label: Text(elementsView ? l.newElement : l.newProject),
              ),
              if (!elementsView)
                OutlinedButton.icon(
                  key: const Key('emptyImport'),
                  onPressed: _import,
                  icon: const Icon(Icons.download),
                  label: Text(l.importProject),
                ),
            ],
          ),
        ),
      ];
    }
    Widget grid(List<ProjectInfo> part) => SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 20,
          mainAxisExtent: 176,
        ),
        itemCount: part.length,
        itemBuilder: (context, i) => ProjectCard(
          project: part[i],
          library: library,
          onOpen: () => ShellScope.of(context).openEditor(part[i].id),
          onMenu: () => showProjectActions(context, library, part[i]),
        ),
      ),
    );
    if (!dated) return [grid(items)];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = today.subtract(const Duration(days: 6));
    final sections = <String, List<ProjectInfo>>{};
    for (final x in items) {
      final t = DateTime.fromMillisecondsSinceEpoch(
        ProjectLibrary.lastTouched(x),
      );
      final key = !t.isBefore(today)
          ? l.today
          : !t.isBefore(week)
          ? l.thisWeek
          : l.earlier;
      (sections[key] ??= []).add(x);
    }
    return [
      for (final MapEntry(:key, :value) in sections.entries) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Text(
              key.toUpperCase(),
              style: MzType.label(color: p.textMuted),
            ),
          ),
        ),
        grid(value),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    ];
  }

  String? _openGroup;

  Future<void> _newGroup(ProjectLibrary library) async {
    final name = await askName(context, title: context.l10n.newGroup);
    if (name != null) await library.createGroup(name);
  }

  Future<void> _groupMenu(ProjectLibrary library, GroupInfo g) async {
    final l = context.l10n;
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('group-rename'),
              leading: const Icon(Icons.drive_file_rename_outline),
              title: Text(l.renameGroup),
              onTap: () => Navigator.pop(c, 'rename'),
            ),
            ListTile(
              key: const Key('group-delete'),
              leading: Icon(
                Icons.delete_outline,
                color: MzPalette.of(context).danger,
              ),
              title: Text(
                l.deleteGroup,
                style: TextStyle(color: MzPalette.of(context).danger),
              ),
              onTap: () => Navigator.pop(c, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (pick == 'rename') {
      final name = await askName(
        context,
        title: l.renameGroup,
        initial: g.name,
      );
      if (name != null) await library.renameGroup(g, name);
    } else if (pick == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(l.deleteGroupTitle(g.name)),
          content: Text(l.deleteGroupBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const Key('confirmDeleteGroup'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.delete),
            ),
          ],
        ),
      );
      if (ok == true) {
        if (_openGroup == g.id) setState(() => _openGroup = null);
        await library.deleteGroup(g);
      }
    }
  }

  /// Folders two by two; the open one's projects slide out in a panel under its row and push
  /// the rest down.
  List<Widget> _groupSlivers(
    BuildContext context,
    ProjectLibrary library,
    List<GroupInfo> groups,
  ) {
    final l = context.l10n;
    final cells = <Widget>[
      for (final g in groups)
        FolderCard(
          group: g,
          library: library,
          open: g.id == _openGroup,
          onTap: () =>
              setState(() => _openGroup = _openGroup == g.id ? null : g.id),
          onMenu: () => _groupMenu(library, g),
        ),
      _DashedTile(
        key: const Key('newGroup'),
        icon: Icons.create_new_folder_outlined,
        label: l.newGroup,
        height: 104,
        onTap: () => _newGroup(library),
      ),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 2) {
      final pair = cells.sublist(
        i,
        i + 2 > cells.length ? cells.length : i + 2,
      );
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pair[0]),
              const SizedBox(width: 8),
              Expanded(child: pair.length > 1 ? pair[1] : const SizedBox()),
            ],
          ),
        ),
      );
      final openIndex = groups.indexWhere((g) => g.id == _openGroup);
      final panel = openIndex >= i && openIndex < i + 2
          ? _GroupPanel(
              group: groups[openIndex],
              library: library,
              left: openIndex == i,
              onMenu: () => _groupMenu(library, groups[openIndex]),
            )
          : null;
      rows.add(
        AnimatedSize(
          duration: MzMotion.of(context, MzMotion.slow),
          curve: MzMotion.standard,
          alignment: Alignment.topCenter,
          child: panel ?? const SizedBox(width: double.infinity),
        ),
      );
    }
    return [
      if (groups.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: _EmptyNote(title: l.noGroups, hint: l.noGroupsHint),
          ),
        ),
      SliverList.list(children: rows),
    ];
  }
}

/// A dashed "add" tile (New group, New in group).
class _DashedTile extends StatelessWidget {
  const _DashedTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.height = 112,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            border: Border.all(color: p.line, width: 1.5),
            borderRadius: const BorderRadius.all(MzRadius.m),
          ),
          // Short tiles put the icon beside the label instead of above it.
          child: Flex(
            direction: height < 72 ? Axis.horizontal : Axis.vertical,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: MzSize.iconM, color: p.accent),
              const SizedBox(width: 8, height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(
                  size: 11,
                  color: p.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An open group: its projects in a three-column grid with a "New in group" tile, in an
/// orange-edged panel whose notch points at the folder.
class _GroupPanel extends StatelessWidget {
  const _GroupPanel({
    required this.group,
    required this.library,
    required this.left,
    required this.onMenu,
  });

  final GroupInfo group;
  final ProjectLibrary library;

  /// The folder is in the left column (the notch follows it).
  final bool left;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final shell = ShellScope.of(context);
    final members = library.inGroup(group.id);
    return Padding(
      key: Key('panel-${group.id}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 16),
            decoration: BoxDecoration(
              color: p.card,
              border: Border.all(color: p.accent, width: 2),
              borderRadius: const BorderRadius.all(Radius.circular(24)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        group.name.toUpperCase(),
                        style: MzType.display(17, color: p.text),
                      ),
                    ),
                    IconButton(
                      key: const Key('groupMenu'),
                      tooltip: MaterialLocalizations.of(context)
                          .showMenuTooltip,
                      icon: Icon(Icons.more_horiz, color: p.textMuted),
                      onPressed: onMenu,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 6 - 20) / 3;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 14,
                      children: [
                        for (final pr in members)
                          SizedBox(
                            width: w,
                            child: GestureDetector(
                              key: Key('member-${pr.id}'),
                              onTap: () => shell.openEditor(pr.id),
                              onLongPress: () =>
                                  showProjectActions(context, library, pr),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    height: 112,
                                    child: ProjectCover(
                                      project: pr,
                                      library: library,
                                      radius: 12,
                                      chips: false,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    pr.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: MzType.body(
                                      size: 12,
                                      color: p.text,
                                      weight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        SizedBox(
                          width: w,
                          child: _DashedTile(
                            key: const Key('newInGroup'),
                            icon: Icons.add,
                            label: context.l10n.newInGroup,
                            onTap: () =>
                                createProjectFlow(context, groupId: group.id),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          // The notch pointing up at the open folder.
          Positioned(
            top: -9,
            left: left ? 70 : null,
            right: left ? null : 70,
            child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border(
                    left: BorderSide(color: p.accent, width: 2),
                    top: BorderSide(color: p.accent, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    // Drawn 36 tall; the tap area keeps the 48 dp minimum.
    return Semantics(
      button: true,
      child: GestureDetector(
        key: const Key('projectsImport'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: MzTapTarget(
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: const BorderRadius.all(MzRadius.m),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download, size: MzSize.iconM, color: p.accent),
                const SizedBox(width: 6),
                Text(
                  context.l10n.importShort,
                  style: MzType.body(
                    size: 12,
                    color: p.text,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({
    super.key,
    required this.title,
    required this.hint,
    this.actions = const [],
  });
  final String title;
  final String hint;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: MzType.title(color: p.text),
          ),
          const SizedBox(height: 6),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: MzType.body(color: p.textMuted),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// A group drawn as a folder: two of its projects peek out of a frosted front, with its name
/// and count underneath. `open` turns it orange.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.group,
    required this.library,
    required this.onTap,
    this.onMenu,
    this.open = false,
  });

  final GroupInfo group;
  final ProjectLibrary library;
  final VoidCallback onTap;
  final VoidCallback? onMenu;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final members = library.inGroup(group.id);
    final lift = open ? -12.0 : 0.0;
    Widget peek(int i, double left, double angle) => i < members.length
        ? AnimatedPositioned(
            duration: MzMotion.of(context, MzMotion.medium),
            curve: MzMotion.settle,
            left: left,
            top: 6 + lift,
            width: 88,
            height: 64,
            child: Transform.rotate(
              angle: open ? angle * 2 : angle,
              child: ProjectCover(
                project: members[i],
                library: library,
                radius: 9,
                chips: false,
              ),
            ),
          )
        : const SizedBox();
    return Semantics(
      button: true,
      label: group.name,
      child: GestureDetector(
        key: Key('group-${group.id}'),
        onTap: onTap,
        onLongPress: onMenu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 104,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The folder's back with its tab.
                  Positioned(
                    left: 0,
                    top: 2,
                    width: 70,
                    height: 20,
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.raised,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    top: 16,
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.raised,
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  peek(1, 40, 0.1),
                  peek(0, 14, -0.12),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 56,
                    child: AnimatedContainer(
                      duration: MzMotion.of(context, MzMotion.medium),
                      padding: const EdgeInsets.fromLTRB(12, 0, 10, 10),
                      alignment: Alignment.bottomCenter,
                      decoration: BoxDecoration(
                        color: open ? p.accent : p.card.withValues(alpha: 0.92),
                        border: Border(
                          top: BorderSide(color: p.line.withValues(alpha: 0.6)),
                        ),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(16),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            open ? Icons.folder_open : Icons.folder,
                            size: MzSize.iconM,
                            color: open ? p.onAccent : p.accent,
                          ),
                          const Spacer(),
                          Icon(
                            open ? Icons.expand_less : Icons.expand_more,
                            size: MzSize.iconM,
                            color: open ? p.onAccent : p.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 13,
                      color: open ? p.accentText : p.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: open ? p.accent : p.raised,
                    borderRadius: const BorderRadius.all(MzRadius.pill),
                  ),
                  child: Text(
                    '${members.length}',
                    style: MzType.body(
                      size: 11,
                      color: open ? p.onAccent : p.text,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `text` with the matched part of `query` in bold orange.
TextSpan highlight(String text, String query, MzPalette p) {
  final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query);
  if (i < 0) return TextSpan(text: text);
  return TextSpan(
    children: [
      TextSpan(text: text.substring(0, i)),
      TextSpan(
        text: text.substring(i, i + query.length),
        style: TextStyle(color: p.accent, fontWeight: FontWeight.w900),
      ),
      TextSpan(text: text.substring(i + query.length)),
    ],
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.onTrailing,
  });

  final Widget leading;
  final InlineSpan title;
  final String subtitle;
  final IconData trailing;
  final VoidCallback onTap;
  final VoidCallback? onTrailing;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 14,
                      color: p.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(size: 12, color: p.textMuted),
                  ),
                ],
              ),
            ),
            // With its own action (a menu) it is a button with a name; otherwise the chevron
            // only repeats the row's tap and is left out of the semantics.
            if (onTrailing != null)
              IconButton(
                tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                onPressed: onTrailing,
                icon: Icon(trailing, color: p.textMuted, size: 20),
              )
            else
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(trailing, color: p.textMuted, size: 20),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
