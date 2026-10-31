import 'dart:convert';
import 'dart:async';

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge.dart'
    show AnyhowException;

import '../../data/projects/editor_backend.dart';
import 'playback.dart';

/// Editor state: the engine's view of the project, the playhead, playback and autosave.
class EditorController extends ChangeNotifier {
  EditorController({
    required this.backend,
    required this.projectId,
    required this.playback,
    this.autosaveDelay = const Duration(milliseconds: 1500),
  });

  final EditorBackend backend;
  final String projectId;
  final Playback playback;
  final Duration autosaveDelay;

  ProjectView? view;
  String? error;
  int playheadMs = 0;
  bool playing = false;

  /// When on, property changes write keyframes at the playhead.
  bool autoKey = false;

  /// Timeline zoom.
  double pxPerSecond = 120;

  Timer? _autosave;
  Timer? _clock;

  List<ElementInfo> get elements => view?.elements ?? const [];
  List<ElementInfo> get selected => elements.where((e) => e.selected).toList();
  ElementInfo? get single => selected.length == 1 ? selected.first : null;
  int get durationMs => view?.durationMs ?? 0;
  double get fps => view?.fps ?? 30;

  /// The frame showing at `ms`, and the first millisecond of a frame.
  int frameAt(int ms) => (ms * fps / 1000).floor();
  int frameStart(int frame) => (frame * 1000 / fps).ceil();

  Future<void> open() => _run(() => backend.open(projectId));

  Future<void> close() async {
    _autosave?.cancel();
    _clock?.cancel();
    if (playing) playback.pause();
    try {
      await backend.close(projectId);
    } catch (e) {
      // Nothing is lost: the engine keeps the project open until it saves.
      error = e.toString();
    }
  }

  /// Edits the engine refused so far; the page shows each one once.
  int failures = 0;

  /// The engine's own words for a failure, without the bridge's wrapping.
  static String describeError(Object e) {
    final text = switch (e) {
      AnyhowException(:final message) => message,
      _ => e.toString().replaceFirst(RegExp(r'^\w*Exception: '), ''),
    };
    return text.split('\n').first.trim();
  }

  /// Runs an edit and shows its result; returns whether the engine accepted it.
  Future<bool> _run(
    Future<ProjectView> Function() op, {
    bool save = true,
  }) async {
    var ok = false;
    try {
      view = await op();
      error = null;
      ok = true;
      // The length follows the content (ADR-0023): an edit can end the project before the
      // playhead, which would leave new layers past the end and the preview wrapped to 0.
      if (durationMs > 0 && playheadMs >= durationMs) {
        playheadMs = frameStart(frameAt(durationMs - 1));
        playback.seek(playheadMs);
      }
      if (save) _scheduleSave();
    } catch (e) {
      error = describeError(e);
      failures++;
    }
    notifyListeners();
    return ok;
  }

  void _scheduleSave() {
    _autosave?.cancel();
    _autosave = Timer(autosaveDelay, () => backend.save());
  }

  /// Saves now (app going to the background).
  Future<void> flush() async {
    _autosave?.cancel();
    await backend.save();
  }

  // ------------------------------------------------------------ playback

  void togglePlay() => playing ? pause() : play();

  void play() {
    playback.play();
    playing = true;
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(milliseconds: 33), (_) {
      final t = playback.timeMs().round();
      // The engine always loops; without Loop, playback stops at the end instead.
      if (!loop && t < playheadMs) {
        pause();
        seek(durationMs);
        return;
      }
      playheadMs = t;
      notifyListeners();
    });
    notifyListeners();
  }

  void pause() {
    playback.pause();
    playing = false;
    _clock?.cancel();
    // The engine reports the time of the last frame it drew, which can lag the pause by a
    // frame; seeking to it makes the preview, the timecode and edits agree on one frame.
    seek(playback.timeMs().round());
  }

  /// Moves the playhead to the frame containing `ms`.
  void seek(int ms) {
    final clamped = ms.clamp(0, durationMs > 0 ? durationMs - 1 : 0);
    playheadMs = frameStart(frameAt(clamped));
    playback.seek(playheadMs);
    notifyListeners();
  }

  /// Whether playback starts over at the end (the control bar's Loop).
  bool loop = true;

  void toggleLoop() {
    loop = !loop;
    notifyListeners();
  }

  /// The nearest keyframe before (`dir` < 0) or after the playhead: the selected layers', or
  /// every layer's when none is selected. Null when there is none.
  int? keyframeNear(int dir) {
    final layers = selected.isEmpty ? elements : selected;
    int? best;
    for (final e in layers) {
      for (final k in e.keyframesMs) {
        final t = k.toInt();
        if (dir < 0 ? t < playheadMs : t > playheadMs) {
          if (best == null || (dir < 0 ? t > best : t < best)) best = t;
        }
      }
    }
    return best;
  }

  void stepKeyframe(int dir) {
    final t = keyframeNear(dir);
    if (t != null) seek(t);
  }

  /// Moves by whole frames. Stepping in milliseconds drifts: 33 ms at 30 fps lands back on
  /// the same frame every third step.
  void stepFrames(int n) => seek(frameStart(frameAt(playheadMs) + n));

  // ------------------------------------------------------------ selection and layers

  void select(List<String> ids) {
    try {
      view = backend.select(ids);
    } catch (e) {
      error = e.toString();
    }
    notifyListeners();
  }

  Future<void> addShape(String kind) =>
      _run(() => backend.addShape(kind, playheadMs));
  Future<void> addText([String text = 'Text']) =>
      _run(() => backend.addText(text, playheadMs));
  Future<bool> importMedia(String path, String name) =>
      _run(() => backend.importMedia(path, name, playheadMs));
  Future<void> deleteSelected() =>
      _run(() => backend.delete_(selected.map((e) => e.id).toList()));
  Future<void> duplicateSelected() =>
      _run(() => backend.duplicate_(selected.map((e) => e.id).toList()));

  // ------------------------------------------------------------ canvas guides

  /// The canvas rail's grid, snapping and safe areas.
  bool canvasGrid = false, canvasSnap = true, canvasSafe = false;

  /// Two fingers are zooming the canvas: one-finger layer drags pause.
  bool canvasPinching = false;

  void setCanvasGuides({bool? grid, bool? snap, bool? safe}) {
    canvasGrid = grid ?? canvasGrid;
    canvasSnap = snap ?? canvasSnap;
    canvasSafe = safe ?? canvasSafe;
    notifyListeners();
  }

  // ------------------------------------------------------------ selection tools

  /// Layers copied with Copy, kept for Paste in this or another project.
  static String? clipboard;

  /// A layer's look copied with Copy style.
  static Map<String, Object?>? styleClipboard;

  /// The style keys Paste style carries: the look, never the shape or the layout.
  static const styleKeys = [
    'fill',
    'stroke',
    'shadow',
    'glow',
    'borders',
    'font',
    'blend',
  ];

  void selectAll() => select([for (final e in elements) e.id]);

  Future<void> copySelected() async {
    final ids = [for (final e in selected) e.id];
    if (ids.isEmpty) return;
    try {
      clipboard = await backend.copyLayers(ids);
    } catch (e) {
      error = describeError(e);
    }
    notifyListeners();
  }

  Future<void> paste() async {
    final clip = clipboard;
    if (clip != null) await _run(() => backend.pasteLayers(clip, playheadMs));
  }

  void copyStyle() {
    final s = single == null ? null : styleOf(single!.id);
    if (s == null) return;
    styleClipboard = {
      for (final k in styleKeys)
        if (s.containsKey(k)) k: s[k],
    };
    notifyListeners();
  }

  Future<void> pasteStyle() async {
    final s = styleClipboard;
    if (s == null) return;
    for (final e in selected) {
      await setStyle(e.id, {
        for (final MapEntry(:key, :value) in s.entries)
          // A font only means something to text.
          if (key != 'font' || e.kind == 'text') key: value,
      });
    }
  }

  /// Saves the selected layers as a new element; returns its id, or null on failure.
  Future<String?> saveSelectedAsElement(String title) async {
    final ids = [for (final e in selected) e.id];
    if (ids.isEmpty) return null;
    try {
      return await backend.createElement(await backend.copyLayers(ids), title);
    } catch (e) {
      error = describeError(e);
      notifyListeners();
      return null;
    }
  }

  /// The selected layers' frames on the canvas at the playhead, as rectangles.
  Map<String, Rect> _bounds() => {
    for (final e in selected)
      if (backend.outline(e.id, playheadMs.toDouble()) case final o?
          when o.length >= 8)
        e.id: Rect.fromPoints(
          Offset(
            [o[0], o[2], o[4], o[6]].reduce(math.min),
            [o[1], o[3], o[5], o[7]].reduce(math.min),
          ),
          Offset(
            [o[0], o[2], o[4], o[6]].reduce(math.max),
            [o[1], o[3], o[5], o[7]].reduce(math.max),
          ),
        ),
  };

  /// Lines the selected layers up: `left`, `hcenter`, `right`, `top`, `vcenter` or `bottom`,
  /// against the selection's bounds or the canvas. One undo step.
  Future<void> align(String how, {bool toCanvas = false}) async {
    final b = _bounds();
    final v = view;
    if (b.isEmpty || v == null) return;
    final ref = toCanvas || b.length == 1
        ? Rect.fromLTWH(0, 0, v.width.toDouble(), v.height.toDouble())
        : b.values.reduce((a, c) => a.expandToInclude(c));
    for (final MapEntry(key: id, value: r) in b.entries) {
      final d = switch (how) {
        'left' => Offset(ref.left - r.left, 0),
        'hcenter' => Offset(ref.center.dx - r.center.dx, 0),
        'right' => Offset(ref.right - r.right, 0),
        'top' => Offset(0, ref.top - r.top),
        'vcenter' => Offset(0, ref.center.dy - r.center.dy),
        _ => Offset(0, ref.bottom - r.bottom),
      };
      await _nudge(id, d);
    }
    endGesture();
  }

  /// Spaces the selected layers' centres evenly between the outermost two.
  Future<void> distribute({bool vertical = false}) async {
    final b = _bounds().entries.toList()
      ..sort(
        (a, c) => vertical
            ? a.value.center.dy.compareTo(c.value.center.dy)
            : a.value.center.dx.compareTo(c.value.center.dx),
      );
    if (b.length < 3) return;
    final first = b.first.value.center, last = b.last.value.center;
    for (var i = 1; i < b.length - 1; i++) {
      final t = i / (b.length - 1);
      final want = Offset.lerp(first, last, t)!;
      final now = b[i].value.center;
      await _nudge(
        b[i].key,
        vertical ? Offset(0, want.dy - now.dy) : Offset(want.dx - now.dx, 0),
      );
    }
    endGesture();
  }

  Future<void> _nudge(String id, Offset d) async {
    final p = propsOf(id);
    if (p == null || d == Offset.zero) return;
    await setProperty(id, 'position', [p.x + d.dx, p.y + d.dy]);
  }

  /// Plays the selected clips one after another, in their current order in time.
  Future<void> lineUp() async {
    final clips = [...selected]..sort((a, b) => a.startMs.compareTo(b.startMs));
    if (clips.length < 2) return;
    var at = clips.first.endMs;
    for (final e in clips.skip(1)) {
      final d = at - e.startMs;
      if (d != 0) await moveBy([e.id], d);
      at += e.endMs - e.startMs;
    }
    endGesture();
  }

  /// Whether the playhead is inside clip `e`, where it can be split.
  bool playheadIn(ElementInfo e) =>
      playheadMs > e.startMs && playheadMs < e.endMs;

  /// Splits the picked clip at the playhead; both halves stay on its row and the right half
  /// is picked, ready for the next cut. False when the playhead is not inside it.
  Future<bool> splitSelected() async {
    final e = single;
    if (e == null || !playheadIn(e)) return false;
    final at = playheadMs;
    if (!await _run(() => backend.split(e.id, at))) return false;
    _pickRightHalf(e, at);
    return true;
  }

  void _pickRightHalf(ElementInfo e, int at) {
    final right = elements.where((x) => x.lane == e.lane && x.startMs == at);
    if (right.isNotEmpty) select([right.first.id]);
  }

  /// Splits every clip the playhead is inside (the ticked ones, when some are ticked);
  /// returns how many were split (each its own undo step).
  Future<int> splitAllHere() async {
    final at = playheadMs;
    final pool = selected.length > 1 ? selected : elements;
    final clips = [
      for (final e in pool)
        if (playheadIn(e)) e,
    ];
    var n = 0;
    for (final e in clips) {
      if (await _run(() => backend.split(e.id, at))) n++;
    }
    return n;
  }

  /// Cuts the picked (or ticked) clips at the playhead, keeping the part after it
  /// (`before`) or before it, as one undo step.
  Future<bool> cutAt({required bool before}) async {
    final clips = [
      for (final e in selected)
        if (playheadIn(e)) e,
    ];
    if (clips.isEmpty) return false;
    for (final e in clips) {
      await trim(e.id, start: before, atMs: playheadMs);
    }
    endGesture();
    return true;
  }

  /// Lines the ticked clips up in time: their starts with the earliest start (`'start'`), or
  /// their ends with the latest end (`'end'`), as one undo step.
  Future<void> alignTimes(String how) async {
    final clips = selected;
    if (clips.length < 2) return;
    final to = how == 'start'
        ? clips.map((e) => e.startMs).reduce(math.min)
        : clips.map((e) => e.endMs).reduce(math.max);
    for (final e in clips) {
      final d = to - (how == 'start' ? e.startMs : e.endMs);
      if (d != 0) await moveBy([e.id], d);
    }
    endGesture();
  }

  // ------------------------------------------------------------ layer order

  /// Moves a layer to `toIndex` in [elements] (bottom to top: the last one is in front).
  Future<void> moveLayer(String id, int toIndex) async {
    final from = elements.indexWhere((e) => e.id == id);
    final to = toIndex.clamp(0, elements.length - 1);
    if (from < 0 || from == to) return;
    await _run(() => backend.reorder(id, to));
  }

  /// One step towards the front (+1) or the back (-1).
  Future<void> stepLayer(String id, int by) =>
      moveLayer(id, elements.indexWhere((e) => e.id == id) + by);

  Future<void> layerToFront(String id) => moveLayer(id, elements.length - 1);
  Future<void> layerToBack(String id) => moveLayer(id, 0);

  Future<void> renameLayer(String id, String name) {
    final n = name.trim();
    if (n.isEmpty) return Future.value();
    return _run(() => backend.renameLayer(id, n));
  }

  /// Hidden layers stay on the timeline but are left out of preview and export.
  Future<void> setHidden(String id, bool hidden) =>
      _run(() => backend.setHidden(id, hidden));

  /// Counts undos and redos: fields holding their own copy of a value (text) reload then.
  int history = 0;

  Future<void> undo() => _run(() {
    history++;
    return backend.undo();
  });
  Future<void> redo() => _run(() {
    history++;
    return backend.redo();
  });

  // ------------------------------------------------------------ timeline gestures

  /// The timeline's header column shows layer names (wide) or just kind and eye.
  bool timelineNames = false;

  void toggleTimelineNames() {
    timelineNames = !timelineNames;
    notifyListeners();
  }

  Future<void> moveBy(List<String> ids, int deltaMs) =>
      _run(() => backend.move(ids, deltaMs, gesture: true));
  Future<void> trim(String id, {required bool start, required int atMs}) =>
      _run(() => backend.trim(id, start: start, atMs: atMs, gesture: true));

  void endGesture() => backend.endGesture();

  // ------------------------------------------------------------ properties

  ElementProps? propsOf(String id) {
    try {
      return backend.props(id, playheadMs);
    } catch (_) {
      return null;
    }
  }

  Future<void> setProperty(
    String id,
    String name,
    List<double> values, {
    bool gesture = true,
  }) => _run(
    () => backend.setProperty(
      id,
      name,
      values,
      playheadMs,
      animate: autoKey,
      gesture: gesture,
    ),
  );

  /// The properties the control bar's ◆ keys at once.
  static const keyedTogether = ['position', 'scale', 'rotation', 'opacity'];

  /// Whether the layer has a keyframe at the playhead.
  bool keyedHere(String id) => propsOf(id)?.keyedHere.isNotEmpty ?? false;

  /// The control bar's ◆: removes the layer's keyframes at the playhead, or keys its transform
  /// and opacity there.
  Future<void> toggleKeyHere(String id) async {
    final props = propsOf(id);
    if (props == null) return;
    if (props.keyedHere.isNotEmpty) {
      for (final name in props.keyedHere) {
        await toggleKeyframe(id, name, true);
      }
    } else {
      for (final name in keyedTogether) {
        await toggleKeyframe(id, name, false);
      }
    }
  }

  Future<void> toggleKeyframe(String id, String name, bool present) =>
      _run(() => backend.keyframe(id, name, playheadMs, add: !present));

  /// Moves a layer's keyframes at `fromMs` to `toMs` (a timeline drag, one undo step until
  /// [endGesture]).
  Future<bool> moveKeyframes(String id, int fromMs, int toMs) =>
      _run(() => backend.moveKeyframes(id, fromMs, toMs, gesture: true));

  /// Project settings: size, frame rate and background in one undo step; layers follow the
  /// frame as `reframe` says (`fit`, `fill` or `keep`).
  Future<void> setCanvas({
    required int width,
    required int height,
    required double fps,
    required int backgroundRgba,
    String reframe = 'fit',
  }) => _run(
    () => backend.setCanvas(
      width: width,
      height: height,
      fps: fps,
      backgroundRgba: backgroundRgba,
      reframe: reframe,
    ),
  );

  /// A property's keyframes on a layer with the easing into each (document JSON), in time
  /// order; empty when the property has none or cannot be read.
  List<({int atMs, Map<String, Object?> easing})> keyframesOf(
    String id,
    String name, {
    String? fx,
  }) {
    try {
      return [
        for (final k in backend.keyframes(id, name, fx: fx))
          (
            atMs: k.atMs,
            easing: (jsonDecode(k.easingJson) as Map).cast<String, Object?>(),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Sets the easing into `name`'s keyframe at `atMs`, or into all of its keyframes; with
  /// `fx`, `name` is that effect's parameter.
  Future<void> setEasing(
    String id,
    String name,
    int atMs,
    Map<String, Object?> easing, {
    String? fx,
    bool all = false,
    bool gesture = false,
  }) => _run(
    () => backend.setEasing(
      id,
      name,
      atMs,
      easing,
      fx: fx,
      all: all,
      gesture: gesture,
    ),
  );

  Future<void> setText(String id, String text) =>
      _run(() => backend.setText(id, text));

  // ------------------------------------------------------------ styles

  /// The layer's style in document JSON, or null when it cannot be read.
  Map<String, Object?>? styleOf(String id) {
    try {
      return backend.style(id);
    } catch (_) {
      return null;
    }
  }

  /// Applies a style patch (absent keys stay; null removes a decoration).
  Future<void> setStyle(
    String id,
    Map<String, Object?> patch, {
    bool gesture = false,
  }) => _run(() => backend.setStyle(id, patch, gesture: gesture));

  List<ShapeInfo> get shapeLibrary => backend.shapeLibrary();

  Future<void> addLibraryShape(String shapeId) =>
      _run(() => backend.addLibraryShape(shapeId, playheadMs));

  Future<void> changeShape(String id, String shapeId) =>
      _run(() => backend.changeShape(id, shapeId));

  /// Turns shape layer `id` into a path as it looks at the playhead.
  Future<void> shapeToPath(String id) =>
      _run(() => backend.shapeToPath(id, playheadMs.toDouble()));

  Future<void> addDrawing() => _run(() => backend.addDrawing(playheadMs));

  Future<void> addPath(Map<String, Object?> geometry) =>
      _run(() => backend.addPath(geometry, playheadMs));

  /// Appends a freehand stroke (document `BrushStroke` JSON) to a drawing layer.
  Future<void> addBrushStroke(String id, Map<String, Object?> stroke) =>
      _run(() => backend.addBrushStroke(id, stroke));

  // ------------------------------------------------------------ effects

  List<Map<String, Object?>> effectsOf(String id) {
    try {
      return backend.effectsOf(id, playheadMs);
    } catch (_) {
      return const [];
    }
  }

  Future<bool> addEffect(String id, String effectId) =>
      _run(() => backend.addEffect(id, effectId));

  Future<void> removeEffect(String id, String fx) =>
      _run(() => backend.removeEffect(id, fx));

  Future<void> moveEffect(String id, String fx, int to) =>
      _run(() => backend.moveEffect(id, fx, to));

  Future<void> setEffectEnabled(String id, String fx, bool on) =>
      _run(() => backend.setEffectEnabled(id, fx, on));

  Future<void> duplicateEffect(String id, String fx) =>
      _run(() => backend.duplicateEffect(id, fx));

  Future<void> soloEffect(String id, String fx) =>
      _run(() => backend.soloEffect(id, fx));

  Future<void> resetEffect(String id, String fx) =>
      _run(() => backend.resetEffect(id, fx));

  /// Effects copied with [copyEffects] (JSON), waiting to be pasted.
  String? copiedEffects;

  /// Copies the layer's effect `fx` (all its effects when null).
  void copyEffects(String id, [String? fx]) {
    copiedEffects = backend.copyEffects(id, [?fx]);
    notifyListeners();
  }

  /// Pastes copied effects onto the selected layers (or `ids`).
  Future<void> pasteEffects([List<String>? ids]) async {
    final json = copiedEffects;
    final to = ids ?? [for (final e in selected) e.id];
    if (json == null || to.isEmpty) return;
    await _run(() => backend.pasteEffects(to, json));
  }

  /// Sets an effect parameter at the playhead (keyframed when auto-key is on).
  Future<void> setEffectParam(
    String id,
    String fx,
    String name,
    Map<String, Object?> value, {
    bool gesture = false,
  }) => _run(
    () => backend.setEffectParam(
      id,
      fx,
      name,
      value,
      playheadMs,
      animate: autoKey,
      gesture: gesture,
    ),
  );

  Future<void> toggleEffectKeyframe(
    String id,
    String fx,
    String name,
    bool present,
  ) => _run(
    () => backend.effectKeyframe(id, fx, name, playheadMs, add: !present),
  );

  /// Replaces effect `fx`'s settings with one of its presets, in one undo step.
  Future<bool> applyEffectPreset(String id, String fx, String preset) =>
      _run(() => backend.applyEffectPreset(id, fx, preset));

  Future<void> setBlend(String id, String mode) =>
      _run(() => backend.setBlend(id, mode));

  Future<void> setClip(String id, bool clip) =>
      _run(() => backend.setClip(id, clip));

  /// Imports a `.cube` file and sets it on an effect's LUT parameter.
  Future<void> importLutInto(
    String id,
    String fx,
    String name,
    String path,
    String fileName,
  ) async {
    try {
      final lut = await backend.importLut(path, fileName);
      await setEffectParam(id, fx, name, {'type': 'lut', 'v': lut});
    } catch (e) {
      error = e.toString();
      notifyListeners();
    }
  }

  Future<void> addAdjustment() => _run(() => backend.addAdjustment(playheadMs));

  /// A property's expression (`null` when it has none).
  String? expressionOf(String id, String prop) {
    try {
      return backend.expression(id, prop);
    } catch (_) {
      return null;
    }
  }

  Future<void> setExpression(String id, String prop, String source) =>
      _run(() => backend.setExpression(id, prop, source));

  Future<void> setEffectExpression(
    String id,
    String fx,
    String name,
    String source,
  ) => _run(() => backend.setEffectExpression(id, fx, name, source));

  /// Adds `id` to the selection, or takes it out.
  void toggleSelected(String id) {
    final ids = selected.map((e) => e.id).toList();
    ids.contains(id) ? ids.remove(id) : ids.add(id);
    select(ids);
  }

  Future<void> groupSelected() =>
      _run(() => backend.group(selected.map((e) => e.id).toList()));

  Future<void> ungroup(String id) => _run(() => backend.ungroup(id));

  /// Inserts a copy of an element project at the playhead.
  Future<void> insertElement(String elementId) =>
      _run(() => backend.insertElement(elementId, playheadMs));

  Future<void> addCamera() => _run(() => backend.addCamera(playheadMs));

  Future<void> addNull() => _run(() => backend.addNull(playheadMs));

  Future<void> setParent(String id, String? parent) =>
      _run(() => backend.setParent(id, parent));

  Future<void> setShake(
    String id,
    double strength,
    double twist,
    double speed,
    double settle,
  ) => _run(() => backend.setShake(id, strength, twist, speed, settle));

  Future<void> setFollow(String id, String? path, {bool orient = true}) =>
      _run(() => backend.setFollow(id, path, orient: orient));

  Future<void> morphInto(String id, String? shape) =>
      _run(() => backend.morphInto(id, shape));

  void setAutoKey(bool on) {
    autoKey = on;
    notifyListeners();
  }

  /// Zooms the timeline so the whole project spans `width` px (half each side of the
  /// centred playhead).
  void fitTimeline(double width) {
    if (durationMs <= 0) return;
    pxPerSecond = ((width - 32) * 1000 / durationMs).clamp(10, 2000);
    notifyListeners();
  }

  void zoom(double factor) {
    pxPerSecond = (pxPerSecond * factor).clamp(10, 2000);
    notifyListeners();
  }

  /// Disposed: the editor has closed.
  bool closed = false;

  @override
  void dispose() {
    closed = true;
    _autosave?.cancel();
    _clock?.cancel();
    super.dispose();
  }
}
