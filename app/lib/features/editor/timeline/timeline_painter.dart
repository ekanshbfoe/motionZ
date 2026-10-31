import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';
import 'clip_thumbs.dart';
import 'timeline_layout.dart';

class TimelinePainter extends CustomPainter {
  TimelinePainter({
    required this.layout,
    required this.playheadMs,
    required this.durationMs,
    this.palette = MzPalette.dark,
    this.ghosts = const [],
    this.thumbs,
    this.liftId,
    this.liftDy = 0,
    this.targetRow,
    this.selecting = false,
    this.rowLift,
    this.rowLiftDy = 0,
    this.rowTarget,
  }) : super(repaint: thumbs);

  /// A whole row held and slid up or down: its index, how far it has moved, and the row it
  /// would land on. The rows in between slide aside to open the gap.
  final int? rowLift;
  final double rowLiftDy;
  final int? rowTarget;

  /// The clip being dragged and how far up or down it has moved with the finger.
  final String? liftId;
  final double liftDy;

  /// The row a lifted clip would land on, highlighted.
  final int? targetRow;

  /// Select mode: tick boxes on the clips.
  final bool selecting;

  final TimelineLayout layout;
  final int playheadMs;
  final int durationMs;
  final MzPalette palette;

  /// Dashed "+ Add …" rows shown while the project is empty.
  final List<String> ghosts;

  /// Filmstrips and waveforms inside media and audio clips.
  final ClipThumbs? thumbs;

  TextStyle get _label => TextStyle(
    color: palette.textMuted,
    fontSize: 10,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout;
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    // Rows scroll under the ruler.
    final rows = Rect.fromLTRB(
      0,
      TimelineLayout.rulerHeight,
      size.width,
      size.height,
    );
    canvas.save();
    canvas.clipRect(rows);
    // Lanes.
    for (var r = 0; r < l.rows.length; r++) {
      if (r.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(0, l.rowTop(r), size.width, TimelineLayout.rowHeight),
          Paint()..color = palette.text.withValues(alpha: 0.03),
        );
      }
    }
    canvas.restore();
    // Beyond the project end.
    final endX = l.x(durationMs);
    if (endX < size.width) {
      canvas.drawRect(
        Rect.fromLTRB(math.max(endX, 0), 0, size.width, size.height),
        Paint()..color = MzColors.shade,
      );
    }
    _ruler(canvas, size);
    canvas.save();
    canvas.clipRect(rows);
    if (targetRow case final t?) {
      canvas.drawRect(
        Rect.fromLTWH(0, l.rowTop(t), size.width, TimelineLayout.rowHeight),
        Paint()..color = palette.accent.withValues(alpha: 0.12),
      );
    }
    (int, ElementInfo)? lifted;
    final from = rowLift, to = rowTarget ?? rowLift;
    if (from != null && to != null) _slot(canvas, size, to);
    for (var r = 0; r < l.lanes.length; r++) {
      if (r == from) continue;
      final shift = from != null && to != null
          ? TimelineLayout.gapShift(r, from, to)
          : 0.0;
      canvas.save();
      canvas.translate(0, shift);
      // The selected piece last, so its handles sit over its neighbours.
      final pieces = [
        for (final e in l.lanes[r])
          if (!e.selected) e,
        for (final e in l.lanes[r])
          if (e.selected) e,
      ];
      for (final e in pieces) {
        if (e.id == liftId && liftDy != 0) {
          lifted = (r, e);
          _outline(canvas, r, e);
          continue;
        }
        _clip(canvas, size, r, e);
      }
      _cuts(canvas, r);
      canvas.restore();
    }
    _ghosts(canvas, size);
    canvas.restore();
    if (from != null && from < l.lanes.length) {
      _liftedRow(canvas, size, rows, from);
    }
    // The dragged clip floats over the rows, under the finger.
    if (lifted case (final r, final e)) {
      canvas.save();
      canvas.clipRect(rows);
      canvas.translate(0, liftDy);
      final rect = _rect(r, e);
      canvas.drawShadow(
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8))),
        MzColors.shadow,
        8,
        true,
      );
      _clip(canvas, size, r, e);
      canvas.restore();
    }
    // Playhead: fixed in the middle; the timeline moves under it.
    final px = l.x(playheadMs);
    final ph = Paint()..color = palette.text;
    canvas.drawRect(Rect.fromLTWH(px - 1, 0, 2, size.height), ph);
    canvas.drawPath(
      Path()
        ..moveTo(px - 6, 0)
        ..lineTo(px + 6, 0)
        ..lineTo(px, 8)
        ..close(),
      ph,
    );
  }

  void _ruler(Canvas canvas, Size size) {
    final l = layout;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, TimelineLayout.rulerHeight),
      Paint()..color = palette.background,
    );
    canvas.drawLine(
      Offset(0, TimelineLayout.rulerHeight - 0.5),
      Offset(size.width, TimelineLayout.rulerHeight - 0.5),
      Paint()..color = palette.line,
    );
    final step = rulerStepMs(l.pxPerSecond);
    final first = (l.ms(0) / step).floor() * step;
    final tick = Paint()
      ..color = palette.line
      ..strokeWidth = 1;
    for (var t = math.max(0, first); l.x(t) < size.width; t += step) {
      final x = l.x(t);
      canvas.drawLine(
        Offset(x, TimelineLayout.rulerHeight - 6),
        Offset(x, TimelineLayout.rulerHeight),
        tick,
      );
      final tp = TextPainter(
        text: TextSpan(text: formatTime(t), style: _label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, 2));
      final half = t + step / 2;
      canvas.drawLine(
        Offset(l.x(half), TimelineLayout.rulerHeight - 3),
        Offset(l.x(half), TimelineLayout.rulerHeight),
        tick,
      );
    }
  }

  /// A filmstrip inside video clips and a waveform inside clips with sound.
  void _thumbnails(Canvas canvas, RRect rr, ElementInfo e) {
    final t = thumbs;
    if (t == null || (e.kind != 'media' && e.kind != 'audio')) return;
    final rect = rr.outerRect;
    canvas.save();
    canvas.clipRRect(rr);
    final film = e.kind == 'media' ? t.filmstrip(e) : null;
    if (film != null) {
      final fw = rect.height * ClipThumbs.frameWidth / ClipThumbs.frameHeight;
      final paint = Paint()..filterQuality = FilterQuality.low;
      for (var x = rect.left; x < rect.right; x += fw) {
        final i = ((x - rect.left) / rect.width * film.length).floor().clamp(
          0,
          film.length - 1,
        );
        final img = film[i];
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH(x, rect.top, fw, rect.height),
          paint,
        );
      }
      // Keeps the name readable over the pictures.
      canvas.drawRect(rect, Paint()..color = MzColors.shade);
    }
    final wave = t.waveform(e);
    if (wave != null) {
      final bar = Paint()
        ..color = MzColors.onImage.withValues(alpha: film == null ? 0.55 : 0.4);
      final w = rect.width / wave.length;
      final mid = rect.top + rect.height * 0.62;
      final reach = rect.height * 0.34;
      for (var i = 0; i < wave.length; i++) {
        final h = math.max(1.0, wave[i] * reach);
        canvas.drawRect(
          Rect.fromLTWH(rect.left + i * w, mid - h / 2, math.max(1, w - 1), h),
          bar,
        );
      }
    }
    canvas.restore();
  }

  /// Select mode's tick box at a clip's end.
  void _tick(Canvas canvas, Rect clip, bool on) {
    if (clip.width < 30) return;
    final box = Rect.fromLTWH(clip.right - 26, clip.center.dy - 10, 20, 20);
    final rr = RRect.fromRectAndRadius(box, const Radius.circular(6));
    if (on) {
      canvas.drawRRect(rr, Paint()..color = palette.accent);
      canvas.drawPath(
        Path()
          ..moveTo(box.left + 5, box.center.dy)
          ..lineTo(box.left + 9, box.center.dy + 4)
          ..lineTo(box.right - 5, box.top + 6),
        Paint()
          ..color = palette.onAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawRRect(rr, Paint()..color = MzColors.shade);
      canvas.drawRRect(
        rr,
        Paint()
          ..color = MzColors.onImage.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  /// A light line with a dot on top where one piece of a split clip meets the next.
  void _cuts(Canvas canvas, int row) {
    final l = layout;
    final pieces = l.lanes[row];
    final top = l.rowTop(row) + TimelineLayout.clipInset - 2;
    final cut = Paint()
      ..color = palette.text.withValues(alpha: 0.85)
      ..strokeWidth = 2;
    for (final a in pieces) {
      for (final b in pieces) {
        if (a.endMs == b.startMs && !a.selected && !b.selected) {
          final x = l.x(a.endMs);
          canvas.drawLine(
            Offset(x, top),
            Offset(
              x,
              top + TimelineLayout.rowHeight - 2 * TimelineLayout.clipInset + 4,
            ),
            cut,
          );
          canvas.drawCircle(
            Offset(x, top + 2),
            4,
            Paint()..color = palette.text,
          );
        }
      }
    }
  }

  /// Where a lifted row will land: a dashed slot.
  void _slot(Canvas canvas, Size size, int row) {
    final rect = Rect.fromLTWH(
      4,
      layout.rowTop(row) + 3,
      size.width - 8,
      TimelineLayout.rowHeight - 6,
    );
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)));
    canvas.drawPath(
      path,
      Paint()..color = palette.accent.withValues(alpha: 0.08),
    );
    _dashed(canvas, path, palette.accent);
  }

  /// The held row, floating under the finger: a grey band with all of its clips.
  void _liftedRow(Canvas canvas, Size size, Rect rows, int r) {
    canvas.save();
    canvas.clipRect(rows);
    canvas.translate(0, rowLiftDy);
    final band = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        -14,
        layout.rowTop(r),
        size.width + 10,
        TimelineLayout.rowHeight,
      ),
      const Radius.circular(14),
    );
    canvas.drawShadow(Path()..addRRect(band), MzColors.shadow, 10, true);
    canvas.drawRRect(band, Paint()..color = palette.raised);
    for (final e in layout.lanes[r]) {
      _clip(canvas, size, r, e);
    }
    canvas.drawRRect(
      band,
      Paint()
        ..color = palette.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    canvas.restore();
  }

  Rect _rect(int row, ElementInfo e) {
    final l = layout;
    final top = l.rowTop(row) + TimelineLayout.clipInset;
    return Rect.fromLTRB(
      l.x(e.startMs),
      top,
      l.x(e.endMs),
      l.rowTop(row) + TimelineLayout.rowHeight - TimelineLayout.clipInset,
    );
  }

  /// Where a dragged clip came from: a dashed outline.
  void _outline(Canvas canvas, int row, ElementInfo e) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(_rect(row, e), const Radius.circular(8)),
      );
    _dashed(canvas, path, palette.textMuted);
  }

  void _dashed(Canvas canvas, Path path, Color color) {
    final dash = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 5), dash);
      }
    }
  }

  void _clip(Canvas canvas, Size size, int row, ElementInfo e) {
    final l = layout;
    final rect = _rect(row, e);
    if (rect.right < -TimelineLayout.handleWidth || rect.left > size.width) {
      return;
    }
    final base = MzColors.clip(e.kind);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(8));
    canvas.drawRRect(
      rr,
      Paint()
        ..color = e.hidden
            ? base.withValues(alpha: 0.35)
            : base.withValues(alpha: 0.9),
    );
    _thumbnails(canvas, rr, e);
    if (e.selected) {
      // Orange means selected: an outline and trim handles outside the clip's ends.
      final accent = Paint()..color = palette.accent;
      canvas.drawRRect(
        rr.inflate(1.25),
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      const w = TimelineLayout.handleWidth;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(rect.left - w, rect.top, w, rect.height),
          topLeft: const Radius.circular(8),
          bottomLeft: const Radius.circular(8),
        ),
        accent,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(rect.right, rect.top, w, rect.height),
          topRight: const Radius.circular(8),
          bottomRight: const Radius.circular(8),
        ),
        accent,
      );
      // Chevrons: ‹ at the start, › at the end.
      final chevron = Paint()
        ..color = palette.onAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final cy = rect.center.dy;
      final sx = rect.left - w / 2, ex = rect.right + w / 2;
      canvas.drawPath(
        Path()
          ..moveTo(sx + 3, cy - 6)
          ..lineTo(sx - 3, cy)
          ..lineTo(sx + 3, cy + 6),
        chevron,
      );
      canvas.drawPath(
        Path()
          ..moveTo(ex - 3, cy - 6)
          ..lineTo(ex + 3, cy)
          ..lineTo(ex - 3, cy + 6),
        chevron,
      );
    }
    if (selecting) _tick(canvas, rect, e.selected);
    canvas.save();
    canvas.clipRRect(rr);
    final name = e.text?.isNotEmpty == true ? e.text! : e.name;
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          color: MzColors.onImage,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, rect.width - 14));
    tp.paint(canvas, Offset(math.max(rect.left, 0) + 8, rect.top + 3));
    // Keyframes big enough to tap; the one under the playhead is outlined.
    final cy = rect.bottom - 8;
    final kf = Paint()..color = MzColors.keyframe;
    final on = Paint()
      ..color = palette.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final t in e.keyframesMs) {
      final x = l.x(t.toInt());
      final d = Path()
        ..moveTo(x, cy - 5)
        ..lineTo(x + 5, cy)
        ..lineTo(x, cy + 5)
        ..lineTo(x - 5, cy)
        ..close();
      canvas.drawPath(d, kf);
      if ((t.toInt() - playheadMs).abs() < 1) canvas.drawPath(d, on);
    }
    canvas.restore();
  }

  void _ghosts(Canvas canvas, Size size) {
    final l = layout;
    for (var i = 0; i < ghosts.length; i++) {
      final top = l.rowTop(i) + TimelineLayout.clipInset;
      final rect = Rect.fromLTRB(
        l.x(playheadMs) + 2,
        top,
        size.width - 12,
        top + TimelineLayout.rowHeight - 2 * TimelineLayout.clipInset,
      );
      if (rect.width < 40) continue;
      final path = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(6)));
      final dash = Paint()
        ..color = palette.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 10) {
          canvas.drawPath(m.extractPath(d, d + 5), dash);
        }
      }
      final tp = TextPainter(
        text: TextSpan(
          children: [
            TextSpan(
              text: '+  ',
              style: TextStyle(color: palette.accent, fontSize: 13),
            ),
            TextSpan(
              text: ghosts[i],
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - 20);
      tp.paint(canvas, Offset(rect.left + 12, rect.center.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(TimelinePainter old) =>
      old.playheadMs != playheadMs ||
      old.durationMs != durationMs ||
      old.layout.pxPerSecond != layout.pxPerSecond ||
      old.layout.scroll != layout.scroll ||
      old.layout.rowScroll != layout.rowScroll ||
      old.palette != palette ||
      old.ghosts.length != ghosts.length ||
      old.liftId != liftId ||
      old.liftDy != liftDy ||
      old.targetRow != targetRow ||
      old.selecting != selecting ||
      old.rowLift != rowLift ||
      old.rowLiftDy != rowLiftDy ||
      old.rowTarget != rowTarget ||
      !identical(old.layout.elements, layout.elements);
}
