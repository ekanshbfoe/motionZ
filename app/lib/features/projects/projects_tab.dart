import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../shell/app_shell.dart';
import 'create_flow.dart';
import 'library.dart';
import 'project_actions.dart';
import 'project_card.dart';

/// The Projects workspace (P15): Import, search, the Projects · Groups · Elements filter, sort
/// and a feed of every project, newest first.
class ProjectsTab extends StatefulWidget {
  const ProjectsTab({super.key});

  @override
  State<ProjectsTab> createState() => ProjectsTabState();
}

class ProjectsTabState extends State<ProjectsTab> {
  final _query = TextEditingController();
  String _filter = 'projects';
  String _sort = 'recent';
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      final s = SettingsScope.maybeOf(context);
      if (s != null) {
        _filter = s.projectsFilter;
        _sort = s.projectsSort;
      }
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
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

  Future<void> _import() async {
    final shell = ShellScope.of(context);
    try {
      final id = await shell.library.pickAndImport();
      if (id != null && mounted) await shell.openEditor(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.l10n.notAPackage)));
      }
    }
  }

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

  bool _matches(String text) {
    final q = _query.text.trim().toLowerCase();
    return q.isEmpty || text.toLowerCase().contains(q);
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
            final projects = _sorted([
              for (final x in library.projects)
                if (_matches(x.title)) x,
            ]);
            final elements = _sorted([
              for (final x in library.elements)
                if (_matches(x.title)) x,
            ]);
            final groups = [
              for (final g in library.groups)
                if (_matches(g.name)) g,
            ];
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: MzSearchField(
                      key: const Key('projectsSearch'),
                      hint: l.searchProjects,
                      controller: _query,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: MzSegmented<String>(
                            height: 52,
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
                        const SizedBox(width: 8),
                        MzIconButton(
                          key: const Key('sort'),
                          icon: Icons.swap_vert,
                          tooltip: l.sortBy(_sortLabel(_sort)),
                          size: 52,
                          onPressed: _nextSort,
                        ),
                      ],
                    ),
                  ),
                ),
                ...switch (_filter) {
                  'groups' => _groupSlivers(context, library, groups),
                  'elements' => _feed(context, library, elements, dated: false),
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

  /// A grid of cards, split into Today / This week / Earlier when `dated`.
  List<Widget> _feed(
    BuildContext context,
    ProjectLibrary library,
    List<ProjectInfo> items, {
    required bool dated,
  }) {
    final l = context.l10n;
    final p = MzPalette.of(context);
    if (items.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyNote(
            key: const Key('feedEmpty'),
            title: _filter == 'elements' ? l.noElements : l.noProjects,
            hint: _filter == 'elements' ? l.noElementsHint : l.noProjectsHint,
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
          mainAxisExtent: 186,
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
              leading: const Icon(Icons.delete_outline, color: MzColors.danger),
              title: Text(
                l.deleteGroup,
                style: const TextStyle(color: MzColors.danger),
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
        height: 128,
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
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pair[0]),
              const SizedBox(width: 12),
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
            border: Border.all(color: p.line, width: 2),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: p.accent),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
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
    return Material(
      color: p.card,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: InkWell(
        key: const Key('projectsImport'),
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 13, 14, 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.download, size: 20, color: p.accent),
              const SizedBox(width: 6),
              Text(
                context.l10n.importShort,
                style: MzType.body(
                  size: 13,
                  color: p.text,
                  weight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({super.key, required this.title, required this.hint});
  final String title;
  final String hint;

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
            width: 104,
            height: 80,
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
              height: 128,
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
                    height: 80,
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
                            color: open ? p.onAccent : p.accent,
                          ),
                          const Spacer(),
                          Icon(
                            open ? Icons.expand_less : Icons.expand_more,
                            size: 20,
                            color: open ? p.onAccent : p.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 14,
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
