import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../style/style_json.dart' as sj;

/// Brush tools of a drawing layer (the document's `BrushTool` names).
enum BrushTool { pen, brush, marker, eraser }

/// The current brush: tool, colour and width in scene pixels.
class BrushSettings extends ChangeNotifier {
  BrushTool tool = BrushTool.pen;
  Color color = const Color(0xFFFFFFFF);
  double width = 12;

  void set({BrushTool? tool, Color? color, double? width}) {
    this.tool = tool ?? this.tool;
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    notifyListeners();
  }
}

/// Draws over the preview: shows the stroke under the finger and, on release, reports it in the
/// drawing layer's local coordinates as document `BrushStroke` JSON.
class DrawingOverlay extends StatefulWidget {
  const DrawingOverlay({
    super.key,
    required this.sceneSize,
    required this.toLocal,
    required this.settings,
    required this.onStroke,
  });

  /// Scene width and height in scene pixels.
  final Size sceneSize;

  /// Maps a scene point to the drawing layer's local coordinates.
  final Offset Function(Offset scene) toLocal;
  final BrushSettings settings;
  final ValueChanged<Map<String, Object?>> onStroke;

  @override
  State<DrawingOverlay> createState() => _DrawingOverlayState();
}

class _DrawingOverlayState extends State<DrawingOverlay> {
  /// Points of the stroke in progress: overlay position and pressure.
  final _points = <(Offset, double)>[];
  Duration? _lastTime;
  Offset? _lastPos;

  /// Normalised pressure: from the stylus when it reports a range, otherwise from speed (fast
  /// strokes thin out like a real brush).
  double _pressure(PointerEvent e) {
    if (e.pressureMax > e.pressureMin + 0.01) {
      return ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin))
          .clamp(0.05, 1.0);
    }
    final last = _lastPos, lastT = _lastTime;
    _lastPos = e.localPosition;
    _lastTime = e.timeStamp;
    if (last == null || lastT == null) return 1;
    final dt = (e.timeStamp - lastT).inMicroseconds / 1e6;
    if (dt <= 0) return _points.isEmpty ? 1 : _points.last.$2;
    final speed = (e.localPosition - last).distance / dt;
    return (1.0 - speed / 4000).clamp(0.3, 1.0);
  }

  void _add(PointerEvent e) =>
      setState(() => _points.add((e.localPosition, _pressure(e))));

  void _finish(Size size) {
    if (_points.isEmpty) return;
    final k = widget.sceneSize.width / size.width;
    final s = widget.settings;
    final stroke = {
      'tool': s.tool.name,
      'color': sj.rgba(s.color),
      'width': s.width,
      'points': [
        for (final (p, pressure) in _points)
          () {
            final l = widget.toLocal(p * k);
            return {'x': l.dx, 'y': l.dy, 'pressure': pressure};
          }(),
      ],
    };
    setState(() {
      _points.clear();
      _lastPos = null;
      _lastTime = null;
    });
    widget.onStroke(stroke);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Listener(
      key: const Key('drawingOverlay'),
      behavior: HitTestBehavior.opaque,
      onPointerDown: _add,
      onPointerMove: _add,
      onPointerUp: (_) => _finish(box.biggest),
      onPointerCancel: (_) => setState(_points.clear),
      child: CustomPaint(
        size: box.biggest,
        painter: _StrokePainter(
          points: List.of(_points),
          settings: widget.settings,
          scale: box.biggest.width / widget.sceneSize.width,
        ),
      ),
    ),
  );
}

class _StrokePainter extends CustomPainter {
  _StrokePainter({
    required this.points,
    required this.settings,
    required this.scale,
  });
  final List<(Offset, double)> points;
  final BrushSettings settings;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final eraser = settings.tool == BrushTool.eraser;
    final color = eraser
        ? MzColors.textMuted.withValues(alpha: 0.6)
        : settings.color.withValues(
            alpha: settings.tool == BrushTool.marker ? 0.6 : 1,
          );
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < points.length; i++) {
      final (p, pressure) = points[i];
      final w = settings.tool == BrushTool.brush
          ? settings.width * (0.15 + 0.85 * pressure)
          : settings.width;
      paint.strokeWidth = math.max(1, w * scale);
      final from = i == 0 ? p : points[i - 1].$1;
      canvas.drawLine(from, p, paint);
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) => true;
}

/// Tool, size and colour controls shown while drawing.
class DrawingToolbar extends StatelessWidget {
  const DrawingToolbar({
    super.key,
    required this.settings,
    required this.onDone,
  });
  final BrushSettings settings;
  final VoidCallback onDone;

  static const _colors = [
    Color(0xFFFFFFFF),
    Color(0xFF000000),
    Color(0xFFFF4D6D),
    Color(0xFFFFC857),
    Color(0xFF27AE8F),
    Color(0xFF3A7BD5),
    Color(0xFF7C6CF2),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => Container(
      color: MzColors.surfaceRaised,
      padding: const EdgeInsets.symmetric(horizontal: MzSpace.s),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final t in BrushTool.values)
                IconButton(
                  key: Key('brush-${t.name}'),
                  tooltip: t.name,
                  isSelected: settings.tool == t,
                  icon: Icon(switch (t) {
                    BrushTool.pen => Icons.edit,
                    BrushTool.brush => Icons.brush,
                    BrushTool.marker => Icons.highlight,
                    BrushTool.eraser => Icons.auto_fix_normal,
                  }),
                  onPressed: () => settings.set(tool: t),
                ),
              Expanded(
                child: Slider(
                  key: const Key('brushWidth'),
                  value: settings.width,
                  min: 1,
                  max: 120,
                  onChanged: (w) => settings.set(width: w),
                ),
              ),
              TextButton(
                key: const Key('drawingDone'),
                onPressed: onDone,
                child: const Text('Done'),
              ),
            ],
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final (i, col) in _colors.indexed)
                  GestureDetector(
                    key: Key('brushColour-$i'),
                    onTap: () => settings.set(color: col),
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: col,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: settings.color == col
                              ? MzColors.accent
                              : MzColors.outline,
                          width: settings.color == col ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Inverse of an element transform (position, uniform-ish scale, rotation in degrees): scene
/// point → element-local point.
Offset sceneToLocal(
  Offset scene, {
  required Offset position,
  required double scaleX,
  required double scaleY,
  required double rotationDeg,
}) {
  final d = scene - position;
  final a = -rotationDeg * math.pi / 180;
  final r = Offset(
    d.dx * math.cos(a) - d.dy * math.sin(a),
    d.dx * math.sin(a) + d.dy * math.cos(a),
  );
  return Offset(
    scaleX == 0 ? 0 : r.dx / scaleX,
    scaleY == 0 ? 0 : r.dy / scaleY,
  );
}

/// An element transform applied to a local point: local → scene (inverse of [sceneToLocal]).
Offset localToScene(
  Offset local, {
  required Offset position,
  required double scaleX,
  required double scaleY,
  required double rotationDeg,
}) {
  final s = Offset(local.dx * scaleX, local.dy * scaleY);
  final a = rotationDeg * math.pi / 180;
  return position +
      Offset(
        s.dx * math.cos(a) - s.dy * math.sin(a),
        s.dx * math.sin(a) + s.dy * math.cos(a),
      );
}
