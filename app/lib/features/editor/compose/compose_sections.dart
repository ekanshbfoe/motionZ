import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';
import '../editor_controller.dart';
import '../inspector_widgets.dart';
import '../style/style_json.dart';

/// Composition controls for the selected layer: 3D placement, camera, group, clip timing,
/// text animators and parenting. Animatable numbers are keyframeable properties; the rest go
/// through style patches.
class ComposeSections extends StatelessWidget {
  const ComposeSections({
    super.key,
    required this.c,
    required this.id,
    required this.props,
    required this.style,
    this.page,
  });

  final EditorController c;
  final String id;
  final ElementProps props;
  final Json style;

  /// Only this inspector page's sections (`transform`, `camera`, `speed`, `text`, `motion`);
  /// all when null.
  final String? page;

  String get kind => style['kind'] as String? ?? '';

  bool _on(String p) => page == null || page == p;

  @override
  Widget build(BuildContext context) {
    final visual = !const {
      'audio',
      'adjustment',
      'camera',
      'null',
    }.contains(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if ((visual || kind == 'null') && _on('transform')) _ThreeD(this),
        if (style['camera'] is Map && _on('camera')) _Camera(this),
        if (kind == 'group' && _on('transform')) _Group(this),
        if (style['timing'] is Map &&
            (_on('speed') || kind == 'group' && _on('transform')))
          _Timing(this),
        if (kind == 'text' && _on('text')) _Animators(this),
        if (visual && _on('motion')) _Motion(this),
        if (kind != 'camera' && _on('motion')) _Parent(this),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: MzSpace.m),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.labelLarge),
        ),
        ?trailing,
      ],
    ),
  );
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.label, this.value, this.onChanged, {required this.k});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String k;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
      Switch(key: Key(k), value: value, onChanged: onChanged),
    ],
  );
}

/// A plain (not keyframed) slider for a value inside a style patch.
class _PlainSlider extends StatelessWidget {
  const _PlainSlider({
    required this.k,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.onChangeEnd,
  });
  final String k;
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  /// Ends the drag's undo step: every change of one drag is a single step.
  final VoidCallback onChangeEnd;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 64,
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
      Expanded(
        child: Slider(
          key: Key(k),
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChanged: onChanged,
          onChangeEnd: (_) => onChangeEnd(),
        ),
      ),
      SizedBox(
        width: 56,
        child: Text(
          value.toStringAsFixed(max <= 10 ? 2 : 0),
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 12),
        ),
      ),
      const SizedBox(width: 48),
    ],
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.k,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String k;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: MzSpace.xs),
    child: SegmentedButton<T>(
      key: Key(k),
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

// ---------------------------------------------------------------- 3D

class _ThreeD extends StatelessWidget {
  const _ThreeD(this.s);
  final ComposeSections s;

  @override
  Widget build(BuildContext context) {
    final p = s.props;
    final tilt = p.tilt.length == 2 ? p.tilt : [0.0, 0.0];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('3D'),
        PropSlider(
          c: s.c,
          id: s.id,
          prop: 'depth',
          label: 'Depth',
          value: p.depth,
          min: -1000,
          max: 4000,
          props: p,
          pack: (z) => [z],
        ),
        PropSlider(
          c: s.c,
          id: s.id,
          prop: 'tilt',
          label: 'Tilt X',
          value: tilt[0],
          min: -180,
          max: 180,
          props: p,
          pack: (x) => [x, tilt[1]],
        ),
        PropSlider(
          c: s.c,
          id: s.id,
          prop: 'tilt',
          label: 'Tilt Y',
          value: tilt[1],
          min: -180,
          max: 180,
          props: p,
          pack: (y) => [tilt[0], y],
          showKey: false,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- camera

class _Camera extends StatelessWidget {
  const _Camera(this.s);
  final ComposeSections s;

  Json get cam => s.style['camera'] as Json;

  void _set(String key, Object? value, {bool gesture = false}) => s.c.setStyle(
    s.id,
    {'camera': withKey(cam, key, value)},
    gesture: gesture,
  );

  @override
  Widget build(BuildContext context) {
    final fog = cam['fog'] as Json?;
    final focus = cam['focus'] as Json?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Camera'),
        _Choice<String>(
          k: 'cameraProjection',
          value: cam['projection'] as String? ?? 'perspective',
          options: const {'perspective': 'Perspective', 'orthographic': 'Flat'},
          onChanged: (v) => _set('projection', v),
        ),
        if (s.props.fov != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'fov',
            label: 'Lens',
            value: s.props.fov!,
            min: 5,
            max: 150,
            props: s.props,
            pack: (v) => [v],
          ),
        _Toggle(
          'Fog',
          fog != null,
          (on) => _set(
            'fog',
            on
                ? {
                    'color': fixed(rgba(const Color(0xFF101218))),
                    'near': fixed(0.0),
                    'far': fixed(2000.0),
                  }
                : null,
          ),
          k: 'cameraFog',
        ),
        if (fog != null)
          _PlainSlider(
            k: 'cameraFogFar',
            label: 'Fog far',
            value: trackDouble(fog['far']) ?? 2000,
            min: 100,
            max: 8000,
            onChanged: (v) =>
                _set('fog', withKey(fog, 'far', fixed(v)), gesture: true),
            onChangeEnd: s.c.endGesture,
          ),
        _Toggle(
          'Depth of field',
          focus != null,
          (on) => _set(
            'focus',
            on
                ? {
                    'distance': fixed(0.0),
                    'depth': fixed(200.0),
                    'strength': fixed(1.0),
                  }
                : null,
          ),
          k: 'cameraFocus',
        ),
        if (focus != null) ...[
          _PlainSlider(
            k: 'cameraFocusDistance',
            label: 'Focus',
            value: trackDouble(focus['distance']) ?? 0,
            min: -1000,
            max: 4000,
            onChanged: (v) => _set(
              'focus',
              withKey(focus, 'distance', fixed(v)),
              gesture: true,
            ),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'cameraFocusStrength',
            label: 'Blur',
            value: trackDouble(focus['strength']) ?? 1,
            min: 0,
            max: 5,
            onChanged: (v) => _set(
              'focus',
              withKey(focus, 'strength', fixed(v)),
              gesture: true,
            ),
            onChangeEnd: s.c.endGesture,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- group

const _retimeLabels = {
  'off': 'Off',
  'stretch': 'Stretch',
  'freeze': 'Freeze end',
  'loop': 'Loop',
  'loopStretch': 'Loop to fit',
  'blank': 'Play once',
};

class _Group extends StatelessWidget {
  const _Group(this.s);
  final ComposeSections s;

  @override
  Widget build(BuildContext context) {
    final retime = (s.style['retime'] as Json?) ?? {'method': 'off'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Group'),
        _Choice<String>(
          k: 'groupPrecompose',
          value: s.style['precompose'] as String? ?? 'dynamic',
          options: const {
            'off': 'Pass-through',
            'dynamic': 'Isolated',
            'fixed': 'Fixed size',
          },
          onChanged: (v) => s.c.setStyle(s.id, {'precompose': v}),
        ),
        Row(
          children: [
            const Expanded(
              child: Text('Fill clip', style: TextStyle(fontSize: 12)),
            ),
            DropdownButton<String>(
              key: const Key('groupRetime'),
              value: retime['method'] as String? ?? 'off',
              items: [
                for (final MapEntry(:key, :value) in _retimeLabels.entries)
                  DropdownMenuItem(value: key, child: Text(value)),
              ],
              onChanged: (m) =>
                  s.c.setStyle(s.id, {'retime': withKey(retime, 'method', m)}),
            ),
          ],
        ),
        _Toggle(
          'Show background',
          s.style['showBackground'] as bool? ?? false,
          (on) => s.c.setStyle(s.id, {'showBackground': on}),
          k: 'groupBackground',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- clip timing

class _Timing extends StatelessWidget {
  const _Timing(this.s);
  final ComposeSections s;

  Json get timing => s.style['timing'] as Json;

  void _set(String key, Object? value, {bool gesture = false}) => s.c.setStyle(
    s.id,
    {'timing': withKey(timing, key, value)},
    gesture: gesture,
  );

  @override
  Widget build(BuildContext context) {
    final speed = timing['speed'];
    final inPoint = (timing['in_point'] as num? ?? 0).toDouble();
    final held = timing['hold'] != null;
    final remapped = timing['remap'] != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Timing'),
        if (speed is num && !held && !remapped)
          _PlainSlider(
            k: 'clipSpeed',
            label: 'Speed',
            value: speed.toDouble(),
            min: 0.1,
            max: 8,
            onChanged: (v) =>
                _set('speed', (v * 20).round() / 20, gesture: true),
            onChangeEnd: s.c.endGesture,
          ),
        if (!held && !remapped) ...[
          _Toggle(
            'Reverse',
            timing['reversed'] as bool? ?? false,
            (on) => _set('reversed', on),
            k: 'clipReverse',
          ),
          _Toggle(
            'Loop',
            timing['looped'] as bool? ?? false,
            (on) => _set('looped', on),
            k: 'clipLoop',
          ),
        ],
        _Toggle(
          'Freeze frame',
          held,
          (on) => _set('hold', on ? inPoint.round() : null),
          k: 'clipFreeze',
        ),
        _Toggle(
          'Time remap',
          remapped,
          (on) => _set('remap', on ? fixed(inPoint) : null),
          k: 'clipRemap',
        ),
        if (remapped && s.props.timeRemap != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'timeRemap',
            label: 'Shows',
            value: s.props.timeRemap!,
            min: 0,
            max: math.max(10000, s.props.timeRemap! * 2),
            props: s.props,
            pack: (v) => [v],
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- text animators

Json _keys(double from, double to, {double until = 0.3}) => {
  'value': from,
  'keys': [
    {'t': 0.0, 'value': from},
    {
      't': until,
      'value': to,
      'easing': {
        'type': 'cubicBezier',
        'x1': 0.3,
        'y1': 0.0,
        'x2': 0.2,
        'y2': 1.0,
      },
    },
  ],
};

/// Ready-made animators: each reveals or moves the text over the start of the clip.
final textAnimatorPresets = <String, Json Function()>{
  'Typewriter': () => {
    'name': 'Typewriter',
    'selector': {'start': _keys(0, 1)},
    'props': {'opacity': fixed(0.0)},
  },
  'Fade up': () => {
    'name': 'Fade up',
    'selector': {'start': _keys(0, 1), 'shape': 'rampUp'},
    'props': {'opacity': fixed(0.0), 'position': fixed(vec2(0, 40))},
  },
  'Pop words': () => {
    'name': 'Pop words',
    'selector': {'start': _keys(0, 1), 'unit': 'words'},
    'props': {'opacity': fixed(0.0), 'scale': fixed(0.2)},
  },
  'Wave': () => {
    'name': 'Wave',
    'selector': {
      'start': fixed(0.0),
      'end': fixed(0.3),
      'shape': 'smooth',
      'offset': _keys(-0.3, 1.0, until: 1.0),
    },
    'props': {'position': fixed(vec2(0, -30))},
  },
  'Scramble': () => {
    'name': 'Scramble',
    'selector': {'start': _keys(0, 1), 'randomize': true},
    'props': {'opacity': fixed(0.0), 'rotation': fixed(-40.0)},
  },
};

class _Animators extends StatelessWidget {
  const _Animators(this.s);
  final ComposeSections s;

  List<Json> get list => [
    for (final a in (s.style['animators'] as List? ?? const [])) a as Json,
  ];

  void _put(List<Json> a, {bool gesture = false}) =>
      s.c.setStyle(s.id, {'animators': a}, gesture: gesture);

  @override
  Widget build(BuildContext context) {
    final a = list;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          'Text animation',
          trailing: PopupMenuButton<String>(
            key: const Key('addAnimator'),
            icon: const Icon(Icons.add, size: 20),
            tooltip: 'Add text animation',
            onSelected: (name) => _put([...a, textAnimatorPresets[name]!()]),
            itemBuilder: (_) => [
              for (final name in textAnimatorPresets.keys)
                PopupMenuItem(
                  key: Key('animatorPreset-$name'),
                  value: name,
                  child: Text(name),
                ),
            ],
          ),
        ),
        for (var i = 0; i < a.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  a[i]['name'] as String? ?? 'Animator',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              IconButton(
                key: Key('animatorRemove-$i'),
                tooltip: 'Remove',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _put([...a]..removeAt(i)),
              ),
            ],
          ),
          _PlainSlider(
            k: 'animatorAmount-$i',
            label: 'Amount',
            value: trackDouble((a[i]['selector'] as Json?)?['amount']) ?? 1.0,
            min: 0,
            max: 1,
            onChanged: (v) {
              final sel = (a[i]['selector'] as Json?) ?? {};
              final next = [...a];
              next[i] = withKey(
                a[i],
                'selector',
                withKey(sel, 'amount', fixed(v)),
              );
              _put(next, gesture: true);
            },
            onChangeEnd: s.c.endGesture,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- parenting

class _Parent extends StatelessWidget {
  const _Parent(this.s);
  final ComposeSections s;

  @override
  Widget build(BuildContext context) {
    final others = s.c.elements.where((e) => e.id != s.id).toList();
    final current = s.style['parent'] as String?;
    return Row(
      children: [
        const Expanded(
          child: Text('Follow layer', style: TextStyle(fontSize: 12)),
        ),
        // Layer names can be long (imported file names): the picker takes the rest of the
        // row and cuts them short instead of overflowing it.
        Expanded(
          child: DropdownButton<String>(
            key: const Key('parentPicker'),
            isExpanded: true,
            value: others.any((e) => e.id == current) ? current : '',
            items: [
              const DropdownMenuItem(value: '', child: Text('None')),
              for (final e in others)
                DropdownMenuItem(
                  value: e.id,
                  child: Text(e.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (p) =>
                s.c.setParent(s.id, p == null || p.isEmpty ? null : p),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- built-in motion

/// Shake, follow a path, morph into another shape.
class _Motion extends StatefulWidget {
  const _Motion(this.s);
  final ComposeSections s;

  @override
  State<_Motion> createState() => _MotionState();
}

class _MotionState extends State<_Motion> {
  ComposeSections get s => widget.s;

  Json? get shake => s.style['shake'] as Json?;

  double _shake(String k, double d) => (shake?[k] as num?)?.toDouble() ?? d;

  void _setShake({
    double? strength,
    double? twist,
    double? speed,
    double? settle,
  }) => s.c.setShake(
    s.id,
    strength ?? _shake('strength', 20),
    twist ?? _shake('twist', 0),
    speed ?? _shake('speed', 12),
    settle ?? _shake('settle', 0.6),
  );

  @override
  Widget build(BuildContext context) {
    final follow = s.style['follow'] as Json?;
    final paths = s.c.elements
        .where((e) => e.id != s.id && e.kind == 'shape')
        .toList();
    final morphTo = s.style['morphTo'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Title('Motion'),
        _Toggle(
          'Shake',
          shake != null,
          (on) => on ? _setShake() : s.c.setShake(s.id, 0, 0, 12, 0),
          k: 'shake',
        ),
        if (shake != null) ...[
          _PlainSlider(
            k: 'shakeStrength',
            label: 'Strength',
            value: _shake('strength', 20),
            min: 0,
            max: 150,
            onChanged: (v) => _setShake(strength: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeTwist',
            label: 'Twist',
            value: _shake('twist', 0),
            min: 0,
            max: 45,
            onChanged: (v) => _setShake(twist: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeSpeed',
            label: 'Speed',
            value: _shake('speed', 12),
            min: 1,
            max: 30,
            onChanged: (v) => _setShake(speed: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeSettle',
            label: 'Settle (s)',
            value: _shake('settle', 0.6),
            min: 0,
            max: 5,
            onChanged: (v) => _setShake(settle: v),
            onChangeEnd: s.c.endGesture,
          ),
        ],
        Row(
          children: [
            const Expanded(
              child: Text('Follow path', style: TextStyle(fontSize: 12)),
            ),
            Expanded(
              child: DropdownButton<String>(
                key: const Key('followPath'),
                isExpanded: true,
                value: paths.any((e) => e.id == follow?['path'])
                    ? follow!['path'] as String
                    : '',
                items: [
                  const DropdownMenuItem(value: '', child: Text('None')),
                  for (final e in paths)
                    DropdownMenuItem(
                      value: e.id,
                      child: Text(e.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (p) => s.c.setFollow(
                  s.id,
                  p == null || p.isEmpty ? null : p,
                  orient: follow?['orient'] as bool? ?? true,
                ),
              ),
            ),
          ],
        ),
        if (follow != null) ...[
          _Toggle(
            'Turn with the path',
            follow['orient'] as bool? ?? true,
            (on) => s.c.setFollow(s.id, follow['path'] as String, orient: on),
            k: 'followOrient',
          ),
          if (s.props.follow != null)
            PropSlider(
              c: s.c,
              id: s.id,
              prop: 'follow',
              label: 'Along',
              value: s.props.follow!,
              min: 0,
              max: 1,
              props: s.props,
              pack: (v) => [v],
            ),
        ],
        if (s.kind == 'shape') ...[
          Row(
            children: [
              const Expanded(
                child: Text('Morph into', style: TextStyle(fontSize: 12)),
              ),
              DropdownButton<String>(
                key: const Key('morphInto'),
                value: morphTo ?? '',
                items: [
                  const DropdownMenuItem(value: '', child: Text('None')),
                  for (final sh in s.c.shapeLibrary)
                    DropdownMenuItem(value: sh.id, child: Text(sh.label)),
                ],
                onChanged: (v) =>
                    s.c.morphInto(s.id, v == null || v.isEmpty ? null : v),
              ),
            ],
          ),
          if (morphTo != null && s.props.morph != null)
            PropSlider(
              c: s.c,
              id: s.id,
              prop: 'morph',
              label: 'Morph',
              value: s.props.morph!,
              min: 0,
              max: 1,
              props: s.props,
              pack: (v) => [v],
            ),
        ],
      ],
    );
  }
}
