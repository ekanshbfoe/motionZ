import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import 'timeline_layout.dart';

class TimelinePainter extends CustomPainter {
  TimelinePainter({
    required this.layout,
    required this.playheadMs,
    required this.durationMs,
  });

  final TimelineLayout layout;
  final int playheadMs;
  final int durationMs;

  static final _label = TextStyle(
    color: MzColors.textMuted,
    fontSize: 10,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final l = layout;
    canvas.drawRect(Offset.zero & size, Paint()..color = MzColors.surface);
    // Lanes.
    for (var r = 0; r < l.rows.length; r++) {
      if (r.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(0, l.rowTop(r), size.width, TimelineLayout.rowHeight),
          Paint()..color = const Color(0x08FFFFFF),
        );
      }
    }
    // Beyond the project end.
    final endX = l.x(durationMs);
    if (endX < size.width) {
      canvas.drawRect(
        Rect.fromLTRB(math.max(endX, 0), 0, size.width, size.height),
        Paint()..color = const Color(0x55000000),
      );
    }
    _ruler(canvas, size);
    for (var r = 0; r < l.rows.length; r++) {
      _clip(canvas, size, r);
    }
    // Playhead.
    final px = l.x(playheadMs);
    final ph = Paint()..color = MzColors.playhead;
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
      Paint()..color = MzColors.surfaceRaised,
    );
    final step = rulerStepMs(l.pxPerSecond);
    final first = (l.ms(0) / step).floor() * step;
    final tick = Paint()
      ..color = MzColors.outline
      ..strokeWidth = 1;
    for (var t = math.max(0, first); l.x(t) < size.width; t += step) {
      final x = l.x(t);
      canvas.drawLine(
        Offset(x, TimelineLayout.rulerHeight - 8),
        Offset(x, TimelineLayout.rulerHeight),
        tick,
      );
      final tp = TextPainter(
        text: TextSpan(text: formatTime(t), style: _label),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x + 3, 4));
      final half = t + step / 2;
      canvas.drawLine(
        Offset(l.x(half), TimelineLayout.rulerHeight - 4),
        Offset(l.x(half), TimelineLayout.rulerHeight),
        tick,
      );
    }
  }

  void _clip(Canvas canvas, Size size, int row) {
    final l = layout;
    final e = l.rows[row];
    final top = l.rowTop(row) + 4;
    final rect = Rect.fromLTRB(
      l.x(e.startMs),
      top,
      l.x(e.endMs),
      top + TimelineLayout.rowHeight - 8,
    );
    if (rect.right < 0 || rect.left > size.width) return;
    final base = MzColors.clip(e.kind);
    final rr = RRect.fromRectAndRadius(rect, MzRadius.s);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = e.hidden
            ? base.withValues(alpha: 0.35)
            : base.withValues(alpha: 0.85),
    );
    if (e.selected) {
      canvas.drawRRect(
        rr.deflate(1),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final handle = Paint()..color = Colors.white;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.left, rect.top, 5, rect.height),
          MzRadius.s,
        ),
        handle,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.right - 5, rect.top, 5, rect.height),
          MzRadius.s,
        ),
        handle,
      );
    }
    canvas.save();
    canvas.clipRRect(rr);
    final name = e.text?.isNotEmpty == true ? e.text! : e.name;
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, rect.width - 14));
    tp.paint(canvas, Offset(math.max(rect.left, 0) + 8, rect.top + 4));
    final cy = rect.bottom - 8;
    final kf = Paint()..color = MzColors.keyframe;
    for (final t in e.keyframesMs) {
      final x = l.x(t.toInt());
      canvas.drawPath(
        Path()
          ..moveTo(x, cy - 4)
          ..lineTo(x + 4, cy)
          ..lineTo(x, cy + 4)
          ..lineTo(x - 4, cy)
          ..close(),
        kf,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TimelinePainter old) =>
      old.playheadMs != playheadMs ||
      old.durationMs != durationMs ||
      old.layout.pxPerSecond != layout.pxPerSecond ||
      old.layout.scroll != layout.scroll ||
      !identical(old.layout.elements, layout.elements);
}
