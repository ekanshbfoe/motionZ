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
    // Standard density keeps Material controls at the 48 dp touch minimum.
    visualDensity: VisualDensity.standard,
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
    // Material controls still used inside inspector sections look like the kit's.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.card,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.onAccent : p.text,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.card, width: 3)),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(
          MzType.body(size: 12, weight: FontWeight.w800),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onAccent : p.textMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.accent : p.raised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.card,
      selectedColor: p.accent,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: MzType.body(size: 13, color: p.text, weight: FontWeight.w700),
      secondaryLabelStyle: MzType.body(
        size: 13,
        color: p.onAccent,
        weight: FontWeight.w800,
      ),
      checkmarkColor: p.onAccent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        textStyle: MzType.body(weight: FontWeight.w800),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accentText,
        minimumSize: const Size(mzMinTouch, mzMinTouch),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.card,
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: p.accent, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.raised,
      contentTextStyle: MzType.body(color: p.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
