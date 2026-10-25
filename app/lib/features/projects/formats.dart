/// Short labels for project formats: "9:16", "1080p", "0:12".
library;

import '../../data/projects/editor_backend.dart' show StarterInfo;
import '../../l10n/generated/app_localizations.dart';

/// The aspect ratio as the usual name ("9:16", "21:9"), or reduced "W:H".
String aspectLabel(int w, int h) {
  if (w <= 0 || h <= 0) return '–';
  const known = [
    (16, 9),
    (9, 16),
    (1, 1),
    (4, 5),
    (5, 4),
    (4, 3),
    (3, 4),
    (21, 9),
    (9, 21),
    (2, 1),
    (1, 2),
  ];
  for (final (a, b) in known) {
    if ((w / h - a / b).abs() < 0.01) return '$a:$b';
  }
  int gcd(int a, int b) => b == 0 ? a : gcd(b, a % b);
  final g = gcd(w, h);
  return '${w ~/ g}:${h ~/ g}';
}

/// The short side as a resolution name ("1080p", "4K").
String resolutionLabel(int w, int h) {
  final s = w < h ? w : h;
  if (s >= 2160) return '4K';
  return '${s}p';
}

/// A frame rate without needless decimals ("30", "29.97").
String fpsLabel(double fps) => fps == fps.roundToDouble()
    ? fps.toStringAsFixed(0)
    : fps.toStringAsFixed(2);

/// A duration as m:ss.
String durationLabel(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A starter's title in the app's language; the engine names them in English.
String starterTitle(AppLocalizations l, StarterInfo s) => switch (s.id) {
  'title' => l.starterTitleCard,
  'story' => l.starterStory,
  'cards' => l.starterCards,
  'lower-third' => l.starterLowerThird,
  _ => s.title,
};

/// A title made safe for a file name: only characters file systems refuse are dropped, so a
/// Hindi or accented title keeps its name (an ASCII-only filter emptied it).
String safeFileName(String title) =>
    title.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '').trim();
