import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../editor_controller.dart';
import 'timeline_layout.dart';
import 'timeline_painter.dart';

enum _Mode { none, scrub, scroll, move, trimStart, trimEnd, zoom }

/// The editor timeline: tap to select, drag the ruler to scrub, drag a clip to move it, drag its
/// edges to trim, drag empty space to scroll, pinch to zoom.
class TimelineView extends StatefulWidget {
  const TimelineView({super.key, required this.controller});
  final EditorController controller;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  double _scroll = 0;
  _Mode _mode = _Mode.none;
  String? _dragId;
  double _dragStartX = 0;
  int _sentDeltaMs = 0;
  int? _lastTrimMs;
  double _lastScale = 1;

  /// Where the finger first touched: gestures start after the touch slop, but drags must be
  /// measured (and hit-tested) from the real touch-down point so clips track the finger exactly.
  Offset? _down;

  EditorController get c => widget.controller;

  TimelineLayout _layout(double width) => TimelineLayout(
    elements: c.elements,
    pxPerSecond: c.pxPerSecond,
    scroll: _scroll,
    width: width,
  );

  void _onTapUp(TapUpDetails d, double width) {
    final hit = _layout(width).hit(d.localPosition.dx, d.localPosition.dy);
    switch (hit.region) {
      case TimelineRegion.ruler:
        c.seek(_layout(width).ms(d.localPosition.dx).round());
      case TimelineRegion.body ||
          TimelineRegion.startEdge ||
          TimelineRegion.endEdge:
        c.select([hit.element!.id]);
        HapticFeedback.selectionClick();
      case TimelineRegion.empty:
        c.select(const []);
    }
  }

  /// A long press adds a clip to the selection (or takes it out), for grouping.
  void _onLongPress(LongPressStartDetails d, double width) {
    final hit = _layout(width).hit(d.localPosition.dx, d.localPosition.dy);
    if (hit.element == null) return;
    c.toggleSelected(hit.element!.id);
    HapticFeedback.mediumImpact();
  }

  void _onStart(ScaleStartDetails d, double width) {
    if (d.pointerCount >= 2) {
      _mode = _Mode.zoom;
      _lastScale = 1;
      return;
    }
    final l = _layout(width);
    final origin = _down ?? d.localFocalPoint;
    final hit = l.hit(origin.dx, origin.dy);
    _dragStartX = origin.dx;
    _sentDeltaMs = 0;
    _lastTrimMs = null;
    switch (hit.region) {
      case TimelineRegion.ruler:
        _mode = _Mode.scrub;
        c.seek(l.ms(d.localFocalPoint.dx).round());
      case TimelineRegion.body:
        _mode = _Mode.move;
        _dragId = hit.element!.id;
        if (!hit.element!.selected) c.select([_dragId!]);
      case TimelineRegion.startEdge:
        _mode = _Mode.trimStart;
        _dragId = hit.element!.id;
      case TimelineRegion.endEdge:
        _mode = _Mode.trimEnd;
        _dragId = hit.element!.id;
      case TimelineRegion.empty:
        _mode = _Mode.scroll;
    }
  }

  void _onUpdate(ScaleUpdateDetails d, double width) {
    final l = _layout(width);
    switch (_mode) {
      case _Mode.zoom:
        final factor = d.scale / _lastScale;
        _lastScale = d.scale;
        // Keep the time under the fingers fixed while zooming.
        final anchorMs = l.ms(d.localFocalPoint.dx);
        c.zoom(factor);
        setState(
          () => _scroll =
              (anchorMs * c.pxPerSecond / 1000 +
                      TimelineLayout.leftPad -
                      d.localFocalPoint.dx)
                  .clamp(0, double.infinity),
        );
      case _Mode.scrub:
        c.seek(l.ms(d.localFocalPoint.dx).round());
      case _Mode.scroll:
        setState(
          () => _scroll = (_scroll - d.focalPointDelta.dx).clamp(
            0,
            double.infinity,
          ),
        );
      case _Mode.move:
        final total = snapToFrame(
          (d.localFocalPoint.dx - _dragStartX) * 1000 / c.pxPerSecond,
          c.fps,
        );
        final step = total - _sentDeltaMs;
        if (step != 0) {
          _sentDeltaMs = total;
          final ids = c.selected.map((e) => e.id).toList();
          c.moveBy(ids.isEmpty ? [_dragId!] : ids, step);
        }
      case _Mode.trimStart || _Mode.trimEnd:
        final at = snapToFrame(l.ms(d.localFocalPoint.dx), c.fps);
        if (at != _lastTrimMs) {
          _lastTrimMs = at;
          c.trim(_dragId!, start: _mode == _Mode.trimStart, atMs: at);
        }
      case _Mode.none:
        break;
    }
  }

  void _onEnd(ScaleEndDetails d) {
    if (_mode == _Mode.move ||
        _mode == _Mode.trimStart ||
        _mode == _Mode.trimEnd) {
      c.endGesture();
      HapticFeedback.lightImpact();
    }
    _mode = _Mode.none;
    _dragId = null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        return ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final l = _layout(box.maxWidth);
            // Follow the playhead during playback.
            if (c.playing) {
              final px = l.x(c.playheadMs);
              if (px > box.maxWidth * 0.8 || px < 0) {
                _scroll =
                    (c.playheadMs * c.pxPerSecond / 1000 - box.maxWidth * 0.2)
                        .clamp(0, double.infinity);
              }
            }
            return Listener(
              onPointerDown: (e) => _down = e.localPosition,
              child: GestureDetector(
                key: const Key('timeline'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _onTapUp(d, box.maxWidth),
                onLongPressStart: (d) => _onLongPress(d, box.maxWidth),
                onScaleStart: (d) => _onStart(d, box.maxWidth),
                onScaleUpdate: (d) => _onUpdate(d, box.maxWidth),
                onScaleEnd: _onEnd,
                child: CustomPaint(
                  size: Size(box.maxWidth, box.maxHeight),
                  painter: TimelinePainter(
                    layout: _layout(box.maxWidth),
                    playheadMs: c.playheadMs,
                    durationMs: c.durationMs,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
