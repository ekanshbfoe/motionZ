import 'package:flutter/material.dart';

import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'drawing/drawing_overlay.dart';
import 'editor_chrome.dart';
import 'editor_controller.dart';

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
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Material(
      color: p.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              const SizedBox(width: 2),
              EditorIconButton(
                key: cancelKey,
                icon: Icons.close,
                tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
                onPressed: onCancel ?? onDone,
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mode.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MzType.display(14, color: p.text),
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
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton.icon(
                  key: doneKey,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    minimumSize: const Size(0, MzSize.compact),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: onDone,
                  icon: const Icon(Icons.check, size: MzSize.iconS),
                  label: Text(
                    context.l10n.done,
                    style: MzType.body(
                      size: 13,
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
    this.onNudgeEnd,
  });

  final bool editing;
  final VoidCallback? onUndoPoint;

  /// Moves the last point by a canvas-pixel delta (already scaled down for precision).
  final ValueChanged<Offset>? onNudge;

  /// A nudge is one undo step: this ends it when the finger lifts.
  final VoidCallback? onNudgeEnd;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.gesture, size: MzSize.iconM, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  editing ? l.penEditHint : l.penHint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
          const SizedBox(height: 8),
          Expanded(
            child: GestureDetector(
              key: const Key('precisionPad'),
              behavior: HitTestBehavior.opaque,
              onPanUpdate: onNudge == null
                  ? null
                  : (d) => onNudge!(d.delta / 4),
              onPanEnd: onNudgeEnd == null ? null : (_) => onNudgeEnd!(),
              child: Container(
                decoration: BoxDecoration(
                  color: p.card,
                  border: Border.all(color: p.line, width: 1.5),
                  borderRadius: const BorderRadius.all(MzRadius.l),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.touch_app,
                        size: MzSize.iconM,
                        color: p.accent,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l.precisionPad,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(size: 12, color: p.textMuted),
                        ),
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
    final l = context.l10n;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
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
              size: 28,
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
        ],
      ),
    );
  }
}

/// Text editing (P15): font, size, colour and alignment above a live text field; the canvas
/// updates as you type.
class TextPanel extends StatefulWidget {
  const TextPanel({
    super.key,
    required this.c,
    required this.id,
    this.onPickFont,
  });

  final EditorController c;
  final String id;
  final VoidCallback? onPickFont;

  @override
  State<TextPanel> createState() => _TextPanelState();
}

class _TextPanelState extends State<TextPanel> {
  late final _text = TextEditingController(
    text:
        widget.c.elements.where((e) => e.id == widget.id).firstOrNull?.text ??
        '',
  );

  late int _history = widget.c.history;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// After undo or redo the field shows the layer's text again; typing would otherwise send
  /// the undone text straight back.
  void _reloadAfterUndo() {
    if (widget.c.history == _history) return;
    _history = widget.c.history;
    final t =
        widget.c.elements.where((e) => e.id == widget.id).firstOrNull?.text ??
        '';
    if (t != _text.text) {
      _text.value = TextEditingValue(
        text: t,
        selection: TextSelection.collapsed(offset: t.length),
      );
    }
  }

  static const _aligns = ['left', 'center', 'right', 'justify'];

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = widget.c;
    _reloadAfterUndo();
    final props = c.propsOf(widget.id);
    final style = c.styleOf(widget.id) ?? const {};
    final family =
        (style['font'] as Map?)?['family'] as String? ?? l.defaultFont;
    final align = style['align'] as String? ?? 'left';
    final rgba = props?.fillRgba;
    final colour = rgba == null
        ? p.text
        : Color.from(alpha: 1, red: rgba[0], green: rgba[1], blue: rgba[2]);
    Widget box({
      required Widget child,
      VoidCallback? onTap,
      Key? key,
      double? width,
    }) => Material(
      color: p.card,
      borderRadius: const BorderRadius.all(MzRadius.m),
      child: InkWell(
        key: key,
        borderRadius: const BorderRadius.all(MzRadius.m),
        onTap: onTap,
        child: SizedBox(
          height: mzMinTouch,
          width: width,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Center(child: child),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: box(
                  key: const Key('textFont'),
                  onTap: widget.onPickFont,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          family,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            color: p.text,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Icon(Icons.expand_more, color: p.textMuted, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              box(
                key: const Key('textSize'),
                width: 64,
                onTap: props?.textSize == null
                    ? null
                    : () async {
                        final v = await showMzKeypad(
                          context,
                          label: l.textSize,
                          initial: props!.textSize!,
                          decimals: 0,
                          min: 4,
                          max: 2000,
                          step: 2,
                        );
                        if (v != null) {
                          await c.setProperty(widget.id, 'textSize', [
                            v,
                          ], gesture: false);
                        }
                      },
                child: Text(
                  '${props?.textSize?.round() ?? ''}',
                  style: MzType.body(color: p.text, weight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              box(
                key: const Key('textColour'),
                width: 52,
                onTap: rgba == null
                    ? null
                    : () async {
                        final picked = await showMzColorPicker(
                          context,
                          initial: colour,
                          title: l.textColour,
                        );
                        if (picked != null) {
                          await c.setProperty(widget.id, 'fillColor', [
                            picked.r,
                            picked.g,
                            picked.b,
                            picked.a,
                          ], gesture: false);
                        }
                      },
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: colour,
                    borderRadius: const BorderRadius.all(Radius.circular(6)),
                    border: Border.all(color: p.line),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              box(
                key: const Key('textAlignCycle'),
                width: 52,
                onTap: () => c.setStyle(widget.id, {
                  'align':
                      _aligns[(_aligns.indexOf(align) + 1) % _aligns.length],
                }),
                child: Icon(
                  switch (align) {
                    'center' => Icons.format_align_center,
                    'right' => Icons.format_align_right,
                    'justify' => Icons.format_align_justify,
                    _ => Icons.format_align_left,
                  },
                  color: p.text,
                  semanticLabel: l.alignment,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('textEditor'),
            controller: _text,
            autofocus: true,
            minLines: 1,
            maxLines: 3,
            cursorColor: p.accent,
            style: MzType.body(
              size: 15,
              color: p.text,
              weight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              filled: true,
              fillColor: p.card,
              enabledBorder: OutlineInputBorder(
                borderRadius: const BorderRadius.all(MzRadius.l),
                borderSide: BorderSide(color: p.accent, width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: const BorderRadius.all(MzRadius.l),
                borderSide: BorderSide(color: p.accent, width: 2),
              ),
            ),
            onChanged: (t) => c.setText(widget.id, t),
          ),
        ],
      ),
    );
  }
}
