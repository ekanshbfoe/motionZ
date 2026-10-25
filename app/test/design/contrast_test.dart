import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/tokens.dart';

/// WCAG contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test('danger text is readable on both themes', () {
    for (final p in [MzPalette.dark, MzPalette.light]) {
      for (final bg in [p.surface, p.card, p.background]) {
        expect(contrast(p.danger, bg), greaterThanOrEqualTo(4.5), reason: '$p');
      }
    }
  });

  test('text on the accent is readable', () {
    expect(
      contrast(MzPalette.dark.onAccent, MzPalette.dark.accent),
      greaterThanOrEqualTo(4.5),
    );
  });
}
