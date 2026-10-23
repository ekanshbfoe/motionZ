import '../../src/rust/api/preview.dart' as preview;

/// Transport control over the engine preview (faked in widget tests).
abstract interface class Playback {
  void play();
  void pause();
  void seek(int ms);
  double timeMs();
  bool get isPlaying;
}

class EnginePlayback implements Playback {
  const EnginePlayback();

  @override
  void play() => preview.previewPlay();

  @override
  void pause() => preview.previewPause();

  @override
  void seek(int ms) => preview.previewSeek(ms: ms.toDouble());

  @override
  double timeMs() => preview.previewStats().timeMs;

  @override
  bool get isPlaying => preview.previewStats().playing;
}
