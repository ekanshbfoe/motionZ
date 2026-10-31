import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show VoidCallback;

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show Int64List;
import 'package:motionz/data/export/export_platform.dart';
import 'package:motionz/data/projects/editor_backend.dart';
import 'package:motionz/src/rust/api/export.dart' as rust_export;
import 'package:motionz/src/rust/api/media.dart' show ExportSummary;
import 'package:motionz/features/editor/playback.dart';

class FakeElement {
  FakeElement(this.id, this.name, this.kind, this.start, this.end, {this.text});
  final String id;
  String name;
  final String kind;
  int start;
  int end;
  String? text;
  bool selected = false;
  bool hidden = false;
  double opacity = 1;
  double x = 500;
  double y = 500;
  final keyframes = <int>{};

  /// The timeline row shared with split pieces.
  String? lane;

  /// Values last set per property name.
  final values = <String, List<double>>{};

  /// Easing JSON into each keyframe, by `name@atMs`.
  final easings = <String, String>{};

  /// Style in document JSON, as the engine reports it.
  final style = <String, Object?>{};

  /// Expressions by property name.
  final expressions = <String, String>{};
  int strokes = 0;
}

class FakeProject {
  FakeProject(
    this.id,
    this.title,
    this.width,
    this.height,
    this.fps,
    this.durationMs,
  );
  final String id;
  String title;
  int width;
  int height;
  double fps;
  int backgroundRgba = 0x000000ff;
  final int durationMs;
  String kind = 'project';
  String? group;
  int openedAt = 0;
  int modifiedAt = 0;
  String? templateSource;
  String? templateFrom;
  int addedAt = 0;
  final elements = <FakeElement>[];
  final history = <List<FakeElement>>[];
}

/// In-memory stand-in for the engine.
class FakeBackend implements EditorBackend {
  final projects = <String, FakeProject>{};
  final calls = <String>[];
  FakeProject? open_;
  var _next = 0;

  String _id() => 'id-${_next++}';

  FakeProject get p => open_!;

  ProjectView _view() => ProjectView(
    revision: BigInt.from(p.history.length),
    title: p.title,
    width: p.width,
    height: p.height,
    fps: p.fps,
    backgroundRgba: p.backgroundRgba,
    // The length follows the content, as in the engine (ADR-0023).
    durationMs: p.elements.isEmpty
        ? p.durationMs
        : p.elements.map((e) => e.end).reduce(math.max),
    elements: [
      for (final e in p.elements)
        ElementInfo(
          id: e.id,
          name: e.name,
          kind: e.kind,
          startMs: e.start,
          endMs: e.end,
          hidden: e.hidden,
          locked: false,
          selected: e.selected,
          keyframesMs: Int64List.fromList(e.keyframes.toList()..sort()),
          mediaId: null,
          text: e.text,
          lane: e.lane ?? e.id,
        ),
    ],
    undoLabel: p.history.isEmpty ? null : 'Edit',
    redoLabel: null,
    dirty: p.history.isNotEmpty,
  );

  void _snapshot() => p.history.add([for (final e in p.elements) e]);

  @override
  Future<List<ProjectInfo>> list() async {
    lists++;
    if (listFails) throw Exception('storage unreadable');
    return _list();
  }

  /// How many times the library was read.
  var lists = 0;

  /// Makes reading the library fail.
  bool listFails = false;

  /// Holds `close` until completed, like a slow save.
  Completer<void>? closeGate;

  List<ProjectInfo> _list() => [
    for (final x in projects.values)
      ProjectInfo(
        id: x.id,
        title: x.title,
        width: x.width,
        height: x.height,
        fps: x.fps,
        durationMs: x.durationMs,
        modifiedAt: x.modifiedAt,
        elements: x.elements.length,
        kind: x.kind,
        group: x.group,
        openedAt: x.openedAt,
        sizeBytes: 1000 + 100 * x.elements.length,
        templateSource: x.templateSource,
        templateFrom: x.templateFrom,
        addedAt: x.addedAt,
      ),
  ];

  /// Packages written, by project id, and imports (each makes a project).
  final packages = <String, String>{};

  @override
  List<StarterInfo> starters() => const [
    StarterInfo(id: 'title', title: 'Title card', width: 1920, height: 1080),
    StarterInfo(id: 'story', title: 'Story', width: 1080, height: 1920),
  ];

  @override
  Future<String> createStarter(String starterId) async {
    calls.add('createStarter $starterId');
    if (listFails) throw Exception('storage unreadable');
    final s = starters().firstWhere((s) => s.id == starterId);
    return create(
      title: s.title,
      width: s.width,
      height: s.height,
      fps: 30,
      durationMs: 6000,
      backgroundRgba: 0,
    );
  }

  @override
  Future<void> exportPackage(String projectId, String outPath) async {
    calls.add('exportPackage $projectId');
    packages[projectId] = outPath;
  }

  @override
  Future<String> importPackage(String path) async {
    calls.add('importPackage $path');
    if (!path.endsWith('.mzp')) throw Exception('not a package');
    return create(
      title: 'Imported',
      width: 1080,
      height: 1080,
      fps: 30,
      durationMs: 3000,
      backgroundRgba: 0,
    );
  }

  @override
  Future<String> importTemplate(String path) async {
    calls.add('importTemplate $path');
    if (!path.endsWith('.mzp')) throw Exception('not a package');
    if (listFails) throw Exception('storage: No space left on device');
    final name = path
        .split('/')
        .last
        .replaceAll('.mzp', '')
        .replaceFirst(RegExp(r'^\d+-'), '');
    return _template(name, 'imported', null);
  }

  @override
  Future<String> saveAsTemplate(String projectId) async {
    calls.add('saveAsTemplate $projectId');
    final title = projects[projectId]!.title;
    return _template(title, 'saved', title);
  }

  Future<String> _template(String title, String source, String? from) async {
    final id = _id();
    projects[id] = FakeProject(id, title, 1080, 1920, 30, 8000)
      ..kind = 'template'
      ..templateSource = source
      ..templateFrom = from
      ..addedAt = DateTime.now().millisecondsSinceEpoch
      ..modifiedAt = _next;
    return id;
  }

  @override
  Future<String> useTemplate(String templateId) async {
    calls.add('useTemplate $templateId');
    final t = projects[templateId]!;
    return create(
      title: t.title,
      width: t.width,
      height: t.height,
      fps: t.fps,
      durationMs: t.durationMs,
      backgroundRgba: 0,
    );
  }

  @override
  Future<String> create({
    required String title,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required int backgroundRgba,
    String kind = 'project',
  }) async {
    calls.add(
      'create $title ${width}x$height ${fps.toInt()}'
      '${kind == 'project' ? '' : ' $kind'}',
    );
    final id = _id();
    projects[id] = FakeProject(id, title, width, height, fps, durationMs)
      ..kind = kind
      ..modifiedAt = _next;
    return id;
  }

  @override
  Future<void> delete(String id) async => projects.remove(id);

  /// Library groups, in creation order.
  final groupList = <GroupInfo>[];

  @override
  Future<List<GroupInfo>> groups() async => [...groupList];

  @override
  Future<GroupInfo> createGroup(String name) async {
    calls.add('createGroup $name');
    final g = GroupInfo(id: _id(), name: name.trim(), createdAt: _next);
    groupList.add(g);
    return g;
  }

  @override
  Future<void> renameGroup(String groupId, String name) async {
    calls.add('renameGroup $groupId $name');
    final i = groupList.indexWhere((g) => g.id == groupId);
    final old = groupList[i];
    groupList[i] = GroupInfo(id: old.id, name: name, createdAt: old.createdAt);
  }

  @override
  Future<void> deleteGroup(String groupId) async {
    calls.add('deleteGroup $groupId');
    groupList.removeWhere((g) => g.id == groupId);
    for (final p in projects.values) {
      if (p.group == groupId) p.group = null;
    }
  }

  @override
  Future<void> assignGroup(String projectId, String? groupId) async {
    calls.add('assignGroup $projectId $groupId');
    projects[projectId]!.group = groupId;
  }

  /// No covers in tests unless set: card thumbnails show their placeholder.
  String? thumbnailPath;
  var thumbnails = 0;

  @override
  Future<String> thumbnail(String projectId, int maxSide) async {
    thumbnails++;
    return thumbnailPath ?? (throw Exception('no thumbnails in tests'));
  }

  @override
  Future<String> duplicate(String id, String title) async => create(
    title: title,
    width: 100,
    height: 100,
    fps: 30,
    durationMs: 1000,
    backgroundRgba: 0,
  );

  @override
  Future<void> rename(String id, String title) async {
    if (listFails) throw Exception('storage unreadable');
    projects[id]!.title = title;
  }

  @override
  Future<ProjectView> open(String id) async {
    open_ = projects[id]?..openedAt = ++_next;
    return _view();
  }

  @override
  Future<void> close(String id) async {
    await closeGate?.future;
    calls.add('close');
  }

  @override
  Future<bool> save() async {
    calls.add('save');
    return true;
  }

  FakeElement _add(String name, String kind, int at, {String? text}) {
    _snapshot();
    for (final e in p.elements) {
      e.selected = false;
    }
    final e = FakeElement(_id(), name, kind, at, at + 3000, text: text)
      ..selected = true;
    p.elements.add(e);
    return e;
  }

  @override
  Future<ProjectView> addShape(String kind, int atMs) async {
    calls.add('addShape $kind $atMs');
    _add(kind, 'shape', atMs);
    return _view();
  }

  @override
  Future<ProjectView> addText(String text, int atMs) async {
    _add('Text', 'text', atMs, text: text);
    return _view();
  }

  @override
  Future<ProjectView> insertElement(String elementId, int atMs) async {
    calls.add('insertElement $elementId');
    _add(projects[elementId]!.title, 'group', atMs);
    return _view();
  }

  @override
  Future<ProjectView> importMedia(String path, String name, int atMs) async {
    _add(name, 'media', atMs).end = atMs + mediaMs;
    return _view();
  }

  /// How long imported media lasts.
  int mediaMs = 3000;

  @override
  ProjectView select(List<String> ids) {
    for (final e in p.elements) {
      e.selected = ids.contains(e.id);
    }
    return _view();
  }

  @override
  Future<ProjectView> delete_(List<String> ids) async {
    _snapshot();
    p.elements.removeWhere((e) => ids.contains(e.id));
    return _view();
  }

  @override
  Future<ProjectView> duplicate_(List<String> ids) async {
    for (final id in ids) {
      final e = p.elements.firstWhere((e) => e.id == id);
      _add('${e.name} copy', e.kind, e.start);
    }
    return _view();
  }

  @override
  Future<ProjectView> move(
    List<String> ids,
    int deltaMs, {
    bool gesture = false,
  }) async {
    calls.add('move $deltaMs');
    for (final e in p.elements.where((e) => ids.contains(e.id))) {
      e.start += deltaMs;
      e.end += deltaMs;
    }
    return _view();
  }

  @override
  Future<ProjectView> trim(
    String id, {
    required bool start,
    required int atMs,
    bool gesture = false,
  }) async {
    final e = p.elements.firstWhere((e) => e.id == id);
    start ? e.start = atMs : e.end = atMs;
    return _view();
  }

  @override
  Future<ProjectView> split(String id, int atMs) async {
    calls.add('split $atMs');
    final e = p.elements.firstWhere((e) => e.id == id);
    final r = _add('${e.name} 2', e.kind, atMs)..end = e.end;
    e.end = atMs;
    r.selected = true;
    // Like the engine: right above the original, on its row.
    p.elements
      ..remove(r)
      ..insert(p.elements.indexOf(e) + 1, r);
    e.lane ??= e.id;
    r.lane = e.lane;
    return _view();
  }

  @override
  Future<ProjectView> reorder(String id, int toIndex) async {
    calls.add('reorder $id $toIndex');
    _snapshot();
    final e = p.elements.firstWhere((e) => e.id == id);
    p.elements.remove(e);
    p.elements.insert(toIndex.clamp(0, p.elements.length), e);
    return _view();
  }

  @override
  Future<ProjectView> renameLayer(String id, String name) async {
    calls.add('renameLayer $name');
    _snapshot();
    p.elements.firstWhere((e) => e.id == id).name = name;
    return _view();
  }

  @override
  Future<ProjectView> setHidden(String id, bool hidden) async {
    calls.add('setHidden $hidden');
    _snapshot();
    p.elements.firstWhere((e) => e.id == id).hidden = hidden;
    return _view();
  }

  @override
  Future<ProjectView> setText(String id, String text) async {
    p.elements.firstWhere((e) => e.id == id).text = text;
    return _view();
  }

  @override
  Future<ProjectView> setProperty(
    String id,
    String name,
    List<double> values,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  }) async {
    calls.add(
      'set $name ${values.map((v) => v.toStringAsFixed(2)).join(',')}${animate ? ' key' : ''}',
    );
    final e = p.elements.firstWhere((e) => e.id == id);
    if (name == 'opacity') e.opacity = values.first;
    if (name == 'position') {
      e.x = values[0];
      e.y = values[1];
    }
    e.values[name] = values;
    if (animate) e.keyframes.add(atMs);
    return _view();
  }

  /// Effect parameters' keyframes, by `fx/name`.
  final effectKeys = <String, Set<int>>{};

  @override
  List<KeyframeEasing> keyframes(String id, String name, {String? fx}) {
    final e = p.elements.firstWhere((e) => e.id == id);
    final key = fx == null ? name : '$fx/$name';
    final times = fx == null ? e.keyframes : (effectKeys[key] ?? <int>{});
    return [
      for (final at in times.toList()..sort())
        KeyframeEasing(
          atMs: at,
          easingJson: e.easings['$key@$at'] ?? '{"type":"linear"}',
        ),
    ];
  }

  @override
  List<double> sampleEasing(Map<String, Object?> easing, int n) => [
    for (var i = 0; i < n; i++)
      switch (easing['type']) {
        'hold' => i == n - 1 ? 1.0 : 0.0,
        'steps' =>
          (i / (n - 1) * ((easing['count'] as num?) ?? 4)).floor() /
              ((easing['count'] as num?) ?? 4),
        // A Bézier sampled along its parameter: close enough to draw.
        'cubicBezier' => () {
          final t = i / (n - 1), u = 1 - t;
          final y1 = (easing['y1'] as num).toDouble();
          final y2 = (easing['y2'] as num).toDouble();
          return 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t;
        }(),
        'bounce' => () {
          final t = i / (n - 1);
          return 1 - (math.cos(t * math.pi * 3.5)).abs() * (1 - t);
        }(),
        _ => i / (n - 1),
      },
  ];

  @override
  Map<String, Object?> reversedEasing(Map<String, Object?> easing) =>
      easing['type'] == 'cubicBezier'
      ? {
          'type': 'cubicBezier',
          'x1': 1 - (easing['x2'] as num),
          'y1': 1 - (easing['y2'] as num),
          'x2': 1 - (easing['x1'] as num),
          'y2': 1 - (easing['y1'] as num),
        }
      : {'type': 'reverse', 'base': easing};

  @override
  Future<List<double>> clipWaveform(String id, int count) async => [
    for (var i = 0; i < count; i++) 0.2 + 0.7 * ((i * 7) % 10) / 10,
  ];

  /// No video decoder on the host, as with the engine there.
  @override
  Future<List<Uint8List>> clipFilmstrip(
    String id,
    int count,
    int width,
    int height,
  ) async => const [];

  @override
  Future<String> copyLayers(List<String> ids) async {
    calls.add('copy ${ids.length}');
    return jsonEncode(ids);
  }

  @override
  Future<ProjectView> pasteLayers(String clip, int atMs) async {
    final ids = (jsonDecode(clip) as List).cast<String>();
    calls.add('paste ${ids.length} $atMs');
    _snapshot();
    for (final e in p.elements) {
      e.selected = false;
    }
    for (final id in ids) {
      final src = p.elements.firstWhere((e) => e.id == id);
      _add('${src.name} copy', src.kind, atMs).selected = true;
    }
    return _view();
  }

  @override
  Future<String> createElement(String clip, String title) async {
    calls.add('element $title');
    return 'el-$title';
  }

  @override
  Future<ProjectView> setCanvas({
    required int width,
    required int height,
    required double fps,
    required int backgroundRgba,
    required String reframe,
  }) async {
    calls.add('canvas $width×$height ${fps.round()} $backgroundRgba $reframe');
    p.history.add([for (final e in p.elements) e]);
    p
      ..width = width
      ..height = height
      ..fps = fps
      ..backgroundRgba = backgroundRgba;
    return _view();
  }

  @override
  Future<ProjectView> setEasing(
    String id,
    String name,
    int atMs,
    Map<String, Object?> easing, {
    String? fx,
    bool all = false,
    bool gesture = false,
  }) async {
    final json = jsonEncode(easing);
    final key = fx == null ? name : '$fx/$name';
    calls.add('easing $key $atMs $json${all ? ' all' : ''}');
    final e = p.elements.firstWhere((e) => e.id == id);
    final times = fx == null ? e.keyframes : effectKeys[key] ?? <int>{};
    for (final at in all ? times : {atMs}) {
      e.easings['$key@$at'] = json;
    }
    return _view();
  }

  @override
  Future<ProjectView> keyframe(
    String id,
    String name,
    int atMs, {
    required bool add,
  }) async {
    final e = p.elements.firstWhere((e) => e.id == id);
    add ? e.keyframes.add(atMs) : e.keyframes.remove(atMs);
    return _view();
  }

  @override
  Future<ProjectView> moveKeyframes(
    String id,
    int fromMs,
    int toMs, {
    bool gesture = false,
  }) async {
    calls.add('moveKeyframes $fromMs->$toMs');
    final e = p.elements.firstWhere((e) => e.id == id);
    if (!e.keyframes.remove(fromMs)) throw StateError('no keyframe here');
    e.keyframes.add(toMs);
    return _view();
  }

  @override
  Future<ProjectView> undo() async {
    calls.add('undo');
    if (p.history.isNotEmpty) {
      final last = p.history.removeLast();
      p.elements
        ..clear()
        ..addAll(last);
    }
    return _view();
  }

  @override
  Future<ProjectView> redo() async => _view();

  @override
  void endGesture() => calls.add('endGesture');

  /// A 200×200 box around the layer's position (nothing for cameras and nulls).
  @override
  /// A star's `inner` dot sits 40 px right of the layer; dragging it sets `inner` to the
  /// distance from the layer's centre over 100.
  @override
  List<ShapeHandleInfo> shapeHandles(String id, double atMs) {
    final e = p.elements.firstWhere((x) => x.id == id);
    final g = e.style['geometry'] as Map<String, Object?>?;
    if (g?['shape'] != 'star') return const [];
    return [ShapeHandleInfo(param: 'inner', x: e.x + 40, y: e.y)];
  }

  @override
  double? shapeHandleValue(
    String id,
    String param,
    double x,
    double y,
    double atMs,
  ) {
    final e = p.elements.firstWhere((x) => x.id == id);
    calls.add('handle $param');
    final (dx, dy) = (x - e.x, y - e.y);
    return math.sqrt(dx * dx + dy * dy) / 100;
  }

  @override
  List<double>? outline(String id, double atMs) {
    final e = p.elements.firstWhere((x) => x.id == id);
    if (e.kind == 'camera' || e.kind == 'null') return null;
    return [
      e.x - 100,
      e.y - 100,
      e.x + 100,
      e.y - 100,
      e.x + 100,
      e.y + 100,
      e.x - 100,
      e.y + 100,
    ];
  }

  @override
  ElementProps props(String id, int atMs) {
    final e = p.elements.firstWhere((e) => e.id == id);
    return ElementProps(
      x: e.x,
      y: e.y,
      scaleX: e.values['scale']?[0] ?? 1,
      scaleY: e.values['scale']?[1] ?? 1,
      rotation: e.values['rotation']?.first ?? 0,
      opacity: e.opacity,
      fillRgba: Float32List.fromList([1, 1, 1, 1]),
      textSize: e.kind == 'text' ? 64 : null,
      volume: null,
      strokeWidth: e.style['stroke'] == null ? null : 4,
      strokeRgba: e.style['stroke'] == null
          ? null
          : Float32List.fromList([1, 1, 1, 1]),
      trim: null,
      letterSpacing: e.kind == 'text' ? 0 : null,
      lineSpacing: e.kind == 'text' ? 1.2 : null,
      cornerRadius: e.kind == 'shape' ? 0 : null,
      shadowBlur: e.style['shadow'] == null ? null : 16,
      shadowRgba: e.style['shadow'] == null
          ? null
          : Float32List.fromList([0, 0, 0, 0.5]),
      shadowOffset: e.style['shadow'] == null
          ? null
          : Float32List.fromList([0, 8]),
      glowRadius: e.style['glow'] == null ? null : 12,
      glowIntensity: e.style['glow'] == null ? null : 1,
      glowRgba: e.style['glow'] == null
          ? null
          : Float32List.fromList([1, 1, 1, 1]),
      depth: e.values['depth']?.first ?? 0,
      tilt: Float32List.fromList(e.values['tilt'] ?? [0, 0]),
      skew: Float32List.fromList(e.values['skew'] ?? [0, 0]),
      fov: e.kind == 'camera' ? 60 : null,
      timeRemap: (e.style['timing'] as Map?)?['remap'] == null ? null : 0,
      morph: e.style['morphTo'] == null ? null : 0,
      follow: e.style['follow'] == null ? null : 0,
      keyedHere: e.keyframes.contains(atMs) ? ['position'] : [],
      expressions: [for (final MapEntry(:key) in e.expressions.entries) key],
      animated: e.keyframes.isEmpty ? [] : ['position'],
    );
  }

  /// Style patches in order, as sent.
  final patches = <Map<String, Object?>>[];
  var families = <FontFamily>[
    const FontFamily(
      name: 'Inter',
      source: 'bundled',
      minWeight: 100,
      maxWeight: 900,
      hasItalic: false,
    ),
  ];
  var needs = <FontNeed>[];

  @override
  Map<String, Object?> style(String id) {
    final e = p.elements.firstWhere((e) => e.id == id);
    return {
      'kind': e.kind,
      if (e.kind == 'drawing') 'drawingStrokes': e.strokes,
      'borders': <Object?>[],
      ...e.style,
    };
  }

  @override
  Future<ProjectView> setStyle(
    String id,
    Map<String, Object?> patch, {
    bool gesture = false,
  }) async {
    calls.add('setStyle ${patch.keys.join(',')}${gesture ? ' gesture' : ''}');
    patches.add(patch);
    final e = p.elements.firstWhere((e) => e.id == id);
    for (final MapEntry(:key, :value) in patch.entries) {
      if (value == null) {
        e.style.remove(key);
      } else {
        e.style[key] = value;
      }
    }
    return _view();
  }

  @override
  List<ShapeInfo> shapeLibrary() => const [
    ShapeInfo(
      id: 'star',
      label: 'Star',
      group: 'basic',
      keywords: '',
      aspect: 1,
      open: false,
      params: [
        ShapeParamInfo(name: 'points', defaultValue: 5, min: 3, max: 12),
        ShapeParamInfo(name: 'inner', defaultValue: 0.45, min: 0.05, max: 1),
      ],
    ),
    ShapeInfo(
      id: 'heart',
      label: 'Heart',
      group: 'basic',
      keywords: 'love',
      aspect: 1,
      open: false,
      params: [],
    ),
    ShapeInfo(
      id: 'rocket',
      label: 'Rocket',
      group: 'objects',
      keywords: 'space launch',
      aspect: 1,
      open: false,
      params: [],
    ),
  ];

  @override
  List<String> shapeGroups() => const [
    'basic',
    'arrows',
    'callouts',
    'symbols',
    'nature',
    'objects',
    'people',
    'decor',
  ];

  /// Every shape is a box.
  @override
  List<double> shapeOutline(String id, double width, double height) => [
    0, -width / 2, -height / 2, //
    1, width / 2, -height / 2,
    1, width / 2, height / 2,
    1, -width / 2, height / 2,
    4,
  ];

  @override
  Future<ProjectView> changeShape(String id, String shapeId) async {
    calls.add('changeShape $id $shapeId');
    p.elements.firstWhere((e) => e.id == id).style['geometry'] = {
      'type': 'parametric',
      'shape': shapeId,
      'params': <String, Object?>{},
    };
    return _view();
  }

  /// Every shape becomes a 100 px square with a second contour (a hole) behind it.
  @override
  Future<ProjectView> shapeToPath(String id, double atMs) async {
    calls.add('shapeToPath $id');
    Map<String, Object?> pt(double x, double y) => {
      'pos': {
        'value': {'x': x, 'y': y},
      },
    };
    p.elements.firstWhere((e) => e.id == id).style['geometry'] = {
      'type': 'path',
      'contours': [
        {
          'closed': true,
          'hole': false,
          'points': [pt(-50, -50), pt(50, -50), pt(50, 50), pt(-50, 50)],
        },
        {
          'closed': true,
          'hole': false,
          'points': [pt(-10, -10), pt(-10, 10), pt(10, 10), pt(10, -10)],
        },
      ],
    };
    return _view();
  }

  @override
  Future<ProjectView> addLibraryShape(String shapeId, int atMs) async {
    calls.add('addLibraryShape $shapeId');
    _add(shapeId, 'shape', atMs);
    p.elements.last.style['geometry'] = {
      'type': 'parametric',
      'shape': shapeId,
      'params': <String, Object?>{},
    };
    return _view();
  }

  @override
  Future<ProjectView> addPath(Map<String, Object?> geometry, int atMs) async {
    final contour = (geometry['contours'] as List).first as Map;
    calls.add(
      'addPath ${(contour['points'] as List).length} ${contour['closed']}',
    );
    _add('Path', 'shape', atMs);
    p.elements.last.style['geometry'] = geometry;
    return _view();
  }

  @override
  Future<ProjectView> addDrawing(int atMs) async {
    calls.add('addDrawing');
    _add('Drawing', 'drawing', atMs);
    return _view();
  }

  @override
  Future<ProjectView> addBrushStroke(
    String id,
    Map<String, Object?> stroke,
  ) async {
    calls.add('addBrushStroke ${(stroke['points'] as List).length}');
    p.elements.firstWhere((e) => e.id == id).strokes++;
    return _view();
  }

  @override
  Future<List<String>> importFont(String path, String name) async {
    calls.add('importFont $name');
    return ['Fake Sans'];
  }

  @override
  List<FontFamily> fontFamilies() => families;

  @override
  Future<List<String>> registerFontFile(String path, String source) async {
    calls.add('registerFontFile $source');
    return [path.split('/').last.split('-').first];
  }

  @override
  List<FontNeed> fontsNeeded() => needs;

  /// Effect stacks per element: `{id, effect, name, enabled, params}` maps.
  final effects = <String, List<Map<String, Object?>>>{};
  var _fx = 0;

  @override
  List<Map<String, Object?>> effectsLibrary() => const [
    {'id': 'blur.gaussian', 'name': 'Gaussian Blur', 'category': 'Blur'},
    {'id': 'color.invert', 'name': 'Invert', 'category': 'Colour'},
    {'id': 'distort.wave', 'name': 'Wave', 'category': 'Distort'},
  ];

  static List<Map<String, Object?>> _params(String effectId) =>
      switch (effectId) {
        'blur.gaussian' => [
          {
            'name': 'radius',
            'label': 'Radius',
            'kind': 'float',
            'value': {'type': 'float', 'v': 12.0},
            'min': 0.0,
            'max': 200.0,
            'unit': 'px',
            'keyframeable': true,
            'keyedHere': false,
            'animated': false,
          },
        ],
        'distort.wave' => [
          {
            'name': 'direction',
            'label': 'Direction',
            'kind': 'choice',
            'value': {'type': 'choice', 'v': 'horizontal'},
            'options': ['horizontal', 'vertical'],
            'keyframeable': false,
            'keyedHere': false,
            'animated': false,
          },
        ],
        _ => [],
      };

  @override
  List<Map<String, Object?>> effectsOf(String id, int atMs) =>
      effects[id] ?? [];

  /// Effects the engine refuses to add, as it does on layers that cannot have them.
  final refusedEffects = <String>{};

  @override
  Future<ProjectView> addEffect(String id, String effectId) async {
    calls.add('addEffect $effectId');
    if (refusedEffects.contains(effectId)) throw Exception('refused');
    final name = effectsLibrary().firstWhere(
      (e) => e['id'] == effectId,
    )['name'];
    (effects[id] ??= []).add({
      'id': 'fx-${_fx++}',
      'effect': effectId,
      'name': name,
      'category': '',
      'enabled': true,
      'unknown': false,
      'params': _params(effectId),
    });
    return _view();
  }

  @override
  Future<ProjectView> removeEffect(String id, String fx) async {
    calls.add('removeEffect');
    effects[id]?.removeWhere((e) => e['id'] == fx);
    return _view();
  }

  @override
  Future<ProjectView> duplicateEffect(String id, String fx) async {
    calls.add('duplicateEffect');
    final list = effects[id]!;
    final i = list.indexWhere((e) => e['id'] == fx);
    list.insert(i + 1, {...list[i], 'id': 'fx-${_fx++}'});
    return _view();
  }

  @override
  Future<ProjectView> soloEffect(String id, String fx) async {
    calls.add('soloEffect');
    final list = effects[id]!;
    final alone = list.every((e) => (e['enabled'] == true) == (e['id'] == fx));
    for (final (i, e) in list.indexed) {
      list[i] = {...e, 'enabled': alone || e['id'] == fx};
    }
    return _view();
  }

  @override
  Future<ProjectView> resetEffect(String id, String fx) async {
    calls.add('resetEffect');
    return _view();
  }

  @override
  String copyEffects(String id, List<String> fx) => jsonEncode([
    for (final e in effects[id] ?? const <Map<String, Object?>>[])
      if (fx.isEmpty || fx.contains(e['id'])) e,
  ]);

  @override
  Future<ProjectView> pasteEffects(List<String> ids, String json) async {
    calls.add('pasteEffects ${ids.length}');
    for (final id in ids) {
      for (final e in (jsonDecode(json) as List).cast<Map<String, Object?>>()) {
        (effects[id] ??= []).add({...e, 'id': 'fx-${_fx++}'});
      }
    }
    return _view();
  }

  @override
  Future<ProjectView> moveEffect(String id, String fx, int to) async {
    calls.add('moveEffect $to');
    final list = effects[id]!;
    final e = list.firstWhere((e) => e['id'] == fx);
    list.remove(e);
    list.insert(to.clamp(0, list.length), e);
    return _view();
  }

  @override
  Future<ProjectView> setEffectEnabled(
    String id,
    String fx,
    bool enabled,
  ) async {
    calls.add('setEffectEnabled $enabled');
    effects[id]!.firstWhere((e) => e['id'] == fx)['enabled'] = enabled;
    return _view();
  }

  @override
  Future<ProjectView> setEffectParam(
    String id,
    String fx,
    String name,
    Map<String, Object?> value,
    int atMs, {
    bool animate = false,
    bool gesture = false,
  }) async {
    calls.add('setEffectParam $name ${value['type']} ${value['v']}');
    final params =
        (effects[id]!.firstWhere((e) => e['id'] == fx)['params'] as List)
            .cast<Map<String, Object?>>();
    params.firstWhere((p) => p['name'] == name)['value'] = value;
    return _view();
  }

  @override
  Future<ProjectView> effectKeyframe(
    String id,
    String fx,
    String name,
    int atMs, {
    required bool add,
  }) async {
    calls.add('effectKeyframe $name $add');
    final keys = effectKeys.putIfAbsent('$fx/$name', () => <int>{});
    add ? keys.add(atMs) : keys.remove(atMs);
    return _view();
  }

  /// The language effect text was last asked in.
  String? effectLanguage;

  @override
  void setEffectLanguage(String lang) => effectLanguage = lang;

  @override
  Future<ProjectView> applyEffectPreset(
    String id,
    String fx,
    String preset,
  ) async {
    calls.add('applyEffectPreset $fx $preset');
    return _view();
  }

  @override
  Future<ProjectView> setBlend(String id, String mode) async {
    calls.add('setBlend $mode');
    p.elements.firstWhere((e) => e.id == id).style['blend'] = mode;
    return _view();
  }

  @override
  Future<ProjectView> setClip(String id, bool clip) async {
    calls.add('setClip $clip');
    p.elements.firstWhere((e) => e.id == id).style['clipToBelow'] = clip;
    return _view();
  }

  @override
  Future<String> importLut(String path, String name) async {
    calls.add('importLut $name');
    return 'lut-1';
  }

  @override
  Future<ProjectView> group(List<String> ids) async {
    calls.add('group ${ids.length}');
    _snapshot();
    p.elements.removeWhere((e) => ids.contains(e.id));
    _add('Group', 'group', 0).style.addAll({
      'precompose': 'dynamic',
      'retime': {'method': 'off'},
      'showBackground': false,
      'timing': {
        'in_point': 0,
        'speed': 1.0,
        'looped': false,
        'reversed': false,
      },
    });
    return _view();
  }

  @override
  Future<ProjectView> ungroup(String id) async {
    calls.add('ungroup');
    p.elements.removeWhere((e) => e.id == id);
    return _view();
  }

  @override
  Future<ProjectView> addCamera(int atMs) async {
    calls.add('addCamera');
    _add('Camera', 'camera', atMs).style['camera'] = {
      'projection': 'perspective',
      'fov': {'value': 60.0},
    };
    return _view();
  }

  @override
  Future<ProjectView> addNull(int atMs) async {
    calls.add('addNull');
    _add('Null', 'null', atMs);
    return _view();
  }

  @override
  Future<ProjectView> setParent(String id, String? parent) async {
    calls.add('setParent $parent');
    p.elements.firstWhere((e) => e.id == id).style['parent'] = parent;
    return _view();
  }

  /// Options of every export started, and how many status polls it takes to finish.
  final exports = <Map<String, Object?>>[];
  var exportPolls = 3;
  var exportFails = false;
  int _polls = 0;
  String _exportState = 'idle';
  String _exportOut = '';

  @override
  rust_export.ExportEstimate exportEstimate(Map<String, Object?> options) {
    final f = options['format'] as String;
    if (f == 'webm' && options['codec'] == 'avc') throw Exception('invalid');
    const ext = {'pngSequence': 'zip', 'jpeg': 'jpg', 'aac': 'm4a'};
    return rust_export.ExportEstimate(
      bytes: BigInt.from(f == 'gif' ? 3 * 1024 * 1024 : 24 * 1024 * 1024),
      seconds: 42,
      extension_: ext[f] ?? f,
      mime: f == 'gif' ? 'image/gif' : 'video/mp4',
    );
  }

  @override
  void exportStart(Map<String, Object?> options, String outPath) {
    calls.add('exportStart ${options['format']}');
    exports.add(options);
    _polls = 0;
    _exportState = 'running';
    _exportOut = outPath;
  }

  @override
  rust_export.ExportStatus exportStatus() {
    if (_exportState == 'running' && ++_polls >= exportPolls) {
      _exportState = exportFails ? 'failed' : 'done';
    }
    return rust_export.ExportStatus(
      state: _exportState,
      done: _polls.clamp(0, exportPolls),
      total: exportPolls,
      outPath: _exportOut,
      error: _exportState == 'failed' ? 'encoder exploded' : null,
      summary: _exportState == 'done'
          ? ExportSummary(
              frames: 30,
              audioFrames: BigInt.zero,
              encoder: 'fake',
              elapsedMs: BigInt.from(1500),
              bytes: BigInt.from(2 * 1024 * 1024),
              width: 1080,
              height: 1920,
              bitrate: 0,
              mediaErrors: const [],
            )
          : null,
      stage: _exportState == 'running' ? 'render' : 'verify',
      bytes: _polls * 100000,
      fps: 30,
      failure: _exportState == 'failed' ? 'encoderStalled' : null,
      fixes: _exportState == 'failed'
          ? const ['softwareEncoder', 'lowerTo1080p', 'tryAgain']
          : const [],
    );
  }

  /// Height asked for by the screen (0 = Turbo).
  int previewHeight = 270;

  @override
  void exportSetPreview(int maxHeight) {
    calls.add('exportSetPreview $maxHeight');
    previewHeight = maxHeight;
  }

  @override
  rust_export.ExportPreview? exportPreview(int after) {
    if (previewHeight == 0 || _polls <= after) return null;
    return rust_export.ExportPreview(
      seq: _polls,
      frame: _polls,
      width: 2,
      height: 2,
      rgba: Uint8List.fromList(List.filled(16, 255)),
    );
  }

  @override
  String exportKey(Map<String, Object?> options) =>
      options.toString().hashCode.toRadixString(16);

  @override
  void exportCancel() {
    calls.add('exportCancel');
    if (_exportState == 'running') _exportState = 'cancelled';
  }

  @override
  Future<ProjectView> setExpression(
    String id,
    String prop,
    String source,
  ) async {
    calls.add('setExpression $prop $source');
    final e = p.elements.firstWhere((e) => e.id == id);
    source.trim().isEmpty
        ? e.expressions.remove(prop)
        : e.expressions[prop] = source;
    return _view();
  }

  @override
  String? expression(String id, String prop) =>
      p.elements.firstWhere((e) => e.id == id).expressions[prop];

  @override
  Future<ProjectView> setEffectExpression(
    String id,
    String fx,
    String name,
    String source,
  ) async {
    calls.add('setEffectExpression $name $source');
    return _view();
  }

  @override
  (List<double>?, String?) checkExpression(String source, List<double> value) {
    if (source.contains('(') && !source.contains(')')) {
      return (null, 'unexpected end of input');
    }
    if (source.trim() == 'value * 2') {
      return ([for (final v in value) v * 2], null);
    }
    return (value, null);
  }

  @override
  Future<ProjectView> setShake(
    String id,
    double strength,
    double twist,
    double speed,
    double settle,
  ) async {
    calls.add('setShake $strength $twist $speed $settle');
    final e = p.elements.firstWhere((e) => e.id == id);
    if (strength == 0 && twist == 0) {
      e.style.remove('shake');
    } else {
      e.style['shake'] = {
        'strength': strength,
        'twist': twist,
        'speed': speed,
        'settle': settle,
      };
    }
    return _view();
  }

  @override
  Future<ProjectView> setFollow(
    String id,
    String? path, {
    bool orient = true,
  }) async {
    calls.add('setFollow $path $orient');
    final e = p.elements.firstWhere((e) => e.id == id);
    path == null
        ? e.style.remove('follow')
        : e.style['follow'] = {'path': path, 'orient': orient};
    return _view();
  }

  @override
  Future<ProjectView> morphInto(String id, String? shape) async {
    calls.add('morphInto $shape');
    final e = p.elements.firstWhere((e) => e.id == id);
    shape == null ? e.style.remove('morphTo') : e.style['morphTo'] = shape;
    return _view();
  }

  @override
  Future<ProjectView> addAdjustment(int atMs) async {
    calls.add('addAdjustment');
    _add('Adjustment', 'adjustment', atMs);
    return _view();
  }

  @override
  Future<Uint8List> effectThumbnail(
    String effectId,
    int width,
    int height,
  ) async => Uint8List(width * height * 4);
}

extension FakeStyle on FakeBackend {
  FakeElement element(String id) => p.elements.firstWhere((e) => e.id == id);
}

class FakePlayback implements Playback {
  double time = 0;
  bool _playing = false;

  @override
  bool get isPlaying => _playing;

  @override
  void pause() => _playing = false;

  @override
  void play() => _playing = true;

  @override
  void seek(int ms) => time = ms.toDouble();

  @override
  double timeMs() => time;
}

class FakeExportPlatform implements ExportPlatform {
  final calls = <String>[];
  List<EncoderInfo> list = const [
    EncoderInfo(
      mime: 'video/avc',
      name: 'hw.avc',
      hardware: true,
      maxWidth: 1920,
      maxHeight: 1088,
    ),
    EncoderInfo(
      mime: 'video/hevc',
      name: 'hw.hevc',
      hardware: true,
      maxWidth: 3840,
      maxHeight: 2160,
      tenBit: true,
    ),
    EncoderInfo(
      mime: 'video/x-vnd.on2.vp9',
      name: 'c2.android.vp9.encoder',
      hardware: false,
      maxWidth: 2048,
      maxHeight: 2048,
    ),
  ];
  VoidCallback? cancel;

  @override
  set onCancel(VoidCallback? f) => cancel = f;

  @override
  Future<List<EncoderInfo>> encoders() async => list;

  @override
  Future<void> startService(String title) async {
    calls.add('start $title');
    if (serviceFails) throw Exception('background start not allowed');
  }

  /// Makes the foreground service refuse to start, as Android 12+ can.
  bool serviceFails = false;

  @override
  Future<void> progress(int done, int total, String text) async =>
      calls.add('progress $done/$total');

  @override
  Future<void> stopService({String? text}) async => calls.add('stop $text');

  @override
  Future<String?> save(String path, String mime, String name) async {
    calls.add('save $name $mime');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return 'content://media/1';
  }

  @override
  Future<void> share(String path, String mime) async =>
      calls.add('share $mime');
}

class MemoryPendingExports implements PendingExports {
  PendingExport? value;

  @override
  Future<PendingExport?> load() async => value;

  @override
  Future<void> save(PendingExport p) async => value = p;

  @override
  Future<void> clear() async => value = null;
}
