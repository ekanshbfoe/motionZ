import 'package:flutter/material.dart';

import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import '../style/style_json.dart';

IconData _shapeIcon(String id) => switch (id) {
  'rectangle' => Icons.square,
  'rounded' => Icons.rounded_corner,
  'ellipse' => Icons.circle,
  'polygon' => Icons.pentagon,
  'star' => Icons.star,
  'triangle' => Icons.change_history,
  'diamond' => Icons.diamond,
  'cross' => Icons.add,
  'arrow' => Icons.arrow_forward,
  'ring' => Icons.radio_button_unchecked,
  'arc' => Icons.donut_large,
  'heart' => Icons.favorite,
  'capsule' => Icons.medication,
  'speechBubble' || 'speech_bubble' || 'bubble' => Icons.chat_bubble,
  'gear' => Icons.settings,
  'crescent' => Icons.dark_mode,
  'burst' => Icons.brightness_7,
  'line' => Icons.horizontal_rule,
  'wave' => Icons.waves,
  _ => Icons.category,
};

/// The shapes sheet (P15): every shape (the three basics and the shape library) as tiles, added
/// filled or as an outline.
class ShapeSheet extends StatefulWidget {
  const ShapeSheet({super.key, required this.c, this.scroll});
  final EditorController c;
  final ScrollController? scroll;

  static Future<void> show(BuildContext context, EditorController c) =>
      showMzSheet<void>(
        context: context,
        initial: 0.6,
        builder: (_, scroll) => ShapeSheet(c: c, scroll: scroll),
      );

  @override
  State<ShapeSheet> createState() => _ShapeSheetState();
}

class _ShapeSheetState extends State<ShapeSheet> {
  bool _outline = false;

  Future<void> _add(Future<void> Function() add) async {
    Navigator.of(context).pop();
    await add();
    final e = widget.c.single;
    if (_outline && e != null && e.kind == 'shape') {
      await widget.c.setStyle(e.id, {
        'fill': {'type': 'none'},
        'stroke': stroke(width: 12),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = widget.c;
    final tiles = [
      (
        'add-rectangle',
        'rectangle',
        l.shapeRectangle,
        () => c.addShape('rectangle'),
      ),
      ('add-rounded', 'rounded', l.shapeRounded, () => c.addShape('rounded')),
      ('add-ellipse', 'ellipse', l.shapeEllipse, () => c.addShape('ellipse')),
      for (final sh in c.shapeLibrary)
        ('shape-${sh.id}', sh.id, sh.label, () => c.addLibraryShape(sh.id)),
    ];
    return MzSheet(
      title: l.shapesTitle,
      actions: [
        SizedBox(
          width: 160,
          child: MzSegmented<bool>(
            height: MzSize.compact + 4,
            dense: true,
            segments: [
              MzSegment(false, l.shapeFilled, key: const Key('shapesFilled')),
              MzSegment(true, l.styleOutline, key: const Key('shapesOutline')),
            ],
            selected: _outline,
            onChanged: (v) => setState(() => _outline = v),
          ),
        ),
        const SizedBox(width: 4),
      ],
      body: GridView.count(
        key: const Key('shapePicker'),
        controller: widget.scroll,
        crossAxisCount: 5,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final (key, id, label, add) in tiles)
            GestureDetector(
              key: Key(key),
              onTap: () => _add(add),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: const BorderRadius.all(MzRadius.m),
                      ),
                      child: Center(
                        child: _outline
                            ? Icon(
                                _shapeIcon(id),
                                size: 28,
                                color: p.text,
                                fill: 0,
                              )
                            : Icon(_shapeIcon(id), size: 28, color: p.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 11,
                      color: p.textMuted,
                      weight: FontWeight.w700,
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
