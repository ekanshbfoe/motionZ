import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/settings_scope.dart';
import '../../data/export/export_platform.dart';
import '../../data/fonts/font_manager.dart';
import '../../data/platform/incoming_files.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../editor/editor_page.dart';
import '../editor/playback.dart';
import 'create_project_sheet.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.backend,
    this.playback = const EnginePlayback(),
    this.previewEnabled = true,
    this.fonts,
    this.exportPlatform,
    this.exportsDir,
    this.incoming = const NoIncomingFiles(),
    this.pickPackage,
    this.onOpenSettings,
  });
  final EditorBackend backend;
  final Playback playback;
  final FontManager? fonts;

  /// Sharing packages (the platform channel by default).
  final ExportPlatform? exportPlatform;
  final Future<Directory> Function()? exportsDir;

  /// Packages opened from other apps.
  final IncomingFiles incoming;

  /// Picks a package file to import (the system file picker by default).
  final Future<String?> Function()? pickPackage;

  final VoidCallback? onOpenSettings;

  /// Widget tests run without the native preview.
  final bool previewEnabled;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ProjectInfo>? _projects;
  String? _error;
  StreamSubscription<String>? _incoming;

  @override
  void initState() {
    super.initState();
    _refresh();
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

  void _toast(String Function(AppLocalizations l) text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text(context.l10n))));
  }

  Future<void> _import(String path) async {
    try {
      final id = await widget.backend.importPackage(path);
      await _refresh();
      if (mounted) await _openEditor(id);
    } catch (e) {
      _toast((l) => l.notAPackage);
    }
  }

  Future<void> _pickAndImport() async {
    final pick =
        widget.pickPackage ??
        () async {
          final files = await FilePicker.pickFiles();
          if (files.isEmpty) return null;
          final f = files.single;
          if (f.path != null) return f.path;
          // A content URI: copy it somewhere the engine can read.
          final tmp =
              '${(await getTemporaryDirectory()).path}/import-${f.name}';
          await f.xFile.saveTo(tmp);
          return tmp;
        };
    final path = await pick();
    if (path != null) await _import(path);
  }

  Future<void> _sharePackage(ProjectInfo p) async {
    try {
      final dir =
          await (widget.exportsDir ??
              () async =>
                  Directory('${(await getTemporaryDirectory()).path}/exports')
                      .create(recursive: true))();
      final safe = p.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
      final path = '${dir.path}/${safe.isEmpty ? 'project' : safe}.mzp';
      await widget.backend.exportPackage(p.id, path);
      await (widget.exportPlatform ?? MethodChannelExportPlatform()).share(
        path,
        'application/x-motionz',
      );
    } catch (e) {
      _toast((l) => l.packageFailed('$e'));
    }
  }

  Future<void> _fromStarter(StarterInfo s) async {
    final id = await widget.backend.createStarter(s.id);
    await _openEditor(id);
  }

  Future<void> _refresh() async {
    try {
      final p = await widget.backend.list();
      if (mounted) setState(() => _projects = p);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _create() async {
    final spec = await CreateProjectSheet.show(context);
    if (spec == null || !mounted) return;
    final id = await widget.backend.create(
      title: spec.title,
      width: spec.width,
      height: spec.height,
      fps: spec.fps,
      durationMs: spec.durationMs,
      backgroundRgba: spec.backgroundRgba,
    );
    await _openEditor(id);
  }

  Future<void> _openEditor(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditorTheme(
          child: EditorPage(
            backend: widget.backend,
            projectId: id,
            playback: widget.playback,
            showPreview: widget.previewEnabled,
            fonts: widget.fonts,
          ),
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _menu(ProjectInfo p, String action) async {
    switch (action) {
      case 'duplicate':
        await widget.backend.duplicate(p.id, '${p.title} copy');
      case 'package':
        await _sharePackage(p);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(c.l10n.deleteTitle(p.title)),
            content: Text(c.l10n.cannotUndo),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(c.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(c.l10n.delete),
              ),
            ],
          ),
        );
        if (ok == true) await widget.backend.delete(p.id);
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final projects = _projects;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.appTitle),
        actions: [
          IconButton(
            key: const Key('importPackage'),
            tooltip: context.l10n.importPackage,
            onPressed: _pickAndImport,
            icon: const Icon(Icons.unarchive_outlined),
          ),
          if (widget.onOpenSettings != null)
            IconButton(
              key: const Key('settings'),
              tooltip: context.l10n.settings,
              onPressed: widget.onOpenSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('newProject'),
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(context.l10n.newProject),
      ),
      body: _error != null
          ? Center(
              child: Text(
                _error!,
                style: const TextStyle(color: MzColors.danger),
              ),
            )
          : projects == null
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _Starters(
                    starters: widget.backend.starters(),
                    onPick: _fromStarter,
                  ),
                ),
                if (projects.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.all(MzSpace.l),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: MzSpace.m,
                            crossAxisSpacing: MzSpace.m,
                            childAspectRatio: 0.8,
                          ),
                      itemCount: projects.length,
                      itemBuilder: (_, i) => _ProjectCard(
                        project: projects[i],
                        onOpen: () => _openEditor(projects[i].id),
                        onMenu: (a) => _menu(projects[i], a),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// "Start from a template": the starter projects, side by side.
class _Starters extends StatelessWidget {
  const _Starters({required this.starters, required this.onPick});
  final List<StarterInfo> starters;
  final ValueChanged<StarterInfo> onPick;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          MzSpace.l,
          MzSpace.l,
          MzSpace.l,
          MzSpace.s,
        ),
        child: Text(
          context.l10n.startFromTemplate,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ),
      SizedBox(
        height: 96,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: MzSpace.l),
          scrollDirection: Axis.horizontal,
          itemCount: starters.length,
          separatorBuilder: (_, _) => const SizedBox(width: MzSpace.m),
          itemBuilder: (_, i) {
            final s = starters[i];
            return InkWell(
              key: Key('starter-${s.id}'),
              borderRadius: const BorderRadius.all(MzRadius.m),
              onTap: () => onPick(s),
              child: Container(
                width: 140,
                padding: const EdgeInsets.all(MzSpace.m),
                decoration: const BoxDecoration(
                  color: MzColors.surfaceRaised,
                  borderRadius: BorderRadius.all(MzRadius.m),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      s.width >= s.height
                          ? Icons.crop_landscape
                          : Icons.crop_portrait,
                      color: MzColors.accent,
                    ),
                    Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.movie_creation_outlined,
          size: 56,
          color: MzColors.textMuted,
        ),
        const SizedBox(height: MzSpace.m),
        Text(context.l10n.noProjects, key: const Key('noProjects')),
        const SizedBox(height: MzSpace.xs),
        Text(
          context.l10n.noProjectsHint,
          style: const TextStyle(color: MzColors.textMuted),
        ),
      ],
    ),
  );
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.onOpen,
    required this.onMenu,
  });
  final ProjectInfo project;
  final VoidCallback onOpen;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final p = project;
    final seconds = (p.durationMs / 1000).toStringAsFixed(
      p.durationMs % 1000 == 0 ? 0 : 1,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(MzRadius.m),
      ),
      child: InkWell(
        key: Key('project-${p.id}'),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                color: MzColors.surfaceRaised,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: p.width / p.height,
                  child: Container(
                    margin: const EdgeInsets.all(MzSpace.m),
                    decoration: BoxDecoration(
                      border: Border.all(color: MzColors.outline),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                MzSpace.m,
                MzSpace.s,
                0,
                MzSpace.s,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${p.width}×${p.height} · ${seconds}s',
                          style: const TextStyle(
                            color: MzColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: onMenu,
                    itemBuilder: (c) => [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text(c.l10n.duplicate),
                      ),
                      PopupMenuItem(
                        value: 'package',
                        child: Text(c.l10n.sharePackage),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(c.l10n.delete),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
