import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../tokens.dart';

/// A small upper-case section label with an optional caption on the right
/// ("RESOLUTION ··· 1080 × 1920").
class MzSectionLabel extends StatelessWidget {
  const MzSectionLabel(this.text, {super.key, this.caption, this.padding});

  final String text;
  final String? caption;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MzType.label(color: p.textMuted),
            ),
          ),
          // A long caption (German, large text) shares the row instead of crushing the label.
          if (caption != null)
            Expanded(
              child: Text(
                caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: MzType.body(
                  size: 12,
                  color: p.text,
                  weight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// [AnimatedSize] that just shows the child when motion is reduced: a zero-length
/// AnimatedSize re-dirties its own layout and trips Flutter's layout assert.
class MzAnimatedSize extends StatelessWidget {
  const MzAnimatedSize({
    super.key,
    required this.duration,
    required this.child,
    this.curve = Curves.linear,
    this.alignment = Alignment.center,
  });

  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = MzMotion.of(context, duration);
    if (d == Duration.zero) return child;
    return AnimatedSize(
      duration: d,
      curve: curve,
      alignment: alignment,
      child: child,
    );
  }
}

/// An on/off switch: orange track when on.
class MzToggle extends StatelessWidget {
  const MzToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox(
          width: mzMinTouch,
          height: mzMinTouch,
          child: Center(
            child: AnimatedContainer(
              duration: MzMotion.of(context, MzMotion.fast),
              width: 40,
              height: 24,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                color: value ? p.accent : p.raised,
                borderRadius: const BorderRadius.all(MzRadius.pill),
              ),
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: value ? p.onAccent : p.textMuted,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A settings-style row: icon, title (and a line under it), and a toggle, a value or a chevron.
class MzRow extends StatelessWidget {
  const MzRow({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.value,
    this.toggle,
    this.onToggle,
    this.onTap,
    this.selected = false,
  });

  /// The chosen one of a set (a language): a check mark, announced as selected.
  final bool selected;

  final String title;
  final IconData? icon;
  final String? subtitle;
  final String? value;

  /// Shows a [MzToggle] instead of a chevron.
  final bool? toggle;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    // One screen-reader item: the title, its line and the switch state together.
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: InkWell(
          onTap: toggle != null ? () => onToggle?.call(!toggle!) : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: mzMinTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: MzSize.iconM, color: p.textMuted),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            size: 14,
                            color: p.text,
                            weight: FontWeight.w600,
                          ),
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              subtitle!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.body(size: 12, color: p.textMuted),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.check, color: p.accent),
                    ),
                  if (value != null)
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          value!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(size: 12, color: p.textMuted),
                        ),
                      ),
                    ),
                  if (toggle != null)
                    MzToggle(value: toggle!, onChanged: onToggle)
                  else if (onTap != null && !selected)
                    Icon(
                      Icons.chevron_right,
                      size: MzSize.iconM,
                      color: p.textMuted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card that groups rows, with hairlines between them.
class MzGroup extends StatelessWidget {
  const MzGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return ClipRRect(
      borderRadius: const BorderRadius.all(MzRadius.l),
      child: ColoredBox(
        color: p.card,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: p.line),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// A square icon button on a card colour (36 dp drawn, 48 dp to tap).
class MzIconButton extends StatelessWidget {
  const MzIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.size = 36,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  /// Orange instead of the card colour.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: SizedBox(
            width: size < mzMinTouch ? mzMinTouch : size,
            height: size < mzMinTouch ? mzMinTouch : size,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: filled ? p.accent : p.card,
                  borderRadius: BorderRadius.all(Radius.circular(size * 0.32)),
                ),
                child: Icon(
                  icon,
                  size: (size * 0.55).clamp(16.0, 24.0),
                  color: filled
                      ? p.onAccent
                      : (onPressed == null ? p.textMuted : p.text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One swatch of an [MzSwatchRow].
class MzSwatch {
  const MzSwatch(this.color, {this.label});

  /// Null draws the transparent checkerboard.
  final Color? color;
  final String? label;
}

/// A row of colour circles; the picked one gets an orange ring. An optional last circle opens a
/// full colour picker.
class MzSwatchRow extends StatelessWidget {
  const MzSwatchRow({
    super.key,
    required this.swatches,
    required this.selected,
    required this.onPick,
    this.onCustom,
    this.size = MzSize.compact,
  });

  final List<MzSwatch> swatches;

  /// Index into [swatches], or null when the colour is a custom one.
  final int? selected;
  final ValueChanged<int> onPick;
  final VoidCallback? onCustom;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    Widget circle(int i) {
      final s = swatches[i];
      final on = i == selected;
      return Semantics(
        button: true,
        selected: on,
        label: s.label,
        child: GestureDetector(
          onTap: () => onPick(i),
          child: SizedBox(
            width: mzMinTouch,
            height: mzMinTouch,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: s.color,
                  border: s.color == p.background || s.color == null
                      ? Border.all(color: p.line, width: 1.5)
                      : null,
                  boxShadow: on
                      ? [
                          BoxShadow(color: p.surface, spreadRadius: 3),
                          BoxShadow(color: p.accent, spreadRadius: 5),
                        ]
                      : null,
                ),
                child: s.color == null
                    ? ClipOval(child: CustomPaint(painter: _Checker(p)))
                    : null,
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 2,
      runSpacing: 2,
      children: [
        for (var i = 0; i < swatches.length; i++) circle(i),
        if (onCustom != null)
          Semantics(
            button: true,
            label: context.l10n.colorCustom,
            child: GestureDetector(
              onTap: onCustom,
              child: SizedBox(
                width: mzMinTouch,
                height: mzMinTouch,
                child: Center(
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: p.line, width: 2),
                    ),
                    child: Icon(
                      Icons.colorize,
                      size: MzSize.iconS,
                      color: p.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The transparency checkerboard.
class _Checker extends CustomPainter {
  _Checker(this.p);
  final MzPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 6.0;
    final a = Paint()..color = p.raised;
    final b = Paint()..color = p.textMuted;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        final odd = ((x / cell).floor() + (y / cell).floor()).isOdd;
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), odd ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(_Checker old) => old.p != p;
}
