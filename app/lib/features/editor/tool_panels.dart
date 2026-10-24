import 'package:flutter/material.dart';

import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'drawing/drawing_overlay.dart';

/// In a tool mode the top bar becomes this (P15): ✕ cancel, the mode's name over the layer's,
/// and an orange Done.
class ModeBar extends StatelessWidget implements PreferredSizeWidget {
  const ModeBar({
    super.key,
    required this.mode,
    required this.layer,
    required this.onDone,
    this.onCancel,
    this.doneKey,
    this.cancelKey,
  });

  final String mode;
  final String layer;
  final VoidCallback onDone;
  final VoidCallback? onCancel;
  final Key? doneKey;
  final Key? cancelKey;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Material(
      color: p.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              IconButton(
                key: cancelKey,
                tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
                onPressed: onCancel ?? onDone,
                icon: Icon(Icons.close, color: p.text),
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mode.toUpperCase(),
                      style: MzType.display(17, color: p.text),
                    ),
                    if (layer.isNotEmpty)
                      Text(
                        layer,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(size: 11, color: p.textMuted),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  key: doneKey,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: onDone,
                  icon: const Icon(Icons.check, size: 20),
                  label: Text(
                    context.l10n.done,
                    style: MzType.body(
                      size: 14,
                      color: p.onAccent,
                      weight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pen's panel: what to do next, remove the last point, and a precision pad that nudges
/// the last point in quarter steps.
class PenPanel extends StatelessWidget {
  const PenPanel({
    super.key,
    required this.editing,
    required this.onUndoPoint,
    required this.onNudge,
  });

  final bool editing;
  final VoidCallback? onUndoPoint;

  /// Moves the last point by a canvas-pixel delta (already scaled down for precision).
  final ValueChanged<Offset>? onNudge;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.gesture, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  editing ? l.penEditHint : l.penHint,
                  style: MzType.body(size: 12, color: p.textMuted),
                ),
              ),
              if (!editing)
                MzIconButton(
                  key: const Key('penUndoPoint'),
                  icon: Icons.undo,
                  tooltip: l.undoPoint,
                  onPressed: onUndoPoint,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: GestureDetector(
              key: const Key('precisionPad'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: onNudge == null
                  ? null
                  : (d) => onNudge!(d.delta / 4),
              child: Container(
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border.all(color: p.line, width: 1.5),
                  borderRadius: const BorderRadius.all(MzRadius.xl),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.touch_app, color: p.accent),
                      const SizedBox(height: 6),
                      Text(
                        l.precisionPad,
                        textAlign: TextAlign.center,
                        style: MzType.body(size: 12, color: p.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The drawing panel: brush kind, size and colour.
class DrawPanel extends StatelessWidget {
  const DrawPanel({super.key, required this.settings});
  final BrushSettings settings;

  static const colours = [
    MzColors.accent,
    Color(0xFFF4EFE9),
    Color(0xFF1B0D02),
    Color(0xFFFFC857),
    Color(0xFF3A7BD5),
    Color(0xFF27AE8F),
    Color(0xFFD94F8A),
  ];

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: MzSegmented<BrushTool>(
              segments: [
                for (final (t, icon, label) in [
                  (BrushTool.pen, Icons.edit, l.brushPen),
                  (BrushTool.brush, Icons.brush, l.brushBrush),
                  (BrushTool.marker, Icons.highlight, l.brushMarker),
                  (BrushTool.eraser, Icons.auto_fix_normal, l.brushEraser),
                ])
                  MzSegment(t, label, icon: icon, key: Key('brush-${t.name}')),
              ],
              dense: true,
              selected: settings.tool,
              onChanged: (t) => settings.set(tool: t),
            ),
          ),
          MzPropertyRow(
            label: l.brushSize,
            value: settings.width,
            min: 1,
            max: 120,
            sliderKey: const Key('brushWidth'),
            onChanged: (w) => settings.set(width: w),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: MzSwatchRow(
              size: 32,
              swatches: [
                for (final (i, c) in colours.indexed)
                  MzSwatch(c, label: 'brushColour-$i'),
              ],
              selected: colours.contains(settings.color)
                  ? colours.indexOf(settings.color)
                  : null,
              onPick: (i) => settings.set(color: colours[i]),
              onCustom: () async {
                final c = await showMzColorPicker(
                  context,
                  initial: settings.color,
                );
                if (c != null) settings.set(color: c);
              },
            ),
          ),
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
          Divider(color: p.line, height: 1),
        ],
      ),
    );
  }
}
