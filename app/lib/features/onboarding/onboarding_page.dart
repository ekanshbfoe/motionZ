import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';

/// The first-run intro, "Zero-G Studio" (P15): three cards drawing their own looping
/// animations float in 3D, and the app's tools fall as pills that can be flicked around. Skip
/// appears after 1.5 s; Start creating ends it. With Reduce motion everything stands still.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_frame);
  Duration _last = Duration.zero;

  /// Seconds since the intro opened.
  double t = 0;
  final pills = <_Pill>[];
  Size _area = Size.zero;
  bool _leaving = false;

  /// Stops the physics once the pills have settled, or after 15 s, to save the battery.
  static const cap = 15.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MzReduceMotion.of(context) && !_ticker.isActive && t < cap) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _frame(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    setState(() {
      t += dt;
      _step(dt);
    });
    if (t > cap && pills.every((p) => p.v.distance < 4 && !p.held)) {
      _ticker.stop();
    }
  }

  void _seed(Size area, List<String> labels) {
    if (pills.isNotEmpty && area == _area) return;
    _area = area;
    if (pills.isNotEmpty) {
      for (final p in pills) {
        p.pos = Offset(
          p.pos.dx.clamp(0, math.max(0, area.width - p.size.width)),
          p.pos.dy.clamp(0, math.max(0, area.height - p.size.height)),
        );
      }
      return;
    }
    final rnd = math.Random(7);
    for (final (i, label) in labels.indexed) {
      final w = 32.0 + label.length * 7.5;
      pills.add(
        _Pill(
          label,
          Size(w, 36),
          Offset(
            rnd.nextDouble() * math.max(1, area.width - w),
            -60.0 - i * 70,
          ),
          i == 0,
        ),
      );
    }
    if (MzReduceMotion.of(context)) _restingLayout(area);
  }

  /// Pills stacked on the floor in rows, for Reduce motion.
  void _restingLayout(Size area) {
    var x = 0.0, y = area.height;
    final rows = <List<_Pill>>[[]];
    for (final p in pills) {
      if (x + p.size.width > area.width) {
        rows.add([]);
        x = 0;
      }
      rows.last.add(p);
      x += p.size.width + 8;
    }
    for (final row in rows) {
      y -= 44;
      var rx = 0.0;
      for (final p in row) {
        p.pos = Offset(rx, y);
        rx += p.size.width + 8;
      }
    }
  }

  void _step(double dt) {
    const gravity = 1400.0, bounce = 0.35, friction = 0.985;
    for (final p in pills) {
      if (p.held) continue;
      p.v = Offset(p.v.dx * friction, p.v.dy + gravity * dt);
      p.pos += p.v * dt;
      final maxX = _area.width - p.size.width,
          maxY = _area.height - p.size.height;
      if (p.pos.dx < 0) {
        p.pos = Offset(0, p.pos.dy);
        p.v = Offset(-p.v.dx * bounce, p.v.dy);
      } else if (p.pos.dx > maxX) {
        p.pos = Offset(maxX, p.pos.dy);
        p.v = Offset(-p.v.dx * bounce, p.v.dy);
      }
      if (p.pos.dy > maxY) {
        p.pos = Offset(p.pos.dx, maxY);
        p.v = Offset(p.v.dx * 0.9, -p.v.dy * bounce);
        if (p.v.dy.abs() < 30) p.v = Offset(p.v.dx, 0);
      }
    }
    // Push overlapping pills apart along the shallower axis.
    for (var pass = 0; pass < 3; pass++) {
      for (var i = 0; i < pills.length; i++) {
        for (var j = i + 1; j < pills.length; j++) {
          final a = pills[i], b = pills[j];
          final ra = a.pos & a.size, rb = b.pos & b.size;
          if (!ra.overlaps(rb)) continue;
          final ox = math.min(ra.right, rb.right) - math.max(ra.left, rb.left);
          final oy = math.min(ra.bottom, rb.bottom) - math.max(ra.top, rb.top);
          final wa = a.held ? 0.0 : (b.held ? 1.0 : 0.5), wb = 1 - wa;
          if (oy < ox) {
            final s = ra.center.dy < rb.center.dy ? -1.0 : 1.0;
            a.pos += Offset(0, s * oy * wa);
            b.pos -= Offset(0, s * oy * wb);
            final vy = (a.v.dy + b.v.dy) / 2;
            if (!a.held) a.v = Offset(a.v.dx, vy * bounce);
            if (!b.held) b.v = Offset(b.v.dx, vy * bounce);
          } else {
            final s = ra.center.dx < rb.center.dx ? -1.0 : 1.0;
            a.pos += Offset(s * ox * wa, 0);
            b.pos -= Offset(s * ox * wb, 0);
            final vx = (a.v.dx + b.v.dx) / 2;
            if (!a.held) a.v = Offset(vx * bounce, a.v.dy);
            if (!b.held) b.v = Offset(vx * bounce, b.v.dy);
          }
        }
      }
    }
  }

  void _wake() {
    if (!_ticker.isActive && !MzReduceMotion.of(context)) {
      _last = Duration.zero;
      t = math.min(t, cap - 3);
      _ticker.start();
    }
  }

  Future<void> _start() async {
    if (_leaving) return;
    HapticFeedback.mediumImpact();
    setState(() => _leaving = true);
    // Ignition: the pills launch upwards before the studio opens.
    for (final p in pills) {
      p.v = Offset(p.v.dx, -1800 - p.size.width * 4);
    }
    _wake();
    await Future<void>.delayed(
      MzMotion.of(context, const Duration(milliseconds: 420)),
    );
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final still = MzReduceMotion.of(context);
    final labels = [
      l.toolKeyframes,
      l.addText,
      l.toolEffects,
      l.toolMasks,
      l.toolCurves,
      l.toolExport4k,
      l.toolScripting,
      l.kindAudio,
    ];
    return Scaffold(
      key: const Key('onboarding'),
      backgroundColor: p.background,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedOpacity(
                  opacity: still || t > 1.5 ? 1 : 0,
                  duration: const Duration(milliseconds: 300),
                  child: TextButton(
                    key: const Key('introSkip'),
                    onPressed: widget.onDone,
                    child: Text(l.introSkip),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 184,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    _FloatingCard(index: i, t: t, still: still),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Text(
                l.introTitle.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: MzType.display(26, color: p.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text(
                l.introBody,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(size: 13, color: p.textMuted),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LayoutBuilder(
                  builder: (context, box) {
                    _seed(Size(box.maxWidth, box.maxHeight), labels);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (final pill in pills)
                          Positioned(
                            left: pill.pos.dx,
                            top: pill.pos.dy,
                            width: pill.size.width,
                            height: pill.size.height,
                            child: GestureDetector(
                              onPanStart: (_) {
                                pill.held = true;
                                pill.v = Offset.zero;
                                _wake();
                              },
                              onPanUpdate: (d) =>
                                  setState(() => pill.pos += d.delta),
                              onPanEnd: (d) {
                                pill.held = false;
                                pill.v = d.velocity.pixelsPerSecond;
                                _wake();
                              },
                              child: _PillView(pill: pill),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: MzSlabButton(
                key: const Key('introStart'),
                label: l.introStart,
                icon: Icons.arrow_forward,
                onTap: _start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill {
  _Pill(this.label, this.size, this.pos, this.accent);
  final String label;
  final Size size;
  Offset pos;
  Offset v = Offset.zero;
  bool held = false;
  final bool accent;
}

class _PillView extends StatelessWidget {
  const _PillView({required this.pill});
  final _Pill pill;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pill.accent ? p.accent : p.raised,
        border: Border.all(color: pill.accent ? p.accent : p.line),
        borderRadius: const BorderRadius.all(MzRadius.pill),
        boxShadow: pill.held
            ? [
                BoxShadow(
                  color: p.accent.withValues(alpha: 0.4),
                  blurRadius: 16,
                ),
              ]
            : null,
      ),
      child: Center(
        child: Text(
          pill.label,
          maxLines: 1,
          style: MzType.body(
            size: 13,
            color: pill.accent ? p.onAccent : p.text,
            weight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

/// A card tilted in 3D that draws one of three looping motion studies.
class _FloatingCard extends StatelessWidget {
  const _FloatingCard({
    required this.index,
    required this.t,
    required this.still,
  });

  final int index;
  final double t;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final phase = index * 2.1;
    final bob = still ? 0.0 : math.sin(t * 1.2 + phase) * 8;
    final yaw =
        (index - 1) * 0.42 + (still ? 0 : math.sin(t * 0.7 + phase) * 0.12);
    final pitch = still ? 0.05 : math.cos(t * 0.9 + phase) * 0.08;
    return Transform.translate(
      offset: Offset(0, bob + (index == 1 ? -12 : 10)),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0016)
          ..rotateY(-yaw)
          ..rotateX(pitch),
        child: Container(
          width: index == 1 ? 104 : 84,
          height: index == 1 ? 160 : 128,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: const BorderRadius.all(MzRadius.l),
            border: Border.all(color: p.line),
            boxShadow: [
              BoxShadow(
                color: MzColors.shadow,
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: _LoopPainter(
              kind: index,
              t: still ? 0.6 : t,
              accent: p.accent,
              gold: MzColors.clip('text'),
              ink: p.text,
              faint: p.line,
            ),
          ),
        ),
      ),
    );
  }
}

class _LoopPainter extends CustomPainter {
  _LoopPainter({
    required this.kind,
    required this.t,
    required this.accent,
    required this.gold,
    required this.ink,
    required this.faint,
  });

  final int kind;
  final double t;
  final Color accent;
  final Color gold;
  final Color ink;
  final Color faint;

  @override
  void paint(Canvas canvas, Size size) {
    final k = (t / 2.4) % 1.0;
    final eased = Curves.easeInOutCubic.transform(k < 0.5 ? k * 2 : 2 - k * 2);
    switch (kind) {
      case 0:
        // A ball arcing along a path, with its motion trail.
        final path = Path()
          ..moveTo(size.width * 0.15, size.height * 0.8)
          ..quadraticBezierTo(
            size.width * 0.5,
            size.height * 0.05,
            size.width * 0.85,
            size.height * 0.8,
          );
        canvas.drawPath(
          path,
          Paint()
            ..color = faint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        final metric = path.computeMetrics().first;
        for (var i = 5; i >= 0; i--) {
          final at = (eased - i * 0.03).clamp(0.0, 1.0);
          final pos = metric.getTangentForOffset(metric.length * at)!.position;
          canvas.drawCircle(
            pos,
            10 - i * 1.2,
            Paint()..color = accent.withValues(alpha: 1 - i * 0.16),
          );
        }
      case 1:
        // A square turning and scaling between two keyframes.
        final c = size.center(Offset.zero);
        canvas.save();
        canvas.translate(c.dx, c.dy - 14);
        canvas.rotate(eased * math.pi / 2);
        final s = 34 + eased * 18;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s, height: s),
            const Radius.circular(8),
          ),
          Paint()..color = accent,
        );
        canvas.restore();
        final y = size.height - 30;
        canvas.drawLine(
          Offset(16, y),
          Offset(size.width - 16, y),
          Paint()
            ..color = faint
            ..strokeWidth = 2,
        );
        for (final x in [16.0, size.width - 16]) {
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(math.pi / 4);
          canvas.drawRect(
            const Rect.fromLTWH(-5, -5, 10, 10),
            Paint()..color = gold,
          );
          canvas.restore();
        }
        canvas.drawCircle(
          Offset(16 + eased * (size.width - 32), y),
          4,
          Paint()..color = ink,
        );
      default:
        // Text lines wiping in, one after another.
        for (var i = 0; i < 3; i++) {
          final local = ((k * 1.6) - i * 0.25).clamp(0.0, 1.0);
          final w =
              (size.width - 32) *
              (i == 2 ? 0.55 : 1) *
              Curves.easeOutCubic.transform(local);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(16, size.height * 0.3 + i * 26, w, 14),
              const Radius.circular(7),
            ),
            Paint()..color = i == 0 ? gold : ink.withValues(alpha: 0.75),
          );
        }
    }
  }

  @override
  bool shouldRepaint(_LoopPainter old) => old.t != t || old.accent != accent;
}
