import 'package:flutter/material.dart';

import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';

/// The quick bar over the timeline while one clip is picked (Editor v3): Split (long-press for
/// more ways to cut), Cut before, Cut after, Speed or Volume, Duplicate, Delete.
class QuickBar extends StatelessWidget {
  const QuickBar({
    super.key,
    required this.c,
    required this.onSplit,
    required this.onSplitMenu,
    required this.onCut,
    this.onSpeed,
  });
  final EditorController c;
  final VoidCallback onSplit;
  final VoidCallback onSplitMenu;

  /// Cut before (true) or after (false) the playhead.
  final ValueChanged<bool> onCut;

  /// Opens the Speed (media) or Volume (audio) page; null for other kinds.
  final VoidCallback? onSpeed;

  static const height = 60.0;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final e = c.single;
    final inside = e != null && c.playheadIn(e);
    Widget item(
      String key,
      IconData icon,
      String label,
      VoidCallback? onTap, {
      VoidCallback? onLongPress,
      Color? color,
      bool dim = false,
    }) => Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          key: Key(key),
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: const BorderRadius.all(MzRadius.m),
          child: SizedBox(
            height: height - 8,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: dim ? p.textMuted : color ?? p.text,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(
                    size: 10,
                    weight: FontWeight.w700,
                    color: dim ? p.textMuted : color ?? p.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          // Greyed while the playhead is off the clip; a tap then says why.
          item(
            'quick-split',
            Icons.content_cut,
            l.split,
            onSplit,
            onLongPress: onSplitMenu,
            color: p.accent,
            dim: !inside,
          ),
          item(
            'quick-cutBefore',
            Icons.first_page,
            l.cutBefore,
            () => onCut(true),
            dim: !inside,
          ),
          item(
            'quick-cutAfter',
            Icons.last_page,
            l.cutAfter,
            () => onCut(false),
            dim: !inside,
          ),
          if (onSpeed != null)
            item(
              'quick-speed',
              e?.kind == 'audio' ? Icons.volume_up : Icons.speed,
              e?.kind == 'audio' ? l.propVolume : l.propSpeed,
              onSpeed,
            ),
          item(
            'quick-duplicate',
            Icons.copy_all_outlined,
            l.duplicate,
            c.duplicateSelected,
          ),
          item(
            'quick-delete',
            Icons.delete_outline,
            l.delete,
            c.deleteSelected,
            color: p.danger,
          ),
        ],
      ),
    );
  }
}

/// Long-press on Split: split this clip, every layer at the playhead, or cut either side.
Future<String?> showSplitMenu(BuildContext context) {
  final l = context.l10n;
  final rows = [
    ('split-this', Icons.content_cut, l.splitThis, null),
    ('split-all', Icons.vertical_split_outlined, l.splitEveryLayer, null),
    ('split-before', Icons.first_page, l.cutBefore, l.cutBeforeHint),
    ('split-after', Icons.last_page, l.cutAfter, l.cutAfterHint),
  ];
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (s) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (key, icon, title, hint) in rows)
            ListTile(
              key: Key(key),
              leading: Icon(icon),
              title: Text(title),
              subtitle: hint == null
                  ? null
                  : Text(
                      hint,
                      style: MzType.body(
                        size: 11,
                        color: MzPalette.of(s).textMuted,
                      ),
                    ),
              onTap: () => Navigator.pop(s, key),
            ),
        ],
      ),
    ),
  );
}

/// How the timeline moves: one rule per gesture.
Future<void> showTimelineTips(BuildContext context) {
  final l = context.l10n;
  final rules = [
    (Icons.touch_app_outlined, l.tipTap, l.tipTapBody),
    (Icons.swipe, l.tipSlide, l.tipSlideBody),
    (Icons.pan_tool_outlined, l.tipScroll, l.tipScrollBody),
    (Icons.back_hand_outlined, l.tipHold, l.tipHoldBody),
    (Icons.library_add_check_outlined, l.tipSelect, l.tipSelectBody),
    (Icons.chevron_left, l.tipTrim, l.tipTrimBody),
    (Icons.content_cut, l.tipSplit, l.tipSplitBody),
    (Icons.pinch_outlined, l.tipPinch, l.tipPinchBody),
    (Icons.drag_indicator, l.tipRow, l.tipRowBody),
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (s) {
      final p = MzPalette.of(s);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(s).height * 0.85,
          ),
          child: ListView(
            key: const Key('timelineTips'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(l.tipsTitle, style: MzType.title(color: p.text)),
              const SizedBox(height: 8),
              for (final (icon, title, body) in rules)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: p.card,
                          borderRadius: const BorderRadius.all(MzRadius.m),
                        ),
                        child: Icon(icon, color: p.accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: MzType.body(
                                size: 14,
                                weight: FontWeight.w800,
                                color: p.text,
                              ),
                            ),
                            Text(
                              body,
                              style: MzType.body(size: 12, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('tipsDone'),
                onPressed: () => Navigator.pop(s),
                child: Text(l.gotIt),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// A one-time card under the timeline's rows pointing at the tips.
class TipsCard extends StatelessWidget {
  const TipsCard({super.key, required this.onShow, required this.onClose});
  final VoidCallback onShow;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Material(
      key: const Key('tipsCard'),
      color: p.card,
      borderRadius: const BorderRadius.all(MzRadius.m),
      child: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(
          children: [
            Icon(Icons.lightbulb_outline, size: 18, color: p.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.tipsCard,
                maxLines: 2,
                style: MzType.body(
                  size: 12,
                  weight: FontWeight.w700,
                  color: p.text,
                ),
              ),
            ),
            TextButton(
              key: const Key('tipsShow'),
              onPressed: onShow,
              child: Text(l.tipsShow),
            ),
            IconButton(
              key: const Key('tipsClose'),
              tooltip: l.cancel,
              onPressed: onClose,
              icon: Icon(Icons.close, size: 18, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
