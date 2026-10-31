import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../data/projects/editor_backend.dart';

/// Filmstrips and waveforms for the timeline's clips, fetched once per clip span and kept
/// while the editor is open. Listeners hear when one arrives.
class ClipThumbs extends ChangeNotifier {
  ClipThumbs(this.backend);
  final EditorBackend backend;

  static const frameWidth = 48, frameHeight = 36, frames = 8, peaks = 96;

  final _frames = <String, List<ui.Image>>{};
  final _waves = <String, List<double>>{};
  final _pending = <String>{};
  bool _closed = false;

  String _key(ElementInfo e) => '${e.id}:${e.startMs}:${e.endMs}';

  /// A video clip's frames, or null while they load (or when it has none).
  List<ui.Image>? filmstrip(ElementInfo e) {
    final k = _key(e);
    final got = _frames[k];
    if (got == null && _pending.add('f$k')) _loadFrames(e, k);
    return got == null || got.isEmpty ? null : got;
  }

  /// A clip's sound as peaks, or null while they load (or when it is silent).
  List<double>? waveform(ElementInfo e) {
    final k = _key(e);
    final got = _waves[k];
    if (got == null && _pending.add('w$k')) _loadWave(e, k);
    return got == null || got.isEmpty ? null : got;
  }

  Future<void> _loadFrames(ElementInfo e, String k) async {
    var images = <ui.Image>[];
    try {
      final raw = await backend.clipFilmstrip(
        e.id,
        frames,
        frameWidth,
        frameHeight,
      );
      images = [for (final r in raw) await _image(r)];
    } catch (_) {
      // No decoder here (host tests), or the media is gone: plain clips.
    }
    if (_closed) return;
    _frames[k] = images;
    notifyListeners();
  }

  Future<void> _loadWave(ElementInfo e, String k) async {
    var peaks = const <double>[];
    try {
      peaks = await backend.clipWaveform(e.id, ClipThumbs.peaks);
    } catch (_) {}
    if (_closed) return;
    _waves[k] = peaks;
    notifyListeners();
  }

  static Future<ui.Image> _image(Uint8List rgba) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      frameWidth,
      frameHeight,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  @override
  void dispose() {
    _closed = true;
    for (final list in _frames.values) {
      for (final i in list) {
        i.dispose();
      }
    }
    super.dispose();
  }
}
