import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import '../inspector_widgets.dart';
import '../expressions/expression_sheet.dart';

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
          child: Text(
            context.l10n.fxEffectsCount(stack.length),
            style: MzType.label(color: p.textMuted),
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

  String get fxId => widget.fx['id']! as String;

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
                Expanded(
                  child: Text(
                    widget.fx['name'] as String? ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 14,
                      color: p.text,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
                icon(
                  Icons.arrow_upward,
                  l.fxMoveUp,
                  index == 0
                      ? null
                      : () => c.moveEffect(widget.id, fxId, index - 1),
                ),
                icon(
                  Icons.arrow_downward,
                  l.fxMoveDown,
                  index == widget.count - 1
                      ? null
                      : () => c.moveEffect(widget.id, fxId, index + 1),
                ),
                icon(
                  Icons.close,
                  l.remove,
                  () => c.removeEffect(widget.id, fxId),
                  key: Key('effectRemove-$index'),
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
              for (final param in params)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _ParamEditor(
                    c: c,
                    id: widget.id,
                    fxId: fxId,
                    p: param,
                  ),
                ),
          ],
        ),
      ),
    );
  }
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
    return Row(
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
  }

  Widget _slider(
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    int? divisions,
    String? suffix,
  }) {
    return Row(
      children: [
        Expanded(
          child: Slider(
            key: Key('fxSlider-$fxId-$name'),
            value: value.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: (_) => c.endGesture(),
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            '${value.toStringAsFixed(max - min <= 4 ? 2 : 0)}${suffix ?? ''}',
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
        return _labelled(
          context,
          _slider(
            (v as num?)?.toDouble() ?? min,
            min,
            max,
            (x) => _set('float', x, gesture: true),
            suffix: unit,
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
        return _labelled(
          context,
          DropdownButton<String>(
            key: Key('fxChoice-$fxId-$name'),
            isExpanded: true,
            value: options.contains(v) ? v as String : options.firstOrNull,
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o,
                  child: Text(modeLabel(o.replaceAll('_', ' '))),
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
