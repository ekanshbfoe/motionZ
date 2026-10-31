import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/tokens.dart';

/// Rounds `v` to the nearest multiple of `step` (no rounding when `step` is 0).
double snapTo(double v, double step) =>
    step <= 0 ? v : (v / step).roundToDouble() * step;

/// A ruler scrubbed sideways (or up and down): the value follows the finger, faster the
/// further it travels in one move. Shows a label on the left and the value on the right.
class ScrubRuler extends StatefulWidget {
  const ScrubRuler({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.readout,
    this.perPixel = 1,
    this.min = double.negativeInfinity,
    this.max = double.infinity,
    this.vertical = false,
    this.onStart,
    this.onEnd,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final String label;

  /// The value as shown, e.g. "120%".
  final String readout;

  /// Value change per logical pixel of slow movement.
  final double perPixel;
  final double min;
  final double max;
  final bool vertical;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;

  @override
  State<ScrubRuler> createState() => _ScrubRulerState();
}

class _ScrubRulerState extends State<ScrubRuler> {
  double _raw = 0;
  double _shift = 0;

  void _start() {
    _raw = widget.value;
    widget.onStart?.call();
  }

  void _move(double d) {
    // Up to 4× faster for a quick flick, 1× when moving slowly.
    final speed = 1 + math.min(3.0, d.abs() / 12);
    _raw = (_raw + d * widget.perPixel * speed).clamp(widget.min, widget.max);
    setState(() => _shift += d);
    widget.onChanged(_raw);
  }

  void _step(double sign) {
    widget.onStart?.call();
    widget.onChanged(
      (widget.value + sign * widget.perPixel * 10).clamp(
        widget.min,
        widget.max,
      ),
    );
    widget.onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final v = widget.vertical;
    return Semantics(
      slider: true,
      label: widget.label,
      value: widget.readout,
      increasedValue: (widget.value + widget.perPixel * 10).toStringAsFixed(1),
      decreasedValue: (widget.value - widget.perPixel * 10).toStringAsFixed(1),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: v ? null : (_) => _start(),
        onHorizontalDragUpdate: v ? null : (d) => _move(d.delta.dx),
        onHorizontalDragEnd: v ? null : (_) => widget.onEnd?.call(),
        onVerticalDragStart: v ? (_) => _start() : null,
        onVerticalDragUpdate: v ? (d) => _move(-d.delta.dy) : null,
        onVerticalDragEnd: v ? (_) => widget.onEnd?.call() : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: const BorderRadius.all(MzRadius.m),
          ),
          child: CustomPaint(
            painter: _TicksPainter(
              shift: _shift,
              vertical: v,
              tick: p.line,
              mark: p.accent,
            ),
            child: v
                ? Stack(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: Icon(
                          Icons.keyboard_arrow_up,
                          size: 18,
                          color: p.textMuted,
                        ),
                      ),
                      Align(
                        alignment: const Alignment(0, 0.35),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          color: p.background,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MzType.body(
                              size: 10,
                              weight: FontWeight.w700,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MzType.body(
                              size: 10,
                              weight: FontWeight.w700,
                              color: p.textMuted,
                            ),
                          ),
                        ),
                        Text(
                          widget.readout,
                          style: MzType.body(
                            size: 11,
                            weight: FontWeight.w800,
                            color: p.text,
                          ),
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

class _TicksPainter extends CustomPainter {
  _TicksPainter({
    required this.shift,
    required this.vertical,
    required this.tick,
    required this.mark,
  });
  final double shift;
  final bool vertical;
  final Color tick;
  final Color mark;

  static const gap = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Paint()
      ..color = tick
      ..strokeWidth = 1.5;
    final along = vertical ? size.height : size.width;
    final across = vertical ? size.width : size.height;
    final off = shift % gap;
    for (var i = -1; i * gap < along + gap; i++) {
      final a = i * gap + (vertical ? -off : off);
      final major = (i - (shift / gap).floor()) % 5 == 0;
      final len = across * (major ? 0.42 : 0.26);
      final c = across / 2 + (vertical ? 0 : 6);
      if (vertical) {
        canvas.drawLine(Offset(c - len / 2, a), Offset(c + len / 2, a), t);
      } else {
        canvas.drawLine(Offset(a, c - len / 2), Offset(a, c + len / 2), t);
      }
    }
    final m = Paint()
      ..color = mark
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    if (vertical) {
      canvas.drawLine(
        Offset(6, size.height / 2),
        Offset(size.width - 6, size.height / 2),
        m,
      );
    } else {
      canvas.drawLine(
        Offset(size.width / 2, 6),
        Offset(size.width / 2, size.height - 6),
        m,
      );
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) =>
      old.shift != shift || old.tick != tick || old.mark != mark;
}

/// A round dial turned with one finger. It counts whole turns, so 405° is one turn plus 45°;
/// with `snap` the value lands on multiples of 15° with a tick of haptics.
class RotationDial extends StatefulWidget {
  const RotationDial({
    super.key,
    required this.degrees,
    required this.onChanged,
    required this.label,
    this.snap = false,
    this.onStart,
    this.onEnd,
    this.size = 160,
    this.center,
  });

  final double degrees;
  final ValueChanged<double> onChanged;
  final String label;
  final bool snap;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;
  final double size;

  /// Shown in the middle (usually the value, tappable to type one).
  final Widget? center;

  @override
  State<RotationDial> createState() => _RotationDialState();
}

class _RotationDialState extends State<RotationDial> {
  double _raw = 0;
  double? _last;

  double _angleOf(Offset local) {
    final c = Offset(widget.size / 2, widget.size / 2);
    final d = local - c;
    // 0° at the top, clockwise.
    return math.atan2(d.dx, -d.dy) * 180 / math.pi;
  }

  void _start(Offset local) {
    _raw = widget.degrees;
    _last = _angleOf(local);
    widget.onStart?.call();
  }

  void _move(Offset local) {
    final a = _angleOf(local);
    var d = a - (_last ?? a);
    if (d > 180) d -= 360;
    if (d < -180) d += 360;
    _last = a;
    _raw += d;
    final next = widget.snap ? snapTo(_raw, 15) : _raw;
    if (widget.snap && next != widget.degrees) HapticFeedback.selectionClick();
    if (next != widget.degrees) widget.onChanged(next);
  }

  void _end() {
    _last = null;
    widget.onEnd?.call();
  }

  void _step(double by) {
    widget.onStart?.call();
    widget.onChanged(widget.degrees + by);
    widget.onEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      slider: true,
      label: widget.label,
      value: '${widget.degrees.round()}°',
      increasedValue: '${(widget.degrees + (widget.snap ? 15 : 1)).round()}°',
      decreasedValue: '${(widget.degrees - (widget.snap ? 15 : 1)).round()}°',
      onIncrease: () => _step(widget.snap ? 15 : 1),
      onDecrease: () => _step(widget.snap ? -15 : -1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _start(d.localPosition),
        onPanUpdate: (d) => _move(d.localPosition),
        onPanEnd: (_) => _end(),
        onPanCancel: _end,
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            painter: _DialPainter(
              degrees: widget.degrees,
              track: p.line,
              face: p.background,
              arc: p.accent,
              knob: p.text,
            ),
            child: Center(child: widget.center),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.degrees,
    required this.track,
    required this.face,
    required this.arc,
    required this.knob,
  });
  final double degrees;
  final Color track;
  final Color face;
  final Color arc;
  final Color knob;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 14;
    canvas.drawCircle(c, r, Paint()..color = face);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    final rest = degrees % 360;
    final sweep = (degrees != 0 && rest == 0 ? 360 : rest) * math.pi / 180;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = arc
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    final a = degrees * math.pi / 180;
    canvas.drawCircle(
      c + Offset(math.sin(a) * r, -math.cos(a) * r),
      11,
      Paint()..color = knob,
    );
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.degrees != degrees || old.arc != arc || old.track != track;
}

/// "1 turn + 45°" for 405°, "−1 turn + 45°" for −405°; just "45°" under one turn.
String turnsLabel(
  double degrees,
  String Function(int turns, int rest) withTurns,
) {
  final whole = (degrees.abs() / 360).floor();
  final rest = (degrees.abs() - whole * 360).round();
  final sign = degrees < 0 ? '−' : '';
  return whole == 0 ? '$sign$rest°' : '$sign${withTurns(whole, rest)}';
}

/// A pad dragged with one finger to move something by the finger's travel, or with two
/// fingers at a quarter of the speed for fine placement.
class DragPad extends StatelessWidget {
  const DragPad({
    super.key,
    required this.onDelta,
    required this.semanticLabel,
    this.onStart,
    this.onEnd,
    this.child,
  });

  /// Movement in logical pixels, already slowed down for a two-finger drag.
  final ValueChanged<Offset> onDelta;
  final String semanticLabel;
  final VoidCallback? onStart;
  final VoidCallback? onEnd;
  final Widget? child;

  static const fine = 0.25;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (_) => onStart?.call(),
        onScaleUpdate: (d) =>
            onDelta(d.focalPointDelta * (d.pointerCount > 1 ? fine : 1)),
        onScaleEnd: (_) => onEnd?.call(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: const BorderRadius.all(MzRadius.l),
          ),
          child: CustomPaint(
            painter: _DotsPainter(p.line),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.dot);
  final Color dot;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dot;
    for (var x = 8.0; x < size.width; x += 16) {
      for (var y = 8.0; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.dot != dot;
}
