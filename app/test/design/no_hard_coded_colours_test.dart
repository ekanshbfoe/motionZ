import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Screens take their colours from the design system (ADR-0021). Files listed here hold
/// *content* colours — swatches, brush and style defaults written into documents — which are
/// data, not chrome.
const contentColours = {
  'lib/features/editor/inspector_widgets.dart': 'swatches and the hue bar',
  'lib/features/editor/tool_panels.dart': 'brush swatches',
  'lib/features/editor/drawing/drawing_overlay.dart': 'default brush colour',
  'lib/features/editor/style/style_json.dart':
      'style defaults written to documents',
  'lib/features/editor/style/style_sections.dart':
      'style defaults written to documents',
  'lib/features/editor/compose/compose_sections.dart':
      'adjustment layer default',
};

void main() {
  test('no hard-coded colours outside design/', () {
    final literal = RegExp(r'Color\(0x|(?<![A-Za-z])Colors\.(?!transparent)');
    final offenders = <String>[];
    for (final f in Directory('lib/features').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (contentColours.containsKey(f.path)) continue;
      for (final (i, line) in f.readAsLinesSync().indexed) {
        if (literal.hasMatch(line)) offenders.add('${f.path}:${i + 1}: $line');
      }
    }
    expect(offenders, isEmpty, reason: 'use MzPalette or MzColors');
  });
}
