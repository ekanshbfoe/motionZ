import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'editor_controller.dart';
import 'timeline/timeline_layout.dart';

/// The editor's top bar (P15): ✕ back, the project's name, and the orange Export button. It is
/// 48 tall with 44 dp tap areas, so the canvas gets the room.
class EditorTopBar extends StatelessWidget implements PreferredSizeWidget {
  const EditorTopBar({
    super.key,
    required this.title,
    required this.onClose,
    required this.onExport,
  });

  final String title;
  final VoidCallback onClose;
  final VoidCallback? onExport;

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
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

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
        color: onPressed == null ? p.line : p.text,
      ),
    );
  }
}

/// Undo, redo, frame steps around a big Play, the timecode and timeline zoom.
class EditorTransport extends StatelessWidget {
  const EditorTransport({super.key, required this.c});
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final v = c.view;
    Widget btn(IconData icon, String tip, VoidCallback? onTap, {Key? key}) =>
        EditorIconButton(key: key, icon: icon, tooltip: tip, onPressed: onTap);
    // Zoom buttons only where they fit; the timeline also pinches to zoom.
    final roomy = MediaQuery.sizeOf(context).width >= 7 * mzEditorTouch + 112;
    return Container(
      height: mzEditorTouch,
      color: p.surface,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          btn(
            Icons.undo,
            v?.undoLabel == null ? l.undo : l.undoNamed(v!.undoLabel!),
            v?.undoLabel == null ? null : c.undo,
            key: const Key('undo'),
          ),
          btn(
            Icons.redo,
            l.redo,
            v?.redoLabel == null ? null : c.redo,
            key: const Key('redo'),
          ),
          const Spacer(),
          btn(Icons.chevron_left, l.previousFrame, () => c.stepFrames(-1)),
          Semantics(
            button: true,
            label: c.playing ? l.pause : l.play,
            child: GestureDetector(
              key: const Key('play'),
              onTap: c.togglePlay,
              behavior: HitTestBehavior.opaque,
              child: MzTapTarget(
                size: mzEditorTouch,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: p.text,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    c.playing ? Icons.pause : Icons.play_arrow,
                    size: MzSize.iconL,
                    color: p.background,
                  ),
                ),
              ),
            ),
          ),
          btn(Icons.chevron_right, l.nextFrame, () => c.stepFrames(1)),
          const Spacer(),
          Text(
            formatTime(c.playheadMs),
            key: const Key('timecode'),
            style: MzType.mono(size: 11, color: p.textMuted),
          ),
          if (roomy) ...[
            btn(Icons.zoom_out, l.zoomOut, () => c.zoom(1 / 1.4)),
            btn(Icons.zoom_in, l.zoomIn, () => c.zoom(1.4)),
          ] else
            const SizedBox(width: 8),
        ],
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
