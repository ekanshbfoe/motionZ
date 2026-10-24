import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import 'editor_controller.dart';
import 'expressions/expression_sheet.dart';

/// A keyframeable property slider: label, slider, value and keyframe toggle.
class PropSlider extends StatelessWidget {
  const PropSlider({
    super.key,
    required this.c,
    required this.id,
    required this.prop,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.props,
    required this.pack,
    this.showKey = true,
  });

  final EditorController c;
  final String id;
  final String prop;
  final String label;
  final double value;
  final double min;
  final double max;
  final ElementProps props;
  final List<double> Function(double) pack;
  final bool showKey;

  Future<void> _editExpression(BuildContext context) async {
    final src = await ExpressionSheet.show(
      context,
      label: label,
      initial: c.expressionOf(id, prop),
      sample: pack(value),
      check: c.backend.checkExpression,
    );
    if (src != null) await c.setExpression(id, prop, src);
  }

  @override
  Widget build(BuildContext context) {
    final keyed = props.keyedHere.contains(prop);
    final animated = props.animated.contains(prop);
    final scripted = props.expressions.contains(prop);
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            key: Key('slider-$prop-$label'),
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            // A scripted property is computed each frame; its slider would have no effect.
            onChanged: scripted
                ? null
                : (x) => c.setProperty(id, prop, pack(x)),
            onChangeEnd: (_) => c.endGesture(),
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            value.toStringAsFixed(max <= 4 ? 2 : 0),
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        if (showKey)
          IconButton(
            key: Key('expr-$prop'),
            tooltip: scripted ? 'Edit expression' : 'Add expression',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.functions,
              size: 18,
              color: scripted ? MzColors.accent : MzColors.textMuted,
            ),
            onPressed: () => _editExpression(context),
          ),
        if (showKey)
          IconButton(
            key: Key('key-$prop'),
            tooltip: keyed ? 'Remove keyframe' : 'Add keyframe',
            icon: Icon(
              keyed ? Icons.diamond : Icons.diamond_outlined,
              size: 18,
              color: keyed || animated ? MzColors.keyframe : MzColors.textMuted,
            ),
            onPressed: () => c.toggleKeyframe(id, prop, keyed),
          )
        else
          const SizedBox(width: 96),
      ],
    );
  }
}

/// Colour swatches for a keyframeable colour property (fill, stroke, shadow, glow).
class ColorPropRow extends StatelessWidget {
  const ColorPropRow({
    super.key,
    required this.c,
    required this.id,
    required this.rgba,
    required this.keyed,
    this.prop = 'fillColor',
    this.label = 'Colour',
  });
  final EditorController c;
  final String id;
  final List<double> rgba;
  final bool keyed;
  final String prop;
  final String label;

  static const swatches = [
    Color(0xFFFFFFFF),
    Color(0xFF000000),
    Color(0xFF7C6CF2),
    Color(0xFFFF4D6D),
    Color(0xFFFFC857),
    Color(0xFF27AE8F),
    Color(0xFF3A7BD5),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: MzSpace.s),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: Wrap(
              spacing: MzSpace.s,
              children: [
                for (final s in swatches)
                  GestureDetector(
                    onTap: () => c.setProperty(id, prop, [
                      s.r,
                      s.g,
                      s.b,
                      rgba[3],
                    ], gesture: false),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: s,
                        shape: BoxShape.circle,
                        border: Border.all(color: MzColors.outline),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              keyed ? Icons.diamond : Icons.diamond_outlined,
              size: 18,
              color: keyed ? MzColors.keyframe : MzColors.textMuted,
            ),
            onPressed: () => c.toggleKeyframe(id, prop, keyed),
          ),
        ],
      ),
    );
  }
}
