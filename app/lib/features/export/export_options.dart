import '../../data/export/export_platform.dart';

/// What the user exports, in the export screen's terms.
enum ExportKind { video, gif, webp, image, frames, audio }

const containerLabels = {
  'mp4': 'MP4',
  'mov': 'MOV',
  'mkv': 'MKV',
  'webm': 'WebM',
};

const codecLabels = {
  'avc': 'H.264',
  'hevc': 'HEVC',
  'vp9': 'VP9',
  'av1': 'AV1',
};

const codecMimes = {
  'avc': 'video/avc',
  'hevc': 'video/hevc',
  'vp9': 'video/x-vnd.on2.vp9',
  'av1': 'video/av01',
};

/// Codecs each container can carry.
const containerCodecs = {
  'mp4': ['avc', 'hevc'],
  'mov': ['avc', 'hevc'],
  'mkv': ['avc', 'hevc', 'vp9', 'av1'],
  'webm': ['vp9', 'av1'],
};

/// Short sides offered for sizing (0 = the project's own size).
const shortSides = [0, 480, 720, 1080, 1440, 2160];

/// One export's choices. Immutable; the screen edits through [copyWith].
class ExportChoice {
  const ExportChoice({
    this.kind = ExportKind.video,
    this.container = 'mp4',
    this.codec = 'avc',
    this.tenBit = false,
    this.transparent = false,
    this.shortSide = 0,
    this.fps,
    this.quality = 1.0,
    this.gifGlobalPalette = true,
    this.gifDither = true,
    this.loop = true,
    this.still = 'png',
    this.jpegQuality = 92,
    this.audio = 'aac',
    this.encoder,
  });

  final ExportKind kind;
  final String container;
  final String codec;
  final bool tenBit;
  final bool transparent;
  final int shortSide;

  /// Null keeps the project's frame rate.
  final double? fps;
  final double quality;
  final bool gifGlobalPalette;
  final bool gifDither;
  final bool loop;
  final String still;
  final int jpegQuality;
  final String audio;

  /// A specific video encoder by name (a software one after a failure); null lets the
  /// platform choose.
  final String? encoder;

  ExportChoice copyWith({
    ExportKind? kind,
    String? container,
    String? codec,
    bool? tenBit,
    bool? transparent,
    int? shortSide,
    double? fps,
    bool clearFps = false,
    double? quality,
    bool? gifGlobalPalette,
    bool? gifDither,
    bool? loop,
    String? still,
    int? jpegQuality,
    String? audio,
    String? encoder,
    bool clearEncoder = false,
  }) => ExportChoice(
    kind: kind ?? this.kind,
    container: container ?? this.container,
    codec: codec ?? this.codec,
    tenBit: tenBit ?? this.tenBit,
    transparent: transparent ?? this.transparent,
    shortSide: shortSide ?? this.shortSide,
    fps: clearFps ? null : fps ?? this.fps,
    quality: quality ?? this.quality,
    gifGlobalPalette: gifGlobalPalette ?? this.gifGlobalPalette,
    gifDither: gifDither ?? this.gifDither,
    loop: loop ?? this.loop,
    still: still ?? this.still,
    jpegQuality: jpegQuality ?? this.jpegQuality,
    audio: audio ?? this.audio,
    encoder: clearEncoder ? null : encoder ?? this.encoder,
  );

  /// Whether the background can be left out.
  bool get canBeTransparent => switch (kind) {
    ExportKind.video => container == 'webm' && codec == 'vp9',
    ExportKind.image => still == 'png',
    ExportKind.gif || ExportKind.webp || ExportKind.frames => true,
    ExportKind.audio => false,
  };

  bool get hasPicture => kind != ExportKind.audio;

  /// The engine's export options for a project of `width`×`height`; `atMs` places a still.
  Map<String, Object?> toOptions({
    required int width,
    required int height,
    int atMs = 0,
  }) {
    final size = sizeFor(width, height, shortSide);
    final o = <String, Object?>{
      if (hasPicture && shortSide != 0) 'width': size.$1,
      if (hasPicture && shortSide != 0) 'height': size.$2,
      if (fps != null && hasPicture) 'fps': fps,
      'transparent': transparent && canBeTransparent,
    };
    switch (kind) {
      case ExportKind.video:
        o['format'] = container;
        o['codec'] = codec;
        o['tenBit'] = tenBit && codec == 'hevc';
        o['quality'] = quality;
        if (encoder != null) o['encoder'] = encoder;
      case ExportKind.gif:
        o['format'] = 'gif';
        o['gifGlobalPalette'] = gifGlobalPalette;
        o['gifDither'] = gifDither;
        if (!loop) o['repeat'] = 0;
      case ExportKind.webp:
        o['format'] = 'webp';
        if (!loop) o['repeat'] = 0;
      case ExportKind.image:
        o['format'] = still;
        o['atMs'] = atMs;
        if (still == 'jpeg') o['jpegQuality'] = jpegQuality;
      case ExportKind.frames:
        o['format'] = 'pngSequence';
      case ExportKind.audio:
        o['format'] = audio;
    }
    return o;
  }
}

/// Output size for a short side (0 = unchanged), even dimensions, aspect kept.
(int, int) sizeFor(int width, int height, int shortSide) {
  if (shortSide == 0) return (width, height);
  final short = width < height ? width : height;
  final k = shortSide / short;
  int even(double v) => (v / 2).round() * 2;
  return (even(width * k), even(height * k));
}

/// Encoders for a codec, hardware first.
List<EncoderInfo> encodersFor(List<EncoderInfo> all, String codec) {
  final mime = codecMimes[codec];
  final list = all.where((e) => e.mime == mime).toList()
    ..sort((a, b) => (b.hardware ? 1 : 0) - (a.hardware ? 1 : 0));
  return list;
}

/// Whether some encoder for `codec` takes a `w`×`h` picture (either orientation).
bool sizeSupported(List<EncoderInfo> all, String codec, int w, int h) {
  final big = w > h ? w : h, small = w > h ? h : w;
  return encodersFor(all, codec).any((e) {
    final mb = e.maxWidth > e.maxHeight ? e.maxWidth : e.maxHeight;
    final ms = e.maxWidth > e.maxHeight ? e.maxHeight : e.maxWidth;
    return big <= mb && small <= ms;
  });
}

/// Codecs this device can encode, in display order.
List<String> availableCodecs(List<EncoderInfo> all, String container) => [
  for (final c in containerCodecs[container]!)
    if (encodersFor(all, c).isNotEmpty) c,
];

String formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

String formatSeconds(double s) {
  if (s < 60) return '${s.ceil()} s';
  final m = (s / 60).floor(), r = (s % 60).round();
  return r == 0 ? '$m min' : '$m min $r s';
}

/// The MIME type of an exported file, from its extension.
String mimeOf(String path) => switch (path.split('.').last) {
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  'mkv' => 'video/x-matroska',
  'webm' => 'video/webm',
  'gif' => 'image/gif',
  'webp' => 'image/webp',
  'png' => 'image/png',
  'jpg' => 'image/jpeg',
  'zip' => 'application/zip',
  'm4a' => 'audio/mp4',
  'flac' => 'audio/flac',
  'wav' => 'audio/wav',
  _ => 'application/octet-stream',
};
