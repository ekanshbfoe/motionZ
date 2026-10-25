import 'package:flutter/material.dart';

import '../tokens.dart';

/// One option of an [MzSegmented].
class MzSegment<T> {
  const MzSegment(this.value, this.label, {this.icon, this.count, this.key});
  final T value;
  final String label;
  final IconData? icon;

  /// A small number after the label ("Projects 12").
  final int? count;
  final Key? key;
}

/// Segmented pills: one tap picks an option; the picked one is a solid orange pill (ADR-0021).
class MzSegmented<T> extends StatelessWidget {
  const MzSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.height = MzSize.regular,
    this.dense = false,
  });

  final List<MzSegment<T>> segments;
  final T? selected;
  final ValueChanged<T>? onChanged;
  final double height;

  /// Smaller type for long rows (five frame rates).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    // The bar is drawn [height] tall; each pill's tap area is the full 48 dp row around it.
    final tap = height < mzMinTouch ? mzMinTouch : height;
    return SizedBox(
      height: tap,
      child: Stack(
        children: [
          Positioned.fill(
            top: (tap - height) / 2,
            bottom: (tap - height) / 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: const BorderRadius.all(MzRadius.pill),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                for (final s in segments)
                  Expanded(
                    child: _Pill(
                      key: s.key,
                      segment: s,
                      on: s.value == selected,
                      height: height - 8,
                      dense: dense,
                      onTap: onChanged == null
                          ? null
                          : () => onChanged!(s.value),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill<T> extends StatelessWidget {
  const _Pill({
    super.key,
    required this.segment,
    required this.on,
    required this.height,
    required this.dense,
    required this.onTap,
  });

  final MzSegment<T> segment;
  final bool on;
  final double height;
  final bool dense;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final fg = on ? p.onAccent : (onTap == null ? p.textMuted : p.text);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: MzMotion.of(context, MzMotion.fast),
            height: height,
            constraints: BoxConstraints(minHeight: height),
            decoration: BoxDecoration(
              color: on ? p.accent : Colors.transparent,
              borderRadius: const BorderRadius.all(MzRadius.pill),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (segment.icon != null) ...[
                  Icon(segment.icon, size: MzSize.iconS, color: fg),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    segment.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: dense ? 11 : 12,
                      color: fg,
                      weight: on ? FontWeight.w900 : FontWeight.w700,
                    ),
                  ),
                ),
                if (segment.count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: on ? p.onAccent : p.raised,
                      borderRadius: const BorderRadius.all(MzRadius.pill),
                    ),
                    child: Text(
                      '${segment.count}',
                      style: MzType.body(
                        size: 11,
                        color: on ? p.accent : p.text,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill chip: an option in a scrolling row, a group, a filter. `dashed` draws the "+ New…"
/// kind that adds something.
class MzChip extends StatelessWidget {
  const MzChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.dashed = false,
    this.onTap,
    this.onLongPress,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool dashed;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final fg = selected ? p.onAccent : (dashed ? p.accentText : p.text);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        // The chip is 32 tall; the tap area keeps the 48 dp minimum.
        child: SizedBox(
          height: mzMinTouch,
          child: Center(widthFactor: 1, child: _chip(context, p, fg)),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, MzPalette p, Color fg) =>
      AnimatedContainer(
        duration: MzMotion.of(context, MzMotion.fast),
        height: MzSize.compact,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? p.accent : (dashed ? null : p.card),
          border: dashed ? Border.all(color: p.line, width: 1.5) : null,
          borderRadius: const BorderRadius.all(MzRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: MzSize.iconS, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              maxLines: 1,
              style: MzType.body(
                size: 12,
                color: fg,
                weight: selected ? FontWeight.w900 : FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}
