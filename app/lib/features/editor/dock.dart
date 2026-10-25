import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'editor_chrome.dart';
import 'editor_controller.dart';

/// What the Add dock's tiles do; the editor page supplies the flows that need it.
class AddActions {
  const AddActions({
    required this.media,
    required this.audio,
    required this.shape,
    required this.draw,
    required this.pen,
    required this.elements,
    required this.text,
  });

  final VoidCallback media;
  final VoidCallback audio;
  final VoidCallback shape;
  final VoidCallback draw;
  final VoidCallback pen;
  final VoidCallback elements;
  final VoidCallback text;
}

/// Nothing selected: every way to add a layer, as one swipeable row of tiles (P15). About 96 dp
/// tall, so the canvas keeps the room.
class AddDock extends StatelessWidget {
  const AddDock({super.key, required this.c, required this.actions});

  final EditorController c;
  final AddActions actions;

  static const tileSize = 64.0;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final tiles = [
      ('add-media', Icons.perm_media_outlined, l.addMedia, actions.media),
      ('add-text', Icons.title, l.addText, actions.text),
      ('add-shape', Icons.category_outlined, l.addShape, actions.shape),
      ('add-audio', Icons.graphic_eq, l.addAudio, actions.audio),
      ('add-drawing', Icons.brush_outlined, l.addDraw, actions.draw),
      ('add-pen', Icons.gesture, l.addPen, actions.pen),
      ('add-elements', Icons.widgets_outlined, l.addElements, actions.elements),
      ('add-camera', Icons.videocam_outlined, l.addCamera, c.addCamera),
      ('add-null', Icons.filter_center_focus, l.addNull, c.addNull),
      ('add-adjustment', Icons.tune, l.addAdjustment, c.addAdjustment),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l.add.toUpperCase(),
                  maxLines: 1,
                  style: MzType.label(color: p.textMuted),
                ),
              ),
              Flexible(
                child: Text(
                  l.swipeForMore,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(size: 11, color: p.textMuted),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: AddDock.tileSize,
          child: SingleChildScrollView(
            key: const Key('addDock'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (i, (key, icon, label, onTap)) in tiles.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  MzTile(
                    key: Key(key),
                    label: label,
                    icon: icon,
                    width: AddDock.tileSize,
                    height: AddDock.tileSize,
                    onTap: onTap,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Whether the engine lets a layer of this kind carry effects.
bool canHaveEffects(String kind) =>
    kind != 'audio' && kind != 'camera' && kind != 'null';

/// The inspector pages a layer offers, in tile order.
List<(String, IconData, String)> pagesFor(BuildContext context, ElementInfo e) {
  final l = context.l10n;
  final k = e.kind;
  return [
    if (k != 'audio') ('transform', Icons.open_with, l.propTransform),
    if (k == 'shape' || k == 'text')
      ('fill', Icons.format_color_fill, l.propFill),
    if (k == 'shape' || k == 'text' || k == 'media' || k == 'drawing')
      ('outline', Icons.border_style, l.propOutline),
    if (k == 'text') ('text', Icons.text_fields, l.propText),
    if (k == 'media') ('speed', Icons.speed, l.propSpeed),
    if (k == 'audio') ('speed', Icons.volume_up, l.propVolume),
    if (k == 'camera') ('camera', Icons.videocam_outlined, l.propCamera),
    if (k != 'audio' && k != 'camera') ('blend', Icons.layers, l.propBlend),
    if (k != 'audio') ('motion', Icons.animation, l.propMotion),
    if (canHaveEffects(k)) ('effects', Icons.auto_awesome, l.propEffects),
  ];
}

/// A layer (or several) selected: its name, quick actions and one swipeable row of property
/// tiles (P15).
class EditDock extends StatelessWidget {
  const EditDock({
    super.key,
    required this.c,
    required this.onOpenPage,
    this.onDraw,
    this.onEditPath,
  });

  final EditorController c;
  final ValueChanged<String> onOpenPage;
  final VoidCallback? onDraw;
  final VoidCallback? onEditPath;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final sel = c.selected;
    final e = c.single;
    Widget quick(
      String key,
      IconData icon,
      String label,
      VoidCallback onTap, {
      bool danger = false,
    }) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: p.card,
          borderRadius: const BorderRadius.all(MzRadius.m),
          child: InkWell(
            key: Key(key),
            borderRadius: const BorderRadius.all(MzRadius.m),
            onTap: onTap,
            child: SizedBox(
              height: mzMinTouch,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: MzSize.iconM,
                    color: danger ? MzPalette.of(context).danger : p.text,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: MzType.body(
                        size: 12,
                        color: danger ? MzPalette.of(context).danger : p.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final pages = e == null
        ? const <(String, IconData, String)>[]
        : pagesFor(context, e);
    final effects = e == null ? 0 : c.effectsOf(e.id).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
          child: Row(
            children: [
              if (e != null) ...[KindDot(e.kind), const SizedBox(width: 8)],
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: e?.name ?? l.layersSelected(sel.length),
                    children: [
                      if (e != null)
                        TextSpan(
                          text: '  ·  ${e.kind}',
                          style: MzType.body(size: 12, color: p.textMuted),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.title(size: 14, color: p.text),
                ),
              ),
              MzIconButton(
                key: const Key('deselect'),
                icon: Icons.close,
                tooltip: l.deselect,
                size: MzSize.compact,
                onPressed: () => c.select(const []),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              if (e != null)
                quick(
                  'tool-split',
                  Icons.content_cut,
                  l.split,
                  c.splitSelected,
                ),
              if (onDraw != null)
                quick('tool-draw', Icons.brush, l.addDraw, onDraw!),
              if (onEditPath != null)
                quick('tool-path', Icons.gesture, l.points, onEditPath!),
              if (sel.length > 1)
                quick(
                  'tool-group',
                  Icons.layers_outlined,
                  l.group,
                  c.groupSelected,
                )
              else if (e?.kind == 'group')
                quick(
                  'tool-ungroup',
                  Icons.layers_clear_outlined,
                  l.ungroup,
                  () => c.ungroup(e!.id),
                ),
              quick(
                'tool-duplicate',
                Icons.copy_all_outlined,
                l.duplicate,
                c.duplicateSelected,
              ),
              quick(
                'tool-delete',
                Icons.delete_outline,
                l.delete,
                c.deleteSelected,
                danger: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (pages.isNotEmpty)
          SizedBox(
            height: mzMinTouch,
            child: SingleChildScrollView(
              key: const Key('propRow'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (id, icon, label)) in pages.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    _PropTile(
                      key: Key('prop-$id'),
                      icon: icon,
                      label: label,
                      badge: id == 'effects' && effects > 0 ? '$effects' : null,
                      onTap: () => onOpenPage(id),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _PropTile extends StatelessWidget {
  const _PropTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Material(
      color: p.card,
      borderRadius: const BorderRadius.all(MzRadius.m),
      child: InkWell(
        borderRadius: const BorderRadius.all(MzRadius.m),
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(10, 0, badge == null ? 12 : 26, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: MzSize.iconM, color: p.accent),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 96),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MzType.body(
                        size: 12,
                        color: p.text,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (badge != null)
              Positioned(
                right: 6,
                top: 15,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: const BorderRadius.all(MzRadius.pill),
                  ),
                  child: Text(
                    badge!,
                    style: MzType.body(
                      size: 10,
                      color: p.onAccent,
                      weight: FontWeight.w900,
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

/// An inspector page in the dock: ← back, its name, Auto-key, then its controls.
class InspectorPanel extends StatelessWidget {
  const InspectorPanel({
    super.key,
    required this.c,
    required this.title,
    required this.onBack,
    required this.child,
    this.full = false,
    this.onFull,
  });

  final EditorController c;
  final String title;
  final VoidCallback onBack;
  final Widget child;

  /// Showing every section (dragged up) rather than this page's.
  final bool full;
  final ValueChanged<bool>? onFull;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Column(
      children: [
        // Drag the handle up for every section, down for this page's again.
        GestureDetector(
          key: const Key('pageHandle'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: onFull == null
              ? null
              : (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -200) onFull!(true);
                  if (v > 200) onFull!(false);
                },
          // A thin bar with a taller grab area.
          child: SizedBox(
            height: 24,
            width: double.infinity,
            child: Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.line,
                  borderRadius: const BorderRadius.all(MzRadius.pill),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
          child: Row(
            children: [
              IconButton(
                key: const Key('pageBack'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack,
                icon: Icon(Icons.arrow_back, size: MzSize.iconM, color: p.text),
              ),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.display(14, color: p.text),
                ),
              ),
              if (onFull != null)
                IconButton(
                  key: const Key('pageExpand'),
                  tooltip: full
                      ? context.l10n.showThisPage
                      : context.l10n.showEverySection,
                  onPressed: () => onFull!(!full),
                  icon: Icon(
                    full ? Icons.unfold_less : Icons.unfold_more,
                    size: MzSize.iconM,
                    color: p.textMuted,
                  ),
                ),
              MzChip(
                key: const Key('autoKey'),
                label: context.l10n.autoKey,
                icon: c.autoKey
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                selected: c.autoKey,
                onTap: () => c.setAutoKey(!c.autoKey),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
