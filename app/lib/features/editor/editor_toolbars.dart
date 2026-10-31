import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'dock.dart';
import 'layer_sheet.dart';
import 'editor_chrome.dart';
import 'editor_controller.dart';

/// The bottom toolbar's height (Editor v3), above the system inset.
const editorToolbarHeight = 72.0;

/// Undo and redo | previous keyframe, Play, next keyframe | add keyframe and loop: always under
/// the preview (Editor v3).
class EditorControlBar extends StatelessWidget {
  const EditorControlBar({super.key, required this.c});
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final v = c.view;
    final e = c.single;
    final keyed = e != null && c.keyedHere(e.id);
    Widget btn(
      IconData icon,
      String tip,
      VoidCallback? onTap, {
      Key? key,
      Color? color,
    }) => EditorIconButton(
      key: key,
      icon: icon,
      tooltip: tip,
      onPressed: onTap,
      color: color,
    );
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
          btn(
            Icons.skip_previous_outlined,
            l.previousKeyframe,
            c.keyframeNear(-1) == null ? null : () => c.stepKeyframe(-1),
            key: const Key('prevKey'),
          ),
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
          btn(
            Icons.skip_next_outlined,
            l.nextKeyframe,
            c.keyframeNear(1) == null ? null : () => c.stepKeyframe(1),
            key: const Key('nextKey'),
          ),
          const Spacer(),
          btn(
            keyed ? Icons.diamond : Icons.diamond_outlined,
            keyed ? l.removeKeyframe : l.addKeyframe,
            e == null ? null : () => c.toggleKeyHere(e.id),
            key: const Key('addKey'),
            color: keyed ? MzColors.keyframe : null,
          ),
          btn(
            c.loop ? Icons.repeat_on_outlined : Icons.repeat,
            c.loop ? l.loopOn : l.loopOff,
            c.toggleLoop,
            key: const Key('loop'),
            color: c.loop ? p.accent : null,
          ),
        ],
      ),
    );
  }
}

/// A labelled toolbar button: icon over a short label, 64 wide and the toolbar's height.
class ToolbarButton extends StatelessWidget {
  const ToolbarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.danger = false,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;
  final bool danger;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final color = danger
        ? p.danger
        : accent
        ? p.accent
        : p.text;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(MzRadius.m),
        child: SizedBox(
          width: 64,
          height: editorToolbarHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: badge != null,
                label: badge == null ? null : Text(badge!),
                backgroundColor: p.accent,
                child: Icon(icon, size: 24, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(
                  size: 11,
                  weight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A scrolling row of [ToolbarButton]s that fades out at the right edge when there is more.
class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.scrollKey,
    required this.children,
    this.leading,
  });
  final Key scrollKey;
  final List<Widget> children;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Row(
      children: [
        ?leading,
        if (leading != null) Container(width: 1, height: 40, color: p.line),
        Expanded(
          child: ShaderMask(
            shaderCallback: (r) => LinearGradient(
              colors: [p.text, p.text, p.text.withValues(alpha: 0)],
              stops: const [0, 0.88, 1],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: SingleChildScrollView(
              key: scrollKey,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 4, right: 24),
              child: Row(children: children),
            ),
          ),
        ),
      ],
    );
  }
}

/// Nothing selected: the ways to add a layer, with the rarer ones under More (Editor v3).
class AddToolbar extends StatelessWidget {
  const AddToolbar({super.key, required this.c, required this.actions});
  final EditorController c;
  final AddActions actions;

  Future<void> _more(BuildContext context) async {
    final l = context.l10n;
    final rows = [
      ('add-elements', Icons.widgets_outlined, l.addElements, actions.elements),
      ('add-camera', Icons.videocam_outlined, l.addCamera, c.addCamera),
      ('add-null', Icons.filter_center_focus, l.addNull, c.addNull),
      ('add-adjustment', Icons.tune, l.addAdjustment, c.addAdjustment),
    ];
    final picked = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      builder: (s) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (key, icon, label, onTap) in rows)
              ListTile(
                key: Key(key),
                leading: Icon(icon),
                title: Text(
                  label,
                  style: MzType.body(size: 15, weight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(s, onTap),
              ),
          ],
        ),
      ),
    );
    picked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _ToolRow(
      scrollKey: const Key('addDock'),
      children: [
        for (final (key, icon, label, onTap) in [
          ('add-media', Icons.perm_media_outlined, l.addMedia, actions.media),
          ('add-text', Icons.title, l.addText, actions.text),
          ('add-shape', Icons.category_outlined, l.addShape, actions.shape),
          ('add-audio', Icons.graphic_eq, l.addAudio, actions.audio),
          ('add-drawing', Icons.brush_outlined, l.addDraw, actions.draw),
          ('add-pen', Icons.gesture, l.addPen, actions.pen),
          ('add-more', Icons.more_horiz, l.more, () => _more(context)),
        ])
          ToolbarButton(key: Key(key), icon: icon, label: label, onTap: onTap),
      ],
    );
  }
}

/// A layer (or several) selected: Done, the property panels, then the layer's actions
/// (Editor v3). Two levels only: a tool opens a panel, Done goes back.
class LayerToolbar extends StatelessWidget {
  const LayerToolbar({
    super.key,
    required this.c,
    required this.onOpenPage,
    this.onDraw,
    this.onEditPath,
    this.onChangeShape,
    this.onSplit,
    this.onGroup,
  });

  final EditorController c;
  final ValueChanged<String> onOpenPage;

  /// Split with its messages; [EditorController.splitSelected] when null.
  final VoidCallback? onSplit;

  /// Group, then leave select mode; [EditorController.groupSelected] when null.
  final VoidCallback? onGroup;
  final VoidCallback? onDraw;
  final VoidCallback? onEditPath;

  /// Shape layers: pick another shape for it.
  final VoidCallback? onChangeShape;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final sel = c.selected;
    final e = c.single;
    final effects = e == null ? 0 : c.effectsOf(e.id).length;
    Widget tool(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool danger = false,
      String? badge,
    }) => ToolbarButton(
      key: Key(key),
      icon: icon,
      label: label,
      onTap: onTap,
      danger: danger,
      badge: badge,
    );
    return _ToolRow(
      scrollKey: const Key('propRow'),
      leading: ToolbarButton(
        key: const Key('deselect'),
        icon: Icons.check,
        label: l.done,
        accent: true,
        onTap: () => c.select(const []),
      ),
      children: [
        // Split first: the timeline's most common edit.
        if (e != null)
          tool(
            'tool-split',
            Icons.content_cut,
            l.split,
            onSplit ?? c.splitSelected,
          ),
        if (e != null)
          for (final (id, icon, label) in pagesFor(context, e))
            tool(
              'prop-$id',
              icon,
              // Short names under the icons; the panels show the full ones.
              switch (id) {
                'transform' => l.toolTransform,
                'fill' => l.toolFill,
                'outline' => l.toolOutline,
                'blend' => l.toolBlend,
                _ => label,
              },
              () => onOpenPage(id),
              badge: id == 'effects' && effects > 0 ? '$effects' : null,
            ),
        if (e != null)
          tool(
            'tool-layer',
            Icons.layers_outlined,
            l.toolLayer,
            () => showLayerSheet(context, c, e.id),
          ),
        if (onDraw != null) tool('tool-draw', Icons.brush, l.addDraw, onDraw!),
        if (onChangeShape != null)
          tool(
            'tool-changeShape',
            Icons.category_outlined,
            l.toolShape,
            onChangeShape!,
          ),
        if (onEditPath != null)
          tool('tool-path', Icons.gesture, l.points, onEditPath!),
        if (sel.length > 1)
          tool(
            'tool-group',
            Icons.layers_outlined,
            l.group,
            onGroup ?? c.groupSelected,
          )
        else if (e?.kind == 'group')
          tool(
            'tool-ungroup',
            Icons.layers_clear_outlined,
            l.ungroup,
            () => c.ungroup(e!.id),
          ),
        tool(
          'tool-duplicate',
          Icons.copy_all_outlined,
          l.duplicate,
          c.duplicateSelected,
        ),
        tool(
          'tool-delete',
          Icons.delete_outline,
          l.delete,
          c.deleteSelected,
          danger: true,
        ),
      ],
    );
  }
}
