import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// The format a new project starts with (Home's slab and the Build Sheet).
@immutable
class ProjectFormat {
  const ProjectFormat({
    this.width = 1080,
    this.height = 1920,
    this.fps = 30,
    this.backgroundRgba = 0x000000ff,
  });

  final int width;
  final int height;
  final double fps;
  final int backgroundRgba;

  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'fps': fps,
    'background': backgroundRgba,
  };

  static ProjectFormat? fromJson(Object? j) {
    if (j is! Map) return null;
    final w = j['width'], h = j['height'], f = j['fps'], b = j['background'];
    if (w is! int || h is! int || f is! num) return null;
    return ProjectFormat(
      width: w,
      height: h,
      fps: f.toDouble(),
      backgroundRgba: b is int ? b : 0x000000ff,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ProjectFormat &&
      other.width == width &&
      other.height == height &&
      other.fps == fps &&
      other.backgroundRgba == backgroundRgba;

  @override
  int get hashCode => Object.hash(width, height, fps, backgroundRgba);
}

/// A named set of export options the user saved.
@immutable
class ExportPreset {
  const ExportPreset(this.name, this.options);
  final String name;
  final Map<String, Object?> options;

  Map<String, Object?> toJson() => {'name': name, 'options': options};

  static ExportPreset? fromJson(Object? j) =>
      j is Map && j['name'] is String && j['options'] is Map
      ? ExportPreset(
          j['name'] as String,
          (j['options'] as Map).cast<String, Object?>(),
        )
      : null;
}

/// Device-wide preferences from the Settings screen, kept in `device/settings.json`. Unknown or
/// mistyped values fall back to their defaults, so older files keep loading.
class AppSettings extends ChangeNotifier {
  AppSettings({this.file, this.applyPreview});

  /// Where the settings live (none in tests).
  final File? file;

  /// Hands the preview preference to the engine.
  final void Function(String preference)? applyPreview;

  String _preview = 'auto';
  String? _language;
  String _theme = 'dark';
  bool _keepEditorDark = true;
  bool _reduceMotion = false;
  double _interfaceScale = 1;
  bool _rememberLastUsed = true;
  ProjectFormat _defaultFormat = const ProjectFormat();
  ProjectFormat? _lastFormat;
  String _projectsFilter = 'projects';
  String _projectsSort = 'recent';
  bool _onboardingSeen = false;
  bool _timelineTipsSeen = false;
  List<String> _recentShapes = const [];
  List<String> _favouriteEffects = const [];
  List<String> _recentEffects = const [];
  List<ExportPreset> _exportPresets = const [];
  Map<String, Object?>? _lastExport;
  List<int> _savedColors = const [];

  /// `auto`, `smooth`, `balanced` or `sharp`.
  String get preview => _preview;

  /// A language code, or null to follow the phone.
  String? get language => _language;

  /// `system`, `light` or `dark`.
  String get theme => _theme;

  /// The editor stays dark whatever [theme] says (colours judge better on dark grey).
  bool get keepEditorDark => _keepEditorDark;

  /// Cuts transitions and physics (the phone's own setting does too).
  bool get reduceMotion => _reduceMotion;

  /// How much bigger or smaller than normal the whole interface is drawn.
  double get interfaceScale => _interfaceScale;
  static const minInterfaceScale = 0.8;
  static const maxInterfaceScale = 1.3;

  /// New projects start with the last format used instead of [defaultFormat].
  bool get rememberLastUsed => _rememberLastUsed;
  ProjectFormat get defaultFormat => _defaultFormat;

  /// The format the next new project starts with.
  ProjectFormat get nextFormat =>
      (_rememberLastUsed ? _lastFormat : null) ?? _defaultFormat;

  /// The Projects tab's filter: `projects`, `groups` or `elements`.
  String get projectsFilter => _projectsFilter;

  /// `recent`, `name` or `length`.
  String get projectsSort => _projectsSort;
  bool get onboardingSeen => _onboardingSeen;

  /// The timeline's "how it moves" card was dismissed.
  bool get timelineTipsSeen => _timelineTipsSeen;

  /// Shapes added lately, newest first (the shape picker's Recent group).
  List<String> get recentShapes => _recentShapes;

  /// Effects starred in the browser, newest first.
  List<String> get favouriteEffects => _favouriteEffects;

  /// Effects added lately, newest first (the browser's Recent tab).
  List<String> get recentEffects => _recentEffects;
  List<ExportPreset> get exportPresets => _exportPresets;

  /// The options of the last export, offered as "Last used".
  Map<String, Object?>? get lastExport => _lastExport;

  /// Colours saved in the colour picker, as ARGB.
  List<int> get savedColors => _savedColors;

  /// Time spent in the editor per project id (ms), for Project settings' edit-time counter.
  Map<String, int> _editMs = {};
  int editTimeMs(String projectId) => _editMs[projectId] ?? 0;
  // Saved quietly: nothing shows it live, and the editor adds to it while it closes.
  Future<void> addEditTime(String projectId, int ms) {
    if (ms <= 0) return Future.value();
    _editMs = {..._editMs, projectId: editTimeMs(projectId) + ms};
    return _save();
  }

  Future<void> load() async {
    try {
      final f = file;
      if (f != null && await f.exists()) {
        final j = (jsonDecode(await f.readAsString()) as Map)
            .cast<String, Object?>();
        T read<T>(String k, T fallback) => j[k] is T ? j[k] as T : fallback;
        _preview = read('preview', 'auto');
        _language = j['language'] is String ? j['language'] as String : null;
        _theme = const ['system', 'light', 'dark'].contains(j['theme'])
            ? j['theme'] as String
            : 'dark';
        _keepEditorDark = read('keepEditorDark', true);
        _reduceMotion = read('reduceMotion', false);
        _interfaceScale = read<num>(
          'interfaceScale',
          1,
        ).toDouble().clamp(minInterfaceScale, maxInterfaceScale);
        _rememberLastUsed = read('rememberLastUsed', true);
        _defaultFormat =
            ProjectFormat.fromJson(j['defaultFormat']) ?? const ProjectFormat();
        _lastFormat = ProjectFormat.fromJson(j['lastFormat']);
        _projectsFilter = read('projectsFilter', 'projects');
        _projectsSort = read('projectsSort', 'recent');
        _onboardingSeen = read('onboardingSeen', false);
        _timelineTipsSeen = read('timelineTipsSeen', false);
        _recentShapes = [
          for (final x in read<List<Object?>>('recentShapes', const []))
            if (x is String) x,
        ];
        _favouriteEffects = [
          for (final x in read<List<Object?>>('favouriteEffects', const []))
            if (x is String) x,
        ];
        _recentEffects = [
          for (final x in read<List<Object?>>('recentEffects', const []))
            if (x is String) x,
        ];
        _exportPresets = [
          for (final p in read<List<Object?>>('exportPresets', const []))
            ?ExportPreset.fromJson(p),
        ];
        _lastExport = j['lastExport'] is Map
            ? (j['lastExport'] as Map).cast<String, Object?>()
            : null;
        _savedColors = [
          for (final c in read<List<Object?>>('savedColors', const []))
            if (c is int) c,
        ];
        _editMs = {
          for (final MapEntry(:key, :value) in read<Map<String, Object?>>(
            'editTime',
            const {},
          ).entries)
            if (value is int) key: value,
        };
      }
    } catch (_) {
      // Unreadable settings fall back to the defaults.
    }
    applyPreview?.call(_preview);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'preview': _preview,
    'language': _language,
    'theme': _theme,
    'keepEditorDark': _keepEditorDark,
    'reduceMotion': _reduceMotion,
    'interfaceScale': _interfaceScale,
    'rememberLastUsed': _rememberLastUsed,
    'defaultFormat': _defaultFormat.toJson(),
    'lastFormat': _lastFormat?.toJson(),
    'projectsFilter': _projectsFilter,
    'projectsSort': _projectsSort,
    'onboardingSeen': _onboardingSeen,
    'timelineTipsSeen': _timelineTipsSeen,
    'recentShapes': _recentShapes,
    'favouriteEffects': _favouriteEffects,
    'recentEffects': _recentEffects,
    'exportPresets': [for (final p in _exportPresets) p.toJson()],
    'lastExport': _lastExport,
    'savedColors': _savedColors,
    'editTime': _editMs,
  };

  /// Saves run one after another, each writing a temporary file and renaming it over the
  /// old one: two quick changes interleaving, or the app dying mid-write, would otherwise leave
  /// a broken file, and a broken file resets every setting (onboarding included).
  Future<void> _saving = Future.value();

  Future<void> _save() => _saving = _saving.then((_) => _write());

  Future<void> _write() async {
    final f = file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(toJson()), flush: true);
      await tmp.rename(f.path);
    } on FileSystemException {
      // Settings are a convenience; failing to keep them must not break the app.
    }
  }

  Future<void> _change(void Function() f) async {
    f();
    notifyListeners();
    await _save();
  }

  Future<void> setPreview(String p) async {
    _preview = p;
    applyPreview?.call(p);
    notifyListeners();
    await _save();
  }

  Future<void> setLanguage(String? code) => _change(() => _language = code);
  Future<void> setTheme(String t) => _change(() => _theme = t);
  Future<void> setKeepEditorDark(bool v) => _change(() => _keepEditorDark = v);
  Future<void> setReduceMotion(bool v) => _change(() => _reduceMotion = v);
  Future<void> setInterfaceScale(double v) => _change(
    () => _interfaceScale = v.clamp(minInterfaceScale, maxInterfaceScale),
  );
  Future<void> setRememberLastUsed(bool v) =>
      _change(() => _rememberLastUsed = v);
  Future<void> setDefaultFormat(ProjectFormat f) =>
      _change(() => _defaultFormat = f);

  /// Called when a project is created with `f`.
  Future<void> usedFormat(ProjectFormat f) => _change(() => _lastFormat = f);
  Future<void> setProjectsFilter(String f) =>
      _change(() => _projectsFilter = f);
  Future<void> setProjectsSort(String s) => _change(() => _projectsSort = s);
  Future<void> setOnboardingSeen(bool v) => _change(() => _onboardingSeen = v);
  Future<void> setTimelineTipsSeen(bool v) =>
      _change(() => _timelineTipsSeen = v);

  /// Shape `id` was just added: it moves to the front of Recent, which keeps 10.
  Future<void> usedShape(String id) => _change(
    () => _recentShapes = [
      id,
      ...[
        for (final x in _recentShapes)
          if (x != id) x,
      ].take(9),
    ],
  );

  /// Stars or unstars effect `id`.
  Future<void> toggleFavouriteEffect(String id) => _change(
    () => _favouriteEffects = _favouriteEffects.contains(id)
        ? [
            for (final x in _favouriteEffects)
              if (x != id) x,
          ]
        : [id, ..._favouriteEffects],
  );

  /// Effect `id` was just added: it moves to the front of Recent, which keeps 20.
  Future<void> usedEffect(String id) => _change(
    () => _recentEffects = [
      id,
      ...[
        for (final x in _recentEffects)
          if (x != id) x,
      ].take(19),
    ],
  );

  Future<void> addExportPreset(ExportPreset p) => _change(
    () => _exportPresets = [
      for (final x in _exportPresets)
        if (x.name != p.name) x,
      p,
    ],
  );
  Future<void> removeExportPreset(String name) => _change(
    () => _exportPresets = [
      for (final x in _exportPresets)
        if (x.name != name) x,
    ],
  );
  Future<void> setLastExport(Map<String, Object?> options) =>
      _change(() => _lastExport = options);
  Future<void> saveColor(int argb) => _change(
    () => _savedColors = [
      for (final c in _savedColors)
        if (c != argb) c,
      argb,
    ],
  );
}

/// Sizes and clearing of the disposable caches.
abstract class CacheInspector {
  /// Bytes per cache, keyed `proxies`, `thumbnails`, `audio`, `exports`, `incoming`.
  Future<Map<String, int>> sizes();
  Future<void> clear(String key);
}

class DirectoryCacheInspector implements CacheInspector {
  DirectoryCacheInspector(this.dirs);
  final Map<String, Directory> dirs;

  @override
  Future<Map<String, int>> sizes() async => {
    for (final MapEntry(:key, value: d) in dirs.entries) key: await _size(d),
  };

  static Future<int> _size(Directory d) async {
    if (!await d.exists()) return 0;
    var n = 0;
    await for (final e in d.list(recursive: true, followLinks: false)) {
      if (e is File) n += await e.length();
    }
    return n;
  }

  @override
  Future<void> clear(String key) async {
    final d = dirs[key];
    if (d != null && await d.exists()) await d.delete(recursive: true);
  }
}
