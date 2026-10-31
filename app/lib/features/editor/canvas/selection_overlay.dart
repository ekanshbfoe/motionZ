import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';

/// Is `p` inside the quad `q` (x/y pairs, any winding)?
bool quadContains(List<double> q, Offset p) {
  var inside = false;
  for (var i = 0, j = 3; i < 4; j = i++) {
    final (xi, yi, xj, yj) = (q[i * 2], q[i * 2 + 1], q[j * 2], q[j * 2 + 1]);
    if ((yi > p.dy) != (yj > p.dy) &&
        p.dx < (xj - xi) * (p.dy - yi) / (yj - yi) + xi) {
      inside = !inside;
    }
  }
  return inside;
}

/// On the canvas (P15): tap a layer to select it; the selected layer gets an orange frame with
/// four chips (delete, edit, duplicate, rotate/scale), can be dragged to move, and snaps to the
/// canvas centre with a cyan guide.
class CanvasSelection extends StatefulWidget {
  const CanvasSelection({
    super.key,
    required this.c,
    required this.sceneSize,
    required this.onEdit,
  });

  final EditorController c;
  final Size sceneSize;

  /// The ✎ chip: opens the layer's settings (or text editing).
  final VoidCallback onEdit;

  @override
  State<CanvasSelection> createState() => _SelectionOverlayState();
}

class _SelectionOverlayState extends State<CanvasSelection> {
  /// While dragging: where the layer started, in scene px.
  Offset? _start;
  Offset _moved = Offset.zero;
  bool _snapX = false;
  bool _snapY = false;

  /// While rotating/scaling from the corner chip.
  ({double angle, double dist, double rotation, double sx, double sy})? _turn;

  EditorController get c => widget.c;

  /// Scene px per logical px.
  double _k(Size box) => widget.sceneSize.width / box.width;

  void _tap(Offset local, Size box) {
    final scene = local * _k(box);
    // Topmost first: later layers draw above earlier ones.
    for (final e in c.elements.reversed) {
      final q = c.backend.outline(e.id, c.playheadMs.toDouble());
      if (q != null && quadContains(q, scene)) {
        c.select([e.id]);
        return;
      }
    }
    c.select(const []);
  }

  void _dragStart() {
    final e = c.single;
    final p = e == null ? null : c.propsOf(e.id);
    if (p == null) return;
    _start = Offset(p.x, p.y);
    _moved = Offset.zero;
  }

  void _dragUpdate(Offset delta, Size box) {
    final e = c.single;
    final start = _start;
    if (e == null || start == null) return;
    if (c.canvasPinching) return;
    _moved += delta * _k(box);
    var at = start + _moved;
    final centre = widget.sceneSize.center(Offset.zero);
    final snap = 12 * _k(box);
    // Snapping (on by default, the canvas rail turns it off): the centre lines, and with
    // the grid showing, its lines too.
    _snapX = c.canvasSnap && (at.dx - centre.dx).abs() < snap;
    _snapY = c.canvasSnap && (at.dy - centre.dy).abs() < snap;
    at = Offset(_snapX ? centre.dx : at.dx, _snapY ? centre.dy : at.dy);
    if (c.canvasSnap && c.canvasGrid) {
      double grid(double v, double side) {
        final step = side / 12;
        final g = (v / step).roundToDouble() * step;
        return (g - v).abs() < snap ? g : v;
      }

      at = Offset(
        _snapX ? at.dx : grid(at.dx, widget.sceneSize.width),
        _snapY ? at.dy : grid(at.dy, widget.sceneSize.height),
      );
    }
    c.setProperty(e.id, 'position', [at.dx, at.dy]);
    setState(() {});
  }

  void _dragEnd() {
    if (_start == null) return;
    _start = null;
    _snapX = _snapY = false;
    c.endGesture();
    setState(() {});
  }

  void _turnStart(Offset global, Offset centreGlobal) {
    final e = c.single;
    final p = e == null ? null : c.propsOf(e.id);
    if (p == null) return;
    final v = global - centreGlobal;
    _turn = (
      angle: v.direction,
      dist: math.max(v.distance, 1),
      rotation: p.rotation,
      sx: p.scaleX,
      sy: p.scaleY,
    );
  }

  void _turnUpdate(Offset global, Offset centreGlobal) {
    final e = c.single;
    final t = _turn;
    if (e == null || t == null) return;
    final v = global - centreGlobal;
    final k = v.distance / t.dist;
    final rot = t.rotation + (v.direction - t.angle) * 180 / math.pi;
    c.setProperty(e.id, 'rotation', [rot]);
    c.setProperty(e.id, 'scale', [t.sx * k, t.sy * k]);
  }

  void _turnEnd() {
    if (_turn == null) return;
    _turn = null;
    c.endGesture();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final k = _k(size);
        final e = c.single;
        final q = e == null
            ? null
            : c.backend.outline(e.id, c.playheadMs.toDouble());
        final pts = q == null
            ? null
            : [for (var i = 0; i < 4; i++) Offset(q[i * 2], q[i * 2 + 1]) / k];
        // `name` keys the chip (`chip-Delete`) in every language; `label` is what is read out.
        Widget chip(
          int corner,
          IconData icon,
          String name,
          String label,
          VoidCallback? onTap, {
          bool turn = false,
        }) {
          final at = pts![corner];
          final centre = pts.reduce((a, b) => a + b) / 4;
          final box = context.findRenderObject() as RenderBox?;
          Offset g(Offset local) => box?.localToGlobal(local) ?? local;
          // A 30 dp chip inside a 48 dp touch area.
          return Positioned(
            left: at.dx - mzMinTouch / 2,
            top: at.dy - mzMinTouch / 2,
            child: Semantics(
              button: true,
              label: label,
              child: GestureDetector(
                key: Key('chip-$name'),
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                onPanStart: turn
                    ? (d) => _turnStart(d.globalPosition, g(centre))
                    : null,
                onPanUpdate: turn
                    ? (d) => _turnUpdate(d.globalPosition, g(centre))
                    : null,
                onPanEnd: turn ? (_) => _turnEnd() : null,
                child: SizedBox.square(
                  dimension: mzMinTouch,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(9),
                        ),
                      ),
                      child: Icon(icon, size: 17, color: p.onAccent),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Semantics(
                label: l.canvasLabel,
                hint: l.canvasHint,
                child: GestureDetector(
                  key: const Key('canvasTouch'),
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _tap(d.localPosition, size),
                  onPanStart: (d) {
                    final scene = d.localPosition * k;
                    if (q != null && quadContains(q, scene)) _dragStart();
                  },
                  onPanUpdate: (d) => _dragUpdate(d.delta, size),
                  onPanEnd: (_) => _dragEnd(),
                  child: CustomPaint(
                    painter: _Frame(
                      points: pts,
                      accent: p.accent,
                      guideX: _snapX ? size.width / 2 : null,
                      guideY: _snapY ? size.height / 2 : null,
                    ),
                  ),
                ),
              ),
            ),
            if (pts != null) ...[
              chip(
                0,
                Icons.delete_outline,
                'Delete',
                l.delete,
                c.deleteSelected,
              ),
              chip(1, Icons.edit, 'Edit', l.edit, widget.onEdit),
              chip(
                3,
                Icons.content_copy,
                'Duplicate',
                l.duplicate,
                c.duplicateSelected,
              ),
              chip(
                2,
                Icons.threesixty,
                'Rotate and scale',
                l.rotateAndScale,
                null,
                turn: true,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Frame extends CustomPainter {
  _Frame({
    required this.points,
    required this.accent,
    this.guideX,
    this.guideY,
  });

  final List<Offset>? points;
  final Color accent;
  final double? guideX;
  final double? guideY;

  static const guide = MzColors.guide;

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = guide
      ..strokeWidth = 1;
    if (guideX != null) {
      canvas.drawLine(Offset(guideX!, 0), Offset(guideX!, size.height), g);
    }
    if (guideY != null) {
      canvas.drawLine(Offset(0, guideY!), Offset(size.width, guideY!), g);
    }
    final pts = points;
    if (pts == null) return;
    canvas.drawPath(
      Path()..addPolygon(pts, true),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accent,
    );
  }

  @override
  bool shouldRepaint(_Frame old) =>
      old.points != points || old.guideX != guideX || old.guideY != guideY;
}
