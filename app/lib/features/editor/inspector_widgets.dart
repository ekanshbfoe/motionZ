import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'editor_controller.dart';
import 'expressions/expression_sheet.dart';
import 'transform/easing_editor.dart';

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
    this.secondAxis = false,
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

  /// The second value of a pair (Y of X/Y): it shares the first row's track, so its ◆ and ƒ
  /// act on the same property; they are shown on both rows so the rows line up.
  final bool secondAxis;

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
    final decimals = max - min <= 4 ? 2 : 0;
    return MzPropertyRow(
      label: label,
      value: value,
      min: min,
      max: max,
      decimals: decimals,
      keyed: keyed,
      animated: animated,
      // A scripted property is computed each frame; its slider would have no effect.
      expression: scripted ? (c.expressionOf(id, prop) ?? 'ƒ') : null,
      sliderKey: Key('slider-$prop-$label'),
      expressionKey: Key('expr-$prop${secondAxis ? '-2' : ''}'),
      keyframeKey: Key('key-$prop${secondAxis ? '-2' : ''}'),
      valueKey: Key('value-$prop-$label'),
      onChanged: (x) => c.setProperty(id, prop, pack(x)),
      onChangeEnd: (_) => c.endGesture(),
      onExpression: () => _editExpression(context),
      onKeyframe: () => c.toggleKeyframe(id, prop, keyed),
      // The pair's two rows share one track: one Ease chip, under the first.
      onEase: secondAxis ? null : () => showEasingSheet(context, c, id, prop),
      easeKey: Key('ease-$prop'),
      onValueTap: () async {
        // Previews are one gesture; OK keeps it as one undo step, while Cancel or an unchanged
        // value takes it back out of the history.
        var previewed = false;
        final v = await showMzKeypad(
          context,
          label: label,
          initial: value,
          decimals: decimals,
          min: min,
          max: max,
          step: decimals == 0 ? 1 : 0.1,
          onPreview: (x) {
            previewed = true;
            c.setProperty(id, prop, pack(x));
          },
        );
        if (v == null || v == value) {
          if (previewed) {
            c.endGesture();
            await c.undo();
          }
          return;
        }
        await c.setProperty(id, prop, pack(v));
        c.endGesture();
      },
    );
  }
}

/// The colours offered first in every colour row (the picker has the rest).
const mzSwatchColours = [
  Color(0xFFFFFFFF),
  Color(0xFF000000),
  MzColors.accent,
  Color(0xFFFFC857),
  Color(0xFFFF4D6D),
  Color(0xFF27AE8F),
  Color(0xFF3A7BD5),
];

/// A colour row: label, swatches (keys `rowKey-i`), and a last circle that opens the shared
/// colour picker. `trailing` holds a keyframe button where the colour can animate.
class ColourRow extends StatelessWidget {
  const ColourRow({
    super.key,
    this.label,
    required this.onPick,
    required this.rowKey,
    this.current,
    this.trailing,
  });

  /// Shown on the left; none when the row sits inside another labelled row.
  final String? label;
  final ValueChanged<Color> onPick;
  final String rowKey;
  final Color? current;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: MzSpace.xs),
      child: Row(
        children: [
          if (label != null)
            SizedBox(
              width: 72,
              child: Text(
                label!,
                style: MzType.body(
                  size: 13,
                  color: p.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, s) in mzSwatchColours.indexed)
                  Semantics(
                    button: true,
                    label: hexOf(s),
                    child: GestureDetector(
                      key: Key('$rowKey-$i'),
                      onTap: () => onPick(s),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: s,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.line),
                          boxShadow:
                              current != null &&
                                  current!.toARGB32() == s.toARGB32()
                              ? [
                                  BoxShadow(color: p.surface, spreadRadius: 2),
                                  BoxShadow(color: p.accent, spreadRadius: 4),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ),
                GestureDetector(
                  key: Key('$rowKey-custom'),
                  onTap: () async {
                    final c = await showMzColorPicker(
                      context,
                      initial: current ?? p.text,
                      title: label ?? context.l10n.colour,
                    );
                    if (c != null) onPick(c);
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          Color(0xFFFF0000),
                          Color(0xFFFFFF00),
                          Color(0xFF00FF00),
                          Color(0xFF00FFFF),
                          Color(0xFF0000FF),
                          Color(0xFFFF00FF),
                          Color(0xFFFF0000),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A keyframeable colour property (fill, stroke, shadow, glow).
class ColorPropRow extends StatelessWidget {
  const ColorPropRow({
    super.key,
    required this.c,
    required this.id,
    required this.rgba,
    required this.keyed,
    this.prop = 'fillColor',
    this.label,
  });
  final EditorController c;
  final String id;
  final List<double> rgba;
  final bool keyed;
  final String prop;

  /// Shown on the left; “Colour” when not given.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final animated = c.propsOf(id)?.animated.contains(prop) ?? false;
    final key = IconButton(
      icon: Icon(
        keyed ? Icons.diamond : Icons.diamond_outlined,
        size: 18,
        color: keyed ? p.accent : (animated ? MzColors.keyframe : p.textMuted),
      ),
      onPressed: () => c.toggleKeyframe(id, prop, keyed),
    );
    return ColourRow(
      label: label ?? context.l10n.colour,
      rowKey: 'colour-$prop',
      current: Color.from(
        alpha: 1,
        red: rgba[0],
        green: rgba[1],
        blue: rgba[2],
      ),
      onPick: (s) =>
          c.setProperty(id, prop, [s.r, s.g, s.b, rgba[3]], gesture: false),
      trailing: animated
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: Key('ease-$prop'),
                  tooltip: context.l10n.easeButton,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.show_chart,
                    size: 18,
                    color: MzColors.keyframe,
                  ),
                  onPressed: () => showEasingSheet(context, c, id, prop),
                ),
                key,
              ],
            )
          : key,
    );
  }
}
