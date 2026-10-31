import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';

typedef EasingJson = Map<String, Object?>;

/// The four families the editor offers, each with its kinds.
enum EasingFamily { curve, spring, steps, hold }

EasingFamily familyOf(String type) => switch (type) {
  'bounce' || 'elastic' || 'oscillate' || 'noise' => EasingFamily.spring,
  'steps' => EasingFamily.steps,
  'hold' => EasingFamily.hold,
  _ => EasingFamily.curve,
};

/// Starting values for each kind of easing (document JSON, spec 06 §3).
EasingJson defaultEasing(String type) => switch (type) {
  'bounce' => {'type': 'bounce', 'bounces': 3, 'bounciness': 0.5},
  'elastic' => {
    'type': 'elastic',
    'oscillations': 5.0,
    'decay': 3.0,
    'amplitude': 1.0,
  },
  'oscillate' => {
    'type': 'oscillate',
    'cycles': 2.0,
    'sharpness': 0.0,
    'skew': 0.5,
    'decay': 0.0,
  },
  'noise' => {'type': 'noise', 'frequency': 4.0, 'magnitude': 0.2, 'seed': 1},
  'steps' => {'type': 'steps', 'count': 4, 'smoothing': 0.0},
  'hold' => {'type': 'hold'},
  _ => bezier(0.42, 0, 0.58, 1),
};

EasingJson bezier(double x1, double y1, double x2, double y2) => {
  'type': 'cubicBezier',
  'x1': x1,
  'y1': y1,
  'x2': x2,
  'y2': y2,
};

/// Linear, ease in, ease out, ease in-out.
final easingPresets = [
  bezier(0, 0, 1, 1),
  bezier(0.42, 0, 1, 1),
  bezier(0, 0, 0.58, 1),
  bezier(0.42, 0, 0.58, 1),
];

/// The adjustable numbers of a kind: JSON field, whether it is a whole number, range.
List<(String, bool, double, double)> easingParams(String type) =>
    switch (type) {
      'bounce' => [('bounces', true, 1, 10), ('bounciness', false, 0, 1)],
      'elastic' => [
        ('oscillations', false, 1, 20),
        ('decay', false, 0, 10),
        ('amplitude', false, 0.1, 3),
      ],
      'oscillate' => [
        ('cycles', false, 0.5, 10),
        ('sharpness', false, 0, 1),
        ('decay', false, 0, 10),
      ],
      'noise' => [
        ('frequency', false, 1, 20),
        ('magnitude', false, 0, 1),
        ('seed', true, 0, 999),
      ],
      'steps' => [('count', true, 1, 50), ('smoothing', false, 0, 1)],
      _ => const [],
    };

/// The easing into one keyframe of a property: pick a family, shape the curve, walk the
/// keyframes, play just this segment. Edits are undoable; a handle drag is one step.
class EasingEditor extends StatefulWidget {
  const EasingEditor({
    super.key,
    required this.c,
    required this.id,
    required this.property,
    required this.onClose,
    this.fx,
  });

  final EditorController c;
  final String id;
  final String property;

  /// The effect instance whose parameter [property] is, for an effect setting.
  final String? fx;
  final VoidCallback onClose;

  /// The ••• menu's Copy.
  static EasingJson? clipboard;

  @override
  State<EasingEditor> createState() => _EasingEditorState();
}

class _EasingEditorState extends State<EasingEditor> {
  late int _index;
  Timer? _loop;

  EditorController get c => widget.c;

  List<({int atMs, EasingJson easing})> get _keys =>
      c.keyframesOf(widget.id, widget.property, fx: widget.fx);

  @override
  void initState() {
    super.initState();
    // The keyframe at or after the playhead; the first has no segment into it.
    final keys = _keys;
    final next = keys.indexWhere((k) => k.atMs >= c.playheadMs);
    _index = (next < 0 ? keys.length - 1 : next).clamp(
      1,
      math.max(1, keys.length - 1),
    );
  }

  @override
  void dispose() {
    _stopLoop();
    super.dispose();
  }

  void _go(int i) {
    final keys = _keys;
    if (i < 1 || i >= keys.length) return;
    setState(() => _index = i);
    c.seek(keys[i].atMs);
  }

  Future<void> _apply(
    EasingJson e, {
    bool gesture = false,
    bool all = false,
  }) async {
    final keys = _keys;
    if (_index >= keys.length) return;
    await c.setEasing(
      widget.id,
      widget.property,
      keys[_index].atMs,
      e,
      fx: widget.fx,
      all: all,
      gesture: gesture,
    );
    if (!gesture) c.endGesture();
    if (mounted) setState(() {});
  }

  void _stopLoop() {
    _loop?.cancel();
    _loop = null;
    if (c.playing) c.pause();
  }

  /// Plays from the previous keyframe to this one, over and over, until pressed again.
  void _togglePlay() {
    if (_loop != null) {
      setState(_stopLoop);
      return;
    }
    final keys = _keys;
    final from = keys[_index - 1].atMs;
    final to = keys[_index].atMs;
    void run() {
      c.seek(from);
      c.play();
    }

    run();
    setState(() {
      _loop = Timer.periodic(
        Duration(milliseconds: math.max(200, to - from + 150)),
        (_) => run(),
      );
    });
  }

  Future<void> _more(EasingJson current) async {
    final l = context.l10n;
    final rows = [
      ('ease-all', Icons.select_all, l.easeApplyAll),
      ('ease-copy', Icons.content_copy, l.easeCopy),
      if (EasingEditor.clipboard != null)
        ('ease-paste', Icons.content_paste, l.easePaste),
      ('ease-mirror', Icons.flip, l.easeMirror),
    ];
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (key, icon, label) in rows)
              ListTile(
                key: Key(key),
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(s, key),
              ),
          ],
        ),
      ),
    );
    switch (picked) {
      case 'ease-all':
        await _apply(current, all: true);
      case 'ease-copy':
        EasingEditor.clipboard = current;
      case 'ease-paste':
        await _apply(EasingEditor.clipboard!);
      case 'ease-mirror':
        await _apply(c.backend.reversedEasing(current));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final keys = _keys;
    if (keys.length < 2) {
      return Center(
        child: Text(
          l.easeNeedsTwo,
          textAlign: TextAlign.center,
          style: MzType.body(size: 13, color: p.textMuted),
        ),
      );
    }
    // Tapping a ◆ on the timeline moves the playhead onto it: edit that keyframe's easing.
    // (Not while this segment plays, which passes the previous keyframe on every loop.)
    final tapped = keys.indexWhere((k) => k.atMs == c.playheadMs);
    if (_loop == null && tapped >= 1) _index = tapped;
    _index = _index.clamp(1, keys.length - 1);
    final current = keys[_index].easing;
    // A mirrored spring or step is stored as a reverse of its base.
    final mirrored = current['type'] == 'reverse';
    final shown = mirrored
        ? (current['base'] as Map).cast<String, Object?>()
        : current;
    final type = (shown['type'] as String?) ?? 'linear';
    final family = familyOf(type);
    final from = keys[_index - 1].atMs;
    final to = keys[_index].atMs;
    final progress = to > from ? (c.playheadMs - from) / (to - from) : -1.0;

    void setShown(EasingJson e, {bool gesture = false}) =>
        _apply(mirrored ? {'type': 'reverse', 'base': e} : e, gesture: gesture);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                IconButton(
                  key: const Key('ease-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () {
                    _stopLoop();
                    widget.onClose();
                  },
                  icon: Icon(Icons.chevron_left, color: p.text),
                ),
                IconButton(
                  key: const Key('ease-prev'),
                  tooltip: l.previousKeyframe,
                  onPressed: _index > 1 ? () => _go(_index - 1) : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_left, size: 20),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.diamond,
                        size: 14,
                        color: MzColors.keyframe,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          l.easeInto(_index + 1, keys.length),
                          key: const Key('ease-title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            size: 13,
                            weight: FontWeight.w800,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('ease-next'),
                  tooltip: l.nextKeyframe,
                  onPressed: _index < keys.length - 1
                      ? () => _go(_index + 1)
                      : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_right, size: 20),
                ),
                IconButton(
                  key: const Key('ease-play'),
                  tooltip: l.easePlaySegment,
                  onPressed: _togglePlay,
                  icon: Icon(
                    _loop == null
                        ? Icons.play_circle_outline
                        : Icons.stop_circle_outlined,
                    color: p.accent,
                  ),
                ),
                IconButton(
                  key: const Key('ease-more'),
                  tooltip: l.more,
                  onPressed: () => _more(current),
                  icon: Icon(Icons.more_horiz, color: p.text),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                for (final (f, icon, label) in [
                  (EasingFamily.curve, Icons.show_chart, l.easeCurve),
                  (EasingFamily.spring, Icons.waves, l.easeSpring),
                  (EasingFamily.steps, Icons.stairs_outlined, l.easeSteps),
                  (EasingFamily.hold, Icons.pause, l.easeHold),
                ]) ...[
                  MzChip(
                    key: Key('ease-family-${f.name}'),
                    label: label,
                    icon: icon,
                    selected: f == family,
                    onTap: f == family
                        ? null
                        : () => setShown(
                            defaultEasing(switch (f) {
                              EasingFamily.curve => 'cubicBezier',
                              EasingFamily.spring => 'bounce',
                              EasingFamily.steps => 'steps',
                              EasingFamily.hold => 'hold',
                            }),
                          ),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (family == EasingFamily.spring)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 6),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (t, label) in [
                      ('bounce', l.easeBounce),
                      ('elastic', l.easeElastic),
                      ('oscillate', l.easeSwing),
                      ('noise', l.easeWiggle),
                    ]) ...[
                      MzChip(
                        key: Key('ease-kind-$t'),
                        label: label,
                        selected: t == type,
                        onTap: t == type
                            ? null
                            : () => setShown(defaultEasing(t)),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (family == EasingFamily.curve) ...[
                    _Presets(current: shown, onPick: (e) => setShown(e)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: _Graph(
                      samples: c.backend.sampleEasing(current, 96),
                      bezier: type == 'cubicBezier' && !mirrored ? shown : null,
                      progress: progress,
                      onHandle: (e) => setShown(e, gesture: true),
                      onHandleEnd: c.endGesture,
                    ),
                  ),
                  if (easingParams(type).isNotEmpty) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 92,
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          for (final (name, whole, min, max) in easingParams(
                            type,
                          ))
                            _Param(
                              key: Key('ease-param-$name'),
                              label: _paramLabel(l, name),
                              value: ((shown[name] as num?) ?? min).toDouble(),
                              whole: whole,
                              min: min,
                              max: max,
                              onSet: (v) => setShown({
                                ...shown,
                                name: whole ? v.round() : v,
                              }),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _paramLabel(AppLocalizations l, String name) => switch (name) {
    'bounces' => l.easeBounces,
    'bounciness' => l.easeBounciness,
    'oscillations' => l.easeOscillations,
    'decay' => l.easeDecay,
    'amplitude' => l.easeAmplitude,
    'cycles' => l.easeCycles,
    'sharpness' => l.easeSharpness,
    'frequency' => l.easeFrequency,
    'magnitude' => l.easeMagnitude,
    'seed' => l.easeSeed,
    'count' => l.easeStepCount,
    'smoothing' => l.easeSmoothing,
    _ => name,
  };
}

class _Presets extends StatelessWidget {
  const _Presets({required this.current, required this.onPick});
  final EasingJson current;
  final ValueChanged<EasingJson> onPick;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final names = [l.easeLinear, l.easeIn, l.easeOut, l.easeInOut];
    bool same(EasingJson a) =>
        current['type'] == 'cubicBezier' &&
        ['x1', 'y1', 'x2', 'y2'].every(
          (k) => ((a[k] as num) - ((current[k] as num?) ?? -9)).abs() < 0.005,
        );
    return SingleChildScrollView(
      child: Column(
        children: [
          for (var i = 0; i < easingPresets.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Tooltip(
                message: names[i],
                child: Semantics(
                  button: true,
                  selected: same(easingPresets[i]),
                  label: names[i],
                  child: InkWell(
                    key: Key('ease-preset-$i'),
                    onTap: () => onPick(easingPresets[i]),
                    borderRadius: const BorderRadius.all(MzRadius.m),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: same(easingPresets[i])
                            ? p.accent.withValues(alpha: 0.16)
                            : p.raised,
                        borderRadius: const BorderRadius.all(MzRadius.m),
                        border: same(easingPresets[i])
                            ? Border.all(color: p.accent, width: 1.5)
                            : null,
                      ),
                      child: CustomPaint(
                        painter: _PresetIcon(
                          easingPresets[i],
                          same(easingPresets[i]) ? p.accent : p.text,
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

class _PresetIcon extends CustomPainter {
  _PresetIcon(this.e, this.color);
  final EasingJson e;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const m = 8.0;
    final w = size.width - 2 * m;
    final h = size.height - 2 * m;
    Offset at(double x, double y) => Offset(m + x * w, m + (1 - y) * h);
    double v(String k) => (e[k] as num).toDouble();
    final path = Path()
      ..moveTo(at(0, 0).dx, at(0, 0).dy)
      ..cubicTo(
        at(v('x1'), v('y1')).dx,
        at(v('x1'), v('y1')).dy,
        at(v('x2'), v('y2')).dx,
        at(v('x2'), v('y2')).dy,
        at(1, 1).dx,
        at(1, 1).dy,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_PresetIcon old) => old.color != color || old.e != e;
}

/// The curve over a grid, the playhead's place in the segment, and for a Bézier its two
/// handles, dragged to reshape it.
class _Graph extends StatefulWidget {
  const _Graph({
    required this.samples,
    required this.bezier,
    required this.progress,
    required this.onHandle,
    required this.onHandleEnd,
  });
  final List<double> samples;
  final EasingJson? bezier;
  final double progress;
  final ValueChanged<EasingJson> onHandle;
  final VoidCallback onHandleEnd;

  @override
  State<_Graph> createState() => _GraphState();
}

class _GraphState extends State<_Graph> {
  int? _handle;

  /// The vertical range shown: 0..1 plus any overshoot, with a margin.
  (double, double) get _range {
    var lo = 0.0, hi = 1.0;
    for (final s in widget.samples) {
      lo = math.min(lo, s);
      hi = math.max(hi, s);
    }
    final b = widget.bezier;
    if (b != null) {
      for (final k in ['y1', 'y2']) {
        final y = (b[k] as num).toDouble();
        lo = math.min(lo, y);
        hi = math.max(hi, y);
      }
    }
    final pad = (hi - lo) * 0.08;
    return (lo - pad, hi + pad);
  }

  Offset _toLocal(double x, double y, Size s) {
    final (lo, hi) = _range;
    return Offset(x * s.width, (1 - (y - lo) / (hi - lo)) * s.height);
  }

  (double, double) _fromLocal(Offset o, Size s) {
    final (lo, hi) = _range;
    final x = (o.dx / s.width).clamp(0.0, 1.0);
    final y = (lo + (1 - o.dy / s.height) * (hi - lo)).clamp(-1.0, 2.0);
    return (x, y);
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final b = widget.bezier;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        Offset handle(int i) => _toLocal(
          (b!['x$i'] as num).toDouble(),
          (b['y$i'] as num).toDouble(),
          size,
        );
        return GestureDetector(
          key: const Key('ease-graph'),
          behavior: HitTestBehavior.opaque,
          onPanStart: b == null
              ? null
              : (d) {
                  final a = (d.localPosition - handle(1)).distance;
                  final z = (d.localPosition - handle(2)).distance;
                  _handle = math.min(a, z) < 44 ? (a <= z ? 1 : 2) : null;
                },
          onPanUpdate: b == null
              ? null
              : (d) {
                  final i = _handle;
                  if (i == null) return;
                  final (x, y) = _fromLocal(d.localPosition, size);
                  widget.onHandle({...b, 'x$i': x, 'y$i': y});
                },
          onPanEnd: (_) {
            if (_handle != null) widget.onHandleEnd();
            _handle = null;
          },
          child: Semantics(
            label: context.l10n.easeGraph,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: const BorderRadius.all(MzRadius.l),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(MzRadius.l),
                child: CustomPaint(
                  size: size,
                  painter: _CurvePainter(
                    samples: widget.samples,
                    range: _range,
                    handles: b == null ? null : (handle(1), handle(2)),
                    progress: widget.progress,
                    grid: p.line,
                    curve: p.accent,
                    knob: p.text,
                    muted: p.textMuted,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter({
    required this.samples,
    required this.range,
    required this.handles,
    required this.progress,
    required this.grid,
    required this.curve,
    required this.knob,
    required this.muted,
  });
  final List<double> samples;
  final (double, double) range;
  final (Offset, Offset)? handles;
  final double progress;
  final Color grid;
  final Color curve;
  final Color knob;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final (lo, hi) = range;
    double yOf(double v) => (1 - (v - lo) / (hi - lo)) * size.height;
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(
        Offset(size.width * i / 4, 0),
        Offset(size.width * i / 4, size.height),
        g,
      );
    }
    for (final v in [0.0, 1.0]) {
      canvas.drawLine(Offset(0, yOf(v)), Offset(size.width, yOf(v)), g);
    }
    if (progress >= 0 && progress <= 1) {
      final x = progress * size.width;
      for (var y = 4.0; y < size.height; y += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(x, y + 4),
          Paint()
            ..color = muted
            ..strokeWidth = 1.5,
        );
      }
    }
    final path = Path();
    for (var i = 0; i < samples.length; i++) {
      final o = Offset(size.width * i / (samples.length - 1), yOf(samples[i]));
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = curve
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final h = handles;
    if (h != null) {
      final arm = Paint()
        ..color = knob
        ..strokeWidth = 2;
      canvas.drawLine(Offset(0, yOf(0)), h.$1, arm);
      canvas.drawLine(Offset(size.width, yOf(1)), h.$2, arm);
      for (final o in [h.$1, h.$2]) {
        canvas.drawCircle(o, 10, Paint()..color = knob);
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.samples != samples ||
      old.handles != handles ||
      old.progress != progress ||
      old.curve != curve;
}

/// One number of a spring or step easing; tap to type it.
class _Param extends StatelessWidget {
  const _Param({
    super.key,
    required this.label,
    required this.value,
    required this.whole,
    required this.min,
    required this.max,
    required this.onSet,
  });
  final String label;
  final double value;
  final bool whole;
  final double min;
  final double max;
  final ValueChanged<double> onSet;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final text = whole ? value.round().toString() : value.toStringAsFixed(2);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        label: '$label $text',
        excludeSemantics: true,
        child: InkWell(
          borderRadius: const BorderRadius.all(MzRadius.s),
          onTap: () async {
            final v = await showMzKeypad(
              context,
              label: label,
              initial: value,
              decimals: whole ? 0 : 2,
              min: min,
              max: max,
              step: whole ? 1 : 0.1,
            );
            if (v != null && v != value) onSet(v.clamp(min, max));
          },
          child: Container(
            height: 44,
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
                    style: MzType.body(
                      size: 14,
                      weight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    style: MzType.body(size: 9, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the easing graph for a property (or effect `fx`'s parameter) in a sheet, for rows
/// outside the Transform panel.
Future<void> showEasingSheet(
  BuildContext context,
  EditorController c,
  String id,
  String property, {
  String? fx,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheet) => SafeArea(
    child: SizedBox(
      height: 380,
      child: ListenableBuilder(
        listenable: c,
        builder: (context, _) => EasingEditor(
          key: ValueKey('easing-${fx ?? ''}$property'),
          c: c,
          id: id,
          property: property,
          fx: fx,
          onClose: () => Navigator.pop(sheet),
        ),
      ),
    ),
  ),
);
