import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';
import '../editor_controller.dart';
import '../inspector_widgets.dart';
import 'style_json.dart';

const _swatches = [
  Color(0xFFFFFFFF),
  Color(0xFF000000),
  Color(0xFF7C6CF2),
  Color(0xFFFF4D6D),
  Color(0xFFFFC857),
  Color(0xFF27AE8F),
  Color(0xFF3A7BD5),
];

/// Style controls for the selected layer: text, fill, shape, stroke and effects. Numbers that
/// can animate go through keyframeable properties; structural choices go through style patches.
class StyleSections extends StatelessWidget {
  const StyleSections({
    super.key,
    required this.c,
    required this.id,
    required this.props,
    required this.style,
    this.onPickFont,
    this.page,
  });

  final EditorController c;
  final String id;
  final ElementProps props;
  final Json style;
  final VoidCallback? onPickFont;

  /// Only this inspector page's sections (`text`, `fill`, `outline`); all when null.
  final String? page;

  String get kind => style['kind'] as String? ?? '';

  bool _on(String p) => page == null || page == p;

  @override
  Widget build(BuildContext context) {
    final fillable = kind == 'shape' || kind == 'text';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (kind == 'text' && _on('text')) _TextSection(this),
        if (fillable && _on('fill')) _FillSection(this),
        if (props.cornerRadius != null && _on('fill'))
          PropSlider(
            c: c,
            id: id,
            prop: 'cornerRadius',
            label: 'Corners',
            value: props.cornerRadius!,
            min: 0,
            max: 400,
            props: props,
            pack: (r) => [r],
          ),
        if (kind == 'shape' && _on('fill')) _ShapeParams(this),
        if (fillable && _on('outline')) _StrokeSection(this),
        if (kind != 'audio' && kind != 'adjustment' && _on('outline'))
          _EffectsSection(this),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.on, this.onChanged, this.switchKey});
  final String title;
  final bool? on;
  final ValueChanged<bool>? onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: MzSpace.m),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.labelLarge),
        ),
        if (on != null)
          Switch(key: switchKey, value: on!, onChanged: onChanged),
      ],
    ),
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.choiceKey,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final Key choiceKey;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: MzSpace.xs),
    child: SegmentedButton<T>(
      key: choiceKey,
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        for (final MapEntry(:key, value: label) in options.entries)
          ButtonSegment(value: key, label: Text(label)),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    ),
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches({
    required this.label,
    required this.onPick,
    required this.rowKey,
  });
  final String label;
  final ValueChanged<Color> onPick;
  final String rowKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: MzSpace.xs),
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
              for (final (i, s) in _swatches.indexed)
                GestureDetector(
                  key: Key('$rowKey-$i'),
                  onTap: () => onPick(s),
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
      ],
    ),
  );
}

// ------------------------------------------------------------------ text

class _TextSection extends StatelessWidget {
  const _TextSection(this.s);
  final StyleSections s;

  @override
  Widget build(BuildContext context) {
    final f = s.style['font'] as Json? ?? const {};
    final family = f['family'] as String? ?? 'Inter';
    final weight = (f['weight'] as num? ?? 400).toInt();
    final align = s.style['align'] as String? ?? 'left';
    final p = s.props;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header('Text'),
        Row(
          children: [
            Expanded(
              child: Text(
                '$family · $weight',
                key: const Key('fontName'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
            TextButton(
              key: const Key('pickFont'),
              onPressed: s.onPickFont,
              child: const Text('Font'),
            ),
          ],
        ),
        _Choice<int>(
          choiceKey: const Key('fontWeight'),
          value: weight >= 600 ? 700 : 400,
          options: const {400: 'Regular', 700: 'Bold'},
          onChanged: (w) =>
              s.c.setStyle(s.id, {'font': withKey(Json.of(f), 'weight', w)}),
        ),
        _Choice<String>(
          choiceKey: const Key('textAlign'),
          value: align,
          options: const {
            'left': 'Left',
            'center': 'Centre',
            'right': 'Right',
            'justify': 'Justify',
          },
          onChanged: (a) => s.c.setStyle(s.id, {'align': a}),
        ),
        if (p.letterSpacing != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'letterSpacing',
            label: 'Spacing',
            value: p.letterSpacing!,
            min: -0.1,
            max: 1,
            props: p,
            pack: (v) => [v],
          ),
        if (p.lineSpacing != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'lineSpacing',
            label: 'Lines',
            value: p.lineSpacing!,
            min: 0.6,
            max: 3,
            props: p,
            pack: (v) => [v],
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ fill

class _FillSection extends StatelessWidget {
  const _FillSection(this.s);
  final StyleSections s;

  @override
  Widget build(BuildContext context) {
    final fill = s.style['fill'] as Json? ?? const {'type': 'none'};
    final type = fill['type'] as String? ?? 'none';
    final kind = type == 'gradient'
        ? fill['kind'] as String? ?? 'linear'
        : type;
    final colors = type == 'gradient' ? gradientColors(fill) : null;
    final solid = s.props.fillRgba;
    final base = solid == null
        ? const Color(0xFFFFFFFF)
        : Color.from(
            alpha: solid[3],
            red: solid[0],
            green: solid[1],
            blue: solid[2],
          );
    void setKind(String k) {
      final Json next = switch (k) {
        'none' => {'type': 'none'},
        'solid' => solidFill(colors?.$1 ?? base),
        _ => gradientFill(
          k,
          colors?.$1 ?? base,
          colors?.$2 ?? const Color(0xFF000000),
        ),
      };
      s.c.setStyle(s.id, {'fill': next});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Header('Fill'),
        _Choice<String>(
          choiceKey: const Key('fillKind'),
          value: kind == 'media' ? 'solid' : kind,
          options: const {
            'none': 'None',
            'solid': 'Solid',
            'linear': 'Linear',
            'radial': 'Radial',
            'sweep': 'Sweep',
          },
          onChanged: setKind,
        ),
        if (solid != null)
          ColorPropRow(
            c: s.c,
            id: s.id,
            rgba: solid,
            keyed: s.props.keyedHere.contains('fillColor'),
          ),
        if (colors != null) ...[
          _Swatches(
            label: 'From',
            rowKey: 'gradFrom',
            onPick: (c) =>
                s.c.setStyle(s.id, {'fill': gradientFill(kind, c, colors.$2)}),
          ),
          _Swatches(
            label: 'To',
            rowKey: 'gradTo',
            onPick: (c) =>
                s.c.setStyle(s.id, {'fill': gradientFill(kind, colors.$1, c)}),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ shape

/// Sliders for a library shape's own parameters (points, inner radius, …). They edit the
/// geometry as a whole, so a drag is one undo step.
class _ShapeParams extends StatelessWidget {
  const _ShapeParams(this.s);
  final StyleSections s;

  @override
  Widget build(BuildContext context) {
    final g = s.style['geometry'] as Json?;
    if (g == null || g['type'] != 'parametric') return const SizedBox.shrink();
    final shapeId = g['shape'] as String?;
    final def = s.c.shapeLibrary.where((d) => d.id == shapeId).firstOrNull;
    if (def == null || def.params.isEmpty) return const SizedBox.shrink();
    final params = Json.of(g['params'] as Json? ?? const {});
    double valueOf(ShapeParamInfo p) {
      final entry = params[p.name] as Json?;
      return trackDouble(entry?['v']) ?? p.defaultValue;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(def.label),
        for (final p in def.params)
          Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(p.name, style: const TextStyle(fontSize: 12)),
              ),
              Expanded(
                child: Slider(
                  key: Key('shapeParam-${p.name}'),
                  value: valueOf(p).clamp(p.min, p.max).toDouble(),
                  min: p.min,
                  max: p.max,
                  onChanged: (v) => s.c.setStyle(s.id, {
                    'geometry': withKey(g, 'params', {
                      ...params,
                      p.name: {'type': 'float', 'v': fixed(v)},
                    }),
                  }, gesture: true),
                  onChangeEnd: (_) => s.c.endGesture(),
                ),
              ),
              SizedBox(
                width: 56,
                child: Text(
                  valueOf(p).toStringAsFixed(p.max <= 4 ? 2 : 0),
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ stroke

class _StrokeSection extends StatelessWidget {
  const _StrokeSection(this.s);
  final StyleSections s;

  @override
  Widget build(BuildContext context) {
    final st = s.style['stroke'] as Json?;
    final p = s.props;
    void patch(String key, Object? value) =>
        s.c.setStyle(s.id, {'stroke': withKey(st!, key, value)});
    final width = p.strokeWidth ?? trackDouble(st?['width']) ?? 4;
    final dashed = (st?['dashes'] as List?)?.isNotEmpty ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          'Outline',
          on: st != null,
          switchKey: const Key('strokeOn'),
          onChanged: (on) =>
              s.c.setStyle(s.id, {'stroke': on ? stroke() : null}),
        ),
        if (st != null) ...[
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'strokeWidth',
            label: 'Width',
            value: width,
            min: 0,
            max: 60,
            props: p,
            pack: (v) => [v],
          ),
          if (p.strokeRgba != null)
            ColorPropRow(
              c: s.c,
              id: s.id,
              prop: 'strokeColor',
              label: 'Colour',
              rgba: p.strokeRgba!,
              keyed: p.keyedHere.contains('strokeColor'),
            ),
          _Choice<String>(
            choiceKey: const Key('strokeAlign'),
            value: st['align'] as String? ?? 'center',
            options: const {
              'inside': 'Inside',
              'center': 'Centre',
              'outside': 'Outside',
            },
            onChanged: (a) => patch('align', a),
          ),
          Row(
            children: [
              const Expanded(
                child: Text('Dashed', style: TextStyle(fontSize: 12)),
              ),
              Switch(
                key: const Key('strokeDashed'),
                value: dashed,
                onChanged: (on) =>
                    patch('dashes', on ? [width * 3, width * 2] : <double>[]),
              ),
            ],
          ),
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'trimStart',
            label: 'Trim from',
            value: p.trim?[0] ?? 0,
            min: 0,
            max: 1,
            props: p,
            pack: (v) => [v],
          ),
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'trimEnd',
            label: 'Trim to',
            value: p.trim?[1] ?? 1,
            min: 0,
            max: 1,
            props: p,
            pack: (v) => [v],
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ effects

class _EffectsSection extends StatelessWidget {
  const _EffectsSection(this.s);
  final StyleSections s;

  @override
  Widget build(BuildContext context) {
    final p = s.props;
    final borders = (s.style['borders'] as List?) ?? const [];
    final firstBorder = borders.isEmpty ? null : borders.first as Json;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          'Shadow',
          on: s.style['shadow'] != null,
          switchKey: const Key('shadowOn'),
          onChanged: (on) =>
              s.c.setStyle(s.id, {'shadow': on ? shadow() : null}),
        ),
        if (p.shadowBlur != null) ...[
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'shadowBlur',
            label: 'Blur',
            value: p.shadowBlur!,
            min: 0,
            max: 100,
            props: p,
            pack: (v) => [v],
          ),
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'shadowOffset',
            label: 'Distance',
            value: p.shadowOffset?[1] ?? 0,
            min: -100,
            max: 100,
            props: p,
            pack: (v) => [p.shadowOffset?[0] ?? 0, v],
          ),
        ],
        _Header(
          'Glow',
          on: s.style['glow'] != null,
          switchKey: const Key('glowOn'),
          onChanged: (on) => s.c.setStyle(s.id, {'glow': on ? glow() : null}),
        ),
        if (p.glowRadius != null) ...[
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'glowRadius',
            label: 'Radius',
            value: p.glowRadius!,
            min: 0,
            max: 100,
            props: p,
            pack: (v) => [v],
          ),
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'glowIntensity',
            label: 'Strength',
            value: p.glowIntensity ?? 1,
            min: 0,
            max: 4,
            props: p,
            pack: (v) => [v],
          ),
          if (p.glowRgba != null)
            ColorPropRow(
              c: s.c,
              id: s.id,
              prop: 'glowColor',
              label: 'Colour',
              rgba: p.glowRgba!,
              keyed: p.keyedHere.contains('glowColor'),
            ),
        ],
        _Header(
          'Border',
          on: firstBorder != null,
          switchKey: const Key('borderOn'),
          onChanged: (on) => s.c.setStyle(s.id, {
            'borders': on ? [border()] : <Json>[],
          }),
        ),
        if (firstBorder != null) ...[
          _BorderWidth(s: s, border: firstBorder),
          _Swatches(
            label: 'Colour',
            rowKey: 'borderColour',
            onPick: (c) => s.c.setStyle(s.id, {
              'borders': [withKey(firstBorder, 'color', fixed(rgba(c)))],
            }),
          ),
        ],
      ],
    );
  }
}

/// Border width: a structural slider (borders are not keyframeable yet), coalesced per drag.
class _BorderWidth extends StatelessWidget {
  const _BorderWidth({required this.s, required this.border});
  final StyleSections s;
  final Json border;

  @override
  Widget build(BuildContext context) {
    final w = trackDouble(border['width']) ?? 4;
    return Row(
      children: [
        const SizedBox(
          width: 64,
          child: Text('Width', style: TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            key: const Key('borderWidth'),
            value: w.clamp(0, 60).toDouble(),
            max: 60,
            onChanged: (v) => s.c.setStyle(s.id, {
              'borders': [withKey(border, 'width', fixed(v))],
            }, gesture: true),
            onChangeEnd: (_) => s.c.endGesture(),
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            w.toStringAsFixed(0),
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(width: 48),
      ],
    );
  }
}
