import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Device-wide preferences from the Settings screen, kept in `device/settings.json`.
class AppSettings extends ChangeNotifier {
  AppSettings({this.file, this.applyPreview});

  /// Where the settings live (none in tests).
  final File? file;

  /// Hands the preview preference to the engine.
  final void Function(String preference)? applyPreview;

  String _preview = 'auto';
  String? _language;

  /// `auto`, `smooth`, `balanced` or `sharp`.
  String get preview => _preview;

  /// A language code, or null to follow the phone.
  String? get language => _language;

  Future<void> load() async {
    try {
      final f = file;
      if (f != null && await f.exists()) {
        final j = (jsonDecode(await f.readAsString()) as Map)
            .cast<String, Object?>();
        _preview = j['preview'] as String? ?? 'auto';
        _language = j['language'] as String?;
      }
    } catch (_) {
      // Unreadable settings fall back to the defaults.
    }
    applyPreview?.call(_preview);
    notifyListeners();
  }

  Future<void> _save() async {
    final f = file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      await f.writeAsString(
        jsonEncode({'preview': _preview, 'language': _language}),
      );
    } on FileSystemException {
      // Settings are a convenience; failing to keep them must not break the app.
    }
  }

  Future<void> setPreview(String p) async {
    _preview = p;
    applyPreview?.call(p);
    notifyListeners();
    await _save();
  }

  Future<void> setLanguage(String? code) async {
    _language = code;
    notifyListeners();
    await _save();
  }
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
