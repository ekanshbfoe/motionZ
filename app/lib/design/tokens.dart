import 'package:flutter/material.dart';

/// motionZ design tokens. Dark-first; every surface and accent comes from here.
abstract final class MzColors {
  static const background = Color(0xFF0E0E12);
  static const surface = Color(0xFF17171D);
  static const surfaceRaised = Color(0xFF202029);
  static const outline = Color(0xFF2E2E3A);
  static const text = Color(0xFFF2F2F7);
  static const textMuted = Color(0xFF9A9AAE);
  static const accent = Color(0xFF7C6CF2);
  static const accentSoft = Color(0x337C6CF2);
  static const playhead = Color(0xFFFF4D6D);
  static const keyframe = Color(0xFFFFC857);
  static const danger = Color(0xFFFF5C5C);

  /// Timeline clip colours by element kind.
  static Color clip(String kind) => switch (kind) {
    'media' => const Color(0xFF3A7BD5),
    'audio' => const Color(0xFF27AE8F),
    'text' => const Color(0xFFD9822B),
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
