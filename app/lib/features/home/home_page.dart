import '../../data/fonts/font_manager.dart';

import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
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
  });
  final EditorBackend backend;
  final Playback playback;
  final FontManager? fonts;

  /// Widget tests run without the native preview.
  final bool previewEnabled;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<ProjectInfo>? _projects;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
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
        builder: (_) => EditorPage(
          backend: widget.backend,
          projectId: id,
          playback: widget.playback,
          showPreview: widget.previewEnabled,
          fonts: widget.fonts,
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _menu(ProjectInfo p, String action) async {
    switch (action) {
      case 'duplicate':
        await widget.backend.duplicate(p.id, '${p.title} copy');
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text('Delete "${p.title}"?'),
            content: const Text('This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Delete'),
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
      appBar: AppBar(title: const Text('motionZ')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('newProject'),
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('New project'),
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
          : projects.isEmpty
          ? const _Empty()
          : GridView.builder(
              padding: const EdgeInsets.all(MzSpace.l),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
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
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.movie_creation_outlined,
          size: 56,
          color: MzColors.textMuted,
        ),
        SizedBox(height: MzSpace.m),
        Text('No projects yet', key: Key('noProjects')),
        SizedBox(height: MzSpace.xs),
        Text(
          'Tap “New project” to start.',
          style: TextStyle(color: MzColors.textMuted),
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
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate'),
                      ),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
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
