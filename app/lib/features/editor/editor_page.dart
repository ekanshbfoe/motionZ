import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/fonts/font_manager.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../fonts/font_browser_page.dart';
import 'drawing/drawing_overlay.dart';
import '../preview/engine_preview.dart';
import 'editor_controller.dart';
import 'inspector.dart';
import 'playback.dart';
import 'timeline/timeline_layout.dart';
import 'timeline/timeline_view.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.backend,
    required this.projectId,
    this.playback = const EnginePlayback(),
    this.showPreview = true,
    this.fonts,
  });
  final EditorBackend backend;
  final String projectId;
  final Playback playback;

  /// Downloads Google fonts; without it the font picker is unavailable.
  final FontManager? fonts;

  /// Widget tests run without the native preview.
  final bool showPreview;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> with WidgetsBindingObserver {
  late final EditorController c = EditorController(
    backend: widget.backend,
    projectId: widget.projectId,
    playback: widget.playback,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.open().then((_) {
      // Google fonts this project uses but the device lacks.
      widget.fonts?.ensureProjectFonts();
    });
  }

  /// The drawing layer being drawn on, or null outside draw mode.
  String? _drawingId;
  final _brush = BrushSettings();

  Future<void> _startDrawing() async {
    var id = c.single?.kind == 'drawing' ? c.single!.id : null;
    if (id == null) {
      await c.addDrawing();
      id = c.single?.kind == 'drawing' ? c.single!.id : null;
    }
    if (mounted) setState(() => _drawingId = id);
  }

  Offset _sceneToDrawing(Offset scene) {
    final p = c.propsOf(_drawingId!);
    if (p == null) return scene;
    return sceneToLocal(
      scene,
      position: Offset(p.x, p.y),
      scaleX: p.scaleX,
      scaleY: p.scaleY,
      rotationDeg: p.rotation,
    );
  }

  void _shapePicker() {
    final shapes = c.shapeLibrary;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: GridView.count(
          key: const Key('shapePicker'),
          crossAxisCount: 4,
          shrinkWrap: true,
          padding: const EdgeInsets.all(MzSpace.m),
          children: [
            for (final sh in shapes)
              InkWell(
                key: Key('shape-${sh.id}'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.addLibraryShape(sh.id);
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.category_outlined),
                    const SizedBox(height: MzSpace.xs),
                    Text(
                      sh.label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFont() async {
    final fonts = widget.fonts;
    final e = c.single;
    if (fonts == null || e == null) return;
    final current = (c.styleOf(e.id)?['font'] as Map?)?['family'] as String?;
    final font = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(
        builder: (_) => FontBrowserPage(
          manager: fonts,
          backend: widget.backend,
          current: current,
        ),
      ),
    );
    if (font != null) await c.setStyle(e.id, {'font': font});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      c.flush();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.close();
    c.dispose();
    super.dispose();
  }

  Future<void> _addMedia() async {
    final files = await FilePicker.pickFiles(type: FileType.media);
    if (files.isEmpty) return;
    final f = files.first;
    var path = f.path;
    File? temp;
    if (path == null) {
      // A content URI: stream it to a temporary file the engine can read (it copies it into the media store).
      final dir = await getTemporaryDirectory();
      temp = File(
        '${dir.path}/import-${DateTime.now().microsecondsSinceEpoch}-${f.name}',
      );
      await f.xFile.saveTo(temp.path);
      path = temp.path;
    }
    try {
      await c.importMedia(path, f.name);
    } finally {
      if (temp != null && await temp.exists()) await temp.delete();
    }
  }

  void _addMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              key: const Key('add-media'),
              leading: const Icon(Icons.perm_media_outlined),
              title: const Text('Photo or video'),
              onTap: () {
                Navigator.pop(ctx);
                _addMedia();
              },
            ),
            ListTile(
              key: const Key('add-text'),
              leading: const Icon(Icons.title),
              title: const Text('Text'),
              onTap: () {
                Navigator.pop(ctx);
                c.addText();
              },
            ),
            ListTile(
              key: const Key('add-rectangle'),
              leading: const Icon(Icons.crop_square),
              title: const Text('Rectangle'),
              onTap: () {
                Navigator.pop(ctx);
                c.addShape('rectangle');
              },
            ),
            ListTile(
              key: const Key('add-rounded'),
              leading: const Icon(Icons.rounded_corner),
              title: const Text('Rounded rectangle'),
              onTap: () {
                Navigator.pop(ctx);
                c.addShape('rounded');
              },
            ),
            ListTile(
              key: const Key('add-ellipse'),
              leading: const Icon(Icons.circle_outlined),
              title: const Text('Ellipse'),
              onTap: () {
                Navigator.pop(ctx);
                c.addShape('ellipse');
              },
            ),
            ListTile(
              key: const Key('add-shapes'),
              leading: const Icon(Icons.category_outlined),
              title: const Text('More shapes'),
              onTap: () {
                Navigator.pop(ctx);
                _shapePicker();
              },
            ),
            ListTile(
              key: const Key('add-drawing'),
              leading: const Icon(Icons.brush_outlined),
              title: const Text('Drawing'),
              onTap: () {
                Navigator.pop(ctx);
                _startDrawing();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final v = c.view;
        return Scaffold(
          appBar: AppBar(
            title: Text(v?.title ?? ''),
            actions: [
              IconButton(
                key: const Key('undo'),
                tooltip: v?.undoLabel == null ? 'Undo' : 'Undo ${v!.undoLabel}',
                onPressed: v?.undoLabel == null ? null : c.undo,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                key: const Key('redo'),
                tooltip: 'Redo',
                onPressed: v?.redoLabel == null ? null : c.redo,
                icon: const Icon(Icons.redo),
              ),
            ],
          ),
          body: v == null
              ? Center(
                  child: c.error != null
                      ? Text(
                          c.error!,
                          style: const TextStyle(color: MzColors.danger),
                        )
                      : const CircularProgressIndicator(),
                )
              : Column(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Container(
                        color: Colors.black,
                        alignment: Alignment.center,
                        padding: const EdgeInsets.all(MzSpace.s),
                        child: AspectRatio(
                          aspectRatio: v.width / v.height,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (widget.showPreview)
                                EnginePreview(
                                  key: const Key('enginePreview'),
                                  aspectRatio: v.width / v.height,
                                )
                              else
                                const ColoredBox(color: MzColors.surfaceRaised),
                              if (_drawingId != null)
                                DrawingOverlay(
                                  sceneSize: Size(
                                    v.width.toDouble(),
                                    v.height.toDouble(),
                                  ),
                                  toLocal: _sceneToDrawing,
                                  settings: _brush,
                                  onStroke: (s) =>
                                      c.addBrushStroke(_drawingId!, s),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    _Transport(c: c),
                    Expanded(flex: 4, child: TimelineView(controller: c)),
                    SizedBox(
                      height: 210,
                      child: _drawingId != null
                          ? Align(
                              alignment: Alignment.topCenter,
                              child: DrawingToolbar(
                                settings: _brush,
                                onDone: () => setState(() => _drawingId = null),
                              ),
                            )
                          : Inspector(
                              controller: c,
                              onPickFont: widget.fonts == null
                                  ? null
                                  : _pickFont,
                            ),
                    ),
                    _ToolRail(
                      c: c,
                      onAdd: _addMenu,
                      onDraw: c.single?.kind == 'drawing' && _drawingId == null
                          ? _startDrawing
                          : null,
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.c});
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback onTap, {Key? key}) => IconButton(
      key: key,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
      padding: EdgeInsets.zero,
      icon: Icon(icon),
      onPressed: onTap,
    );
    return Container(
      color: MzColors.surfaceRaised,
      padding: const EdgeInsets.symmetric(horizontal: MzSpace.xs),
      child: Row(
        children: [
          btn(Icons.skip_previous, () => c.seek(0)),
          btn(Icons.chevron_left, () => c.stepFrames(-1)),
          btn(
            c.playing ? Icons.pause : Icons.play_arrow,
            c.togglePlay,
            key: const Key('play'),
          ),
          btn(Icons.chevron_right, () => c.stepFrames(1)),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${formatTime(c.playheadMs)} / ${formatTime(c.durationMs)}',
                key: const Key('timecode'),
                style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()],
                  color: MzColors.textMuted,
                ),
              ),
            ),
          ),
          btn(Icons.zoom_out, () => c.zoom(1 / 1.4)),
          btn(Icons.zoom_in, () => c.zoom(1.4)),
        ],
      ),
    );
  }
}

class _ToolRail extends StatelessWidget {
  const _ToolRail({required this.c, required this.onAdd, this.onDraw});
  final EditorController c;
  final VoidCallback onAdd;

  /// Enters draw mode on the selected drawing layer.
  final VoidCallback? onDraw;

  @override
  Widget build(BuildContext context) {
    final has = c.selected.isNotEmpty;
    Widget tool(String key, IconData icon, String label, VoidCallback? onTap) =>
        Expanded(
          child: InkWell(
            key: Key(key),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: MzSpace.s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    color: onTap == null ? MzColors.outline : MzColors.text,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: onTap == null
                          ? MzColors.outline
                          : MzColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    return SafeArea(
      top: false,
      child: Container(
        color: MzColors.surface,
        child: Row(
          children: [
            tool('tool-add', Icons.add_circle_outline, 'Add', onAdd),
            if (onDraw != null) tool('tool-draw', Icons.brush, 'Draw', onDraw),
            tool(
              'tool-split',
              Icons.content_cut,
              'Split',
              c.single == null ? null : c.splitSelected,
            ),
            tool(
              'tool-duplicate',
              Icons.copy_all_outlined,
              'Duplicate',
              has ? c.duplicateSelected : null,
            ),
            tool(
              'tool-delete',
              Icons.delete_outline,
              'Delete',
              has ? c.deleteSelected : null,
            ),
          ],
        ),
      ),
    );
  }
}
