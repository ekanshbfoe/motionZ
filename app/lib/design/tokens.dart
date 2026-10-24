import 'package:flutter/material.dart';

/// The colour set of one theme (ADR-0021). Screens read it with [MzPalette.of]; no screen names a
/// colour directly. Orange marks only what is selected, active or the main action.
@immutable
class MzPalette extends ThemeExtension<MzPalette> {
  const MzPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.card,
    required this.raised,
    required this.line,
    required this.text,
    required this.textMuted,
    required this.accentText,
  });

  final Brightness brightness;

  /// The page behind everything.
  final Color background;

  /// Sheets, docks and bars.
  final Color surface;

  /// Cards and tiles.
  final Color card;

  /// Pills, chips and fields on a card.
  final Color raised;

  /// Hairlines and dividers.
  final Color line;
  final Color text;
  final Color textMuted;

  /// The accent used as text or a link: darker on light backgrounds so it stays readable.
  final Color accentText;

  /// Accent fills are the same in both themes.
  Color get accent => MzColors.accent;
  Color get accentPressed => MzColors.accentPressed;

  /// Text and icons on an accent fill.
  Color get onAccent => MzColors.onAccent;

  static const dark = MzPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0B0A09),
    surface: Color(0xFF141210),
    card: Color(0xFF1D1B18),
    raised: Color(0xFF272420),
    line: Color(0xFF2A2622),
    text: Color(0xFFF4EFE9),
    textMuted: Color(0xFFA8A097),
    accentText: Color(0xFFFF9A4D),
  );

  static const light = MzPalette(
    brightness: Brightness.light,
    background: Color(0xFFF6F3EF),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    raised: Color(0xFFEDE8E2),
    line: Color(0xFFE6E0D9),
    text: Color(0xFF1B1714),
    textMuted: Color(0xFF6B635B),
    accentText: Color(0xFFC2410C),
  );

  static MzPalette of(BuildContext context) =>
      Theme.of(context).extension<MzPalette>() ?? dark;

  @override
  MzPalette copyWith({
    Color? background,
    Color? surface,
    Color? card,
    Color? raised,
    Color? line,
    Color? text,
    Color? textMuted,
    Color? accentText,
  }) => MzPalette(
    brightness: brightness,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    card: card ?? this.card,
    raised: raised ?? this.raised,
    line: line ?? this.line,
    text: text ?? this.text,
    textMuted: textMuted ?? this.textMuted,
    accentText: accentText ?? this.accentText,
  );

  @override
  MzPalette lerp(MzPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return MzPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: c(background, other.background),
      surface: c(surface, other.surface),
      card: c(card, other.card),
      raised: c(raised, other.raised),
      line: c(line, other.line),
      text: c(text, other.text),
      textMuted: c(textMuted, other.textMuted),
      accentText: c(accentText, other.accentText),
    );
  }
}

/// motionZ colours that do not change with the theme, and the dark set under its older names
/// (kept while screens move to [MzPalette]).
abstract final class MzColors {
  static const accent = Color(0xFFFF7A1A);
  static const accentPressed = Color(0xFFE5640A);
  static const onAccent = Color(0xFF1B0D02);
  static const accentSoft = Color(0x33FF7A1A);
  static const danger = Color(0xFFFF6B6B);
  static const keyframe = Color(0xFFFFC857);

  static const background = Color(0xFF0B0A09);
  static const surface = Color(0xFF141210);
  static const surfaceRaised = Color(0xFF1D1B18);
  static const outline = Color(0xFF2A2622);
  static const text = Color(0xFFF4EFE9);
  static const textMuted = Color(0xFFA8A097);

  /// The timeline's playhead.
  static const playhead = Color(0xFFF4EFE9);

  /// Timeline clip colours by element kind. Text is gold, so orange on the timeline always
  /// means "selected".
  static Color clip(String kind) => switch (kind) {
    'media' => const Color(0xFF3A7BD5),
    'audio' => const Color(0xFF27AE8F),
    'text' => const Color(0xFFC9A227),
    'shape' => const Color(0xFF7C6CF2),
    'group' => const Color(0xFF8E5BD8),
    'drawing' => const Color(0xFFD94F8A),
    _ => const Color(0xFF6B6B80),
  };
}

abstract final class MzSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
}

abstract final class MzRadius {
  static const s = Radius.circular(6);
  static const m = Radius.circular(10);
  static const l = Radius.circular(16);
}

abstract final class MzMotion {
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 220);
}
