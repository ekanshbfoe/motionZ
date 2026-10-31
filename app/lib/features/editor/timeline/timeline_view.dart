import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'clip_thumbs.dart';
import 'timeline_headers.dart';
import 'timeline_layout.dart';
import 'timeline_painter.dart';

enum _Mode { none, scrub, scroll, move, trimStart, trimEnd, zoom }

/// Dragging rows up or down starts once the finger has gone this far more vertically than
/// sideways.
const _scrollSlop = 8.0;

/// The editor timeline (Editor v3): a header per layer on the left (see [TimelineHeaders]),
/// clips on the right with the playhead in the middle. Tap to select, tap a keyframe to go to
/// it, drag empty space or the ruler to scrub, drag a clip to move it, drag its edges to trim,
/// pinch to zoom. An empty project shows "+ Add media / + Add music" rows.
class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.controller,
    this.onAddMedia,
    this.onAddAudio,
    this.coveredBottom = 0,
    this.selecting = false,
  });
  final EditorController controller;

  /// How much of the timeline's bottom a panel covers: the selected row is kept above it.
  final double coveredBottom;

  /// Select mode: the rows show tick boxes.
  final bool selecting;

  /// The empty project's ghost rows.
  final VoidCallback? onAddMedia;
  final VoidCallback? onAddAudio;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  _Mode _mode = _Mode.none;
  double _scrubFrom = 0;
  String? _dragId;
  double _dragStartX = 0;
  int _sentDeltaMs = 0;
  int? _lastTrimMs;

  late final _thumbs = ClipThumbs(c.backend);

  @override
  void dispose() {
    _thumbs.dispose();
    super.dispose();
  }

  /// The edge's time, shown while trimming.
  int? _trimLabelMs;
  double _lastScale = 1;

  /// Rows scrolled up when there are more layers than fit; see [TimelineLayout.rowScroll].
  double _rowScroll = 0;
  double _rowScrollFrom = 0;
  double _dragStartY = 0;
  double _height = 0;
  String? _shownSelection;

  /// Where the finger first touched: gestures start after the touch slop, but drags must be
  /// measured (and hit-tested) from the real touch-down point so clips track the finger exactly.
  Offset? _down;

  EditorController get c => widget.controller;

  @override
  void didUpdateWidget(TimelineView old) {
    super.didUpdateWidget(old);
    // A panel opened, closed or changed size: bring the selected row back into view.
    if (old.coveredBottom != widget.coveredBottom) _shownSelection = null;
  }

  /// Scroll that keeps the playhead in the middle.
  double _scrollFor(double width) =>
      TimelineLayout.leftPad + c.playheadMs * c.pxPerSecond / 1000 - width / 2;

  /// "Split here" over the selected clip while the playhead is inside it.
  Widget? _splitHere(BuildContext context, TimelineLayout l, double width) {
    final e = c.single;
    if (e == null || c.playing) return null;
    if (c.playheadMs <= e.startMs || c.playheadMs >= e.endMs) return null;
    final row = l.rowOf(e.id);
    if (row < 0) return null;
    final top = l.rowTop(row);
    // Above the row when there is room under the ruler, else below it.
    const h = 36.0;
    final y = top - h - 2 >= TimelineLayout.rulerHeight
        ? top - h - 2
        : top + TimelineLayout.rowHeight + 2;
    if (y + h > _height - widget.coveredBottom) return null;
    return Positioned(
      left: width / 2,
      top: y,
      child: FractionalTranslation(
        translation: const Offset(-0.5, 0),
        child: MzChip(
          key: const Key('splitHere'),
          label: context.l10n.splitHere,
          icon: Icons.content_cut,
          selected: true,
          onTap: c.splitSelected,
        ),
      ),
    );
  }

  TimelineLayout _layout(double width) => TimelineLayout(
    elements: c.elements,
    pxPerSecond: c.pxPerSecond,
    scroll: _scrollFor(width),
    width: width,
    rowScroll: _rowScroll,
  );

  /// Keeps the scroll in range as layers come and go, and brings a newly selected layer's
  /// row into view.
  void _fitRowScroll(double width) {
    final l = _layout(width);
    // The part not under a panel, never less than the ruler and one row.
    final visible = math.max(
      _height - widget.coveredBottom,
      TimelineLayout.rulerHeight + TimelineLayout.rowHeight,
    );
    final max = l.maxRowScroll(visible);
    final selected = c.single?.id;
    if (selected != null && selected != _shownSelection) {
      final row = l.rowOf(selected);
      if (row >= 0) {
        final top = TimelineLayout.rulerHeight + row * TimelineLayout.rowHeight;
        final bottom = top + TimelineLayout.rowHeight;
        if (top - _rowScroll < TimelineLayout.rulerHeight) {
          _rowScroll = top - TimelineLayout.rulerHeight;
        } else if (bottom - _rowScroll > visible) {
          _rowScroll = bottom - visible;
        }
      }
    }
    _shownSelection = selected;
    _rowScroll = _rowScroll.clamp(0, max);
  }

  /// Whether the empty timeline shows its two “add” rows.
  bool get _showGhosts => c.elements.isEmpty && widget.onAddMedia != null;

  List<String> _ghosts(BuildContext context) => _showGhosts
      ? [context.l10n.timelineAddMedia, context.l10n.timelineAddMusic]
      : const [];

  void _onTapUp(TapUpDetails d, double width) {
    if (_showGhosts && d.localPosition.dy >= TimelineLayout.rulerHeight) {
      final row =
          (d.localPosition.dy - TimelineLayout.rulerHeight) ~/
          TimelineLayout.rowHeight;
      if (row == 0) widget.onAddMedia?.call();
      if (row == 1) widget.onAddAudio?.call();
      return;
    }
    final hit = _layout(width).hit(d.localPosition.dx, d.localPosition.dy);
    switch (hit.region) {
      case TimelineRegion.ruler:
        c.seek(_layout(width).ms(d.localPosition.dx).round());
      case TimelineRegion.body ||
          TimelineRegion.startEdge ||
          TimelineRegion.endEdge:
        c.select([hit.element!.id]);
        HapticFeedback.selectionClick();
      case TimelineRegion.keyframe:
        c.select([hit.element!.id]);
        c.seek(hit.keyframeMs!);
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
    _dragStartY = origin.dy;
    _rowScrollFrom = _rowScroll;
    _sentDeltaMs = 0;
    _lastTrimMs = null;
    switch (hit.region) {
      case TimelineRegion.ruler:
        _startScrub();
      case TimelineRegion.body || TimelineRegion.keyframe:
        _mode = _Mode.move;
        _dragId = hit.element!.id;
      case TimelineRegion.startEdge:
        _mode = _Mode.trimStart;
        _dragId = hit.element!.id;
      case TimelineRegion.endEdge:
        _mode = _Mode.trimEnd;
        _dragId = hit.element!.id;
      case TimelineRegion.empty:
        _startScrub();
    }
  }

  /// Scrubbing takes over the playhead: playback stops, or its clock would keep pulling the
  /// playhead away from the finger.
  void _startScrub() {
    if (c.playing) c.pause();
    _mode = _Mode.scrub;
    _scrubFrom = c.playheadMs.toDouble();
  }

  void _onUpdate(ScaleUpdateDetails d, double width) {
    final l = _layout(width);
    switch (_mode) {
      case _Mode.zoom:
        final factor = d.scale / _lastScale;
        _lastScale = d.scale;
        c.zoom(factor);
      case _Mode.scrub || _Mode.move
          when (_mode == _Mode.scrub || _sentDeltaMs == 0) &&
              l.maxRowScroll(_height) > 0 &&
              (d.localFocalPoint.dy - _dragStartY).abs() >
                  (d.localFocalPoint.dx - _dragStartX).abs() + _scrollSlop:
        // A mostly vertical drag scrolls the rows instead (clips only move sideways).
        _mode = _Mode.scroll;
        _onUpdate(d, width);
      case _Mode.scroll:
        setState(() {
          _rowScroll = (_rowScrollFrom - (d.localFocalPoint.dy - _dragStartY))
              .clamp(0, l.maxRowScroll(_height));
        });
      case _Mode.scrub:
        // Dragging moves the timeline under the fixed playhead.
        final moved =
            (d.localFocalPoint.dx - _dragStartX) * 1000 / c.pxPerSecond;
        c.seek((_scrubFrom - moved).clamp(0, c.durationMs.toDouble()).round());
      case _Mode.move:
        final total = snapToFrame(
          (d.localFocalPoint.dx - _dragStartX) * 1000 / c.pxPerSecond,
          c.fps,
        );
        final step = total - _sentDeltaMs;
        if (step != 0) {
          // Selected on the first real move: a vertical drag scrolls rows instead.
          if (_sentDeltaMs == 0 && !c.selected.any((e) => e.id == _dragId)) {
            c.select([_dragId!]);
          }
          _sentDeltaMs = total;
          final ids = c.selected.map((e) => e.id).toList();
          c.moveBy(ids.isEmpty ? [_dragId!] : ids, step);
        }
      case _Mode.trimStart || _Mode.trimEnd:
        // Edges snap to the playhead, the project's ends and other clips' edges.
        final (at, snapped) = snapToTargets(
          snapToFrame(l.ms(d.localFocalPoint.dx), c.fps),
          [
            c.playheadMs,
            0,
            for (final e in c.elements)
              if (e.id != _dragId) ...[e.startMs, e.endMs],
          ],
          c.pxPerSecond,
        );
        if (at != _lastTrimMs) {
          if (snapped) HapticFeedback.selectionClick();
          _lastTrimMs = at;
          setState(() => _trimLabelMs = at);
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
    if (_trimLabelMs != null) setState(() => _trimLabelMs = null);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // The clips share the width with the header column.
        final width = box.maxWidth - TimelineLayout.headerWidth;
        return ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            _height = box.maxHeight;
            _fitRowScroll(width);
            final layout = _layout(width);
            return Row(
              children: [
                SizedBox(
                  width: TimelineLayout.headerWidth,
                  child: TimelineHeaders(
                    controller: c,
                    layout: layout,
                    selecting: widget.selecting,
                    onScroll: (dy) => setState(() {
                      _rowScroll = (_rowScroll - dy).clamp(
                        0,
                        layout.maxRowScroll(_height),
                      );
                    }),
                  ),
                ),
                Expanded(
                  child: Listener(
                    onPointerDown: (e) => _down = e.localPosition,
                    child: Semantics(
                      label: context.l10n.timelineLabel,
                      hint: context.l10n.timelineHint,
                      child: GestureDetector(
                        key: const Key('timeline'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _onTapUp(d, width),
                        onLongPressStart: (d) => _onLongPress(d, width),
                        onScaleStart: (d) => _onStart(d, width),
                        onScaleUpdate: (d) => _onUpdate(d, width),
                        onScaleEnd: _onEnd,
                        child: Stack(
                          children: [
                            CustomPaint(
                              size: Size(width, box.maxHeight),
                              painter: TimelinePainter(
                                layout: layout,
                                playheadMs: c.playheadMs,
                                durationMs: c.durationMs,
                                palette: MzPalette.of(context),
                                ghosts: _ghosts(context),
                                thumbs: _thumbs,
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: widget.coveredBottom + 8,
                              child: IconButton.filledTonal(
                                key: const Key('timelineFit'),
                                tooltip: context.l10n.timelineFit,
                                onPressed: () => c.fitTimeline(width),
                                icon: const Icon(Icons.fit_screen_outlined),
                              ),
                            ),
                            ?_splitHere(context, layout, width),
                            if (_trimLabelMs case final t?)
                              Positioned(
                                left: layout.x(t),
                                top: TimelineLayout.rulerHeight + 2,
                                child: FractionalTranslation(
                                  translation: const Offset(-0.5, 0),
                                  child: Container(
                                    key: const Key('trimTime'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: MzPalette.of(context).text,
                                      borderRadius: const BorderRadius.all(
                                        MzRadius.s,
                                      ),
                                    ),
                                    child: Text(
                                      formatTimecode(t, c.fps),
                                      style: MzType.mono(
                                        size: 11,
                                        color: MzPalette.of(context).background,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
