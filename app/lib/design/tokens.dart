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
    required this.danger,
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

  /// Destructive actions and errors, readable on this theme's surfaces.
  final Color danger;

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
    danger: Color(0xFFFF6B6B),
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
    // #FF6B6B is about 2.8:1 on white; this is above 4.5:1.
    danger: Color(0xFFB42318),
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
    Color? danger,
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
    danger: danger ?? this.danger,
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
      danger: c(danger, other.danger),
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

  /// Dark veil over pictures, for labels drawn on top of them.
  static const scrim = Color(0xBF0B0A09);
  static const scrimClear = Color(0x000B0A09);
  static const scrimDeep = Color(0xD90B0A09);

  /// Text and icons on pictures and scrims, in either theme.
  static const onImage = Color(0xFFF4EFE9);

  /// Drop shadows and the area behind the canvas.
  static const shadow = Color(0x40000000);
  static const shade = Color(0x55000000);
  static const stage = Color(0xFF000000);

  /// Snap guides on the canvas.
  static const guide = Color(0xFF22D3EE);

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

/// Type styles (ADR-0021). Display text is Archivo set heavy; screens upper-case display strings
/// themselves (Flutter has no text transform). The scale: display 24 / 20, title 16, body 14,
/// caption 12, label 11. Bigger display sizes only where there is room (intro, export percent).
abstract final class MzType {
  static const family = 'Archivo';

  static TextStyle display(double size, {Color? color}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w800,
    fontVariations: const [
      FontVariation('wght', 750),
      FontVariation('wdth', 100),
    ],
    height: 0.95,
    letterSpacing: -0.01 * size,
    color: color,
  );

  static TextStyle title({double size = 16, Color? color}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w800,
    fontVariations: const [FontVariation('wght', 800)],
    color: color,
  );

  static TextStyle body({double size = 14, Color? color, FontWeight? weight}) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        fontWeight: weight ?? FontWeight.w500,
        fontVariations: [
          FontVariation('wght', (weight ?? FontWeight.w500).value.toDouble()),
        ],
        color: color,
      );

  /// Small upper-case section labels ("RESOLUTION").
  static TextStyle label({Color? color}) => TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    fontVariations: const [FontVariation('wght', 800)],
    letterSpacing: 1.3,
    color: color,
  );

  /// Hex values, timecodes and expressions: tabular figures keep digits from jumping.
  static TextStyle mono({double size = 14, Color? color}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: FontWeight.w700,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );
}

/// Spacing on the 8-point grid (4 for fine steps).
abstract final class MzSpace {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// Drawn sizes of controls and icons. These are what the eye sees; the tap area around a control
/// is padded out separately by [MzTapTarget].
abstract final class MzSize {
  /// Chips, small pills, toolbar buttons.
  static const compact = 32.0;

  /// Segmented bars, fields, ordinary buttons.
  static const regular = 40.0;

  /// The one main action of a screen.
  static const prominent = 48.0;

  static const iconS = 16.0;
  static const iconM = 20.0;
  static const iconL = 24.0;
}

abstract final class MzRadius {
  static const s = Radius.circular(8);
  static const m = Radius.circular(12);
  static const l = Radius.circular(16);
  static const xl = Radius.circular(20);
  static const xxl = Radius.circular(24);
  static const pill = Radius.circular(999);
}

/// Touch targets: nothing tappable has a smaller tap area than this (48 dp). It is a tap area,
/// not a drawn size.
const double mzMinTouch = 48;

/// The editor's top bar and transport use 44 dp tap areas so the canvas gets the room.
const double mzEditorTouch = 44;

/// Pads [child] out to a tap area of at least [size] without changing how big it looks.
class MzTapTarget extends StatelessWidget {
  const MzTapTarget({super.key, this.size = mzMinTouch, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: size, minHeight: size),
    child: Center(widthFactor: 1, heightFactor: 1, child: child),
  );
}

/// Motion (ADR-0021): springs that overshoot slightly and settle. Everything is cut when the
/// phone's "Remove animations" or our Reduce motion setting is on.
abstract final class MzMotion {
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 380);

  /// For pills, tiles and sheets snapping into place.
  static const spring = SpringDescription(mass: 1, stiffness: 420, damping: 28);

  /// A softer spring for big moves (cards flying, panels opening).
  static const softSpring = SpringDescription(
    mass: 1,
    stiffness: 220,
    damping: 22,
  );

  /// Eases with a little overshoot, for implicit animations.
  static const settle = Curves.easeOutBack;
  static const standard = Curves.easeOutCubic;

  /// Whether to skip motion here.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true ||
      MzReduceMotion.of(context);

  /// `d`, or no time at all when motion is reduced.
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Carries the Reduce motion setting down the tree.
class MzReduceMotion extends InheritedWidget {
  const MzReduceMotion({super.key, required this.reduce, required super.child});

  final bool reduce;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MzReduceMotion>()?.reduce ??
      false;

  @override
  bool updateShouldNotify(MzReduceMotion old) => reduce != old.reduce;
}
