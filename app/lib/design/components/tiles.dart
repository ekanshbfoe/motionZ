import 'package:flutter/material.dart';

import '../tokens.dart';

/// A big rounded tile: an icon (or any picture) over a label, used by docks, format grids and
/// quick-start squares. Selected tiles are solid orange.
class MzTile extends StatelessWidget {
  const MzTile({
    super.key,
    required this.label,
    this.icon,
    this.picture,
    this.sublabel,
    this.badge,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.width,
    this.height = 72,
  });

  final String label;
  final IconData? icon;

  /// Drawn instead of [icon] (a frame shape, a thumbnail).
  final Widget? picture;
  final String? sublabel;

  /// A small count in the corner (effects on a layer).
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final fg = selected ? p.onAccent : p.text;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: MzMotion.of(context, MzMotion.fast),
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: selected ? p.accent : p.card,
            borderRadius: const BorderRadius.all(MzRadius.l),
          ),
          child: Stack(
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  // Large system font sizes shrink the content rather than overflow the tile.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        picture ?? Icon(icon, size: MzSize.iconL, color: fg),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: MzType.body(
                            size: 12,
                            color: fg,
                            weight: FontWeight.w800,
                          ),
                        ),
                        if (sublabel != null)
                          Text(
                            sublabel!,
                            maxLines: 1,
                            style: MzType.body(
                              size: 10,
                              color: selected ? p.onAccent : p.textMuted,
                              weight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? p.onAccent : p.accent,
                      borderRadius: const BorderRadius.all(MzRadius.pill),
                    ),
                    child: Text(
                      badge!,
                      style: MzType.body(
                        size: 10,
                        color: selected ? p.accent : p.onAccent,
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

/// The orange main-action button: New Project on Home, Create in the Build Sheet, Export. Its
/// label is display type; an optional line underneath says what it will do.
class MzSlabButton extends StatelessWidget {
  const MzSlabButton({
    super.key,
    required this.label,
    this.caption,
    this.icon = Icons.arrow_forward,
    this.height = MzSize.prominent,
    this.onTap,
    this.onLongPress,
    this.trailingDisc = false,
  });

  final String label;
  final String? caption;
  final IconData icon;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Puts the icon in a dark disc at the right (the Home slab) instead of after the label.
  final bool trailingDisc;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final enabled = onTap != null;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: trailingDisc
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Text(
          label.toUpperCase(),
          style: MzType.display(trailingDisc ? 22 : 16, color: p.onAccent),
        ),
        if (caption != null) ...[
          const SizedBox(height: 4),
          Text(
            caption!,
            style: MzType.body(
              size: 12,
              // Full strength: faded, it was about 2.6:1 on the orange.
              color: p.onAccent,
              weight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedOpacity(
          duration: MzMotion.of(context, MzMotion.fast),
          opacity: enabled ? 1 : 0.4,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.all(
                trailingDisc ? MzRadius.xl : MzRadius.l,
              ),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: trailingDisc
                ? Row(
                    children: [
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: text,
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.onAccent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(icon, size: MzSize.iconL, color: p.accent),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(fit: BoxFit.scaleDown, child: text),
                      ),
                      const SizedBox(width: 8),
                      Icon(icon, size: MzSize.iconM, color: p.onAccent),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
