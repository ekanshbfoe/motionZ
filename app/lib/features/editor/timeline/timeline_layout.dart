import 'dart:math' as math;

import '../../../data/projects/editor_backend.dart';

/// Geometry shared by the timeline painter and its hit testing.
class TimelineLayout {
  TimelineLayout({
    required this.elements,
    required this.pxPerSecond,
    required this.scroll,
    required this.width,
    this.rowScroll = 0,
  });

  static const rulerHeight = 24.0;
  static const rowHeight = 52.0;

  /// The column of layer headers left of the clips: compact (kind and eye) or with names
  /// (grip, kind, name, eye).
  static const headerCompact = 60.0, headerWide = 148.0;

  /// The picked clip's trim handles, outside its ends.
  static const handleWidth = 24.0;

  /// A clip's inset from the top and bottom of its row.
  static const clipInset = 6.0;

  /// How close (px) a tap must land to a keyframe diamond to pick it.
  static const keyframeGrab = 10.0;
  static const leftPad = 16.0;
  static const edgeGrab = 16.0;

  /// Bottom-to-top elements; rows show the top layer first.
  final List<ElementInfo> elements;
  final double pxPerSecond;
  final double scroll;
  final double width;

  /// How far the rows are scrolled up under the ruler, when there are more than fit.
  final double rowScroll;

  /// Rows, top layer first: neighbouring layers of one lane (the pieces of a split clip)
  /// share a row.
  late final List<List<ElementInfo>> lanes = () {
    final out = <List<ElementInfo>>[];
    for (final e in elements.reversed) {
      if (out.isNotEmpty && out.last.first.lane == e.lane) {
        out.last.add(e);
      } else {
        out.add([e]);
      }
    }
    return out;
  }();

  /// The layer each row's header stands for: its selected piece, else its top one.
  late final List<ElementInfo> rows = [
    for (final l in lanes)
      l.firstWhere((e) => e.selected, orElse: () => l.first),
  ];

  /// The row showing layer `id`, or -1.
  int rowOf(String id) => lanes.indexWhere((l) => l.any((e) => e.id == id));

  double x(num ms) => leftPad + ms * pxPerSecond / 1000 - scroll;
  double ms(double x) => (x + scroll - leftPad) * 1000 / pxPerSecond;

  double rowTop(int row) => rulerHeight + row * rowHeight - rowScroll;

  double get contentHeight => rulerHeight + rows.length * rowHeight;

  /// The furthest the rows can scroll in a timeline `height` tall.
  double maxRowScroll(double height) => math.max(0, contentHeight - height);

  /// While row `from` is lifted towards row `to`, how far row `r` slides to open the gap.
  static double gapShift(int r, int from, int to) {
    if (from < to && r > from && r <= to) return -rowHeight;
    if (from > to && r >= to && r < from) return rowHeight;
    return 0;
  }

  /// The row under `py` (may be outside the rows).
  int rowAt(double py) => ((py - rulerHeight + rowScroll) / rowHeight).floor();

  TimelineHit hit(double px, double py) {
    if (py < rulerHeight) return const TimelineHit(TimelineRegion.ruler);
    final row = rowAt(py);
    if (row < 0 || row >= lanes.length) {
      return const TimelineHit(TimelineRegion.empty);
    }
    // Only the picked clip has trim handles: outside its ends, plus a sliver inside, so a
    // drag on any clip's body always moves it rather than trimming it.
    for (final e in lanes[row]) {
      if (!e.selected) continue;
      final x0 = x(e.startMs), x1 = x(e.endMs);
      final inside = math.min(edgeGrab / 2, (x1 - x0) / 4);
      if (px >= x0 - handleWidth - 4 && px <= x0 + inside) {
        return TimelineHit(TimelineRegion.startEdge, e);
      }
      if (px >= x1 - inside && px <= x1 + handleWidth + 4) {
        return TimelineHit(TimelineRegion.endEdge, e);
      }
    }
    for (final e in lanes[row]) {
      final x0 = x(e.startMs), x1 = x(e.endMs);
      if (px < x0 || px > x1) continue;
      for (final t in e.keyframesMs) {
        if ((px - x(t.toInt())).abs() <= keyframeGrab) {
          return TimelineHit(TimelineRegion.keyframe, e, t.toInt());
        }
      }
      return TimelineHit(TimelineRegion.body, e);
    }
    return const TimelineHit(TimelineRegion.empty);
  }
}

enum TimelineRegion { ruler, body, startEdge, endEdge, keyframe, empty }

class TimelineHit {
  const TimelineHit(this.region, [this.element, this.keyframeMs]);
  final TimelineRegion region;
  final ElementInfo? element;

  /// The keyframe's time, for [TimelineRegion.keyframe].
  final int? keyframeMs;
}

/// `at` moved onto the nearest of `targets` (clip edges, the playhead) when it lies within
/// `px` screen pixels of it; otherwise unchanged. Returns the time and whether it snapped.
(int, bool) snapToTargets(
  int at,
  Iterable<int> targets,
  double pxPerSecond, {
  double px = 10,
}) {
  final reach = px * 1000 / pxPerSecond;
  int? best;
  for (final t in targets) {
    if ((t - at).abs() <= reach &&
        (best == null || (t - at).abs() < (best - at).abs())) {
      best = t;
    }
  }
  return best == null ? (at, false) : (best, true);
}

/// Snaps a time to the start of its frame.
int snapToFrame(double ms, double fps) {
  final frame = (ms * fps / 1000).floor();
  return (frame * 1000 / fps).ceil();
}

/// A readable ruler step (ms) for the zoom level: at least `minPx` between labels.
int rulerStepMs(double pxPerSecond, {double minPx = 70}) {
  const steps = [100, 250, 500, 1000, 2000, 5000, 10000, 30000, 60000];
  for (final s in steps) {
    if (s * pxPerSecond / 1000 >= minPx) return s;
  }
  return steps.last;
}

/// `m:ss.ff` (minutes, seconds, frames), or `m:ss` without `frames`.
String formatTimecode(int ms, double fps, {bool frames = true}) {
  final m = ms ~/ 60000;
  final s = (ms % 60000) ~/ 1000;
  final head = '$m:${s.toString().padLeft(2, '0')}';
  if (!frames) return head;
  final f = ((ms % 1000) * fps / 1000).floor();
  return '$head.${f.toString().padLeft(2, '0')}';
}

String formatTime(int ms) {
  final m = ms ~/ 60000;
  final s = (ms % 60000) / 1000;
  return m > 0
      ? '$m:${s.toStringAsFixed(1).padLeft(4, '0')}'
      : '${s.toStringAsFixed(s >= 10 ? 0 : 1)}s';
}
