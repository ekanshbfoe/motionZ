import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';

/// The editor's top bar (P15): ✕ back, the project's name, and the orange Export button. It is
/// 48 tall with 44 dp tap areas, so the canvas gets the room.
class EditorTopBar extends StatelessWidget implements PreferredSizeWidget {
  const EditorTopBar({
    super.key,
    required this.title,
    required this.onClose,
    required this.onExport,
    this.onSettings,
    this.onLayers,
  });

  final String title;
  final VoidCallback onClose;
  final VoidCallback? onExport;

  /// Opens Project settings.
  final VoidCallback? onSettings;

  /// Opens the layers menu.
  final VoidCallback? onLayers;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: 2),
            EditorIconButton(
              key: const Key('closeEditor'),
              icon: Icons.close,
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: onClose,
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.title(size: 15, color: p.text),
              ),
            ),
            if (onLayers != null)
              EditorIconButton(
                key: const Key('layersMenu'),
                icon: Icons.layers_outlined,
                tooltip: context.l10n.layersMenu,
                onPressed: onLayers,
              ),
            if (onSettings != null)
              EditorIconButton(
                key: const Key('projectSettings'),
                icon: Icons.tune,
                tooltip: context.l10n.psTitle,
                onPressed: onSettings,
              ),
            Semantics(
              button: true,
              enabled: onExport != null,
              child: GestureDetector(
                key: const Key('export'),
                behavior: HitTestBehavior.opaque,
                onTap: onExport,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: MzTapTarget(
                    size: mzEditorTouch,
                    child: Container(
                      height: MzSize.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: onExport == null ? p.raised : p.accent,
                        borderRadius: const BorderRadius.all(MzRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.ios_share,
                            size: MzSize.iconS,
                            color: p.onAccent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.export,
                            style: MzType.body(
                              size: 13,
                              color: p.onAccent,
                              weight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain icon button for the editor's bars: a 44 dp tap area around a 20 dp icon.
class EditorIconButton extends StatelessWidget {
  const EditorIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// The icon's colour when enabled (the text colour by default).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints.tightFor(
        width: mzEditorTouch,
        height: mzEditorTouch,
      ),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(
        icon,
        size: MzSize.iconM,
        color: onPressed == null ? p.line : (color ?? p.text),
      ),
    );
  }
}

/// A small helper so dock headers can show a layer's kind colour.
class KindDot extends StatelessWidget {
  const KindDot(this.kind, {super.key});
  final String kind;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: MzColors.clip(kind),
      borderRadius: const BorderRadius.all(Radius.circular(3)),
    ),
  );
}
