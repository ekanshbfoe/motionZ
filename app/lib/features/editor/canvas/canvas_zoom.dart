import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_chrome.dart';
import '../editor_controller.dart';

/// Zoom for the preview (Editor v3): pinch with two fingers or use the rail to zoom out past
/// the frame's edges (layers' frames stay grabbable there), then Fit. The rail also turns on a
/// grid, snapping and safe-area guides.
class CanvasZoom extends StatefulWidget {
  const CanvasZoom({super.key, required this.c, required this.child});
  final EditorController c;

  /// The canvas (preview and its overlays) at its normal size.
  final Widget child;

  static const minZoom = 0.25, maxZoom = 4.0;

  @override
  State<CanvasZoom> createState() => _CanvasZoomState();
}

class _CanvasZoomState extends State<CanvasZoom> {
  double _zoom = 1;
  Offset _pan = Offset.zero;
  bool _rail = false;

  // Two-finger pinch, read from raw pointers so one-finger drags still reach the canvas.
  final _pointers = <int, Offset>{};
  double? _startDistance;
  double _startZoom = 1;
  Offset? _lastMid;

  EditorController get c => widget.c;

  void _setZoom(double z) => setState(() {
    _zoom = z.clamp(CanvasZoom.minZoom, CanvasZoom.maxZoom);
    if (_zoom == 1) _pan = Offset.zero;
  });

  void _fit() => setState(() {
    _zoom = 1;
    _pan = Offset.zero;
  });

  void _down(PointerDownEvent e) {
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) {
      final [a, b] = _pointers.values.toList();
      _startDistance = (a - b).distance;
      _startZoom = _zoom;
      _lastMid = (a + b) / 2;
      c.canvasPinching = true;
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;
    final d0 = _startDistance;
    if (_pointers.length != 2 || d0 == null || d0 == 0) return;
    final [a, b] = _pointers.values.toList();
    final mid = (a + b) / 2;
    setState(() {
      _zoom = (_startZoom * (a - b).distance / d0).clamp(
        CanvasZoom.minZoom,
        CanvasZoom.maxZoom,
      );
      _pan += mid - (_lastMid ?? mid);
      _lastMid = mid;
      _rail = true;
    });
  }

  void _up(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2) {
      _startDistance = null;
      _lastMid = null;
      if (c.canvasPinching) c.canvasPinching = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final zoomed = _zoom != 1 || _pan != Offset.zero;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (zoomed) CustomPaint(painter: _Pasteboard(p.line)),
        Listener(
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: ClipRect(
            child: Transform(
              key: const Key('canvasTransform'),
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translateByDouble(_pan.dx, _pan.dy, 0, 1)
                ..scaleByDouble(_zoom, _zoom, 1, 1),
              child: widget.child,
            ),
          ),
        ),
        Positioned(
          left: 4,
          top: 4,
          child: EditorIconButton(
            key: const Key('canvasRail'),
            icon: _rail ? Icons.close : Icons.zoom_in,
            tooltip: l.canvasTools,
            onPressed: () => setState(() => _rail = !_rail),
          ),
        ),
        if (_rail)
          Positioned(
            right: 4,
            top: 4,
            // Clear of the full-screen button.
            bottom: 52,
            child: Container(
              width: 48,
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.92),
                borderRadius: const BorderRadius.all(MzRadius.l),
              ),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _Toggle(
                      key: const Key('canvasGrid'),
                      icon: Icons.grid_4x4,
                      tip: l.canvasGrid,
                      on: c.canvasGrid,
                      onTap: () => c.setCanvasGuides(grid: !c.canvasGrid),
                    ),
                    _Toggle(
                      key: const Key('canvasSnap'),
                      icon: Icons.straighten,
                      tip: l.trSnap,
                      on: c.canvasSnap,
                      onTap: () => c.setCanvasGuides(snap: !c.canvasSnap),
                    ),
                    _Toggle(
                      key: const Key('canvasSafe'),
                      icon: Icons.crop_free,
                      tip: l.canvasSafeAreas,
                      on: c.canvasSafe,
                      onTap: () => c.setCanvasGuides(safe: !c.canvasSafe),
                    ),
                    IconButton(
                      key: const Key('canvasZoomIn'),
                      tooltip: l.zoomIn,
                      onPressed: () => _setZoom(_zoom * 1.25),
                      icon: const Icon(Icons.add, size: 20),
                    ),
                    Text(
                      '${(_zoom * 100).round()}%',
                      key: const Key('canvasZoomLevel'),
                      style: MzType.body(
                        size: 10,
                        weight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                    IconButton(
                      key: const Key('canvasZoomOut'),
                      tooltip: l.zoomOut,
                      onPressed: () => _setZoom(_zoom / 1.25),
                      icon: const Icon(Icons.remove, size: 20),
                    ),
                    IconButton(
                      key: const Key('canvasFit'),
                      tooltip: l.timelineFit,
                      onPressed: _fit,
                      icon: const Icon(Icons.fit_screen_outlined, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    super.key,
    required this.icon,
    required this.tip,
    required this.on,
    required this.onTap,
  });
  final IconData icon;
  final String tip;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      toggled: on,
      child: IconButton(
        tooltip: tip,
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: on ? p.accent : p.textMuted),
      ),
    );
  }
}

/// The surface around a zoomed-out frame: a faint grid.
class _Pasteboard extends CustomPainter {
  _Pasteboard(this.line);
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += 20) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_Pasteboard old) => old.line != line;
}

/// The grid (twelfths of the frame) and safe areas (90% action, 80% title) over the canvas.
class CanvasGuides extends CustomPainter {
  CanvasGuides({required this.grid, required this.safe, required this.color});
  final bool grid;
  final bool safe;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    if (grid) {
      for (var i = 1; i < 12; i++) {
        final x = size.width * i / 12, y = size.height * i / 12;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      }
    }
    if (safe) {
      final s = Paint()
        ..color = color.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final k in [0.9, 0.8]) {
        canvas.drawRect(
          Rect.fromCenter(
            center: size.center(Offset.zero),
            width: size.width * k,
            height: size.height * k,
          ),
          s,
        );
      }
    }
  }

  @override
  bool shouldRepaint(CanvasGuides old) =>
      old.grid != grid || old.safe != safe || old.color != color;
}
