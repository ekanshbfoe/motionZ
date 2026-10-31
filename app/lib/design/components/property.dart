import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../tokens.dart';
import 'sheet.dart';

/// One inspector property (P15): label · slider · value · ƒ · ◆. A keyframed value is orange
/// with a filled ◆; an expression-driven one has an orange ƒ and its source under the row.
class MzPropertyRow extends StatelessWidget {
  const MzPropertyRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onChangeEnd,
    this.decimals,
    this.unit = '',
    this.keyed = false,
    this.animated = false,
    this.expression,
    this.onExpression,
    this.onKeyframe,
    this.onEase,
    this.onValueTap,
    this.sliderKey,
    this.expressionKey,
    this.keyframeKey,
    this.valueKey,
    this.easeKey,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  /// Digits after the point; by default 2 for small ranges, else 0.
  final int? decimals;
  final String unit;

  /// A keyframe sits at the playhead.
  final bool keyed;

  /// The property has keyframes somewhere.
  final bool animated;

  /// The expression driving the property, if any. Its slider is then disabled: the value is
  /// computed every frame.
  final String? expression;
  final VoidCallback? onExpression;
  final VoidCallback? onKeyframe;

  /// Opens the easing graph; offered under the row while the value is animated.
  final VoidCallback? onEase;

  /// Opens the keypad for an exact value.
  final VoidCallback? onValueTap;
  final Key? sliderKey;
  final Key? expressionKey;
  final Key? keyframeKey;
  final Key? valueKey;
  final Key? easeKey;

  int get _decimals => decimals ?? (max - min <= 4 ? 2 : 0);

  String get text => '${value.toStringAsFixed(_decimals)}$unit';

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final scripted = expression != null;
    final hot = keyed || scripted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: mzMinTouch,
          child: Row(
            children: [
              const SizedBox(width: 16),
              SizedBox(
                width: 72,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(
                    size: 13,
                    color: p.textMuted,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: p.accent,
                    inactiveTrackColor: p.raised,
                    thumbColor: p.text,
                    overlayColor: p.accent.withValues(alpha: 0.12),
                    disabledActiveTrackColor: p.raised,
                    disabledThumbColor: p.textMuted,
                  ),
                  child: Slider(
                    key: sliderKey,
                    value: value.clamp(min, max).toDouble(),
                    min: min,
                    max: max,
                    onChanged: scripted ? null : onChanged,
                    onChangeEnd: onChangeEnd,
                  ),
                ),
              ),
              Semantics(
                button: onValueTap != null,
                label: '$label $text',
                excludeSemantics: true,
                child: GestureDetector(
                  key: valueKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: scripted ? null : onValueTap,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 54),
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: const BorderRadius.all(Radius.circular(9)),
                    ),
                    child: Text(
                      text,
                      style: MzType.body(
                        size: 13,
                        color: hot ? p.accent : p.text,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              if (onExpression != null)
                IconButton(
                  key: expressionKey,
                  tooltip: scripted ? l.editExpression : l.addExpression,
                  icon: Icon(
                    Icons.functions,
                    size: 19,
                    color: scripted ? p.accent : p.textMuted,
                  ),
                  onPressed: onExpression,
                ),
              if (onKeyframe != null)
                IconButton(
                  key: keyframeKey,
                  tooltip: keyed ? l.removeKeyframe : l.addKeyframe,
                  icon: Icon(
                    keyed ? Icons.diamond : Icons.diamond_outlined,
                    size: 18,
                    color: keyed
                        ? p.accent
                        : (animated ? MzColors.keyframe : p.textMuted),
                  ),
                  onPressed: onKeyframe,
                )
              else
                const SizedBox(width: 8),
            ],
          ),
        ),
        if (animated && !scripted && onEase != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(88, 0, 16, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MzEaseChip(key: easeKey, onTap: onEase!),
            ),
          ),
        if (scripted)
          Padding(
            padding: const EdgeInsets.fromLTRB(88, 0, 16, 8),
            child: GestureDetector(
              onTap: onExpression,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.12),
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                ),
                child: Text(
                  'ƒ $expression',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.mono(size: 11, color: p.accent),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Asks for an exact number with a keypad sheet: quick steps, digits, ✓. `onPreview` sees each
/// valid value as it is typed (to show it live on the canvas). Returns the value, or null.
Future<double?> showMzKeypad(
  BuildContext context, {
  required String label,
  required double initial,
  required int decimals,
  double? min,
  double? max,
  double? reset,
  double step = 0.1,
  ValueChanged<double>? onPreview,
}) => showMzSheet<double>(
  context: context,
  initial: 0.62,
  min: 0.4,
  max: 0.7,
  builder: (context, _) => _Keypad(
    label: label,
    initial: initial,
    decimals: decimals,
    min: min,
    max: max,
    reset: reset,
    step: step,
    onPreview: onPreview,
  ),
);

class _Keypad extends StatefulWidget {
  const _Keypad({
    required this.label,
    required this.initial,
    required this.decimals,
    required this.min,
    required this.max,
    required this.reset,
    required this.step,
    required this.onPreview,
  });

  final String label;
  final double initial;
  final int decimals;
  final double? min;
  final double? max;
  final double? reset;
  final double step;
  final ValueChanged<double>? onPreview;

  @override
  State<_Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<_Keypad> {
  late String _text = widget.initial.toStringAsFixed(widget.decimals);

  double? get _value => double.tryParse(_text);

  double _clamp(double v) => v
      .clamp(
        widget.min ?? double.negativeInfinity,
        widget.max ?? double.infinity,
      )
      .toDouble();

  void _set(String t) {
    setState(() => _text = t);
    final v = _value;
    if (v != null) widget.onPreview?.call(_clamp(v));
  }

  void _key(String k) {
    if (k == '⌫') {
      _set(_text.isEmpty ? '' : _text.substring(0, _text.length - 1));
    } else if (k == '−') {
      _set(_text.startsWith('-') ? _text.substring(1) : '-$_text');
    } else if (k == '.') {
      if (!_text.contains('.')) _set(_text.isEmpty ? '0.' : '$_text.');
    } else {
      _set(_text == '0' ? k : '$_text$k');
    }
  }

  void _apply(double Function(double) f) => _set(
    _clamp(f(_value ?? widget.initial)).toStringAsFixed(widget.decimals),
  );

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    Widget key(String k, {Color? bg, Color? fg, IconData? icon}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: bg ?? p.card,
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          child: InkWell(
            key: Key('keypad-$k'),
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            onTap: () => k == '✓'
                ? Navigator.of(context)
                      .pop(_value == null ? null : _clamp(_value!))
                : _key(k),
            child: SizedBox(
              height: 44,
              child: Center(
                child: icon != null
                    ? Icon(icon, color: fg ?? p.text, size: k == '✓' ? 30 : 24)
                    : Text(
                        k,
                        style: MzType.body(
                          size: 22,
                          color: fg ?? p.text,
                          weight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
    // `name` keys the button (`step-Reset`) in every language; `label` is what it shows.
    Widget step(String label, double Function(double) f, {String? name}) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Material(
              color: p.raised,
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              child: InkWell(
                key: Key('step-${name ?? label}'),
                onTap: () => _apply(f),
                child: SizedBox(
                  height: 36,
                  child: Center(
                    child: Text(
                      label,
                      style: MzType.body(
                        size: 12,
                        color: p.text,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return MzSheet(
      title: widget.label,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  _text.isEmpty ? '0' : _text,
                  key: const Key('keypad-value'),
                  style: MzType.display(28, color: p.text),
                ),
              ),
            ),
            Row(
              children: [
                step('×0.5', (v) => v * 0.5),
                step('−${widget.step}', (v) => v - widget.step),
                step('+${widget.step}', (v) => v + widget.step),
                step('×2', (v) => v * 2),
                if (widget.reset != null)
                  step(
                    context.l10n.resetValue,
                    (_) => widget.reset!,
                    name: 'Reset',
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (final row in const [
              ['7', '8', '9', '⌫'],
              ['4', '5', '6', '−'],
              ['1', '2', '3', '.'],
            ])
              Row(
                children: [
                  for (final k in row)
                    k == '⌫' ? key(k, icon: Icons.backspace_outlined) : key(k),
                ],
              ),
            Row(
              children: [
                key('0'),
                key('✓', bg: p.accent, fg: p.onAccent, icon: Icons.check),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The small “Ease” chip under an animated value: opens the easing graph of its keyframes.
class MzEaseChip extends StatelessWidget {
  const MzEaseChip({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: MzColors.keyframe.withValues(alpha: 0.14),
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.show_chart, size: 16, color: MzColors.keyframe),
              const SizedBox(width: 4),
              Text(
                context.l10n.easeButton,
                style: MzType.body(
                  size: 12,
                  weight: FontWeight.w800,
                  color: p.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
