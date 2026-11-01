import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/export/export_platform.dart';
import '../../data/fonts/font_manager.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/theme.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../export/export_page.dart';
import '../fonts/font_browser_page.dart';
import 'drawing/drawing_overlay.dart';
import 'effects/effect_browser_page.dart';
import '../../app/settings_scope.dart';
import '../../data/settings/app_settings.dart';
import 'project_settings_sheet.dart';
import 'selection_panel.dart';
import 'transform/transform_panel.dart';
import 'pen/pen_overlay.dart';
import '../preview/engine_preview.dart';
import 'editor_chrome.dart';
import 'canvas/canvas_zoom.dart';
import 'canvas/selection_overlay.dart';
import 'pickers/elements_sheet.dart';
import 'pickers/media_sheet.dart';
import 'pickers/shape_sheet.dart';
import 'dock.dart';
import 'editor_controller.dart';
import 'editor_toolbars.dart';
import 'tool_panels.dart';
import 'inspector.dart';
import 'playback.dart';
import 'timeline/timeline_layout.dart' show formatTimecode;
import 'timeline/timeline_tools.dart';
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
    this.onClosed,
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

  /// Called as the editor goes away with the save-and-close still running.
  final void Function(Future<void> closing)? onClosed;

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
    c.addListener(_showFailure);
    c.open().then((_) {
      // Google fonts this project uses but the device lacks.
      widget.fonts?.ensureProjectFonts();
    });
  }

  int _failuresShown = 0;

  /// An edit the engine refused says why, instead of doing nothing.
  void _showFailure() {
    if (c.failures == _failuresShown) return;
    _failuresShown = c.failures;
    final reason = c.error;
    if (!mounted || c.view == null || reason == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const Key('editFailed'),
          content: Text(context.l10n.editFailed(reason)),
        ),
      );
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

  /// Edit points: a shape that is not a path yet becomes one first.
  Future<void> _editPoints() async {
    final e = c.single;
    if (e == null || e.kind != 'shape') return;
    if (!_isPath(e)) await c.shapeToPath(e.id);
    if (mounted) _editPath();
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

  void _penChanged(List<PenPoint> points, bool closed, {bool gesture = false}) {
    _penClosed = closed;
    final id = _penEditing;
    if (id != null) {
      final maps = _layerMaps(id);
      if (maps != null) {
        // The pen edits the first outline; the others (a ring's hole, a picture's details)
        // stay as they are.
        final geometry = pathGeometry(points, closed, maps.$2);
        final old = c.styleOf(id)?['geometry'];
        final rest = old is Map && old['contours'] is List
            ? (old['contours'] as List).skip(1)
            : const [];
        c.setStyle(id, {
          'geometry': {
            ...geometry,
            'contours': [...geometry['contours'] as List, ...rest],
          },
        }, gesture: gesture);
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

  void _shapePicker() => ShapeSheet.show(context, c);

  bool _isPath(ElementInfo? e) {
    if (e == null || e.kind != 'shape') return false;
    final g = c.styleOf(e.id)?['geometry'];
    return g is Map && g['type'] == 'path';
  }

  Future<void> _addEffect() async {
    final e = c.single;
    if (e == null) return;
    // Browsing shows each effect live on the layer: one add, undone when the next is tried
    // or the sheet closes without Add. Previews run one after another, and only an add the
    // engine accepted is undone.
    var previewing = false;
    var queue = Future<void>.value();
    await EffectBrowser.show(
      context,
      backend: widget.backend,
      onPreview: (id) => queue = queue.then((_) async {
        if (previewing) {
          await c.undo();
          previewing = false;
        }
        if (id != null) previewing = await c.addEffect(e.id, id);
      }),
    );
  }

  Future<void> _pickFont() async {
    final fonts = widget.fonts;
    final e = c.single;
    if (fonts == null || e == null) return;
    final current = (c.styleOf(e.id)?['font'] as Map?)?['family'] as String?;
    final font = await showMzSheet<Map<String, Object?>>(
      context: context,
      initial: 0.8,
      builder: (_, scroll) => FontBrowserPage(
        manager: fonts,
        backend: widget.backend,
        current: current,
        scroll: scroll,
      ),
    );
    if (font != null) await c.setStyle(e.id, {'font': font});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      c.flush();
      if (_editing.isRunning) _saveEditTime();
    }
    if (state == AppLifecycleState.resumed) _editing.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settings = SettingsScope.maybeOf(context);
    // Effect names, settings and presets follow the app's language.
    c.backend.setEffectLanguage(Localizations.localeOf(context).languageCode);
  }

  @override
  void dispose() {
    _saveEditTime();
    WidgetsBinding.instance.removeObserver(this);
    widget.onClosed?.call(c.close());
    c.dispose();
    super.dispose();
  }

  Future<void> _addMedia() async {
    final source = await MediaSheet.show(context);
    if (source == null) return;
    final files = await FilePicker.pickFiles(
      type: source == 'photos' ? FileType.media : FileType.any,
    );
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
      final ok = await c.importMedia(path, f.name);
      // Animated GIFs are not played (decision D4): say so rather than surprise.
      if (ok && f.name.toLowerCase().endsWith('.gif') && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('gifAsStill'),
            content: Text(context.l10n.gifAsStill),
          ),
        );
      }
    } finally {
      if (temp != null && await temp.exists()) await temp.delete();
    }
  }

  Future<void> _addAudio() async {
    final files = await FilePicker.pickFiles(type: FileType.audio);
    if (files.isEmpty) return;
    final f = files.first;
    var path = f.path;
    if (path == null) {
      final dir = await getTemporaryDirectory();
      path =
          '${dir.path}/import-${DateTime.now().microsecondsSinceEpoch}-${f.name}';
      await f.xFile.saveTo(path);
    }
    await c.importMedia(path, f.name);
  }

  Future<void> _addElement() async {
    final pick = await ElementsSheet.show(
      context,
      backend: widget.backend,
      except: widget.projectId,
    );
    if (pick != null) await c.insertElement(pick);
  }

  /// The open inspector page (by tile id), or null for the dock's tiles.
  String? _page;

  /// The layer the dock shows; another selection closes the page, which may not exist for it.
  String? _pageLayer;

  /// The preview's share of the screen height (Editor v3): fixed, so it never jumps as
  /// panels open and close.
  static const previewShare = 0.38;

  /// A property panel's height over the timeline.
  static const _panelHeight = 324.0;

  /// The page is dragged up to show every section.
  bool _full = false;

  /// The text layer being typed into, or null outside text mode.
  String? _textId;

  /// What Cancel restores in text mode: the text before typing, or null for a layer added
  /// for it (Cancel then removes it).
  String? _textBefore;

  void _editText(ElementInfo e, {bool added = false}) => setState(() {
    _textId = e.id;
    _textBefore = added ? null : (e.text ?? '');
  });

  Future<void> _addText() async {
    await c.addText();
    final e = c.single;
    if (mounted && e?.kind == 'text') _editText(e!, added: true);
  }

  Future<void> _cancelText() async {
    final id = _textId;
    if (id == null) return;
    setState(() => _textId = null);
    final before = _textBefore;
    if (before == null) {
      c.select([id]);
      await c.deleteSelected();
    } else if (c.elements.where((e) => e.id == id).firstOrNull?.text !=
        before) {
      await c.setText(id, before);
    }
  }

  // Time spent editing this project, added to the settings when the editor closes or the
  // app goes to the background.
  final _editing = Stopwatch()..start();
  AppSettings? _settings;

  /// Select mode: tick boxes on the layer rows and the selection panel.
  bool _selecting = false;
  bool get _selectPanel => _selecting || c.selected.length > 1;

  void _saveEditTime() {
    _editing.stop();
    _settings?.addEditTime(widget.projectId, _editing.elapsedMilliseconds);
    _editing.reset();
  }

  Future<void> _openSettings() {
    final s = SettingsScope.maybeOf(context);
    return showProjectSettings(
      context,
      c,
      editedMs:
          (s?.editTimeMs(widget.projectId) ?? 0) + _editing.elapsedMilliseconds,
    );
  }

  void _snack(String text, {String? action, VoidCallback? onAction}) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text(text),
        // A snackbar with an action stays until dismissed unless told otherwise, covering
        // the bottom toolbar.
        persist: false,
        duration: const Duration(seconds: 3),
        action: action == null
            ? null
            : SnackBarAction(label: action, onPressed: onAction!),
      ),
    );
  }

  /// Off the clip, says why and offers to move the playhead into it.
  bool _offClip() {
    final e = c.single;
    if (e == null || c.playheadIn(e)) return false;
    final l = context.l10n;
    _snack(
      l.splitOffClip,
      action: l.goToClip,
      onAction: () => c.seek(e.startMs + (e.endMs - e.startMs) ~/ 2),
    );
    return true;
  }

  /// Split (quick bar, toolbar, the playhead's scissors): both halves stay on the row, the
  /// right one is picked, Undo is a tap away.
  Future<void> _split() async {
    if (_offClip()) return;
    final l = context.l10n;
    if (await c.splitSelected() && mounted) {
      _snack(l.splitDone, action: l.undo, onAction: c.undo);
    }
  }

  Future<void> _cut(bool before) async {
    if (_offClip()) return;
    await c.cutAt(before: before);
  }

  Future<void> _splitMenu() async {
    final picked = await showSplitMenu(context);
    if (!mounted) return;
    switch (picked) {
      case 'split-this':
        await _split();
      case 'split-all':
        await _splitAll();
      case 'split-before':
        await _cut(true);
      case 'split-after':
        await _cut(false);
    }
  }

  /// Splits every clip under the playhead (the ticked ones, when several are ticked).
  Future<void> _splitAll() async {
    final n = await c.splitAllHere();
    if (n == 0 || !mounted) return;
    final l = context.l10n;
    _snack(
      l.splitDoneMany(n),
      action: l.undo,
      onAction: () async {
        for (var i = 0; i < n; i++) {
          await c.undo();
        }
      },
    );
  }

  /// The one-time card pointing at the timeline tips.
  Widget? _tipsCard() {
    final s = SettingsScope.maybeOf(context);
    if (s == null || s.timelineTipsSeen || c.elements.isEmpty) return null;
    return TipsCard(
      onShow: () async {
        await showTimelineTips(context);
        s.setTimelineTipsSeen(true);
      },
      onClose: () => s.setTimelineTipsSeen(true),
    );
  }

  /// The panel over the timeline for the current mode, or null; never taller than `max`.
  Widget? _panel(BuildContext context, double max) {
    final e = c.single;
    if (e?.id != _pageLayer) {
      _pageLayer = e?.id;
      _page = null;
      _full = false;
    }
    final page = e == null ? null : _page;
    Widget fit(double h, Widget child) =>
        SizedBox(height: math.min(h, max), child: child);
    if (_pen != null) {
      return fit(
        152,
        PenPanel(
          editing: _penEditing != null,
          onUndoPoint: (_pen?.isEmpty ?? true)
              ? null
              : () => setState(() {
                  _pen!.removeLast();
                  _penClosed = false;
                }),
          onNudge: (_pen?.isEmpty ?? true)
              ? null
              : (d) {
                  final last = _pen!.last;
                  last.pos += d;
                  _penChanged(_pen!, _penClosed, gesture: true);
                },
          onNudgeEnd: c.endGesture,
        ),
      );
    }
    if (_drawingId != null) {
      return fit(152, DrawPanel(settings: _brush));
    }
    if (_textId != null && e?.id == _textId) {
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: max),
        child: SingleChildScrollView(
          child: TextPanel(
            key: ValueKey(_textId),
            c: c,
            id: _textId!,
            onPickFont: widget.fonts == null ? null : _pickFont,
          ),
        ),
      );
    }
    if (_selectPanel) {
      return fit(
        SelectionPanel.height,
        SelectionPanel(
          c: c,
          onSplitAll: _splitAll,
          onCut: (before) => c.cutAt(before: before),
          onClose: () {
            setState(() => _selecting = false);
            c.select(const []);
          },
        ),
      );
    }
    if (page != null && e != null) {
      final title = pagesFor(context, e)
          .firstWhere(
            (x) => x.$1 == page,
            orElse: () => (page, Icons.tune, page),
          )
          .$3;
      return fit(
        _full ? max : _panelHeight,
        InspectorPanel(
          c: c,
          title: _full ? e.name : title,
          full: _full,
          onFull: (v) => setState(() => _full = v),
          onBack: () => setState(() {
            _page = null;
            _full = false;
          }),
          child: Builder(
            builder: (context) {
              final inspector = Inspector(
                controller: c,
                page: _full ? null : page,
                showHeader: false,
                onPickFont: widget.fonts == null ? null : _pickFont,
                onAddEffect: _addEffect,
              );
              // Transform opens on the gesture tabs; its sliders are one of them.
              return page == 'transform' && !_full
                  ? TransformPanel(c: c, id: e.id, sliders: inspector)
                  : inspector;
            },
          ),
        ),
      );
    }
    return null;
  }

  /// The quick bar while one clip is picked and no panel is open.
  Widget? _quickBar() {
    final e = c.single;
    if (e == null || _textId != null || _pen != null || _drawingId != null) {
      return null;
    }
    final speed = e.kind == 'media' || e.kind == 'audio';
    return QuickBar(
      key: const Key('quickBar'),
      c: c,
      onSplit: _split,
      onSplitMenu: _splitMenu,
      onCut: _cut,
      onSpeed: speed ? () => setState(() => _page = 'speed') : null,
    );
  }

  /// The bottom toolbar: adding layers, or the selected layer's tools. None while a mode
  /// (pen, drawing, typing) has its own Done.
  Widget? _toolbar() {
    if (_pen != null || _drawingId != null) return null;
    if (_textId != null && c.single?.id == _textId) return null;
    if (c.selected.isNotEmpty) {
      return LayerToolbar(
        c: c,
        onSplit: _split,
        // The group is one layer: select mode has done its job.
        onGroup: () async {
          await c.groupSelected();
          if (mounted) setState(() => _selecting = false);
        },
        onOpenPage: (id) => setState(() => _page = id),
        onDraw: c.single?.kind == 'drawing' ? _startDrawing : null,
        onEditPath: c.single?.kind == 'shape' ? _editPoints : null,
        onChangeShape: c.single?.kind == 'shape'
            ? () => ShapeSheet.show(
                context,
                c,
                onPick: (id) => c.changeShape(c.single!.id, id),
              )
            : null,
      );
    }
    return AddToolbar(
      c: c,
      actions: AddActions(
        media: _addMedia,
        audio: _addAudio,
        shape: _shapePicker,
        draw: _startDrawing,
        pen: _startPen,
        elements: _addElement,
        text: _addText,
      ),
    );
  }

  /// The preview fills the screen, on dark, with its own play bar.
  bool _fullscreen = false;

  /// Keeps the engine preview's texture when it moves in and out of full screen.
  final _previewKey = GlobalKey();

  Widget _previewOf(ProjectView v) => widget.showPreview
      ? KeyedSubtree(
          key: _previewKey,
          child: EnginePreview(
            key: const Key('enginePreview'),
            aspectRatio: v.width / v.height,
          ),
        )
      : const ColoredBox(color: MzColors.surfaceRaised);

  Widget _fullscreenView(ProjectView v) {
    final l = context.l10n;
    return Theme(
      data: motionZTheme(),
      child: Builder(
        builder: (context) {
          final p = MzPalette.of(context);
          return Scaffold(
            key: const Key('fullscreenView'),
            backgroundColor: MzColors.stage,
            body: SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: EditorIconButton(
                      key: const Key('exitFullscreen'),
                      icon: Icons.fullscreen_exit,
                      tooltip: l.exitFullScreen,
                      onPressed: () => setState(() => _fullscreen = false),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: v.width / v.height,
                        child: _previewOf(v),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        EditorIconButton(
                          key: const Key('fullscreenPlay'),
                          icon: c.playing ? Icons.pause : Icons.play_arrow,
                          tooltip: c.playing ? l.pause : l.play,
                          onPressed: c.togglePlay,
                        ),
                        Expanded(
                          child: Slider(
                            key: const Key('fullscreenScrub'),
                            value: c.playheadMs
                                .clamp(0, math.max(c.durationMs, 1))
                                .toDouble(),
                            max: math.max(c.durationMs, 1).toDouble(),
                            onChangeStart: (_) {
                              if (c.playing) c.pause();
                            },
                            onChanged: (x) => c.seek(x.round()),
                          ),
                        ),
                        Text(
                          formatTimecode(c.playheadMs, c.fps, frames: false),
                          style: MzType.mono(size: 11, color: p.textMuted),
                        ),
                        EditorIconButton(
                          icon: c.loop
                              ? Icons.repeat_on_outlined
                              : Icons.repeat,
                          tooltip: c.loop ? l.loopOn : l.loopOff,
                          onPressed: c.toggleLoop,
                          color: c.loop ? p.accent : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Whether Back has a level to step out of before it leaves the editor (Editor v3): a mode,
  /// then an open panel, then the selection.
  bool get _canStepOut =>
      _pen != null ||
      _drawingId != null ||
      (_textId != null && c.single?.id == _textId) ||
      (_page != null && c.single != null) ||
      c.selected.isNotEmpty;

  void _stepOut() {
    if (_pen != null) {
      // A new path is cancelled; an edited one already has its changes.
      setState(() => _pen = null);
    } else if (_drawingId != null) {
      setState(() => _drawingId = null);
    } else if (_textId != null && c.single?.id == _textId) {
      setState(() => _textId = null);
    } else if (_page != null && c.single != null) {
      setState(() {
        _page = null;
        _full = false;
      });
    } else {
      c.select(const []);
    }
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
          projectId: widget.projectId,
          clips: c.elements,
          durationMs: c.durationMs,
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
        // Undo can remove the layer being drawn on: strokes would vanish into nothing.
        if (_drawingId != null && !c.elements.any((e) => e.id == _drawingId)) {
          _drawingId = null;
        }
        if (_fullscreen && v != null) {
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(() => _fullscreen = false);
            },
            child: _fullscreenView(v),
          );
        }
        return PopScope(
          canPop: !_canStepOut,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _stepOut();
          },
          child: Scaffold(
            appBar: _pen != null
                ? ModeBar(
                    mode: _penEditing != null
                        ? context.l10n.penEditMode
                        : context.l10n.penMode,
                    layer: _penEditing == null ? '' : (c.single?.name ?? ''),
                    onDone: _penDone,
                    onCancel: _penEditing != null
                        ? null
                        : () => setState(() => _pen = null),
                    doneKey: const Key('penDone'),
                    cancelKey: const Key('penCancel'),
                  )
                : _textId != null && c.single?.id == _textId
                ? ModeBar(
                    mode: context.l10n.textMode,
                    layer: c.single?.name ?? '',
                    onDone: () => setState(() => _textId = null),
                    onCancel: _cancelText,
                    doneKey: const Key('textDone'),
                    cancelKey: const Key('textCancel'),
                  )
                : _drawingId != null
                ? ModeBar(
                    mode: context.l10n.drawMode,
                    layer: c.single?.name ?? '',
                    onDone: () => setState(() => _drawingId = null),
                    doneKey: const Key('drawingDone'),
                  )
                : EditorTopBar(
                    title: v?.title ?? '',
                    // The top bar's close always leaves; Back steps out a level at a time.
                    onClose: () => Navigator.of(context).pop(),
                    onExport: v == null ? null : _export,
                    onSettings: v == null ? null : _openSettings,
                    onLayers: v == null
                        ? null
                        : () => showLayersMenu(
                            context,
                            c,
                            onSelectMode: () =>
                                setState(() => _selecting = true),
                          ),
                  ),
            body: v == null
                ? Center(
                    child: c.error != null
                        ? Text(
                            c.error!,
                            style: TextStyle(
                              color: MzPalette.of(context).danger,
                            ),
                          )
                        : const CircularProgressIndicator(),
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      final h = box.maxHeight;
                      // A fixed share of the screen, but never more than half the editor.
                      final preview = math.min(
                        MediaQuery.sizeOf(context).height * previewShare,
                        h * 0.5,
                      );
                      final toolbar = _toolbar();
                      final typing =
                          _textId != null &&
                          c.single?.id == _textId &&
                          MediaQuery.viewInsetsOf(context).bottom > 0;
                      return Column(
                        children: [
                          SizedBox(
                            height: preview,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  key: const Key('stage'),
                                  color: MzColors.stage,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.all(MzSpace.s),
                                  child: CanvasZoom(
                                    c: c,
                                    child: Center(
                                      child: AspectRatio(
                                        aspectRatio: v.width / v.height,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            _previewOf(v),
                                            if (c.canvasGrid || c.canvasSafe)
                                              IgnorePointer(
                                                child: CustomPaint(
                                                  painter: CanvasGuides(
                                                    grid: c.canvasGrid,
                                                    safe: c.canvasSafe,
                                                    color: MzColors.onImage,
                                                  ),
                                                ),
                                              ),
                                            if (_pen == null &&
                                                _drawingId == null)
                                              CanvasSelection(
                                                c: c,
                                                sceneSize: Size(
                                                  v.width.toDouble(),
                                                  v.height.toDouble(),
                                                ),
                                                onEdit: () {
                                                  final e = c.single;
                                                  if (e == null) return;
                                                  setState(() {
                                                    if (e.kind == 'text') {
                                                      _editText(e);
                                                    } else {
                                                      _page = pagesFor(
                                                        context,
                                                        e,
                                                      ).first.$1;
                                                    }
                                                  });
                                                },
                                              ),
                                            if (_pen != null)
                                              PenOverlay(
                                                key: ValueKey(
                                                  _penEditing ?? 'new',
                                                ),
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
                                                    c.addBrushStroke(
                                                      _drawingId!,
                                                      s,
                                                    ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: EditorIconButton(
                                    key: const Key('fullscreen'),
                                    icon: Icons.fullscreen,
                                    tooltip: context.l10n.fullScreen,
                                    onPressed: () => setState(() {
                                      _fullscreen = true;
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Typing: the keyboard takes the bottom, the text panel sits on it.
                          if (!typing) EditorControlBar(c: c),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, area) {
                                final panel = _panel(context, area.maxHeight);
                                final quick = panel == null
                                    ? _quickBar()
                                    : null;
                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: TimelineView(
                                        controller: c,
                                        onAddMedia: _addMedia,
                                        onAddAudio: _addAudio,
                                        selecting: _selectPanel,
                                        onSelectMode: () =>
                                            setState(() => _selecting = true),
                                        onSplit: _split,
                                        tips: _tipsCard(),
                                        coveredBottom: panel is SizedBox
                                            ? panel.height ?? 0
                                            : quick != null
                                            ? QuickBar.height
                                            : 0,
                                      ),
                                    ),
                                    if (quick != null)
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        height: QuickBar.height,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: MzPalette.of(context)
                                                .surface,
                                            border: Border(
                                              top: BorderSide(
                                                color: MzPalette.of(context)
                                                    .line,
                                              ),
                                            ),
                                          ),
                                          child: quick,
                                        ),
                                      ),
                                    if (panel != null)
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          key: const Key('panel'),
                                          decoration: BoxDecoration(
                                            color: MzPalette.of(context)
                                                .surface,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: MzRadius.l,
                                                ),
                                            border: Border(
                                              top: BorderSide(
                                                color: MzPalette.of(context)
                                                    .line,
                                              ),
                                            ),
                                          ),
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: MzAnimatedSize(
                                            duration: MzMotion.medium,
                                            curve: MzMotion.standard,
                                            alignment: Alignment.topCenter,
                                            child: panel,
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ),
                          Container(
                            key: const Key('dock'),
                            decoration: BoxDecoration(
                              color: MzPalette.of(context).surface,
                              border: Border(
                                top: BorderSide(
                                  color: MzPalette.of(context).line,
                                ),
                              ),
                            ),
                            child: SafeArea(
                              top: false,
                              child: toolbar == null
                                  ? const SizedBox(width: double.infinity)
                                  : SizedBox(
                                      height: editorToolbarHeight,
                                      child: toolbar,
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}
