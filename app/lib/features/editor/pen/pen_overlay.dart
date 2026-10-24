import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../style/style_json.dart' as sj;

/// One path vertex in scene pixels; handles are offsets from `pos`.
class PenPoint {
  PenPoint(this.pos, {this.handleIn, this.handleOut});
  Offset pos;
  Offset? handleIn;
  Offset? handleOut;

  PenPoint copy() => PenPoint(pos, handleIn: handleIn, handleOut: handleOut);
}

/// What a drag on the overlay is moving.
enum _Grab { point, handleIn, handleOut, newHandle }

/// The pen tool: tap to add corner points, drag while adding to pull out smooth handles, tap the
/// first point to close the path. With an existing path, points and handles can be dragged.
/// Coordinates on screen map to scene pixels through `sceneSize`.
class PenOverlay extends StatefulWidget {
  const PenOverlay({
    super.key,
    required this.sceneSize,
    required this.points,
    required this.closed,
    required this.onChanged,
  });

  final Size sceneSize;

  /// Edited in place; `onChanged` reports every finished gesture.
  final List<PenPoint> points;
  final bool closed;
  final void Function(List<PenPoint> points, bool closed) onChanged;

  @override
  State<PenOverlay> createState() => _PenOverlayState();
}

class _PenOverlayState extends State<PenOverlay> {
  late bool _closed = widget.closed;
  (_Grab, int)? _grab;

  /// Touch tolerance in screen pixels.
  static const _hit = 24.0;

  double _k(Size box) => widget.sceneSize.width / box.width;

  (_Grab, int)? _find(Offset scene, double k) {
    final r = _hit * k;
    final pts = widget.points;
    for (var i = pts.length - 1; i >= 0; i--) {
      final p = pts[i];
      if (p.handleOut != null && (p.pos + p.handleOut! - scene).distance < r) {
        return (_Grab.handleOut, i);
      }
      if (p.handleIn != null && (p.pos + p.handleIn! - scene).distance < r) {
        return (_Grab.handleIn, i);
      }
      if ((p.pos - scene).distance < r) return (_Grab.point, i);
    }
    return null;
  }

  void _down(Offset local, Size box) {
    final k = _k(box);
    final scene = local * k;
    final hit = _find(scene, k);
    final pts = widget.points;
    if (hit != null) {
      // Tapping the first point of an open path closes it.
      if (hit == (_Grab.point, 0) && !_closed && pts.length >= 3) {
        setState(() => _closed = true);
        widget.onChanged(pts, _closed);
        return;
      }
      _grab = hit;
      return;
    }
    if (_closed) return;
    setState(() => pts.add(PenPoint(scene)));
    _grab = (_Grab.newHandle, pts.length - 1);
  }

  void _move(Offset local, Size box) {
    final g = _grab;
    if (g == null) return;
    final scene = local * _k(box);
    final p = widget.points[g.$2];
    setState(() {
      switch (g.$1) {
        case _Grab.point:
          p.pos = scene;
        case _Grab.newHandle || _Grab.handleOut:
          p.handleOut = scene - p.pos;
          // Mirrored handles keep the curve smooth through the point.
          p.handleIn = -(scene - p.pos);
        case _Grab.handleIn:
          p.handleIn = scene - p.pos;
          p.handleOut = -(scene - p.pos);
      }
    });
  }

  void _up() {
    final g = _grab;
    _grab = null;
    if (g == null) return;
    final p = widget.points[g.$2];
    // A tap without a drag adds a corner (no handles).
    if (g.$1 == _Grab.newHandle && (p.handleOut?.distance ?? 0) < 2) {
      p.handleIn = null;
      p.handleOut = null;
    }
    widget.onChanged(widget.points, _closed);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Listener(
      key: const Key('penOverlay'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _down(e.localPosition, box.biggest),
      onPointerMove: (e) => _move(e.localPosition, box.biggest),
      onPointerUp: (_) => _up(),
      child: CustomPaint(
        size: box.biggest,
        painter: _PenPainter(
          points: [for (final p in widget.points) p.copy()],
          closed: _closed,
          scale: 1 / _k(box.biggest),
        ),
      ),
    ),
  );
}

/// The path as a Flutter [Path] in scene units (also used for hit tests in widget tests).
Path penPath(List<PenPoint> pts, bool closed) {
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts[0].pos.dx, pts[0].pos.dy);
  final n = closed ? pts.length : pts.length - 1;
  for (var i = 0; i < n; i++) {
    final a = pts[i], b = pts[(i + 1) % pts.length];
    if (a.handleOut == null && b.handleIn == null) {
      path.lineTo(b.pos.dx, b.pos.dy);
    } else {
      final c1 = a.pos + (a.handleOut ?? Offset.zero);
      final c2 = b.pos + (b.handleIn ?? Offset.zero);
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, b.pos.dx, b.pos.dy);
    }
  }
  if (closed) path.close();
  return path;
}

class _PenPainter extends CustomPainter {
  _PenPainter({
    required this.points,
    required this.closed,
    required this.scale,
  });
  final List<PenPoint> points;
  final bool closed;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final line = Paint()
      ..color = MzColors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 / scale;
    canvas.drawPath(penPath(points, closed), line);
    final handle = Paint()
      ..color = MzColors.textMuted
      ..strokeWidth = 1 / scale;
    final dot = Paint()..color = MzColors.text;
    for (final (i, p) in points.indexed) {
      for (final h in [p.handleIn, p.handleOut]) {
        if (h == null) continue;
        canvas.drawLine(p.pos, p.pos + h, handle);
        canvas.drawCircle(p.pos + h, 5 / scale, handle);
      }
      final r = (i == 0 ? 7 : 5) / scale;
      canvas.drawRect(Rect.fromCircle(center: p.pos, radius: r), dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PenPainter old) => true;
}

/// Document `Geometry::Path` JSON for scene points, mapped into the layer by `toLocal`
/// (handles map as the difference of their mapped ends, so rotation and scale carry over).
Map<String, Object?> pathGeometry(
  List<PenPoint> pts,
  bool closed,
  Offset Function(Offset scene) toLocal,
) {
  Map<String, Object?> v(Offset o) => sj.fixed(sj.vec2(o.dx, o.dy));
  return {
    'type': 'path',
    'contours': [
      {
        'closed': closed,
        'hole': false,
        'points': [
          for (final p in pts)
            {
              'pos': v(toLocal(p.pos)),
              if (p.handleIn != null)
                'handle_in': v(toLocal(p.pos + p.handleIn!) - toLocal(p.pos)),
              if (p.handleOut != null)
                'handle_out': v(toLocal(p.pos + p.handleOut!) - toLocal(p.pos)),
            },
        ],
      },
    ],
  };
}

/// Reads the first contour of a path geometry back into scene points through `toScene`.
(List<PenPoint>, bool)? penPointsOf(
  Map<String, Object?> geometry,
  Offset Function(Offset local) toScene,
) {
  if (geometry['type'] != 'path') return null;
  final contours = geometry['contours'] as List?;
  if (contours == null || contours.isEmpty) return null;
  final c = contours.first as Map<String, Object?>;
  Offset? off(Object? track) {
    final v = sj.trackValue(track);
    if (v is! Map<String, Object?>) return null;
    return Offset((v['x'] as num).toDouble(), (v['y'] as num).toDouble());
  }

  final points = <PenPoint>[];
  for (final p in (c['points'] as List).cast<Map<String, Object?>>()) {
    final pos = off(p['pos']) ?? Offset.zero;
    final hin = off(p['handle_in']);
    final hout = off(p['handle_out']);
    final scene = toScene(pos);
    points.add(
      PenPoint(
        scene,
        handleIn: hin == null ? null : toScene(pos + hin) - scene,
        handleOut: hout == null ? null : toScene(pos + hout) - scene,
      ),
    );
  }
  return (points, c['closed'] == true);
}

/// Controls shown with the pen tool.
class PenToolbar extends StatelessWidget {
  const PenToolbar({
    super.key,
    required this.editing,
    required this.onUndoPoint,
    required this.onDone,
    required this.onCancel,
  });

  /// Editing an existing path (changes apply as you drag) rather than drawing a new one.
  final bool editing;
  final VoidCallback? onUndoPoint;
  final VoidCallback onDone;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Container(
    color: MzColors.surfaceRaised,
    padding: const EdgeInsets.symmetric(horizontal: MzSpace.m),
    child: Row(
      children: [
        Expanded(
          child: Text(
            editing ? 'Drag points and handles' : 'Tap to add points, drag to curve, tap the first point to close',
            style: const TextStyle(fontSize: 12, color: MzColors.textMuted),
          ),
        ),
        if (!editing)
          IconButton(
            key: const Key('penUndoPoint'),
            tooltip: 'Remove last point',
            icon: const Icon(Icons.undo),
            onPressed: onUndoPoint,
          ),
        if (!editing)
          TextButton(
            key: const Key('penCancel'),
            onPressed: onCancel,
            child: const Text('Cancel'),
          ),
        TextButton(
          key: const Key('penDone'),
          onPressed: onDone,
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
