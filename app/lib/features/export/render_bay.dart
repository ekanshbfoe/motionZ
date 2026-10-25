import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../../src/rust/api/export.dart' as rust_export;
import 'export_options.dart';

/// The export in progress (P15 "Render Bay"): the frame being written with a scan line, a big
/// percentage, live numbers, the project's own timeline as the progress bar, the stages, and a
/// hold-to-cancel button.
class RenderBay extends StatelessWidget {
  const RenderBay({
    super.key,
    required this.status,
    required this.preview,
    required this.clips,
    required this.durationMs,
    required this.aspect,
    required this.turbo,
    required this.onTurbo,
    required this.onCancel,
    this.audioOnly = false,
  });

  final rust_export.ExportStatus? status;
  final ui.Image? preview;
  final List<ElementInfo> clips;
  final int durationMs;

  /// Width / height of the output, for the preview card.
  final double aspect;
  final bool turbo;
  final ValueChanged<bool> onTurbo;
  final VoidCallback onCancel;

  /// Audio exports count per mille, not frames: frame and speed figures are hidden.
  final bool audioOnly;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final s = status;
    final fraction = s == null || s.total == 0
        ? 0.0
        : (s.done / s.total).clamp(0.0, 1.0);
    final percent = (fraction * 100).floor();
    final left = s == null || s.fps <= 0 || s.total == 0
        ? null
        : (s.total - s.done) / s.fps;
    return Column(
      key: const Key('exportProgress'),
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final h = math.min(box.maxHeight - 16, 320.0);
              final w = math.min(h * aspect, box.maxWidth - 64);
              return Center(
                child: SizedBox(
                  width: w,
                  height: w / aspect,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(MzRadius.l),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: p.raised),
                        if (preview != null && !turbo)
                          RawImage(image: preview, fit: BoxFit.cover),
                        if (!turbo)
                          Align(
                            alignment: Alignment(0, -1 + 2 * fraction),
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: p.accent,
                                boxShadow: [
                                  BoxShadow(
                                    color: p.accent.withValues(alpha: 0.7),
                                    blurRadius: 18,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (turbo)
                          Center(
                            child: Icon(Icons.bolt, size: 32, color: p.accent),
                          ),
                        if (!audioOnly)
                          Positioned(
                            right: 8,
                            top: 8,
                            child: _Badge('FRAME ${s?.done ?? 0}'),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '$percent',
              key: const Key('exportPercent'),
              style: MzType.display(48, color: p.text),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('%', style: MzType.display(24, color: p.accent)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: const BorderRadius.all(MzRadius.l),
            ),
            child: Row(
              children: [
                if (!audioOnly) ...[
                  _Stat('${s?.done ?? 0}/${s?.total ?? 0}', l.frames),
                  _Stat('${(s?.fps ?? 0).round()} fps', l.speed),
                ],
                _Stat(left == null ? '–' : formatSeconds(left), l.timeLeft),
                _Stat(formatBytes((s?.bytes ?? 0).toInt()), l.soFar),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _TimelineBar(
            clips: clips,
            durationMs: durationMs,
            fraction: fraction,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _Stages(stage: s?.stage ?? ''),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Text(
            l.leaveHint,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: MzType.body(size: 12, color: p.textMuted),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: MzChip(
                    key: const Key('turbo'),
                    label: l.turbo,
                    icon: Icons.bolt,
                    selected: turbo,
                    onTap: () => onTurbo(!turbo),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _HoldToCancel(onCancel: onCancel)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: const BoxDecoration(
      color: MzColors.scrim,
      borderRadius: BorderRadius.all(Radius.circular(6)),
    ),
    child: Text(
      text,
      style: MzType.body(
        size: 10,
        color: MzColors.onImage,
        weight: FontWeight.w800,
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: MzType.mono(size: 14, color: p.text)),
          ),
          Text(label, style: MzType.body(size: 10, color: p.textMuted)),
        ],
      ),
    );
  }
}

/// The project's clips in their colours, lit up to where the export has reached.
class _TimelineBar extends StatelessWidget {
  const _TimelineBar({
    required this.clips,
    required this.durationMs,
    required this.fraction,
  });

  final List<ElementInfo> clips;
  final int durationMs;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final rows = clips.reversed.take(5).toList();
    return Container(
      key: const Key('exportTimeline'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.all(MzRadius.l),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final d = math.max(durationMs, 1);
          return SizedBox(
            height: math.max(rows.length, 1) * 13.0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (final (i, e) in rows.indexed) ...[
                  Positioned(
                    top: i * 13.0,
                    left: e.startMs / d * w,
                    width: math.max((e.endMs - e.startMs) / d * w, 2),
                    height: 9,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: MzColors.clip(e.kind).withValues(alpha: 0.25),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: i * 13.0,
                    left: e.startMs / d * w,
                    width: math.max(
                      math.min(fraction * w, e.endMs / d * w) -
                          e.startMs / d * w,
                      0,
                    ),
                    height: 9,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: MzColors.clip(e.kind),
                        borderRadius: const BorderRadius.all(
                          Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
                Positioned(
                  left: fraction * w - 1.5,
                  top: -5,
                  bottom: -5,
                  width: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: const BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Stages extends StatelessWidget {
  const _Stages({required this.stage});
  final String stage;

  static const order = ['render', 'encode', 'audio', 'package', 'verify'];

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final names = [
      l.stageRender,
      l.stageEncode,
      l.stageAudio,
      l.stagePackage,
      l.stageVerify,
    ];
    final at = order.indexOf(stage);
    return Row(
      children: [
        for (var i = 0; i < order.length; i++)
          Expanded(
            child: Container(
              key: Key('stage-${order[i]}'),
              height: 24,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i == at
                    ? p.accent
                    : i < at
                    ? p.raised
                    : null,
                border: i > at ? Border.all(color: p.line) : null,
                borderRadius: const BorderRadius.all(MzRadius.pill),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (i < at) Icon(Icons.check, size: 13, color: p.accent),
                  Flexible(
                    child: Text(
                      names[i],
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: MzType.body(
                        size: 10,
                        color: i == at
                            ? p.onAccent
                            : i < at
                            ? p.text
                            : p.textMuted,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Cancelling a long export takes a deliberate second-long press; a ring fills meanwhile.
class _HoldToCancel extends StatefulWidget {
  const _HoldToCancel({required this.onCancel});
  final VoidCallback onCancel;

  @override
  State<_HoldToCancel> createState() => _HoldToCancelState();
}

class _HoldToCancelState extends State<_HoldToCancel>
    with SingleTickerProviderStateMixin {
  late final _hold =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            widget.onCancel();
          }
        });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return GestureDetector(
      key: const Key('cancelExport'),
      onLongPressDown: (_) => _hold.forward(from: 0),
      onLongPressUp: () {
        if (_hold.status != AnimationStatus.completed) _hold.reverse();
      },
      onLongPressCancel: () {
        if (_hold.status != AnimationStatus.completed) _hold.reverse();
      },
      child: Container(
        height: mzMinTouch,
        decoration: BoxDecoration(
          border: Border.all(color: p.line, width: 1.5),
          borderRadius: const BorderRadius.all(MzRadius.pill),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _hold,
              builder: (_, _) => SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  value: _hold.value,
                  strokeWidth: 3,
                  color: p.accent,
                  backgroundColor: p.raised,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                context.l10n.holdToCancel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(
                  size: 13,
                  color: p.textMuted,
                  weight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
