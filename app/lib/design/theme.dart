import 'package:flutter/material.dart';

import 'tokens.dart';

/// The Material theme for one palette (ADR-0021): dark by default, light from Settings.
ThemeData motionZTheme([MzPalette p = MzPalette.dark]) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: p.brightness,
        surface: p.surface,
      ).copyWith(
        primary: p.accent,
        onPrimary: p.onAccent,
        secondary: p.accent,
        onSecondary: p.onAccent,
        error: MzColors.danger,
        surface: p.surface,
        onSurface: p.text,
        onSurfaceVariant: p.textMuted,
        outline: p.line,
        outlineVariant: p.line,
        surfaceContainerLowest: p.background,
        surfaceContainerLow: p.surface,
        surfaceContainer: p.card,
        surfaceContainerHigh: p.raised,
        surfaceContainerHighest: p.raised,
      );
  return ThemeData(
    useMaterial3: true,
    fontFamily: MzType.family,
    brightness: p.brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    dividerColor: p.line,
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.text,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(color: p.card, margin: EdgeInsets.zero),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      showDragHandle: true,
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 4,
      activeTrackColor: p.accent,
      thumbColor: p.text,
      inactiveTrackColor: p.raised,
    ),
    visualDensity: VisualDensity.compact,
  );
}
