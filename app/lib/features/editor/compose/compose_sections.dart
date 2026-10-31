import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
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
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l.composeThreeD),
        PropSlider(
          c: s.c,
          id: s.id,
          prop: 'depth',
          label: l.composeDepth,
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
          label: l.composeTiltX,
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
          label: l.composeTiltY,
          value: tilt[1],
          min: -180,
          max: 180,
          props: p,
          pack: (y) => [tilt[0], y],
          secondAxis: true,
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
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l.propCamera),
        _Choice<String>(
          k: 'cameraProjection',
          value: cam['projection'] as String? ?? 'perspective',
          options: {
            'perspective': l.cameraPerspective,
            'orthographic': l.cameraFlat,
          },
          onChanged: (v) => _set('projection', v),
        ),
        if (s.props.fov != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'fov',
            label: l.cameraLens,
            value: s.props.fov!,
            min: 5,
            max: 150,
            props: s.props,
            pack: (v) => [v],
          ),
        _Toggle(
          l.cameraFog,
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
            label: l.cameraFogFar,
            value: trackDouble(fog['far']) ?? 2000,
            min: 100,
            max: 8000,
            onChanged: (v) =>
                _set('fog', withKey(fog, 'far', fixed(v)), gesture: true),
            onChangeEnd: s.c.endGesture,
          ),
        _Toggle(
          l.cameraDepthOfField,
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
            label: l.cameraFocus,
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
            label: l.styleBlur,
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

/// The group retime methods, in the document's names and menu order.
const _retimeMethods = [
  'off',
  'stretch',
  'freeze',
  'loop',
  'loopStretch',
  'blank',
];

String _retimeLabel(AppLocalizations l, String method) => switch (method) {
  'off' => l.retimeOff,
  'stretch' => l.retimeStretch,
  'freeze' => l.retimeFreezeEnd,
  'loop' => l.retimeLoop,
  'loopStretch' => l.retimeLoopToFit,
  'blank' => l.retimePlayOnce,
  _ => method,
};

class _Group extends StatelessWidget {
  const _Group(this.s);
  final ComposeSections s;

  @override
  Widget build(BuildContext context) {
    final retime = (s.style['retime'] as Json?) ?? {'method': 'off'};
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l.group),
        _Choice<String>(
          k: 'groupPrecompose',
          value: s.style['precompose'] as String? ?? 'dynamic',
          options: {
            'off': l.groupPassThrough,
            'dynamic': l.groupIsolated,
            'fixed': l.groupFixedSize,
          },
          onChanged: (v) => s.c.setStyle(s.id, {'precompose': v}),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                l.groupFillClip,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            DropdownButton<String>(
              key: const Key('groupRetime'),
              value: retime['method'] as String? ?? 'off',
              items: [
                for (final method in _retimeMethods)
                  DropdownMenuItem(
                    value: method,
                    child: Text(_retimeLabel(l, method)),
                  ),
              ],
              onChanged: (m) =>
                  s.c.setStyle(s.id, {'retime': withKey(retime, 'method', m)}),
            ),
          ],
        ),
        _Toggle(
          l.groupShowBackground,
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
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l.composeTiming),
        if (speed is num && !held && !remapped)
          _PlainSlider(
            k: 'clipSpeed',
            label: l.composeSpeed,
            value: speed.toDouble(),
            min: 0.1,
            max: 8,
            onChanged: (v) =>
                _set('speed', (v * 20).round() / 20, gesture: true),
            onChangeEnd: s.c.endGesture,
          ),
        if (!held && !remapped) ...[
          _Toggle(
            l.clipReverse,
            timing['reversed'] as bool? ?? false,
            (on) => _set('reversed', on),
            k: 'clipReverse',
          ),
          _Toggle(
            l.clipLoop,
            timing['looped'] as bool? ?? false,
            (on) => _set('looped', on),
            k: 'clipLoop',
          ),
        ],
        _Toggle(
          l.clipFreezeFrame,
          held,
          (on) => _set('hold', on ? inPoint.round() : null),
          k: 'clipFreeze',
        ),
        _Toggle(
          l.clipTimeRemap,
          remapped,
          (on) => _set('remap', on ? fixed(inPoint) : null),
          k: 'clipRemap',
        ),
        if (remapped && s.props.timeRemap != null)
          PropSlider(
            c: s.c,
            id: s.id,
            prop: 'timeRemap',
            label: l.clipShows,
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

/// A preset's name as shown in the menu and the list (the stored `name` stays English).
String animatorLabel(AppLocalizations l, String name) => switch (name) {
  'Typewriter' => l.animatorTypewriter,
  'Fade up' => l.animatorFadeUp,
  'Pop words' => l.animatorPopWords,
  'Wave' => l.animatorWave,
  'Scramble' => l.animatorScramble,
  _ => name,
};

/// Ready-made animators: each reveals or moves the text over the start of the clip. Keyed and
/// saved by their English name, which is the document's identifier for the preset.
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
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(
          l.textAnimation,
          trailing: PopupMenuButton<String>(
            key: const Key('addAnimator'),
            icon: const Icon(Icons.add, size: 20),
            tooltip: l.addTextAnimation,
            onSelected: (name) => _put([...a, textAnimatorPresets[name]!()]),
            itemBuilder: (_) => [
              for (final name in textAnimatorPresets.keys)
                PopupMenuItem(
                  key: Key('animatorPreset-$name'),
                  value: name,
                  child: Text(animatorLabel(l, name)),
                ),
            ],
          ),
        ),
        for (var i = 0; i < a.length; i++) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  animatorLabel(l, a[i]['name'] as String? ?? l.textAnimator),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              IconButton(
                key: Key('animatorRemove-$i'),
                tooltip: l.remove,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _put([...a]..removeAt(i)),
              ),
            ],
          ),
          _PlainSlider(
            k: 'animatorAmount-$i',
            label: l.animatorAmount,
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
    final l = context.l10n;
    return Row(
      children: [
        Expanded(
          child: Text(l.followLayer, style: const TextStyle(fontSize: 12)),
        ),
        // Layer names can be long (imported file names): the picker takes the rest of the
        // row and cuts them short instead of overflowing it.
        Expanded(
          child: DropdownButton<String>(
            key: const Key('parentPicker'),
            isExpanded: true,
            value: others.any((e) => e.id == current) ? current : '',
            items: [
              DropdownMenuItem(value: '', child: Text(l.none)),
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
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(l.propMotion),
        _Toggle(
          l.motionShake,
          shake != null,
          (on) => on ? _setShake() : s.c.setShake(s.id, 0, 0, 12, 0),
          k: 'shake',
        ),
        if (shake != null) ...[
          _PlainSlider(
            k: 'shakeStrength',
            label: l.styleStrength,
            value: _shake('strength', 20),
            min: 0,
            max: 150,
            onChanged: (v) => _setShake(strength: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeTwist',
            label: l.shakeTwist,
            value: _shake('twist', 0),
            min: 0,
            max: 45,
            onChanged: (v) => _setShake(twist: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeSpeed',
            label: l.composeSpeed,
            value: _shake('speed', 12),
            min: 1,
            max: 30,
            onChanged: (v) => _setShake(speed: v),
            onChangeEnd: s.c.endGesture,
          ),
          _PlainSlider(
            k: 'shakeSettle',
            label: l.shakeSettle,
            value: _shake('settle', 0.6),
            min: 0,
            max: 5,
            onChanged: (v) => _setShake(settle: v),
            onChangeEnd: s.c.endGesture,
          ),
        ],
        Row(
          children: [
            Expanded(
              child: Text(l.followPath, style: const TextStyle(fontSize: 12)),
            ),
            Expanded(
              child: DropdownButton<String>(
                key: const Key('followPath'),
                isExpanded: true,
                value: paths.any((e) => e.id == follow?['path'])
                    ? follow!['path'] as String
                    : '',
                items: [
                  DropdownMenuItem(value: '', child: Text(l.none)),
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
            l.followOrient,
            follow['orient'] as bool? ?? true,
            (on) => s.c.setFollow(s.id, follow['path'] as String, orient: on),
            k: 'followOrient',
          ),
          if (s.props.follow != null)
            PropSlider(
              c: s.c,
              id: s.id,
              prop: 'follow',
              label: l.followAlong,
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
              Expanded(
                child: Text(l.morphInto, style: const TextStyle(fontSize: 12)),
              ),
              DropdownButton<String>(
                key: const Key('morphInto'),
                value: morphTo ?? '',
                items: [
                  DropdownMenuItem(value: '', child: Text(l.none)),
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
              label: l.morph,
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
