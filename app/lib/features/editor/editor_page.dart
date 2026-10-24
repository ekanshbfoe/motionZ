import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/export/export_platform.dart';
import '../../data/fonts/font_manager.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../export/export_page.dart';
import '../fonts/font_browser_page.dart';
import 'drawing/drawing_overlay.dart';
import 'effects/effect_browser_page.dart';
import 'pen/pen_overlay.dart';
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
    this.exportPlatform,
    this.exportsDir,
    this.pendingExports,
  });
  final EditorBackend backend;
  final String projectId;
  final Playback playback;

  /// Downloads Google fonts; without it the font picker is unavailable.
  final FontManager? fonts;

  /// Widget tests run without the native preview.
  final bool showPreview;

  /// Encoders, the export notification, saving and sharing (the platform channel by default).
  final ExportPlatform? exportPlatform;

  /// Where exports are written (`exports/` in the cache by default).
  final Future<Directory> Function()? exportsDir;

  /// The interrupted export to offer for resuming (a file next to the exports by default).
  final PendingExports? pendingExports;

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

  /// Pen tool state: points in scene pixels, and the path layer being edited (null while
  /// drawing a new path). `_pen` is null outside pen mode.
  List<PenPoint>? _pen;
  bool _penClosed = false;
  String? _penEditing;

  Offset get _canvasCentre {
    final v = c.view!;
    return Offset(v.width / 2, v.height / 2);
  }

  void _startPen() => setState(() {
    _pen = [];
    _penClosed = false;
    _penEditing = null;
  });

  /// The selected layer's transform as point mappings (pen editing on moved or rotated paths).
  (Offset Function(Offset), Offset Function(Offset))? _layerMaps(String id) {
    final p = c.propsOf(id);
    if (p == null) return null;
    final pos = Offset(p.x, p.y);
    return (
      (Offset local) => localToScene(
        local,
        position: pos,
        scaleX: p.scaleX,
        scaleY: p.scaleY,
        rotationDeg: p.rotation,
      ),
      (Offset scene) => sceneToLocal(
        scene,
        position: pos,
        scaleX: p.scaleX,
        scaleY: p.scaleY,
        rotationDeg: p.rotation,
      ),
    );
  }

  void _editPath() {
    final e = c.single;
    final g = e == null ? null : c.styleOf(e.id)?['geometry'];
    final maps = e == null ? null : _layerMaps(e.id);
    if (g is! Map<String, Object?> || maps == null) return;
    final read = penPointsOf(g, maps.$1);
    if (read == null) return;
    setState(() {
      _pen = read.$1;
      _penClosed = read.$2;
      _penEditing = e!.id;
    });
  }

  void _penChanged(List<PenPoint> points, bool closed) {
    _penClosed = closed;
    final id = _penEditing;
    if (id != null) {
      final maps = _layerMaps(id);
      if (maps != null) {
        c.setStyle(id, {'geometry': pathGeometry(points, closed, maps.$2)});
      }
    }
    setState(() {});
  }

  Future<void> _penDone() async {
    final pts = _pen;
    if (_penEditing == null && pts != null && pts.length >= 2) {
      final centre = _canvasCentre;
      await c.addPath(pathGeometry(pts, _penClosed, (p) => p - centre));
    }
    if (mounted) setState(() => _pen = null);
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

  bool _isPath(ElementInfo? e) {
    if (e == null || e.kind != 'shape') return false;
    final g = c.styleOf(e.id)?['geometry'];
    return g is Map && g['type'] == 'path';
  }

  Future<void> _addEffect() async {
    final e = c.single;
    if (e == null) return;
    final effect = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => EffectBrowserPage(backend: widget.backend),
      ),
    );
    if (effect != null) await c.addEffect(e.id, effect);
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
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                key: const Key('add-adjustment'),
                leading: const Icon(Icons.tune),
                title: const Text('Adjustment layer'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.addAdjustment();
                },
              ),
              ListTile(
                key: const Key('add-pen'),
                leading: const Icon(Icons.gesture),
                title: const Text('Pen'),
                onTap: () {
                  Navigator.pop(ctx);
                  _startPen();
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
              ListTile(
                key: const Key('add-camera'),
                leading: const Icon(Icons.videocam_outlined),
                title: const Text('Camera (3D)'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.addCamera();
                },
              ),
              ListTile(
                key: const Key('add-null'),
                leading: const Icon(Icons.control_camera),
                title: const Text('Null object'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.addNull();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<Directory> _defaultExportsDir() async =>
      Directory('${(await getTemporaryDirectory()).path}/exports')
          .create(recursive: true);

  Future<void> _export() async {
    final v = c.view!;
    c.pause();
    await c.flush();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExportPage(
          backend: widget.backend,
          platform: widget.exportPlatform ?? MethodChannelExportPlatform(),
          title: v.title,
          width: v.width,
          height: v.height,
          fps: v.fps,
          playheadMs: c.playheadMs,
          exportsDir: widget.exportsDir ?? _defaultExportsDir,
          pending:
              widget.pendingExports ??
              FilePendingExports(widget.exportsDir ?? _defaultExportsDir),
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
              IconButton(
                key: const Key('export'),
                tooltip: 'Export',
                onPressed: v == null ? null : _export,
                icon: const Icon(Icons.file_upload_outlined),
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
                              if (_pen != null)
                                PenOverlay(
                                  key: ValueKey(_penEditing ?? 'new'),
                                  sceneSize: Size(
                                    v.width.toDouble(),
                                    v.height.toDouble(),
                                  ),
                                  points: _pen!,
                                  closed: _penClosed,
                                  onChanged: _penChanged,
                                ),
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
                      child: _pen != null
                          ? Align(
                              alignment: Alignment.topCenter,
                              child: PenToolbar(
                                editing: _penEditing != null,
                                onUndoPoint: (_pen?.isEmpty ?? true)
                                    ? null
                                    : () => setState(() {
                                        _pen!.removeLast();
                                        _penClosed = false;
                                      }),
                                onDone: _penDone,
                                onCancel: () => setState(() => _pen = null),
                              ),
                            )
                          : _drawingId != null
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
                              onAddEffect: _addEffect,
                            ),
                    ),
                    _ToolRail(
                      c: c,
                      onAdd: _addMenu,
                      onDraw: c.single?.kind == 'drawing' && _drawingId == null
                          ? _startDrawing
                          : null,
                      onEditPath: _pen == null && _isPath(c.single)
                          ? _editPath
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
  const _ToolRail({
    required this.c,
    required this.onAdd,
    this.onDraw,
    this.onEditPath,
  });
  final EditorController c;
  final VoidCallback onAdd;

  /// Edits the selected path's points with the pen tool.
  final VoidCallback? onEditPath;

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
            if (onEditPath != null)
              tool('tool-path', Icons.gesture, 'Points', onEditPath),
            tool(
              'tool-split',
              Icons.content_cut,
              'Split',
              c.single == null ? null : c.splitSelected,
            ),
            if (c.selected.length > 1)
              tool(
                'tool-group',
                Icons.layers_outlined,
                'Group',
                c.groupSelected,
              )
            else if (c.single?.kind == 'group')
              tool(
                'tool-ungroup',
                Icons.layers_clear_outlined,
                'Ungroup',
                () => c.ungroup(c.single!.id),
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
