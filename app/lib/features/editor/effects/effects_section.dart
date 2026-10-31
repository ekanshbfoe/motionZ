import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import '../inspector_widgets.dart';
import '../expressions/expression_sheet.dart';
import '../transform/easing_editor.dart';
import 'effect_browser_page.dart';
import 'effect_catalog.dart';

typedef Json = Map<String, Object?>;

/// Every blend mode, in the document's names, grouped like most editors list them.
const blendModes = [
  'normal',
  'darken',
  'multiply',
  'colorBurn',
  'linearBurn',
  'darkerColor',
  'lighten',
  'screen',
  'colorDodge',
  'linearDodge',
  'lighterColor',
  'overlay',
  'softLight',
  'hardLight',
  'vividLight',
  'linearLight',
  'pinLight',
  'hardMix',
  'difference',
  'exclusion',
  'subtract',
  'divide',
  'hue',
  'saturation',
  'color',
  'luminosity',
  'mask',
  'cutout',
  'intersect',
];

/// "softLight" → "Soft light": the fallback for names without a translation (effect choices).
String modeLabel(String m) {
  final spaced = m.replaceAllMapped(
    RegExp('[A-Z]'),
    (x) => ' ${x[0]!.toLowerCase()}',
  );
  return spaced[0].toUpperCase() + spaced.substring(1);
}

/// A blend mode's name in the current language; the document keeps the id.
String blendModeLabel(AppLocalizations l, String m) => switch (m) {
  'normal' => l.blendNormal,
  'darken' => l.blendDarken,
  'multiply' => l.blendMultiply,
  'colorBurn' => l.blendColorBurn,
  'linearBurn' => l.blendLinearBurn,
  'darkerColor' => l.blendDarkerColor,
  'lighten' => l.blendLighten,
  'screen' => l.blendScreen,
  'colorDodge' => l.blendColorDodge,
  'linearDodge' => l.blendLinearDodge,
  'lighterColor' => l.blendLighterColor,
  'overlay' => l.blendOverlay,
  'softLight' => l.blendSoftLight,
  'hardLight' => l.blendHardLight,
  'vividLight' => l.blendVividLight,
  'linearLight' => l.blendLinearLight,
  'pinLight' => l.blendPinLight,
  'hardMix' => l.blendHardMix,
  'difference' => l.blendDifference,
  'exclusion' => l.blendExclusion,
  'subtract' => l.blendSubtract,
  'divide' => l.blendDivide,
  'hue' => l.blendHue,
  'saturation' => l.blendSaturation,
  'color' => l.blendColor,
  'luminosity' => l.blendLuminosity,
  'mask' => l.blendMask,
  'cutout' => l.blendCutout,
  'intersect' => l.blendIntersect,
  _ => modeLabel(m),
};

/// Blend mode and clipping for the selected layer.
class LayerSection extends StatelessWidget {
  const LayerSection({
    super.key,
    required this.c,
    required this.id,
    required this.style,
  });
  final EditorController c;
  final String id;
  final Json style;

  @override
  Widget build(BuildContext context) {
    final blend = style['blend'] as String? ?? 'normal';
    final clip = style['clipToBelow'] == true;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(l.fxBlend, style: const TextStyle(fontSize: 12)),
            ),
            Expanded(
              child: DropdownButton<String>(
                key: const Key('blendMode'),
                isExpanded: true,
                value: blendModes.contains(blend) ? blend : 'normal',
                items: [
                  for (final m in blendModes)
                    DropdownMenuItem(
                      value: m,
                      child: Text(blendModeLabel(l, m)),
                    ),
                ],
                onChanged: (m) => m == null ? null : c.setBlend(id, m),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                l.fxClipToBelow,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            Switch(
              key: const Key('clipToBelow'),
              value: clip,
              onChanged: (v) => c.setClip(id, v),
            ),
          ],
        ),
      ],
    );
  }
}

/// The layer's effect stack with editors for every parameter, generated from the effect's
/// definition.
class EffectsSection extends StatelessWidget {
  const EffectsSection({
    super.key,
    required this.c,
    required this.id,
    this.onAddEffect,
  });
  final EditorController c;
  final String id;
  final VoidCallback? onAddEffect;

  @override
  Widget build(BuildContext context) {
    final stack = c.effectsOf(id);
    final p = MzPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: MzSpace.m, bottom: MzSpace.s),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.fxEffectsCount(stack.length),
                  style: MzType.label(color: p.textMuted),
                ),
              ),
              if (c.copiedEffects != null)
                TextButton.icon(
                  key: const Key('effectsPaste'),
                  icon: const Icon(Icons.content_paste, size: 18),
                  label: Text(context.l10n.fxPasteEffects),
                  onPressed: () => c.pasteEffects([id]),
                ),
            ],
          ),
        ),
        for (final (i, fx) in stack.indexed)
          _EffectCard(
            key: ValueKey(fx['id']),
            c: c,
            id: id,
            fx: fx,
            index: i,
            count: stack.length,
          ),
        if (onAddEffect != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: MzSpace.m),
            child: MzSlabButton(
              key: const Key('addEffect'),
              label: context.l10n.fxAddEffect,
              icon: Icons.add,
              onTap: onAddEffect,
            ),
          ),
      ],
    );
  }
}

/// One effect of the stack: on/off, its name, order, remove, and its settings (folded away
/// with the chevron).
class _EffectCard extends StatefulWidget {
  const _EffectCard({
    super.key,
    required this.c,
    required this.id,
    required this.fx,
    required this.index,
    required this.count,
  });
  final EditorController c;
  final String id;
  final Json fx;
  final int index;
  final int count;

  @override
  State<_EffectCard> createState() => _EffectCardState();
}

class _EffectCardState extends State<_EffectCard> {
  bool _open = true;

  /// Every setting, not just the essentials.
  bool _all = false;

  /// The preset tapped last, shown picked until another is.
  String? _preset;

  String get fxId => widget.fx['id']! as String;

  /// The effect's Look or category, as the browser names it.
  String? _category(AppLocalizations l) {
    final raw = widget.fx['category'] as String? ?? '';
    if (raw.isEmpty) return null;
    return looks.contains(raw)
        ? lookLabel(l, raw)
        : groupLabel(l, groupOf(raw));
  }

  Widget _menuRow(IconData i, String label) => Row(
    children: [Icon(i, size: 18), const SizedBox(width: 12), Text(label)],
  );

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = widget.c;
    final index = widget.index;
    final enabled = widget.fx['enabled'] == true;
    final params = (widget.fx['params'] as List? ?? const []).cast<Json>();
    Widget icon(IconData i, String tip, VoidCallback? onTap, {Key? key}) =>
        IconButton(
          key: key,
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          icon: Icon(i, size: 19, color: onTap == null ? p.line : p.textMuted),
          onPressed: onTap,
        );
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Container(
        key: Key('effect-$index'),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: const BorderRadius.all(MzRadius.l),
          border: Border.all(
            color: _open && enabled ? p.accent : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                icon(
                  enabled ? Icons.visibility : Icons.visibility_off,
                  enabled ? l.fxTurnOff : l.fxTurnOn,
                  () => c.setEffectEnabled(widget.id, fxId, !enabled),
                  key: Key('effectOn-$index'),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(9)),
                  child: SizedBox.square(
                    dimension: 36,
                    child: EffectThumb(
                      backend: c.backend,
                      id: widget.fx['effect'] as String? ?? '',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName(widget.fx['name'] as String? ?? ''),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(
                          size: 14,
                          color: p.text,
                          weight: FontWeight.w800,
                        ),
                      ),
                      if (_category(l) case final cat?)
                        Text(
                          cat,
                          maxLines: 1,
                          style: MzType.body(size: 11, color: p.textMuted),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  key: Key('effectMenu-$index'),
                  tooltip: l.more,
                  icon: Icon(Icons.more_vert, size: 20, color: p.textMuted),
                  onSelected: (a) => switch (a) {
                    'up' => c.moveEffect(widget.id, fxId, index - 1),
                    'down' => c.moveEffect(widget.id, fxId, index + 1),
                    'solo' => c.soloEffect(widget.id, fxId),
                    'duplicate' => c.duplicateEffect(widget.id, fxId),
                    'copy' => c.copyEffects(widget.id, fxId),
                    'reset' => c.resetEffect(widget.id, fxId),
                    _ => c.removeEffect(widget.id, fxId),
                  },
                  itemBuilder: (_) => [
                    if (index > 0)
                      PopupMenuItem(
                        value: 'up',
                        child: _menuRow(Icons.arrow_upward, l.fxMoveUp),
                      ),
                    if (index < widget.count - 1)
                      PopupMenuItem(
                        value: 'down',
                        child: _menuRow(Icons.arrow_downward, l.fxMoveDown),
                      ),
                    PopupMenuItem(
                      key: Key('effectSolo-$index'),
                      value: 'solo',
                      child: _menuRow(Icons.center_focus_strong, l.fxSolo),
                    ),
                    PopupMenuItem(
                      key: Key('effectDuplicate-$index'),
                      value: 'duplicate',
                      child: _menuRow(Icons.content_copy, l.duplicate),
                    ),
                    PopupMenuItem(
                      key: Key('effectCopy-$index'),
                      value: 'copy',
                      child: _menuRow(Icons.copy_all, l.fxCopyEffect),
                    ),
                    PopupMenuItem(
                      key: Key('effectReset-$index'),
                      value: 'reset',
                      child: _menuRow(Icons.restart_alt, l.fxResetSettings),
                    ),
                    PopupMenuItem(
                      key: Key('effectRemove-$index'),
                      value: 'remove',
                      child: _menuRow(Icons.delete_outline, l.remove),
                    ),
                  ],
                ),
                icon(
                  _open ? Icons.expand_less : Icons.expand_more,
                  _open ? l.fxFold : l.fxShowSettings,
                  () => setState(() => _open = !_open),
                  key: Key('effectFold-$index'),
                ),
              ],
            ),
            if (_open)
              ...() {
                final shown = visibleParams(params);
                final essentials = essentialParams(shown);
                final more = shown.length > essentials.length;
                final presets = (widget.fx['presets'] as List? ?? const [])
                    .cast<Json>();
                return [
                  if (presets.isNotEmpty)
                    SingleChildScrollView(
                      key: Key('fxPresets-$index'),
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
                      child: Row(
                        children: [
                          for (final pr in presets) ...[
                            MzChip(
                              key: Key('fxPreset-$index-${pr['id']}'),
                              label: pr['label'] as String,
                              selected: _preset == pr['id'],
                              onTap: () {
                                setState(() => _preset = pr['id'] as String);
                                c.applyEffectPreset(
                                  widget.id,
                                  fxId,
                                  pr['id'] as String,
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  for (final param in _all || !more ? shown : essentials)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: _ParamEditor(
                        c: c,
                        id: widget.id,
                        fxId: fxId,
                        p: param,
                      ),
                    ),
                  if (more)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                      child: MzChip(
                        key: Key('fxAll-$index'),
                        label: _all
                            ? l.fxEssentials
                            : l.fxAllSettings(
                                shown.where((x) => !_isLabel(x)).length,
                              ),
                        icon: _all ? Icons.unfold_less : Icons.tune,
                        onTap: () => setState(() => _all = !_all),
                      ),
                    ),
                ];
              }(),
          ],
        ),
      ),
    );
  }
}

bool _isLabel(Json p) => p['kind'] == 'section' || p['kind'] == 'tip';

/// The settings to show: not hidden, and allowed by the switches and choices that control
/// them (Gold's `enableTargets`).
List<Json> visibleParams(List<Json> params) {
  final controlled = <String>{};
  final allowed = <String>{};
  for (final p in params) {
    final targets = [
      for (final t in (p['targets'] as List? ?? const []))
        [for (final x in t as List) x as String],
    ];
    if (targets.isEmpty) continue;
    for (final t in targets) {
      controlled.addAll(t);
    }
    final v = (p['value'] as Json?)?['v'];
    if (p['kind'] == 'bool') {
      if (v == true) allowed.addAll(targets.first);
    } else if (p['kind'] == 'choice') {
      final i = (p['options'] as List? ?? const []).indexOf(v);
      if (i >= 0 && i < targets.length) allowed.addAll(targets[i]);
    }
  }
  final shown = [
    for (final p in params)
      if (p['hidden'] != true &&
          (!controlled.contains(p['name']) || allowed.contains(p['name'])))
        p,
  ];
  // A heading with nothing under it before the next heading is dropped.
  return [
    for (final (i, p) in shown.indexed)
      if (p['kind'] != 'section' ||
          (i + 1 < shown.length && shown[i + 1]['kind'] != 'section'))
        p,
  ];
}

/// The few settings a beginner needs: the first four that are not headings.
List<Json> essentialParams(List<Json> shown) => [
  ...shown.where((p) => !_isLabel(p)).take(4),
];

/// How a number reads for its Gold display type.
String formatValue(double v, String display, double min, double max) =>
    switch (display) {
      'percent' || 'relative-percent' => '${(v * 100).round()}%',
      'angle' || 'angle-range' => '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)}°',
      'seconds' => '${v.toStringAsFixed(2)} s',
      'frames' => '${v.round()} f',
      'hz' => '${v.toStringAsFixed(v < 10 ? 1 : 0)} Hz',
      'rpm' => '${v.round()} rpm',
      'kelvin' => '${v.round()} K',
      'integer' => '${v.round()}',
      _ => v.toStringAsFixed(max - min <= 4 ? 2 : (max - min <= 40 ? 1 : 0)),
    };

/// A slider position (0..1) for `v`, on a log scale when asked (and possible).
double sliderPos(double v, double min, double max, bool log) {
  if (max <= min) return 0;
  if (log && min > 0) {
    return (math.log(v.clamp(min, max) / min) / math.log(max / min)).clamp(
      0,
      1,
    );
  }
  return ((v - min) / (max - min)).clamp(0, 1);
}

/// The value for slider position `t`, snapped to `step`.
double sliderValue(double t, double min, double max, bool log, double? step) {
  var v = log && min > 0 ? min * math.pow(max / min, t) : min + (max - min) * t;
  if (step != null && step > 0) v = (v / step).round() * step;
  return v.clamp(min, max).toDouble();
}

/// Euler angles in degrees (roll about x, pitch about y, yaw about z; applied x, then y,
/// then z) → quaternion x, y, z, w.
List<double> eulerToQuat(double x, double y, double z) {
  double h(double d) => d * math.pi / 360;
  final (cx, sx) = (math.cos(h(x)), math.sin(h(x)));
  final (cy, sy) = (math.cos(h(y)), math.sin(h(y)));
  final (cz, sz) = (math.cos(h(z)), math.sin(h(z)));
  return [
    sx * cy * cz - cx * sy * sz,
    cx * sy * cz + sx * cy * sz,
    cx * cy * sz - sx * sy * cz,
    cx * cy * cz + sx * sy * sz,
  ];
}

/// Quaternion x, y, z, w → Euler degrees (inverse of [eulerToQuat]).
List<double> quatToEuler(List<double> q) {
  final (x, y, z, w) = (q[0], q[1], q[2], q[3]);
  double d(double r) => r * 180 / math.pi;
  final sinp = (2 * (w * y - z * x)).clamp(-1.0, 1.0);
  return [
    d(math.atan2(2 * (w * x + y * z), 1 - 2 * (x * x + y * y))),
    d(math.asin(sinp)),
    d(math.atan2(2 * (w * z + x * y), 1 - 2 * (y * y + z * z))),
  ];
}

class _ParamEditor extends StatelessWidget {
  const _ParamEditor({
    required this.c,
    required this.id,
    required this.fxId,
    required this.p,
  });
  final EditorController c;
  final String id;
  final String fxId;
  final Json p;

  String get name => p['name']! as String;
  String get label => p['label'] as String? ?? name;
  Object? get v => (p['value'] as Json?)?['v'];

  void _set(String type, Object? value, {bool gesture = false}) =>
      c.setEffectParam(id, fxId, name, {
        'type': type,
        'v': value,
      }, gesture: gesture);

  /// The parameter's value as numbers, for checking an expression.
  List<double> get _sample => switch (v) {
    final num n => [n.toDouble()],
    final List<Object?> l => [for (final x in l) (x as num? ?? 0).toDouble()],
    final Map<String, Object?> m => [
      for (final x in m.values) (x as num? ?? 0).toDouble(),
    ],
    _ => [0],
  };

  Widget _labelled(
    BuildContext context,
    Widget child, {
    bool keyframeable = false,
  }) {
    final keyed = p['keyedHere'] == true;
    final animated = p['animated'] == true;
    final expression = p['expression'] as String?;
    final l = context.l10n;
    final row = Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(child: child),
        if (keyframeable)
          Builder(
            builder: (context) => IconButton(
              key: Key('fxExpr-$fxId-$name'),
              tooltip: expression == null ? l.addExpression : l.editExpression,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.functions,
                size: 18,
                color: expression == null
                    ? MzPalette.of(context).textMuted
                    : MzColors.accent,
              ),
              onPressed: () async {
                final src = await ExpressionSheet.show(
                  context,
                  label: label,
                  initial: expression,
                  sample: _sample,
                  check: c.backend.checkExpression,
                );
                if (src != null) {
                  await c.setEffectExpression(id, fxId, name, src);
                }
              },
            ),
          ),
        if (keyframeable)
          IconButton(
            key: Key('fxKey-$fxId-$name'),
            tooltip: keyed ? l.removeKeyframe : l.addKeyframe,
            icon: Icon(
              keyed ? Icons.diamond : Icons.diamond_outlined,
              size: 18,
              color: keyed || animated
                  ? MzColors.keyframe
                  : MzPalette.of(context).textMuted,
            ),
            onPressed: () => c.toggleEffectKeyframe(id, fxId, name, keyed),
          ),
      ],
    );
    if (!keyframeable || !animated || expression != null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: 72, bottom: 4),
          child: MzEaseChip(
            key: Key('fxEase-$fxId-$name'),
            onTap: () => showEasingSheet(context, c, id, name, fx: fxId),
          ),
        ),
      ],
    );
  }

  Widget _slider(
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    int? divisions,
    String? suffix,
    String? display,
    double? step,
    bool log = false,
    String? keySuffix,
  }) {
    final text = display == null
        ? '${value.toStringAsFixed(max - min <= 4 ? 2 : 0)}${suffix ?? ''}'
        : formatValue(value, display, min, max);
    return Row(
      children: [
        Expanded(
          child: Slider(
            key: Key('fxSlider-$fxId-$name${keySuffix ?? ''}'),
            value: sliderPos(value, min, max, log),
            divisions: divisions,
            onChanged: (t) => onChanged(sliderValue(t, min, max, log, step)),
            onChangeEnd: (_) => c.endGesture(),
          ),
        ),
        SizedBox(
          width: 60,
          child: Text(
            text,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final min = (p['min'] as num?)?.toDouble() ?? 0;
    final max = (p['max'] as num?)?.toDouble() ?? 1;
    switch (p['kind']) {
      case 'float':
        final unit = switch (p['unit']) {
          'deg' => '°',
          'px' => '',
          _ => '',
        };
        final display = p['display'] as String?;
        final step = (p['step'] as num?)?.toDouble();
        final whole = display == 'integer' || display == 'frames';
        final steps = whole ? (max - min).round() : null;
        return _labelled(
          context,
          _slider(
            (v as num?)?.toDouble() ?? min,
            min,
            max,
            (x) => _set('float', x, gesture: true),
            suffix: unit,
            display: display,
            step: whole ? 1 : step,
            log: p['logscale'] == true,
            divisions: steps != null && steps > 0 && steps <= 200
                ? steps
                : null,
          ),
          keyframeable: true,
        );
      case 'section':
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 2),
          child: Text(
            label.toUpperCase(),
            style: MzType.body(
              size: 10.5,
              color: MzPalette.of(context).textMuted,
              weight: FontWeight.w800,
            ).copyWith(letterSpacing: 1),
          ),
        );
      case 'tip':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            label,
            style: MzType.body(
              size: 11,
              color: MzPalette.of(context).textMuted,
            ),
          ),
        );
      case 'offset':
        final xy =
            (v as List?)?.map((e) => (e as num).toDouble()).toList() ??
            [0.0, 0.0];
        // Pixels from the layer's centre; without a range, a screen's worth either way.
        final lo = (p['min'] as num?)?.toDouble() ?? -1000;
        final hi = (p['max'] as num?)?.toDouble() ?? 1000;
        return _labelled(
          context,
          Column(
            children: [
              _slider(
                xy[0],
                math.min(lo, xy[0]),
                math.max(hi, xy[0]),
                (x) => _set('point', [x, xy[1]], gesture: true),
                suffix: ' x',
                keySuffix: '-x',
              ),
              _slider(
                xy[1],
                math.min(lo, xy[1]),
                math.max(hi, xy[1]),
                (y) => _set('point', [xy[0], y], gesture: true),
                suffix: ' y',
                keySuffix: '-y',
              ),
            ],
          ),
          keyframeable: true,
        );
      case 'vec3':
        final xyz =
            (v as List?)?.map((e) => (e as num).toDouble()).toList() ??
            [0.0, 0.0, 0.0];
        return _labelled(
          context,
          Column(
            children: [
              for (final i in [0, 1, 2])
                _slider(
                  xyz[i],
                  math.min(-360, xyz[i]),
                  math.max(360, xyz[i]),
                  (x) => _set('vec3', [
                    for (final j in [0, 1, 2]) j == i ? x : xyz[j],
                  ], gesture: true),
                  suffix: ' ${'xyz'[i]}',
                  keySuffix: '-${'xyz'[i]}',
                ),
            ],
          ),
          keyframeable: true,
        );
      case 'orient':
        final q =
            (v as List?)?.map((e) => (e as num).toDouble()).toList() ??
            [0.0, 0.0, 0.0, 1.0];
        final e = quatToEuler(q);
        return _labelled(
          context,
          Column(
            children: [
              for (final i in [0, 1, 2])
                _slider(
                  e[i],
                  -180,
                  180,
                  (x) {
                    final n = [
                      for (final j in [0, 1, 2]) j == i ? x : e[j],
                    ];
                    _set('quat', eulerToQuat(n[0], n[1], n[2]), gesture: true);
                  },
                  display: 'angle',
                  keySuffix: '-${'xyz'[i]}',
                ),
            ],
          ),
          keyframeable: true,
        );
      case 'hue':
        final hs =
            (v as List?)?.map((e) => (e as num).toDouble()).toList() ??
            [0.0, 0.0];
        return _labelled(
          context,
          Column(
            children: [
              _slider(
                hs[0],
                0,
                360,
                (x) => _set('point', [x, hs[1]], gesture: true),
                display: 'angle',
                keySuffix: '-hue',
              ),
              _slider(
                hs[1],
                0,
                1,
                (x) => _set('point', [hs[0], x], gesture: true),
                display: 'percent',
                keySuffix: '-amount',
              ),
            ],
          ),
          keyframeable: true,
        );
      case 'int':
        return _labelled(
          context,
          _slider(
            (v as num?)?.toDouble() ?? min,
            min,
            max,
            (x) => _set('int', x.round(), gesture: true),
            divisions: (max - min).round().clamp(1, 1000),
          ),
        );
      case 'bool':
        return _labelled(
          context,
          Align(
            alignment: Alignment.centerLeft,
            child: Switch(
              key: Key('fxBool-$fxId-$name'),
              value: v == true,
              onChanged: (x) => _set('bool', x),
            ),
          ),
        );
      case 'color':
        return _labelled(
          context,
          ColourRow(
            rowKey: 'fxColour-$fxId-$name',
            onPick: (s) => _set('color', [s.r, s.g, s.b, s.a]),
          ),
          keyframeable: true,
        );
      case 'point':
        final xy =
            (v as List?)?.map((e) => (e as num).toDouble()).toList() ??
            [0.5, 0.5];
        return _labelled(
          context,
          Column(
            children: [
              _slider(
                xy[0],
                0,
                1,
                (x) => _set('point', [x, xy[1]], gesture: true),
              ),
              _slider(
                xy[1],
                0,
                1,
                (y) => _set('point', [xy[0], y], gesture: true),
              ),
            ],
          ),
          keyframeable: true,
        );
      case 'choice':
        final options = (p['options'] as List? ?? const []).cast<String>();
        // Translated options, when the engine has them.
        final shown = (p['optionLabels'] as List? ?? const []).cast<String>();
        return _labelled(
          context,
          DropdownButton<String>(
            key: Key('fxChoice-$fxId-$name'),
            isExpanded: true,
            value: options.contains(v) ? v as String : options.firstOrNull,
            items: [
              for (final (i, o) in options.indexed)
                DropdownMenuItem(
                  value: o,
                  // Our ids read as words; Gold labels are already words.
                  child: Text(
                    i < shown.length
                        ? shown[i]
                        : o.contains(RegExp('[A-Z ]'))
                        ? o
                        : modeLabel(o.replaceAll('_', ' ')),
                  ),
                ),
            ],
            onChanged: (o) => o == null ? null : _set('choice', o),
          ),
        );
      case 'lut':
        return _labelled(
          context,
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('fxLut-$fxId-$name'),
              icon: const Icon(Icons.file_open_outlined, size: 18),
              label: Text(
                v == null
                    ? context.l10n.fxChooseCube
                    : context.l10n.fxReplaceCube,
              ),
              onPressed: () async {
                final files = await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: const ['cube'],
                );
                final f = files.firstOrNull;
                if (f?.path == null) return;
                await c.importLutInto(id, fxId, name, f!.path!, f.name);
              },
            ),
          ),
        );
      case 'layer':
        final layers = c.elements.where((e) => e.id != id).toList();
        final current = layers.any((e) => e.id == v) ? v as String : null;
        return _labelled(
          context,
          DropdownButton<String?>(
            key: Key('fxLayer-$fxId-$name'),
            isExpanded: true,
            value: current,
            hint: Text(context.l10n.none),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(context.l10n.none),
              ),
              for (final ElementInfo e in layers)
                DropdownMenuItem(value: e.id, child: Text(e.name)),
            ],
            onChanged: (l) => _set('layer', l),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
