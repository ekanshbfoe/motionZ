import 'package:flutter/material.dart';

import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../projects/project_actions.dart' show askName;
import 'editor_controller.dart';
import 'timeline/timeline_tools.dart' show showTimelineTips;

/// Select mode's panel (Editor v3): how many are ticked, Select all, the In time row (split or
/// cut at the playhead, line up starts or ends), the align row (to the selection or the
/// canvas), Distribute, Copy and Line up. Group, Duplicate and Delete stay in the layer
/// toolbar below.
class SelectionPanel extends StatefulWidget {
  const SelectionPanel({
    super.key,
    required this.c,
    required this.onClose,
    this.onSplitAll,
    this.onCut,
  });
  final EditorController c;
  final VoidCallback onClose;

  /// Split every ticked clip at the playhead (with its message).
  final VoidCallback? onSplitAll;

  /// Cut the ticked clips before (true) or after the playhead.
  final ValueChanged<bool>? onCut;

  static const height = 220.0;

  @override
  State<SelectionPanel> createState() => _SelectionPanelState();
}

class _SelectionPanelState extends State<SelectionPanel> {
  bool _toCanvas = false;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = widget.c;
    final n = c.selected.length;
    Widget align(String how, IconData icon, String tip) => IconButton(
      key: Key('align-$how'),
      tooltip: tip,
      onPressed: n == 0 ? null : () => c.align(how, toCanvas: _toCanvas),
      icon: Icon(icon, size: 22),
    );
    return Material(
      color: p.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('selectDone'),
                  tooltip: l.done,
                  onPressed: widget.onClose,
                  icon: Icon(Icons.close, color: p.text),
                ),
                Expanded(
                  child: Text(
                    l.selectedCount(n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 15,
                      weight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ),
                MzChip(
                  key: const Key('selectAll'),
                  label: l.selectAll,
                  onTap: c.selectAll,
                ),
              ],
            ),
            // In time: cuts at the playhead and lining clips up.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 4),
                    child: Text(
                      l.inTime.toUpperCase(),
                      style: MzType.body(
                        size: 10,
                        weight: FontWeight.w800,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('time-split'),
                    tooltip: l.splitAllHere,
                    onPressed: n == 0 ? null : widget.onSplitAll,
                    icon: const Icon(Icons.content_cut, size: 22),
                  ),
                  IconButton(
                    key: const Key('time-cutBefore'),
                    tooltip: l.cutBefore,
                    onPressed: n == 0 || widget.onCut == null
                        ? null
                        : () => widget.onCut!(true),
                    icon: const Icon(Icons.first_page, size: 22),
                  ),
                  IconButton(
                    key: const Key('time-cutAfter'),
                    tooltip: l.cutAfter,
                    onPressed: n == 0 || widget.onCut == null
                        ? null
                        : () => widget.onCut!(false),
                    icon: const Icon(Icons.last_page, size: 22),
                  ),
                  IconButton(
                    key: const Key('time-starts'),
                    tooltip: l.alignStarts,
                    onPressed: n < 2 ? null : () => c.alignTimes('start'),
                    icon: const Icon(Icons.align_horizontal_left, size: 22),
                  ),
                  IconButton(
                    key: const Key('time-ends'),
                    tooltip: l.alignEnds,
                    onPressed: n < 2 ? null : () => c.alignTimes('end'),
                    icon: const Icon(Icons.align_horizontal_right, size: 22),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  MzChip(
                    key: const Key('alignTo'),
                    label: _toCanvas ? l.alignToCanvas : l.alignToSelection,
                    icon: _toCanvas ? Icons.crop_portrait : Icons.select_all,
                    onTap: () => setState(() => _toCanvas = !_toCanvas),
                  ),
                  align('left', Icons.align_horizontal_left, l.alignLeft),
                  align(
                    'hcenter',
                    Icons.align_horizontal_center,
                    l.alignCentre,
                  ),
                  align('right', Icons.align_horizontal_right, l.alignRight),
                  align('top', Icons.align_vertical_top, l.alignTop),
                  align('vcenter', Icons.align_vertical_center, l.alignMiddle),
                  align('bottom', Icons.align_vertical_bottom, l.alignBottom),
                  IconButton(
                    key: const Key('distribute'),
                    tooltip: l.distribute,
                    onPressed: n < 3 ? null : c.distribute,
                    icon: const Icon(Icons.horizontal_distribute, size: 22),
                  ),
                  IconButton(
                    key: const Key('distributeV'),
                    tooltip: l.distributeVertically,
                    onPressed: n < 3
                        ? null
                        : () => c.distribute(vertical: true),
                    icon: const Icon(Icons.vertical_distribute, size: 22),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  MzChip(
                    key: const Key('selCopy'),
                    label: l.copyLayers,
                    icon: Icons.content_copy,
                    onTap: n == 0 ? null : c.copySelected,
                  ),
                  const SizedBox(width: 6),
                  MzChip(
                    key: const Key('lineUp'),
                    label: l.lineUp,
                    icon: Icons.schedule,
                    onTap: n < 2 ? null : c.lineUp,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The layers menu (top bar): select, copy and paste layers or their style, save as element.
Future<void> showLayersMenu(
  BuildContext context,
  EditorController c, {
  required VoidCallback onSelectMode,
}) async {
  final l = context.l10n;
  final sel = c.selected;
  final rows = <(String, IconData, String, String?, bool)>[
    ('menu-select', Icons.checklist, l.selectLayers, null, true),
    (
      'menu-selectAll',
      Icons.select_all,
      l.selectAll,
      l.layerCount(c.elements.length),
      c.elements.isNotEmpty,
    ),
    (
      'menu-copy',
      Icons.content_copy,
      l.copyLayers,
      l.withKeyframes,
      sel.isNotEmpty,
    ),
    (
      'menu-paste',
      Icons.content_paste,
      l.pasteLayers,
      l.atThePlayhead,
      EditorController.clipboard != null,
    ),
    (
      'menu-copyStyle',
      Icons.format_paint_outlined,
      l.copyStyle,
      null,
      c.single != null,
    ),
    (
      'menu-pasteStyle',
      Icons.format_color_fill,
      l.pasteStyle,
      l.pasteStyleHint,
      sel.isNotEmpty && EditorController.styleClipboard != null,
    ),
    ('menu-tips', Icons.lightbulb_outline, l.timelineTips, null, true),
    (
      'menu-element',
      Icons.widgets_outlined,
      l.saveAsElement,
      l.saveAsElementHint,
      sel.isNotEmpty,
    ),
  ];
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (s) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (key, icon, title, hint, on) in rows)
              ListTile(
                key: Key(key),
                enabled: on,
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
    ),
  );
  if (!context.mounted) return;
  switch (picked) {
    case 'menu-select':
      onSelectMode();
    case 'menu-selectAll':
      c.selectAll();
      onSelectMode();
    case 'menu-copy':
      await c.copySelected();
    case 'menu-paste':
      await c.paste();
    case 'menu-copyStyle':
      c.copyStyle();
    case 'menu-pasteStyle':
      await c.pasteStyle();
    case 'menu-tips':
      await showTimelineTips(context);
    case 'menu-element':
      final name = await askName(
        context,
        title: l.saveAsElement,
        initial: c.single?.name ?? l.newElement,
      );
      if (name == null || !context.mounted) return;
      final id = await c.saveSelectedAsElement(name);
      if (id != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.savedAsElement(name))));
      }
  }
}
