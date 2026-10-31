import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../projects/project_actions.dart' show askName;
import '../editor_controller.dart';
import 'timeline_layout.dart';

/// The icon for a layer kind in the timeline's header column.
IconData kindIcon(String kind) => switch (kind) {
  'media' => Icons.movie_outlined,
  'audio' => Icons.music_note_outlined,
  'text' => Icons.title,
  'shape' => Icons.category_outlined,
  'group' => Icons.folder_outlined,
  'drawing' => Icons.brush_outlined,
  'path' => Icons.gesture,
  'camera' => Icons.videocam_outlined,
  'null' => Icons.crop_free,
  'adjustment' => Icons.tune,
  _ => Icons.layers_outlined,
};

/// The timeline's left column (Editor v3): one header per row, top layer first, under a
/// button that shows or hides the names. Compact, a header is the kind (drag it up or down to
/// reorder, tap to select, long-press for Rename / Duplicate / Delete) and an eye. With names
/// it adds a grip and the name, and the timecode sits over it.
class TimelineHeaders extends StatefulWidget {
  const TimelineHeaders({
    super.key,
    required this.controller,
    required this.layout,
    required this.onScroll,
    required this.onLiftStart,
    required this.onLiftMove,
    required this.onLiftEnd,
    this.selecting = false,
    this.liftRow,
    this.liftDy = 0,
    this.liftTarget,
  });
  final EditorController controller;

  /// Select mode: a tick box instead of the grip; a tap ticks or unticks the row.
  final bool selecting;
  final TimelineLayout layout;

  /// Rows dragged up or down by `dy` on the column (not on a grip).
  final ValueChanged<double> onScroll;

  /// The row held and slid up or down (the timeline owns the drag, so a row can be lifted
  /// from either side): where it is, and where it would land.
  final int? liftRow;
  final double liftDy;
  final int? liftTarget;
  final ValueChanged<int> onLiftStart;
  final ValueChanged<double> onLiftMove;
  final VoidCallback onLiftEnd;

  @override
  State<TimelineHeaders> createState() => _TimelineHeadersState();
}

class _TimelineHeadersState extends State<TimelineHeaders> {
  /// A long-press on a header that slid past [_pressSlop]: it lifts the row.
  bool _pressLift = false;
  double _pressDy = 0;
  static const _pressSlop = 6.0;

  EditorController get c => widget.controller;

  Future<void> _menu(ElementInfo e) async {
    c.select([e.id]);
    HapticFeedback.mediumImpact();
    final l = context.l10n;
    final p = MzPalette.of(context);
    Widget row(
      String key,
      IconData icon,
      String title, {
      bool danger = false,
    }) => ListTile(
      key: Key('layer-$key'),
      leading: Icon(icon, color: danger ? p.danger : null),
      title: Text(
        title,
        style: MzType.body(
          size: 15,
          weight: FontWeight.w600,
          color: danger ? p.danger : null,
        ),
      ),
      onTap: () => Navigator.pop(context, key),
    );
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                e.name,
                style: MzType.title(color: MzPalette.of(s).text),
              ),
            ),
            row('rename', Icons.drive_file_rename_outline, l.rename),
            row('duplicate', Icons.copy_all_outlined, l.duplicate),
            row('delete', Icons.delete_outline, l.delete, danger: true),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'rename':
        final name = await askName(
          context,
          title: l.renameLayer,
          initial: e.name,
        );
        if (name != null) await c.renameLayer(e.id, name);
      case 'duplicate':
        await c.duplicateSelected();
      case 'delete':
        await c.deleteSelected();
    }
  }

  Widget _timecode(MzPalette p) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: formatTimecode(c.playheadMs, c.fps),
          style: MzType.mono(size: 11, color: p.text),
        ),
        TextSpan(
          text: ' / ${formatTimecode(c.durationMs, c.fps, frames: false)}',
          style: MzType.mono(size: 11, color: p.textMuted),
        ),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.clip,
  );

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = widget.layout;
    final rows = l.rows;
    // Row tops inside the area under the ruler.
    double top(int r) => l.rowTop(r) - TimelineLayout.rulerHeight;
    Widget header(int r) {
      final e = rows[r];
      final lifted = r == widget.liftRow;
      final from = widget.liftRow, to = widget.liftTarget ?? widget.liftRow;
      return Positioned(
        key: ValueKey(e.id),
        left: 0,
        right: 0,
        top:
            top(r) +
            (lifted
                ? widget.liftDy
                : from != null && to != null
                ? TimelineLayout.gapShift(r, from, to)
                : 0),
        height: TimelineLayout.rowHeight,
        child: _HeaderRow(
          element: e,
          lifted: lifted,
          wide: c.timelineNames,
          selecting: widget.selecting,
          onTap: () {
            widget.selecting ? c.toggleSelected(e.id) : c.select([e.id]);
            HapticFeedback.selectionClick();
          },
          // Hold and slide lifts the row; hold and let go opens the menu.
          onPressMove: (d) {
            final dy = d.offsetFromOrigin.dy;
            if (!_pressLift) {
              if (dy.abs() < _pressSlop) return;
              _pressLift = true;
              _pressDy = 0;
              widget.onLiftStart(r);
            }
            widget.onLiftMove(dy - _pressDy);
            _pressDy = dy;
          },
          onPressEnd: () {
            if (!_pressLift) {
              _menu(e);
              return;
            }
            _pressLift = false;
            widget.onLiftEnd();
          },
          // Hides or shows every piece on the row.
          onEye: () async {
            for (final x in l.lanes[r]) {
              await c.setHidden(x.id, !e.hidden);
            }
          },
          onDragStart: () => widget.onLiftStart(r),
          onDragUpdate: (d) => widget.onLiftMove(d.delta.dy),
          onDragEnd: widget.onLiftEnd,
        ),
      );
    }

    final lifted = widget.liftRow ?? -1;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (d) => widget.onScroll(d.delta.dy),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.background,
          border: Border(right: BorderSide(color: p.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: TimelineLayout.rulerHeight,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.line)),
              ),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: c.timelineNames
                        ? context.l10n.timelineHideNames
                        : context.l10n.timelineShowNames,
                    child: InkWell(
                      key: const Key('timelineNames'),
                      onTap: c.toggleTimelineNames,
                      child: SizedBox(
                        width: 48,
                        height: TimelineLayout.rulerHeight,
                        child: Icon(
                          c.timelineNames
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                          size: 18,
                          color: p.textMuted,
                        ),
                      ),
                    ),
                  ),
                  if (c.timelineNames) Expanded(child: _timecode(p)),
                ],
              ),
            ),
            Expanded(
              child: ClipRect(
                child: Stack(
                  children: [
                    for (var r = 0; r < rows.length; r++)
                      if (r != lifted) header(r),
                    if (rows.isNotEmpty && c.timelineNames)
                      Positioned(
                        left: 12,
                        right: 8,
                        top: top(rows.length) + 8,
                        child: Text(
                          context.l10n.layersNewOnTop,
                          maxLines: 2,
                          style: MzType.body(size: 11, color: p.textMuted),
                        ),
                      ),
                    if (lifted >= 0 && lifted < rows.length) header(lifted),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A lifted header: the left end of the row's grey band, outlined in the accent.
ShapeBorder _liftShape(MzPalette p) => RoundedRectangleBorder(
  borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
  side: BorderSide(color: p.accent, width: 2.5),
);

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.element,
    required this.lifted,
    this.wide = true,
    this.selecting = false,
    required this.onTap,
    required this.onPressMove,
    required this.onPressEnd,
    required this.onEye,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });
  final ElementInfo element;
  final bool lifted;

  /// With the grip and the name; compact, the kind icon is the grip.
  final bool wide;
  final bool selecting;
  final VoidCallback onTap;
  final GestureLongPressMoveUpdateCallback onPressMove;
  final VoidCallback onPressEnd;
  final VoidCallback onEye;
  final VoidCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final e = element;
    final dim = e.hidden ? 0.4 : 1.0;
    final name = e.text?.isNotEmpty == true ? e.text! : e.name;
    final eye = SizedBox(
      width: wide ? 36 : 28,
      height: TimelineLayout.rowHeight,
      child: IconButton(
        key: Key('layerEye-${e.id}'),
        padding: EdgeInsets.zero,
        tooltip: e.hidden ? l.layerShow : l.layerHide,
        iconSize: 18,
        color: e.hidden ? p.textMuted : p.text,
        icon: Icon(
          e.hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
        onPressed: onEye,
      ),
    );
    if (!wide) {
      // Compact: the kind chip is the row's handle. Drag it up or down to reorder, tap it to
      // select, long-press it for the menu; in select mode it is a tick box.
      final kind = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: MzColors.clip(e.kind).withValues(alpha: e.hidden ? 0.4 : 1),
          borderRadius: const BorderRadius.all(MzRadius.s),
        ),
        child: Icon(kindIcon(e.kind), size: 15, color: MzColors.onImage),
      );
      final tick = Icon(
        e.selected ? Icons.check_box : Icons.check_box_outline_blank,
        size: 22,
        color: e.selected ? p.accent : p.textMuted,
      );
      return Material(
        color: lifted
            ? p.raised
            : e.selected
            ? p.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        elevation: lifted ? 6 : 0,
        shape: lifted ? _liftShape(p) : null,
        child: Row(
          children: [
            Container(
              width: 3,
              color: e.selected ? p.accent : Colors.transparent,
            ),
            Expanded(
              child: GestureDetector(
                key: Key(selecting ? 'layerTick-${e.id}' : 'layerGrip-${e.id}'),
                behavior: HitTestBehavior.opaque,
                onVerticalDragStart: selecting ? null : (_) => onDragStart(),
                onVerticalDragUpdate: selecting ? null : onDragUpdate,
                onVerticalDragEnd: selecting ? null : (_) => onDragEnd(),
                onVerticalDragCancel: selecting ? null : onDragEnd,
                child: GestureDetector(
                  key: Key('layerName-${e.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  onLongPressMoveUpdate: selecting ? null : onPressMove,
                  onLongPressEnd: selecting ? null : (_) => onPressEnd(),
                  child: Semantics(
                    label: name,
                    hint: selecting ? null : l.layerReorder,
                    checked: selecting ? e.selected : null,
                    selected: e.selected,
                    child: SizedBox(
                      height: TimelineLayout.rowHeight,
                      child: Center(child: selecting ? tick : kind),
                    ),
                  ),
                ),
              ),
            ),
            eye,
          ],
        ),
      );
    }
    return Material(
      color: lifted
          ? p.raised
          : e.selected
          ? p.accent.withValues(alpha: 0.14)
          : Colors.transparent,
      elevation: lifted ? 6 : 0,
      shape: lifted ? _liftShape(p) : null,
      child: Row(
        children: [
          // The selected row's accent bar.
          Container(
            width: 3,
            color: e.selected ? p.accent : Colors.transparent,
          ),
          if (selecting)
            GestureDetector(
              key: Key('layerTick-${e.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Semantics(
                checked: e.selected,
                label: name,
                child: SizedBox(
                  width: 24,
                  height: TimelineLayout.rowHeight,
                  child: Icon(
                    e.selected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 20,
                    color: e.selected ? p.accent : p.textMuted,
                  ),
                ),
              ),
            )
          else
            GestureDetector(
              key: Key('layerGrip-${e.id}'),
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: (_) => onDragStart(),
              onVerticalDragUpdate: onDragUpdate,
              onVerticalDragEnd: (_) => onDragEnd(),
              onVerticalDragCancel: onDragEnd,
              child: Semantics(
                label: l.layerReorder,
                child: SizedBox(
                  width: 24,
                  height: TimelineLayout.rowHeight,
                  child: Icon(
                    Icons.drag_indicator,
                    size: 18,
                    color: p.textMuted,
                  ),
                ),
              ),
            ),
          Expanded(
            child: GestureDetector(
              key: Key('layerName-${e.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onLongPressMoveUpdate: onPressMove,
              onLongPressEnd: (_) => onPressEnd(),
              child: Opacity(
                opacity: dim,
                child: Row(
                  children: [
                    Icon(
                      kindIcon(e.kind),
                      size: 16,
                      color: MzColors.clip(e.kind),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.body(
                          size: 13,
                          weight: e.selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          eye,
        ],
      ),
    );
  }
}
