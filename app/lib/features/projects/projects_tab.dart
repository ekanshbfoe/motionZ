import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../shell/app_shell.dart';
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

  List<Widget> _groupSlivers(
    BuildContext context,
    ProjectLibrary library,
    List<GroupInfo> groups,
  ) {
    final l = context.l10n;
    if (groups.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _EmptyNote(title: l.noGroups, hint: l.noGroupsHint),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 20,
            mainAxisExtent: 186,
          ),
          itemCount: groups.length,
          itemBuilder: (context, i) =>
              FolderCard(group: groups[i], library: library, onTap: () {}),
        ),
      ),
    ];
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
