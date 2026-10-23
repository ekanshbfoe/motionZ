import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import 'editor_controller.dart';

/// Properties of the selected layer at the playhead, with keyframe toggles.
class Inspector extends StatelessWidget {
  const Inspector({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final e = controller.single;
        if (e == null) {
          return const Center(
            child: Text(
              'Select a layer',
              style: TextStyle(color: MzColors.textMuted),
            ),
          );
        }
        final p = controller.propsOf(e.id);
        if (p == null) return const SizedBox.shrink();
        final v = controller.view!;
        return ListView(
          key: const Key('inspector'),
          padding: const EdgeInsets.symmetric(
            horizontal: MzSpace.l,
            vertical: MzSpace.s,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    e.name,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const Text(
                  'Auto-key',
                  style: TextStyle(color: MzColors.textMuted, fontSize: 12),
                ),
                Switch(
                  key: const Key('autoKey'),
                  value: controller.autoKey,
                  onChanged: controller.setAutoKey,
                ),
              ],
            ),
            if (e.kind == 'text')
              _TextField(
                key: ValueKey('text-${e.id}'),
                initial: e.text ?? '',
                onChanged: (t) => controller.setText(e.id, t),
              ),
            _Slider(
              c: controller,
              id: e.id,
              prop: 'position',
              label: 'X',
              value: p.x,
              min: -v.width.toDouble(),
              max: v.width * 2.0,
              props: p,
              pack: (x) => [x, p.y],
            ),
            _Slider(
              c: controller,
              id: e.id,
              prop: 'position',
              label: 'Y',
              value: p.y,
              min: -v.height.toDouble(),
              max: v.height * 2.0,
              props: p,
              pack: (y) => [p.x, y],
              showKey: false,
            ),
            _Slider(
              c: controller,
              id: e.id,
              prop: 'scale',
              label: 'Scale',
              value: p.scaleX,
              min: 0,
              max: 4,
              props: p,
              pack: (s) => [s, s * (p.scaleX == 0 ? 1 : p.scaleY / p.scaleX)],
            ),
            _Slider(
              c: controller,
              id: e.id,
              prop: 'rotation',
              label: 'Rotation',
              value: p.rotation,
              min: -360,
              max: 360,
              props: p,
              pack: (r) => [r],
            ),
            _Slider(
              c: controller,
              id: e.id,
              prop: 'opacity',
              label: 'Opacity',
              value: p.opacity,
              min: 0,
              max: 1,
              props: p,
              pack: (o) => [o],
            ),
            if (p.textSize != null)
              _Slider(
                c: controller,
                id: e.id,
                prop: 'textSize',
                label: 'Size',
                value: p.textSize!,
                min: 4,
                max: v.height / 2,
                props: p,
                pack: (s) => [s],
              ),
            if (p.volume != null)
              _Slider(
                c: controller,
                id: e.id,
                prop: 'volume',
                label: 'Volume',
                value: p.volume!,
                min: 0,
                max: 2,
                props: p,
                pack: (s) => [s],
              ),
            if (p.fillRgba != null)
              _ColorRow(
                c: controller,
                id: e.id,
                rgba: p.fillRgba!,
                keyed: p.keyedHere.contains('fillColor'),
              ),
          ],
        );
      },
    );
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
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

  @override
  Widget build(BuildContext context) {
    final keyed = props.keyedHere.contains(prop);
    final animated = props.animated.contains(prop);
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
            onChanged: (x) => c.setProperty(id, prop, pack(x)),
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
          const SizedBox(width: 48),
      ],
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.c,
    required this.id,
    required this.rgba,
    required this.keyed,
  });
  final EditorController c;
  final String id;
  final List<double> rgba;
  final bool keyed;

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
          const SizedBox(
            width: 64,
            child: Text('Colour', style: TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: Wrap(
              spacing: MzSpace.s,
              children: [
                for (final s in swatches)
                  GestureDetector(
                    onTap: () => c.setProperty(id, 'fillColor', [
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
            onPressed: () => c.toggleKeyframe(id, 'fillColor', keyed),
          ),
        ],
      ),
    );
  }
}

class _TextField extends StatefulWidget {
  const _TextField({super.key, required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<_TextField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const Key('textContent'),
    controller: _c,
    maxLines: 3,
    minLines: 1,
    decoration: const InputDecoration(labelText: 'Text'),
    onChanged: widget.onChanged,
  );
}
