import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import 'clip_thumbs.dart';
import 'timeline_headers.dart';
import 'timeline_layout.dart';
import 'timeline_painter.dart';

enum _Mode { none, scrub, scroll, move, trimStart, trimEnd, keyframe, zoom }

/// Dragging rows up or down starts once the finger has gone this far more vertically than
/// sideways.
const _scrollSlop = 8.0;

/// The editor timeline (Editor v3): a header per layer on the left (see [TimelineHeaders]),
/// clips on the right with the playhead in the middle. Tap a clip to pick it; slide a picked
/// clip to move it in time, or up and down onto another row; drag its orange handles to trim.
/// A long-press picks and moves any clip in one go, or (let go without moving) starts select
/// mode. Sliding anywhere else scrolls, a tap on a keyframe goes to it, two fingers zoom. A
/// scissors button on the playhead splits the picked clip. An empty project shows
/// "+ Add media / + Add music" rows.
class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.controller,
    this.onAddMedia,
    this.onAddAudio,
    this.coveredBottom = 0,
    this.selecting = false,
    this.onSelectMode,
    this.onSplit,
    this.tips,
  });

  /// A one-time card shown under the rows when there is room.
  final Widget? tips;

  /// A long-press on a clip let go without moving: select mode with that clip ticked.
  final VoidCallback? onSelectMode;

  /// The scissors on the playhead; [EditorController.splitSelected] when null.
  final VoidCallback? onSplit;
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

  /// The dragged clip's span when the drag began, for snapping its ends.
  int _fromStart = 0, _fromEnd = 0;

  /// How far a moved clip has gone up or down, and its row then.
  double _liftDy = 0;
  int _fromRow = 0;

  /// Moving several ticked clips: they stay on their rows.
  bool _many = false;

  /// The last finger position of a move or trim, re-applied while auto-scrolling.
  Offset? _last;
  Timer? _autoScroll;

  /// A long-press is driving the drag (it ends in onLongPressEnd, not onScaleEnd).
  bool _pressing = false;

  /// A dragged keyframe: where the layer's keys sit now, where the finger wants them, and the
  /// moves on their way to the engine.
  int _keyAt = 0, _keyWant = 0;
  Future<void>? _keyPump;

  /// The moved clip's span, shown while moving.
  (int, int)? _moveLabel;

  /// A whole row held and slid up or down (from an empty part of it, its header or its ≡
  /// grip): which row, and how far it has gone.
  int? _liftRow;
  double _liftRowDy = 0;
  Timer? _liftScroll;

  late final _thumbs = ClipThumbs(c.backend);

  @override
  void dispose() {
    _autoScroll?.cancel();
    _liftScroll?.cancel();
    _thumbs.dispose();
    super.dispose();
  }

  double get _headerWidth => c.timelineNames
      ? TimelineLayout.headerWide
      : TimelineLayout.headerCompact;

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

  /// Scissors on the playhead, over the picked clip's row, while the playhead is inside it.
  Widget? _splitHere(BuildContext context, TimelineLayout l, double width) {
    final e = c.single;
    if (e == null || c.playing || _mode == _Mode.move) return null;
    if (c.playheadMs <= e.startMs || c.playheadMs >= e.endMs) return null;
    final row = l.rowOf(e.id);
    if (row < 0) return null;
    const size = 36.0;
    final y = l.rowTop(row) + (TimelineLayout.rowHeight - size) / 2;
    if (y < TimelineLayout.rulerHeight ||
        y + size > _height - widget.coveredBottom) {
      return null;
    }
    final p = MzPalette.of(context);
    return Positioned(
      left: l.x(c.playheadMs) - size / 2,
      top: y,
      child: Semantics(
        button: true,
        label: context.l10n.splitHere,
        child: Material(
          key: const Key('splitHere'),
          color: p.text,
          shape: const CircleBorder(),
          elevation: 4,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.mediumImpact();
              (widget.onSplit ?? c.splitSelected)();
            },
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(Icons.content_cut, size: 19, color: p.background),
            ),
          ),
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
        // Select mode: a tap ticks or unticks.
        widget.selecting
            ? c.toggleSelected(hit.element!.id)
            : c.select([hit.element!.id]);
        HapticFeedback.selectionClick();
      case TimelineRegion.keyframe:
        if (widget.selecting) {
          c.toggleSelected(hit.element!.id);
        } else {
          c.select([hit.element!.id]);
          c.seek(hit.keyframeMs!);
        }
        HapticFeedback.selectionClick();
      case TimelineRegion.empty:
        if (!widget.selecting) c.select(const []);
    }
  }

  /// Gets a move of clip `id` ready, from `origin`.
  void _startMove(TimelineLayout l, String id, Offset origin) {
    final e = c.elements.firstWhere((x) => x.id == id);
    _mode = _Mode.move;
    _dragId = id;
    _fromStart = e.startMs;
    _fromEnd = e.endMs;
    _fromRow = l.rowOf(id);
    _liftDy = 0;
    _many = c.selected.length > 1;
    _dragStartX = origin.dx;
    _dragStartY = origin.dy;
    _sentDeltaMs = 0;
  }

  /// A long press picks the clip under the finger. Sliding on moves it; letting go without
  /// moving starts select mode with it ticked.
  void _onLongPress(LongPressStartDetails d, double width) {
    final l = _layout(width);
    final hit = l.hit(d.localPosition.dx, d.localPosition.dy);
    if (hit.element == null) {
      // The empty part of a row: the whole row lifts.
      final row = l.rowAt(d.localPosition.dy);
      if (hit.region != TimelineRegion.empty || widget.selecting) return;
      if (row < 0 || row >= l.lanes.length) return;
      _pressing = true;
      _liftStart(row);
      return;
    }
    final id = hit.element!.id;
    if (!c.selected.any((e) => e.id == id)) c.toggleSelected(id);
    HapticFeedback.mediumImpact();
    _pressing = true;
    _startMove(_layout(width), id, d.localPosition);
  }

  void _onLongPressMove(LongPressMoveUpdateDetails d, double width) {
    if (!_pressing) return;
    if (_liftRow != null) {
      return _liftMove(
        d.offsetFromOrigin.dy - _liftPressDy,
        d.localPosition.dy,
      );
    }
    _apply(d.localPosition, width);
  }

  /// How far the long-press that lifted a row had moved at the last update.
  double _liftPressDy = 0;

  void _onLongPressEnd(LongPressEndDetails d) {
    if (!_pressing) return;
    _pressing = false;
    if (_liftRow != null) {
      _liftEnd();
      return;
    }
    final moved =
        _sentDeltaMs != 0 || _liftDy.abs() > TimelineLayout.rowHeight / 2;
    _finishMove();
    if (!moved) widget.onSelectMode?.call();
  }

  /// The row a lifted row would land on.
  int? get _liftTarget {
    final from = _liftRow;
    if (from == null) return null;
    final n = _layout(0).lanes.length;
    return (from + (_liftRowDy / TimelineLayout.rowHeight).round())
        .clamp(0, math.max(0, n - 1))
        .toInt();
  }

  void _liftStart(int row) {
    if (c.playing) c.pause();
    HapticFeedback.mediumImpact();
    _liftPressDy = 0;
    setState(() {
      _liftRow = row;
      _liftRowDy = 0;
    });
  }

  /// The lifted row follows the finger by `dy`; at `fingerY` near the top or bottom the rows
  /// scroll by themselves, carrying the row along.
  void _liftMove(double dy, [double? fingerY]) {
    if (_liftRow == null) return;
    _liftPressDy += dy;
    final before = _liftTarget;
    setState(() => _liftRowDy += dy);
    if (_liftTarget != before) HapticFeedback.selectionClick();
    final y = fingerY ?? _layout(0).rowTop(_liftRow!) + _liftRowDy;
    const edge = 40.0;
    final bottom = _height - widget.coveredBottom;
    final dir = y < TimelineLayout.rulerHeight + edge
        ? -1
        : (y > bottom - edge ? 1 : 0);
    if (dir == 0) {
      _liftScroll?.cancel();
      _liftScroll = null;
      return;
    }
    _liftScroll ??= Timer.periodic(const Duration(milliseconds: 32), (_) {
      if (_liftRow == null) return;
      final max = _layout(0).maxRowScroll(bottom);
      final to = (_rowScroll + dir * 8).clamp(0, max).toDouble();
      final step = to - _rowScroll;
      if (step == 0) return;
      final before = _liftTarget;
      setState(() {
        _rowScroll = to;
        _liftRowDy += step;
      });
      if (_liftTarget != before) HapticFeedback.selectionClick();
    });
  }

  /// Drops the lifted row into its gap: every piece on it moves above or below the row it
  /// lands on, as one undo step.
  Future<void> _liftEnd() async {
    _liftScroll?.cancel();
    _liftScroll = null;
    final from = _liftRow;
    final target = _liftTarget;
    setState(() {
      _liftRow = null;
      _liftRowDy = 0;
    });
    if (from == null || target == null || target == from) return;
    HapticFeedback.lightImpact();
    final lanes = _layout(0).lanes;
    int index(String x) => c.elements.indexWhere((e) => e.id == x);
    final to = lanes[target];
    final ids = [for (final e in lanes[from]) e.id];
    for (final id in ids) {
      await c.moveLayer(
        id,
        target > from ? index(to.last.id) : index(to.first.id),
      );
    }
    if (!mounted) return;
    final l = context.l10n;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          // A snackbar with an action stays until dismissed unless told otherwise, covering
          // the bottom toolbar.
          persist: false,
          duration: const Duration(seconds: 3),
          content: Text(l.layerMoved),
          action: SnackBarAction(
            label: l.undo,
            onPressed: () async {
              for (var i = 0; i < ids.length; i++) {
                await c.undo();
              }
            },
          ),
        ),
      );
  }

  /// The ≡ grip at the right end of every row: slide it up or down to move the whole row.
  List<Widget> _rowGrips(BuildContext context, TimelineLayout l, double width) {
    if (widget.selecting || c.playing) return const [];
    final p = MzPalette.of(context);
    return [
      for (var r = 0; r < l.lanes.length; r++)
        if (l.rowTop(r) >= TimelineLayout.rulerHeight - 1 &&
            l.rowTop(r) + TimelineLayout.rowHeight <=
                _height - widget.coveredBottom &&
            r != _liftRow)
          Positioned(
            right: 0,
            top:
                l.rowTop(r) +
                (_liftRow != null
                    ? TimelineLayout.gapShift(r, _liftRow!, _liftTarget!)
                    : 0),
            width: 28,
            height: TimelineLayout.rowHeight,
            child: Semantics(
              label: context.l10n.layerReorder,
              child: GestureDetector(
                key: Key('rowGrip-${l.lanes[r].first.id}'),
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: (_) => _liftStart(r),
                onVerticalDragUpdate: (d) =>
                    _liftMove(d.delta.dy, d.localPosition.dy + l.rowTop(r)),
                onVerticalDragEnd: (_) => _liftEnd(),
                onVerticalDragCancel: _liftEnd,
                child: Icon(
                  Icons.drag_handle,
                  size: 20,
                  color: p.textMuted.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
    ];
  }

  void _onStart(ScaleStartDetails d, double width) {
    if (_pressing) return;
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
      // Only a picked (or ticked) clip moves: a slide on any other clip scrolls, so
      // scrolling never moves things by accident.
      // A picked clip's keyframe slides along the clip.
      case TimelineRegion.keyframe
          when hit.element!.selected && !widget.selecting:
        _mode = _Mode.keyframe;
        _dragId = hit.element!.id;
        _keyAt = _keyWant = hit.keyframeMs!;
      case TimelineRegion.body || TimelineRegion.keyframe
          when hit.element!.selected:
        _startMove(l, hit.element!.id, origin);
      case TimelineRegion.startEdge:
        _mode = _Mode.trimStart;
        _dragId = hit.element!.id;
      case TimelineRegion.endEdge:
        _mode = _Mode.trimEnd;
        _dragId = hit.element!.id;
      default:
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
    if (_pressing) return;
    if (_mode == _Mode.zoom) {
      final factor = d.scale / _lastScale;
      _lastScale = d.scale;
      c.zoom(factor);
      return;
    }
    _apply(d.localFocalPoint, width);
  }

  /// The row a lifted clip would land on.
  int? get _targetRow {
    if (_mode != _Mode.move || _many || _fromRow < 0) return null;
    final n = _layout(0).lanes.length;
    final t = (_fromRow + (_liftDy / TimelineLayout.rowHeight).round()).clamp(
      0,
      n - 1,
    );
    return t == _fromRow ? null : t;
  }

  /// Drives the current drag to finger position `at`.
  void _apply(Offset at, double width) {
    final l = _layout(width);
    _last = at;
    switch (_mode) {
      case _Mode.scrub
          when l.maxRowScroll(_height) > 0 &&
              (at.dy - _dragStartY).abs() >
                  (at.dx - _dragStartX).abs() + _scrollSlop:
        // A mostly vertical drag scrolls the rows instead.
        _mode = _Mode.scroll;
        _apply(at, width);
      case _Mode.scroll:
        setState(() {
          _rowScroll = (_rowScrollFrom - (at.dy - _dragStartY)).clamp(
            0,
            l.maxRowScroll(_height),
          );
        });
      case _Mode.scrub:
        // Dragging moves the timeline under the fixed playhead.
        final moved = (at.dx - _dragStartX) * 1000 / c.pxPerSecond;
        c.seek((_scrubFrom - moved).clamp(0, c.durationMs.toDouble()).round());
      case _Mode.move:
        _move(at, width);
      case _Mode.trimStart || _Mode.trimEnd:
        // Edges snap to the playhead, the project's ends and other clips' edges.
        final (t, snapped) = snapToTargets(snapToFrame(l.ms(at.dx), c.fps), [
          c.playheadMs,
          0,
          for (final e in c.elements)
            if (e.id != _dragId) ...[e.startMs, e.endMs],
        ], c.pxPerSecond);
        if (t != _lastTrimMs) {
          if (snapped) HapticFeedback.selectionClick();
          _lastTrimMs = t;
          setState(() => _trimLabelMs = t);
          c.trim(_dragId!, start: _mode == _Mode.trimStart, atMs: t);
        }
        _autoScrollNear(at, width);
      case _Mode.keyframe:
        _keyframeTo(at, l);
        _autoScrollNear(at, width);
      case _Mode.none || _Mode.zoom:
        break;
    }
  }

  /// Slides the dragged keyframe to the finger, inside its clip, snapping to the playhead and
  /// the layer's other keyframes.
  void _keyframeTo(Offset at, TimelineLayout l) {
    final e = c.elements.firstWhere((x) => x.id == _dragId);
    final (t, snapped) = snapToTargets(snapToFrame(l.ms(at.dx), c.fps), [
      c.playheadMs,
      e.startMs,
      e.endMs,
      for (final k in e.keyframesMs)
        if (k.toInt() != _keyAt) k.toInt(),
    ], c.pxPerSecond);
    final to = t.clamp(e.startMs, e.endMs);
    if (to == _keyWant) return;
    if (snapped) HapticFeedback.selectionClick();
    _keyWant = to;
    setState(() => _trimLabelMs = to);
    _keyPump ??= _pumpKeyframe(e.id).whenComplete(() => _keyPump = null);
  }

  /// Sends keyframe moves one at a time until the keys sit where the finger is.
  Future<void> _pumpKeyframe(String id) async {
    while (_keyAt != _keyWant) {
      final to = _keyWant;
      if (!await c.moveKeyframes(id, _keyAt, to)) break;
      _keyAt = to;
    }
  }

  void _move(Offset at, double width) {
    final rowBefore = _targetRow;
    setState(() => _liftDy = _many ? 0 : at.dy - _dragStartY);
    if (_targetRow != rowBefore) HapticFeedback.selectionClick();
    var total = snapToFrame(
      (at.dx - _dragStartX) * 1000 / c.pxPerSecond,
      c.fps,
    );
    // Either end snaps to the playhead, the start, other clips' edges and keyframes.
    final moving = c.selected.map((e) => e.id).toSet()..add(_dragId!);
    final targets = [
      c.playheadMs,
      0,
      for (final e in c.elements)
        if (!moving.contains(e.id)) ...[e.startMs, e.endMs],
    ];
    final (s, sSnap) = snapToTargets(
      _fromStart + total,
      targets,
      c.pxPerSecond,
    );
    final (e, eSnap) = snapToTargets(_fromEnd + total, targets, c.pxPerSecond);
    final snapped = sSnap || eSnap;
    if (sSnap &&
        (!eSnap ||
            (s - _fromStart - total).abs() <= (e - _fromEnd - total).abs())) {
      total = s - _fromStart;
    } else if (eSnap) {
      total = e - _fromEnd;
    }
    total = math.max(total, -_fromStart);
    final step = total - _sentDeltaMs;
    if (step != 0) {
      if (snapped) HapticFeedback.selectionClick();
      _sentDeltaMs = total;
      c.moveBy(_many ? moving.toList() : [_dragId!], step);
    }
    setState(() => _moveLabel = (_fromStart + total, _fromEnd + total));
    _autoScrollNear(at, width);
  }

  /// Near either end of the timeline a move or trim scrolls it, carrying the clip along.
  void _autoScrollNear(Offset at, double width) {
    const edge = 36.0;
    final dir = at.dx < edge ? -1 : (at.dx > width - edge ? 1 : 0);
    if (dir == 0) {
      _autoScroll?.cancel();
      _autoScroll = null;
      return;
    }
    _autoScroll ??= Timer.periodic(const Duration(milliseconds: 32), (_) {
      final last = _last;
      if (last == null || _mode == _Mode.none) return;
      final d = last.dx < edge ? -1 : (last.dx > width - edge ? 1 : 0);
      if (d == 0) return;
      const px = 8.0;
      final ms = (px * 1000 / c.pxPerSecond).round();
      final to = (c.playheadMs + d * ms)
          .clamp(0, math.max(0, c.durationMs - 1))
          .toInt();
      if (to == c.playheadMs) return;
      c.seek(to);
      // The timeline slid under the finger: the clip follows by the same amount.
      _dragStartX -= d * px;
      _apply(last, width);
    });
  }

  void _finishMove() {
    _autoScroll?.cancel();
    _autoScroll = null;
    final id = _dragId;
    final target = _targetRow;
    final from = _fromRow;
    if (_mode == _Mode.keyframe) {
      // The undo step closes once the last move has landed.
      final pending = _keyPump;
      pending == null ? c.endGesture() : pending.whenComplete(c.endGesture);
      HapticFeedback.lightImpact();
    }
    if (_mode == _Mode.move ||
        _mode == _Mode.trimStart ||
        _mode == _Mode.trimEnd) {
      c.endGesture();
      HapticFeedback.lightImpact();
    }
    _mode = _Mode.none;
    _dragId = null;
    _last = null;
    setState(() {
      _trimLabelMs = null;
      _moveLabel = null;
      _liftDy = 0;
    });
    // Dropped on another row: the layer goes above or below the row it lands on.
    if (id != null && target != null) _toRow(id, from, target);
  }

  Future<void> _toRow(String id, int from, int target) async {
    final lanes = _layout(0).lanes;
    if (target >= lanes.length) return;
    int index(String x) => c.elements.indexWhere((e) => e.id == x);
    final to = lanes[target];
    final dest = target > from ? index(to.last.id) : index(to.first.id);
    await c.moveLayer(id, dest);
  }

  void _onEnd(ScaleEndDetails d) {
    if (_pressing) return;
    _finishMove();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // The clips share the width with the header column.
        final width = box.maxWidth - _headerWidth;
        return ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            _height = box.maxHeight;
            _fitRowScroll(width);
            final layout = _layout(width);
            return Row(
              children: [
                SizedBox(
                  width: _headerWidth,
                  child: TimelineHeaders(
                    controller: c,
                    layout: layout,
                    selecting: widget.selecting,
                    liftRow: _liftRow,
                    liftDy: _liftRowDy,
                    liftTarget: _liftTarget,
                    onLiftStart: _liftStart,
                    onLiftMove: _liftMove,
                    onLiftEnd: _liftEnd,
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
                        onLongPressMoveUpdate: (d) =>
                            _onLongPressMove(d, width),
                        onLongPressEnd: _onLongPressEnd,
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
                                liftId: _mode == _Mode.move ? _dragId : null,
                                liftDy: _liftDy,
                                targetRow: _targetRow,
                                selecting: widget.selecting,
                                rowLift: _liftRow,
                                rowLiftDy: _liftRowDy,
                                rowTarget: _liftTarget,
                              ),
                            ),
                            // Under the Fit button.
                            ..._rowGrips(context, layout, width),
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
                            if (_liftRow == null)
                              ?_splitHere(context, layout, width),
                            if (widget.tips case final tips?)
                              if (layout.rowTop(layout.rows.length) + 64 <=
                                  _height - widget.coveredBottom)
                                Positioned(
                                  left: 8,
                                  right: 64,
                                  top: layout.rowTop(layout.rows.length) + 8,
                                  child: tips,
                                ),
                            if (_moveLabel case (final a, final b))
                              Positioned(
                                left: layout.x(a),
                                top: TimelineLayout.rulerHeight + 2,
                                child: _Label(
                                  key: const Key('moveTime'),
                                  text:
                                      '${formatTimecode(a, c.fps)} → ${formatTimecode(b, c.fps)}',
                                ),
                              ),
                            if (_trimLabelMs case final t?)
                              Positioned(
                                left: layout.x(t),
                                top: TimelineLayout.rulerHeight + 2,
                                child: FractionalTranslation(
                                  translation: const Offset(-0.5, 0),
                                  child: _Label(
                                    key: const Key('trimTime'),
                                    text: formatTimecode(t, c.fps),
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

/// A small light tag with a time, over the clips while dragging.
class _Label extends StatelessWidget {
  const _Label({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: p.text,
        borderRadius: const BorderRadius.all(MzRadius.s),
      ),
      child: Text(text, style: MzType.mono(size: 11, color: p.background)),
    );
  }
}
