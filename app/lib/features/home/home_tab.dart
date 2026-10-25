import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/platform/incoming_files.dart';
import '../../data/projects/editor_backend.dart';
import '../../data/settings/app_settings.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../projects/create_flow.dart';
import '../editor/editor_controller.dart' show EditorController;
import '../projects/formats.dart';
import '../projects/library.dart' show isPackageError;
import '../projects/library_error.dart';
import '../projects/project_actions.dart';
import '../projects/project_card.dart';
import '../shell/app_shell.dart';
import '../templates/your_templates_page.dart';

/// Home (P15): quick-start squares, the big New Project slab and the Recent strip whose
/// "View all" switches to the Projects tab.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, this.incoming = const NoIncomingFiles()});

  /// Packages opened from other apps.
  final IncomingFiles incoming;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  StreamSubscription<String>? _incoming;

  @override
  void initState() {
    super.initState();
    widget.incoming.initial().then((p) {
      if (p != null) _import(p);
    });
    _incoming = widget.incoming.files.listen(_import);
  }

  @override
  void dispose() {
    _incoming?.cancel();
    super.dispose();
  }

  ShellScope get _shell => ShellScope.of(context);

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _import(String path) async {
    final String id;
    try {
      id = await _shell.library.importPackage(path);
    } catch (e) {
      if (mounted) {
        _toast(
          isPackageError(e)
              ? context.l10n.notAPackage
              : context.l10n.editFailed(EditorController.describeError(e)),
        );
      }
      return;
    }
    if (mounted) await _shell.openEditor(id);
  }

  Future<void> _pickAndImport() => openYourTemplates(context);

  Future<void> _create() => createProjectFlow(context);

  Future<void> _fromStarter(StarterInfo s) {
    final shell = _shell;
    return reportFailure(context, () async {
      final id = await shell.library.backend.createStarter(s.id);
      await shell.library.refresh();
      await shell.openEditor(id);
    });
  }

  Future<void> _slabMenu() async {
    final l = context.l10n;
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('menu-new'),
              leading: const Icon(Icons.add),
              title: Text(l.newProject),
              onTap: () => Navigator.pop(c, 'new'),
            ),
            ListTile(
              key: const Key('menu-import'),
              leading: const Icon(Icons.download),
              title: Text(l.importProject),
              onTap: () => Navigator.pop(c, 'import'),
            ),
          ],
        ),
      ),
    );
    if (pick == 'new') await _create();
    if (pick == 'import') await _pickAndImport();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final shell = ShellScope.of(context);
    final library = shell.library;
    final format =
        SettingsScope.maybeOf(context)?.nextFormat ?? const ProjectFormat();
    final starters = library.backend.starters();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: library,
          builder: (context, _) {
            final recent = library.recent.take(8).toList();
            return ListView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: 'MOTION',
                            children: [
                              TextSpan(
                                text: 'Z',
                                style: TextStyle(color: p.accent),
                              ),
                            ],
                          ),
                          style: MzType.display(20, color: p.text),
                        ),
                      ),
                      MzIconButton(
                        key: const Key('homeSearch'),
                        icon: Icons.search,
                        tooltip: l.search,
                        onPressed: () =>
                            shell.goTo(ShellTab.projects, search: true),
                      ),
                      MzIconButton(
                        key: const Key('importPackage'),
                        icon: Icons.download,
                        tooltip: l.importPackage,
                        onPressed: _pickAndImport,
                      ),
                    ],
                  ),
                ),
                MzSectionLabel(l.quickStart),
                SizedBox(
                  height: 88,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: starters.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final s = starters[i];
                      return MzTile(
                        key: Key('starter-${s.id}'),
                        label: starterTitle(l, s),
                        sublabel: aspectLabel(s.width, s.height),
                        picture: FrameShape(
                          width: s.width,
                          height: s.height,
                          box: 28,
                        ),
                        width: 88,
                        height: 88,
                        onTap: () => _fromStarter(s),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: MzSlabButton(
                    key: const Key('newProject'),
                    label: l.newProject,
                    caption:
                        '${aspectLabel(format.width, format.height)} · '
                        '${resolutionLabel(format.width, format.height)} · '
                        '${l.fps(format.fps.round())}',
                    icon: Icons.add,
                    trailingDisc: true,
                    height: 80,
                    onTap: _create,
                    onLongPress: _slabMenu,
                  ),
                ),
                SectionHeader(
                  title: l.recent,
                  action: recent.isEmpty ? null : l.viewAll,
                  actionKey: const Key('viewAll'),
                  onAction: () =>
                      shell.goTo(ShellTab.projects, allProjects: true),
                ),
                if (recent.isEmpty && library.error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: LibraryErrorNote(library: library),
                  )
                else if (recent.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Container(
                      key: const Key('noProjects'),
                      height: 96,
                      padding: const EdgeInsets.all(16),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        border: Border.all(color: p.line, width: 1.5),
                        borderRadius: const BorderRadius.all(MzRadius.l),
                      ),
                      child: Text(
                        l.recentEmpty,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(size: 12, color: p.textMuted),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 160,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: recent.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => SizedBox(
                        width: 128,
                        child: ProjectCard(
                          project: recent[i],
                          library: library,
                          onOpen: () => shell.openEditor(recent[i].id),
                          onMenu: () =>
                              showProjectActions(context, library, recent[i]),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A frame drawn at its real proportion (orange when `on`).
class FrameShape extends StatelessWidget {
  const FrameShape({
    super.key,
    required this.width,
    required this.height,
    this.on = false,
    this.box = 44,
  });

  final int width;
  final int height;
  final bool on;
  final double box;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final k = box / (width > height ? width : height);
    return SizedBox(
      width: box,
      height: box,
      child: Center(
        child: Container(
          width: width * k,
          height: height * k,
          decoration: BoxDecoration(
            color: on ? p.onAccent : null,
            border: on ? null : Border.all(color: p.accent, width: 2.5),
            borderRadius: const BorderRadius.all(Radius.circular(5)),
          ),
        ),
      ),
    );
  }
}
