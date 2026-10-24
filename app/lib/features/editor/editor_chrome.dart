import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import 'editor_controller.dart';
import 'timeline/timeline_layout.dart';

/// The editor's top bar (P15): ✕ back, the project's name, and the orange Export button.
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
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 60,
        child: Row(
          children: [
            IconButton(
              key: const Key('closeEditor'),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: onClose,
              icon: Icon(Icons.close, color: p.text),
            ),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.title(color: p.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Material(
                color: onExport == null ? p.raised : p.accent,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                child: InkWell(
                  key: const Key('export'),
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  onTap: onExport,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.ios_share, size: 20, color: p.onAccent),
                        const SizedBox(width: 6),
                        Text(
                          'Export',
                          style: MzType.body(
                            size: 14,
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
          ],
        ),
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
    final v = c.view;
    Widget btn(IconData icon, String tip, VoidCallback? onTap, {Key? key}) =>
        IconButton(
          key: key,
          tooltip: tip,
          constraints: const BoxConstraints.tightFor(
            width: mzMinTouch,
            height: mzMinTouch,
          ),
          padding: EdgeInsets.zero,
          onPressed: onTap,
          icon: Icon(icon, size: 22, color: onTap == null ? p.line : p.text),
        );
    // Zoom buttons only where they fit; the timeline also pinches to zoom.
    final roomy = MediaQuery.sizeOf(context).width >= 7 * mzMinTouch + 80;
    return Container(
      height: 52,
      color: p.surface,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          btn(
            Icons.undo,
            v?.undoLabel == null ? 'Undo' : 'Undo ${v!.undoLabel}',
            v?.undoLabel == null ? null : c.undo,
            key: const Key('undo'),
          ),
          btn(
            Icons.redo,
            'Redo',
            v?.redoLabel == null ? null : c.redo,
            key: const Key('redo'),
          ),
          const Spacer(),
          btn(Icons.chevron_left, 'Previous frame', () => c.stepFrames(-1)),
          Semantics(
            button: true,
            label: c.playing ? 'Pause' : 'Play',
            child: GestureDetector(
              key: const Key('play'),
              onTap: c.togglePlay,
              child: Container(
                width: mzMinTouch,
                height: mzMinTouch,
                decoration: BoxDecoration(
                  color: p.text,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  c.playing ? Icons.pause : Icons.play_arrow,
                  size: 30,
                  color: p.background,
                ),
              ),
            ),
          ),
          btn(Icons.chevron_right, 'Next frame', () => c.stepFrames(1)),
          const Spacer(),
          Text(
            formatTime(c.playheadMs),
            key: const Key('timecode'),
            style: MzType.mono(size: 12, color: p.textMuted),
          ),
          if (roomy) ...[
            btn(Icons.zoom_out, 'Zoom out', () => c.zoom(1 / 1.4)),
            btn(Icons.zoom_in, 'Zoom in', () => c.zoom(1.4)),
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
