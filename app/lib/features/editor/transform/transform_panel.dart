import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'easing_editor.dart';
import 'gesture_controls.dart';

/// The tabs of the Transform panel, in order.
enum TransformTab { move, rotate, scale, skew, threeD, sliders }

/// The property a tab's ◆ keys (Depth shares the position track, so Move keys it too).
String? keyedProperty(TransformTab t) => switch (t) {
  TransformTab.move => 'position',
  TransformTab.rotate => 'rotation',
  TransformTab.scale => 'scale',
  TransformTab.skew => 'skew',
  TransformTab.threeD => 'tilt',
  TransformTab.sliders => null,
};

/// Snaps a position to a 10 px grid and to the canvas centre when within 12 px of it.
Offset snapPosition(Offset p, Size canvas) {
  double one(double v, double centre) =>
      (v - centre).abs() <= 12 ? centre : snapTo(v, 10);
  return Offset(one(p.dx, canvas.width / 2), one(p.dy, canvas.height / 2));
}

/// Transform v2 (Editor v3): gesture controls for the selected layer, one tab per kind of
/// change — Move (with a depth strip), Rotate, Scale, Skew, 3D — plus Sliders, the full list of
/// transform and 3D sliders as before.
class TransformPanel extends StatefulWidget {
  const TransformPanel({
    super.key,
    required this.c,
    required this.id,
    required this.sliders,
  });

  final EditorController c;
  final String id;

  /// The Sliders tab: the inspector's transform page.
  final Widget sliders;

  /// The tab shown when the panel opens: the one used last.
  static TransformTab lastTab = TransformTab.move;

  @override
  State<TransformPanel> createState() => _TransformPanelState();
}

class _TransformPanelState extends State<TransformPanel> {
  TransformTab get _tab => TransformPanel.lastTab;
  bool _linked = true;

  /// The property whose easing is being edited, or null.
  String? _easing;
  bool _snapMove = false;
  bool _snapRotate = false;

  // Values when the current drag started, and how far it has gone.
  List<double> _from = const [];
  Offset _drag = Offset.zero;

  EditorController get c => widget.c;
  String get id => widget.id;

  void _set(String name, List<double> v) => c.setProperty(id, name, v);

  void _begin(List<double> from) {
    _from = from;
    _drag = Offset.zero;
  }

  void _end() => c.endGesture();

  /// Opens the keypad for one value, previewing on the canvas; Cancel takes the preview back.
  Future<void> _type(
    String label,
    double value,
    void Function(double) apply, {
    int decimals = 0,
    double? min,
    double? max,
  }) async {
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
        apply(x);
      },
    );
    if (v == null || v == value) {
      if (previewed) {
        c.endGesture();
        await c.undo();
      }
      return;
    }
    apply(v);
    c.endGesture();
  }

  @override
  Widget build(BuildContext context) {
    final props = c.propsOf(id);
    final view = c.view;
    if (props == null || view == null) return const SizedBox.shrink();
    final canvas = Size(view.width.toDouble(), view.height.toDouble());
    if (_easing != null) {
      return EasingEditor(
        key: ValueKey('easing-$_easing'),
        c: c,
        id: id,
        property: _easing!,
        onClose: () => setState(() => _easing = null),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Tabs(
            tab: _tab,
            onTab: (t) => setState(() => TransformPanel.lastTab = t),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: switch (_tab) {
              TransformTab.move => _move(props, canvas),
              TransformTab.rotate => _rotate(props),
              TransformTab.scale => _scale(props, canvas),
              TransformTab.skew => _skew(props),
              TransformTab.threeD => _threeD(props),
              TransformTab.sliders => widget.sliders,
            },
          ),
        ],
      ),
    );
  }

  /// A row of values over the tab's control, with the tab's extras and its ◆ on the right.
  Widget _values(
    ElementProps props,
    List<Widget> values, {
    List<Widget> extras = const [],
  }) {
    final name = keyedProperty(_tab);
    final keyed = name != null && props.keyedHere.contains(name);
    final l = context.l10n;
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          // Scrolls sideways on narrow phones or with large text.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final v in values) ...[v, const SizedBox(width: 6)],
                ],
              ),
            ),
          ),
          for (final x in extras) ...[x, const SizedBox(width: 6)],
          // Easing needs a segment: two keyframes or more.
          if (name != null && props.animated.contains(name))
            MzChip(
              key: const Key('tr-ease'),
              label: l.easeButton,
              icon: Icons.show_chart,
              onTap: () => setState(() => _easing = name),
            ),
          if (name != null)
            _KeyButton(
              keyed: keyed,
              tooltip: keyed ? l.removeKeyframe : l.addKeyframe,
              onTap: () => c.toggleKeyframe(id, name, keyed),
            ),
        ],
      ),
    );
  }

  Widget _move(ElementProps props, Size canvas) {
    final l = context.l10n;
    final live = props.animated.contains('position');
    void moveTo(double x, double y) {
      final p = _snapMove ? snapPosition(Offset(x, y), canvas) : Offset(x, y);
      _set('position', [p.dx, p.dy]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _values(props, [
          _Value(
            key: const Key('tr-x'),
            text: props.x.round().toString(),
            label: 'X',
            live: live,
            onTap: () => _type('X', props.x, (v) => moveTo(v, props.y)),
          ),
          _Value(
            key: const Key('tr-y'),
            text: props.y.round().toString(),
            label: 'Y',
            live: live,
            onTap: () => _type('Y', props.y, (v) => moveTo(props.x, v)),
          ),
          _Value(
            key: const Key('tr-z'),
            text: props.depth.round().toString(),
            label: l.composeDepth,
            onTap: () =>
                _type(l.composeDepth, props.depth, (v) => _set('depth', [v])),
          ),
        ]),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // Across the pad = across the canvas.
                    final perPx = canvas.width / math.max(1, box.maxWidth);
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: DragPad(
                            key: const Key('tr-movePad'),
                            semanticLabel: l.trMovePad,
                            onStart: () => _begin([props.x, props.y]),
                            onDelta: (d) {
                              _drag += d * perPx;
                              moveTo(_from[0] + _drag.dx, _from[1] + _drag.dy);
                            },
                            onEnd: _end,
                            child: _Hint(
                              icon: Icons.pan_tool_outlined,
                              text: l.trMoveHint,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: MzChip(
                            key: const Key('tr-snap'),
                            label: l.trSnap,
                            icon: Icons.grid_4x4,
                            selected: _snapMove,
                            onTap: () => setState(() => _snapMove = !_snapMove),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 52,
                child: ScrubRuler(
                  key: const Key('tr-depth'),
                  vertical: true,
                  value: props.depth,
                  label: 'Z',
                  readout: props.depth.round().toString(),
                  perPixel: 4,
                  min: -1000,
                  max: 4000,
                  onChanged: (v) => _set('depth', [v]),
                  onEnd: _end,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rotate(ElementProps props) {
    final l = context.l10n;
    final deg = props.rotation;
    String turns(int t, int r) => l.trTurns(t, r);
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Center(
              child: RotationDial(
                key: const Key('tr-dial'),
                size: math.min(box.maxHeight, 180),
                degrees: deg,
                label: l.rotation,
                snap: _snapRotate,
                onChanged: (v) => _set('rotation', [v]),
                onEnd: _end,
                center: _Value(
                  key: const Key('tr-rotation'),
                  text: '${deg.round()}°',
                  label: deg.abs() >= 360 ? turnsLabel(deg, turns) : l.rotation,
                  live: props.animated.contains('rotation'),
                  onTap: () => _type(
                    l.rotation,
                    deg,
                    (v) => _set('rotation', [v]),
                    decimals: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 140,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: _KeyButton(
                    keyed: props.keyedHere.contains('rotation'),
                    tooltip: props.keyedHere.contains('rotation')
                        ? l.removeKeyframe
                        : l.addKeyframe,
                    onTap: () => c.toggleKeyframe(
                      id,
                      'rotation',
                      props.keyedHere.contains('rotation'),
                    ),
                  ),
                ),
                if (props.animated.contains('rotation'))
                  _Action(
                    key: const Key('tr-ease'),
                    icon: Icons.show_chart,
                    label: l.easeButton,
                    onTap: () => setState(() => _easing = 'rotation'),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: _Action(
                        label: '−90°',
                        onTap: () => _once('rotation', [deg - 90]),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _Action(
                        label: '+90°',
                        onTap: () => _once('rotation', [deg + 90]),
                      ),
                    ),
                  ],
                ),
                _Action(
                  icon: Icons.restart_alt,
                  label: l.trReset,
                  onTap: () => _once('rotation', [0]),
                ),
                _Action(
                  key: const Key('tr-snap15'),
                  icon: Icons.straighten,
                  label: l.trSnap15,
                  selected: _snapRotate,
                  onTap: () => setState(() => _snapRotate = !_snapRotate),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One change that is its own undo step.
  void _once(String name, List<double> v) {
    _set(name, v);
    c.endGesture();
  }

  Widget _scale(ElementProps props, Size canvas) {
    final l = context.l10n;
    final sx = props.scaleX;
    final sy = props.scaleY;
    final live = props.animated.contains('scale');
    // The layer's size on the canvas now, and unscaled.
    final o = c.backend.outline(id, c.playheadMs.toDouble());
    double side(int a, int b) => o == null
        ? 0
        : Offset(o[b * 2] - o[a * 2], o[b * 2 + 1] - o[a * 2 + 1]).distance;
    final w = side(0, 1);
    final h = side(0, 3);
    final w0 = sx == 0 ? 0.0 : w / sx.abs();
    final h0 = sy == 0 ? 0.0 : h / sy.abs();
    final ratio = sx == 0 ? 1.0 : sy / sx;
    // Both axes to one size, keeping a flip.
    void both(double s) =>
        _set('scale', [s * (sx < 0 ? -1 : 1), s * (sy < 0 ? -1 : 1)]);
    String pct(double s) => '${(s.abs() * 100).round()}%';
    final fits = w0 > 0 && h0 > 0;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _values(props, [
          _Value(
            key: const Key('tr-w'),
            text: pct(sx),
            label: '${l.width} · ${w.round()} px',
            live: live,
            onTap: () => _type(
              l.width,
              sx.abs() * 100,
              (v) => _set(
                'scale',
                _linked
                    ? [v / 100 * sx.sign, v / 100 * ratio * sx.sign]
                    : [v / 100 * sx.sign, sy],
              ),
            ),
          ),
          _IconToggle(
            key: const Key('tr-link'),
            icon: _linked ? Icons.link : Icons.link_off,
            tooltip: l.trLink,
            selected: _linked,
            onTap: () => setState(() => _linked = !_linked),
          ),
          _Value(
            key: const Key('tr-h'),
            text: pct(sy),
            label: '${l.height} · ${h.round()} px',
            live: live,
            onTap: () => _type(
              l.height,
              sy.abs() * 100,
              (v) => _set(
                'scale',
                _linked && sy != 0
                    ? [v / 100 / ratio * sy.sign, v / 100 * sy.sign]
                    : [sx, v / 100 * sy.sign],
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        SizedBox(
          height: 52,
          child: ScrubRuler(
            key: const Key('tr-scaleRuler'),
            value: sx * 100,
            label: _linked ? l.scale : l.width,
            readout: pct(sx),
            perPixel: 0.5,
            onStart: () => _begin([sx, sy]),
            onChanged: (v) {
              final s = v / 100;
              _set('scale', _linked ? [s, s * ratio] : [s, sy]);
            },
            onEnd: _end,
          ),
        ),
        if (!_linked) ...[
          const SizedBox(height: 6),
          SizedBox(
            height: 52,
            child: ScrubRuler(
              key: const Key('tr-scaleRulerY'),
              value: sy * 100,
              label: l.height,
              readout: pct(sy),
              perPixel: 0.5,
              onChanged: (v) => _set('scale', [sx, v / 100]),
              onEnd: _end,
            ),
          ),
        ],
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in [0.5, 1.0, 1.5, 2.0]) ...[
                MzChip(
                  label: '${(s * 100).round()}%',
                  selected:
                      (sx.abs() - s).abs() < 0.005 &&
                      (sy.abs() - s).abs() < 0.005,
                  onTap: () {
                    both(s);
                    c.endGesture();
                  },
                ),
                const SizedBox(width: 6),
              ],
              if (fits) ...[
                MzChip(
                  key: const Key('tr-fit'),
                  label: l.trFit,
                  onTap: () {
                    both(math.min(canvas.width / w0, canvas.height / h0));
                    c.endGesture();
                  },
                ),
                const SizedBox(width: 6),
                MzChip(
                  key: const Key('tr-fill'),
                  label: l.trFill,
                  onTap: () {
                    both(math.max(canvas.width / w0, canvas.height / h0));
                    c.endGesture();
                  },
                ),
                const SizedBox(width: 6),
              ],
              MzChip(
                key: const Key('tr-flip'),
                label: l.trFlip,
                icon: Icons.flip,
                selected: sx < 0,
                onTap: () => _once('scale', [-sx, sy]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _skew(ElementProps props) {
    final l = context.l10n;
    final sk = props.skew.length == 2 ? props.skew : [0.0, 0.0];
    String deg(double v) => '${v.toStringAsFixed(1)}°';
    Widget ruler(Key key, String label, int axis) => SizedBox(
      height: 52,
      child: ScrubRuler(
        key: key,
        value: sk[axis],
        label: label,
        readout: deg(sk[axis]),
        perPixel: 0.25,
        min: -85,
        max: 85,
        onChanged: (v) => _set('skew', axis == 0 ? [v, sk[1]] : [sk[0], v]),
        onEnd: _end,
      ),
    );
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _values(
          props,
          [
            _Value(
              key: const Key('tr-skewX'),
              text: deg(sk[0]),
              label: l.trSkewX,
              live: props.animated.contains('skew'),
              onTap: () => _type(
                l.trSkewX,
                sk[0],
                (v) => _set('skew', [v, sk[1]]),
                decimals: 1,
                min: -85,
                max: 85,
              ),
            ),
            _Value(
              key: const Key('tr-skewY'),
              text: deg(sk[1]),
              label: l.trSkewY,
              live: props.animated.contains('skew'),
              onTap: () => _type(
                l.trSkewY,
                sk[1],
                (v) => _set('skew', [sk[0], v]),
                decimals: 1,
                min: -85,
                max: 85,
              ),
            ),
          ],
          extras: [
            MzChip(
              label: l.trReset,
              icon: Icons.restart_alt,
              onTap: () => _once('skew', [0, 0]),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ruler(const Key('tr-skewRulerX'), l.trSkewX, 0),
        const SizedBox(height: 8),
        ruler(const Key('tr-skewRulerY'), l.trSkewY, 1),
      ],
    );
  }

  Widget _threeD(ElementProps props) {
    final l = context.l10n;
    final tilt = props.tilt.length == 2 ? props.tilt : [0.0, 0.0];
    final live = props.animated.contains('tilt');
    void setTilt(double x, double y) => _set('tilt', [
      x.clamp(-180, 180).toDouble(),
      y.clamp(-180, 180).toDouble(),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _values(
          props,
          [
            _Value(
              key: const Key('tr-tiltX'),
              text: '${tilt[0].round()}°',
              label: l.composeTiltX,
              live: live,
              onTap: () => _type(
                l.composeTiltX,
                tilt[0],
                (v) => setTilt(v, tilt[1]),
                min: -180,
                max: 180,
              ),
            ),
            _Value(
              key: const Key('tr-tiltY'),
              text: '${tilt[1].round()}°',
              label: l.composeTiltY,
              live: live,
              onTap: () => _type(
                l.composeTiltY,
                tilt[1],
                (v) => setTilt(tilt[0], v),
                min: -180,
                max: 180,
              ),
            ),
            _Value(
              key: const Key('tr-depthValue'),
              text: props.depth.round().toString(),
              label: l.composeDepth,
              onTap: () => _type(
                l.composeDepth,
                props.depth,
                (v) => _set('depth', [v]),
                min: -1000,
                max: 4000,
              ),
            ),
          ],
          extras: [
            MzChip(
              key: const Key('tr-flat'),
              label: l.trFlat,
              icon: Icons.restart_alt,
              onTap: () => _once('tilt', [0, 0]),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // Across the pad = half a turn.
                    final perPx = 180 / math.max(1, box.maxWidth);
                    return DragPad(
                      key: const Key('tr-tiltPad'),
                      semanticLabel: l.trTiltPad,
                      onStart: () => _begin([tilt[0], tilt[1]]),
                      onDelta: (d) {
                        _drag += d * perPx;
                        setTilt(_from[0] - _drag.dy, _from[1] + _drag.dx);
                      },
                      onEnd: _end,
                      child: _Hint(
                        icon: Icons.threed_rotation,
                        text: l.trTiltHint,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 52,
                child: ScrubRuler(
                  key: const Key('tr-depth3d'),
                  vertical: true,
                  value: props.depth,
                  label: l.composeDepth,
                  readout: props.depth.round().toString(),
                  perPixel: 4,
                  min: -1000,
                  max: 4000,
                  onChanged: (v) => _set('depth', [v]),
                  onEnd: _end,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.tab, required this.onTab});
  final TransformTab tab;
  final ValueChanged<TransformTab> onTab;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    String name(TransformTab t) => switch (t) {
      TransformTab.move => l.trMove,
      TransformTab.rotate => l.trRotate,
      TransformTab.scale => l.scale,
      TransformTab.skew => l.trSkew,
      TransformTab.threeD => l.tr3d,
      TransformTab.sliders => l.trSliders,
    };
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          for (final t in TransformTab.values)
            Expanded(
              child: Semantics(
                selected: t == tab,
                button: true,
                child: InkWell(
                  key: Key('trTab-${t.name}'),
                  borderRadius: const BorderRadius.all(MzRadius.m),
                  onTap: () => onTab(t),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t == tab
                          ? p.accent.withValues(alpha: 0.16)
                          : Colors.transparent,
                      borderRadius: const BorderRadius.all(MzRadius.m),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          name(t),
                          maxLines: 1,
                          style: MzType.body(
                            size: 12,
                            weight: FontWeight.w700,
                            color: t == tab ? p.accent : p.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A value with a small label under it; tap to type an exact number.
class _Value extends StatelessWidget {
  const _Value({
    super.key,
    required this.text,
    required this.label,
    required this.onTap,
    this.live = false,
  });
  final String text;
  final String label;
  final VoidCallback onTap;

  /// Animated: shown in the accent colour, like the timeline's keyed values.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      button: true,
      label: '$label $text',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(MzRadius.s),
        child: Container(
          constraints: const BoxConstraints(minWidth: 56, maxWidth: 120),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: p.raised,
            borderRadius: const BorderRadius.all(MzRadius.s),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  text,
                  maxLines: 1,
                  style: MzType.body(
                    size: 13,
                    weight: FontWeight.w800,
                    color: live ? p.accent : p.text,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(size: 9, color: p.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({
    required this.keyed,
    required this.tooltip,
    required this.onTap,
  });
  final bool keyed;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return IconButton(
      key: const Key('tr-key'),
      tooltip: tooltip,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
      icon: Icon(
        keyed ? Icons.diamond : Icons.diamond_outlined,
        size: 20,
        color: keyed ? MzColors.keyframe : p.textMuted,
      ),
    );
  }
}

class _IconToggle extends StatelessWidget {
  const _IconToggle({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      toggled: selected,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        visualDensity: VisualDensity.compact,
        style: IconButton.styleFrom(
          backgroundColor: selected
              ? p.accent.withValues(alpha: 0.16)
              : p.raised,
        ),
        icon: Icon(icon, size: 18, color: selected ? p.accent : p.textMuted),
      ),
    );
  }
}

/// A full-width action in the Rotate tab's column.
class _Action extends StatelessWidget {
  const _Action({
    super.key,
    this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: MzChip(label: label, icon: icon, selected: selected, onTap: onTap),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: p.textMuted),
            const SizedBox(height: 4),
            Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: MzType.body(size: 12, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
