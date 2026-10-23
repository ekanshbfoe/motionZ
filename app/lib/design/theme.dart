import 'package:flutter/material.dart';

import 'tokens.dart';

ThemeData motionZTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: MzColors.accent,
    brightness: Brightness.dark,
    surface: MzColors.surface,
  ).copyWith(primary: MzColors.accent, error: MzColors.danger);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: MzColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: MzColors.background,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: const CardThemeData(
      color: MzColors.surface,
      margin: EdgeInsets.zero,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: MzColors.surface,
      showDragHandle: true,
    ),
    sliderTheme: const SliderThemeData(trackHeight: 3),
    visualDensity: VisualDensity.compact,
  );
}
