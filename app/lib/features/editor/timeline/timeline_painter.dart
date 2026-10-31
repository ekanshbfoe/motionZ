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
  }) : super(repaint: thumbs);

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
    for (var r = 0; r < l.lanes.length; r++) {
      // The selected piece last, so its handles sit over its neighbours.
      final pieces = [
        for (final e in l.lanes[r])
          if (!e.selected) e,
        for (final e in l.lanes[r])
          if (e.selected) e,
      ];
      for (final e in pieces) {
        _clip(canvas, size, r, e);
      }
      _cuts(canvas, r);
    }
    _ghosts(canvas, size);
    canvas.restore();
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

  /// A thin light line where one piece of a split clip meets the next.
  void _cuts(Canvas canvas, int row) {
    final l = layout;
    final pieces = l.lanes[row];
    final top = l.rowTop(row) + 4;
    final cut = Paint()
      ..color = palette.text.withValues(alpha: 0.85)
      ..strokeWidth = 2;
    for (final a in pieces) {
      for (final b in pieces) {
        if (a.endMs == b.startMs && !a.selected && !b.selected) {
          final x = l.x(a.endMs);
          canvas.drawLine(
            Offset(x, top),
            Offset(x, top + TimelineLayout.rowHeight - 8),
            cut,
          );
        }
      }
    }
  }

  void _clip(Canvas canvas, Size size, int row, ElementInfo e) {
    final l = layout;
    final top = l.rowTop(row) + 4;
    final rect = Rect.fromLTRB(
      l.x(e.startMs),
      top,
      l.x(e.endMs),
      top + TimelineLayout.rowHeight - 8,
    );
    if (rect.right < 0 || rect.left > size.width) return;
    final base = MzColors.clip(e.kind);
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(6));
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
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(rect.left - 18, rect.top, 18, rect.height),
          topLeft: const Radius.circular(5),
          bottomLeft: const Radius.circular(5),
        ),
        accent,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(rect.right, rect.top, 18, rect.height),
          topRight: const Radius.circular(5),
          bottomRight: const Radius.circular(5),
        ),
        accent,
      );
    }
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
      final top = l.rowTop(i) + 4;
      final rect = Rect.fromLTRB(
        l.x(playheadMs) + 2,
        top,
        size.width - 12,
        top + TimelineLayout.rowHeight - 8,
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
      !identical(old.layout.elements, layout.elements);
}
