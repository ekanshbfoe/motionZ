import 'package:flutter/material.dart';

import '../../../app/settings_scope.dart';
import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../editor_controller.dart';
import '../style/style_json.dart';

/// The shapes sheet (Shapes v2): every shape in groups (Recent first once something was added),
/// with search, added filled or as an outline. Each tile is the shape itself, drawn from the
/// engine's own outline, so what you tap is what you get. With [onPick] it is "Change shape":
/// the tap hands the shape back instead of adding a layer.
class ShapeSheet extends StatefulWidget {
  const ShapeSheet({super.key, required this.c, this.scroll, this.onPick});
  final EditorController c;
  final ScrollController? scroll;
  final ValueChanged<String>? onPick;

  static Future<void> show(
    BuildContext context,
    EditorController c, {
    ValueChanged<String>? onPick,
  }) => showMzSheet<void>(
    context: context,
    initial: 0.6,
    builder: (_, scroll) => ShapeSheet(c: c, scroll: scroll, onPick: onPick),
  );

  @override
  State<ShapeSheet> createState() => _ShapeSheetState();
}

/// A tile: a basic (rectangle, rounded, ellipse) or a library shape.
class _Tile {
  const _Tile(this.id, this.label, this.group, this.words, this.info);
  final String id;
  final String label;
  final String group;
  final String words;
  final ShapeInfo? info;

  bool get open => info?.open ?? false;
  double get aspect => info?.aspect ?? 1;
}

class _ShapeSheetState extends State<ShapeSheet> {
  bool _outline = false;
  String _query = '';
  String? _group;

  EditorController get c => widget.c;

  List<_Tile> _tiles(BuildContext context) {
    final l = context.l10n;
    return [
      _Tile('rectangle', l.shapeRectangle, 'basic', 'square box', null),
      _Tile('rounded', l.shapeRounded, 'basic', 'rounded square', null),
      _Tile('ellipse', l.shapeEllipse, 'basic', 'circle oval round', null),
      for (final s in c.shapeLibrary)
        _Tile(s.id, s.label, s.group, s.keywords, s),
    ];
  }

  String _groupLabel(BuildContext context, String g) {
    final l = context.l10n;
    return switch (g) {
      'recent' => l.shapeGroupRecent,
      'basic' => l.shapeGroupBasic,
      'arrows' => l.shapeGroupArrows,
      'callouts' => l.shapeGroupCallouts,
      'symbols' => l.shapeGroupSymbols,
      'nature' => l.shapeGroupNature,
      'objects' => l.shapeGroupObjects,
      'people' => l.shapeGroupPeople,
      'decor' => l.shapeGroupDecor,
      _ => g,
    };
  }

  Future<void> _add(_Tile t) async {
    Navigator.of(context).pop();
    SettingsScope.maybeOf(context)?.usedShape(t.id);
    if (widget.onPick case final pick?) return pick(t.id);
    if (t.info == null) {
      await c.addShape(t.id);
    } else {
      await c.addLibraryShape(t.id);
    }
    final e = c.single;
    // Lines already come as an outline.
    if (_outline && !t.open && e != null && e.kind == 'shape') {
      await c.setStyle(e.id, {
        'fill': {'type': 'none'},
        'stroke': stroke(width: 12),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final all = _tiles(context);
    final recent = SettingsScope.maybeOf(context)?.recentShapes ?? const [];
    final groups = [
      if (recent.isNotEmpty) 'recent',
      ...c.backend.shapeGroups(),
    ];
    final group = groups.contains(_group)
        ? _group!
        : (recent.isNotEmpty ? 'recent' : 'basic');
    final q = _query.trim().toLowerCase();
    final shown = q.isNotEmpty
        ? [
            for (final t in all)
              if ('${t.label} ${t.id} ${t.words}'.toLowerCase().contains(q)) t,
          ]
        : group == 'recent'
        ? [for (final id in recent) ?all.where((t) => t.id == id).firstOrNull]
        : [
            for (final t in all)
              if (t.group == group) t,
          ];
    return MzSheet(
      title: widget.onPick == null ? l.shapesTitle : l.changeShape,
      scrollController: widget.scroll,
      actions: [
        if (widget.onPick == null) ...[
          SizedBox(
            width: 160,
            child: MzSegmented<bool>(
              height: MzSize.compact + 4,
              dense: true,
              segments: [
                MzSegment(false, l.shapeFilled, key: const Key('shapesFilled')),
                MzSegment(
                  true,
                  l.styleOutline,
                  key: const Key('shapesOutline'),
                ),
              ],
              selected: _outline,
              onChanged: (v) => setState(() => _outline = v),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ],
      search: MzSearchField(
        key: const Key('shapeSearch'),
        hint: l.shapeSearchHint,
        onChanged: (v) => setState(() => _query = v),
      ),
      tabs: q.isNotEmpty
          ? null
          : _GroupTabs(
              groups: groups,
              selected: group,
              label: (g) => _groupLabel(context, g),
              onSelected: (g) => setState(() => _group = g),
            ),
      body: shown.isEmpty
          ? ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.all(32),
              children: [
                Text(
                  l.shapeNoResults,
                  key: const Key('shapeNoResults'),
                  textAlign: TextAlign.center,
                  style: MzType.body(color: MzPalette.of(context).textMuted),
                ),
              ],
            )
          : GridView.count(
              key: const Key('shapePicker'),
              controller: widget.scroll,
              crossAxisCount: 5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.78,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                for (final t in shown)
                  _ShapeTile(
                    key: Key(t.info == null ? 'add-${t.id}' : 'shape-${t.id}'),
                    tile: t,
                    outline: _outline,
                    backend: c.backend,
                    onTap: () => _add(t),
                  ),
              ],
            ),
    );
  }
}

/// The group pills, keyed by group id (`shapeGroup-symbols`).
class _GroupTabs extends StatelessWidget {
  const _GroupTabs({
    required this.groups,
    required this.selected,
    required this.label,
    required this.onSelected,
  });
  final List<String> groups;
  final String selected;
  final String Function(String) label;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: mzMinTouch,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 8,
        children: [
          for (final g in groups)
            MzChip(
              key: Key('shapeGroup-$g'),
              label: label(g),
              selected: g == selected,
              onTap: () => onSelected(g),
            ),
        ],
      ),
    ),
  );
}

class _ShapeTile extends StatelessWidget {
  const _ShapeTile({
    super.key,
    required this.tile,
    required this.outline,
    required this.backend,
    required this.onTap,
  });
  final _Tile tile;
  final bool outline;
  final EditorBackend backend;
  final VoidCallback onTap;

  /// The shape fitted in a box `side` wide on its longer edge.
  Path _path(double side) {
    final a = tile.aspect;
    final (w, h) = a >= 1 ? (side, side / a) : (side * a, side);
    final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    return switch (tile.id) {
      'rectangle' => Path()..addRect(r),
      'rounded' =>
        Path()
          ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(side * 0.2))),
      'ellipse' => Path()..addOval(r),
      _ => outlinePath(backend.shapeOutline(tile.id, w, h)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      button: true,
      label: tile.label,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: const BorderRadius.all(MzRadius.m),
                ),
                child: Center(
                  child: CustomPaint(
                    size: const Size.square(34),
                    painter: _ShapePainter(
                      path: _path(34),
                      color: p.text,
                      stroke: outline || tile.open,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: Text(
                tile.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(
                  size: 11,
                  color: p.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Engine outline commands (see [EditorBackend.shapeOutline]) as a Flutter path.
Path outlinePath(List<double> c) {
  final path = Path();
  var i = 0;
  while (i < c.length) {
    switch (c[i].toInt()) {
      case 0:
        path.moveTo(c[i + 1], c[i + 2]);
        i += 3;
      case 1:
        path.lineTo(c[i + 1], c[i + 2]);
        i += 3;
      case 2:
        path.quadraticBezierTo(c[i + 1], c[i + 2], c[i + 3], c[i + 4]);
        i += 5;
      case 3:
        path.cubicTo(
          c[i + 1],
          c[i + 2],
          c[i + 3],
          c[i + 4],
          c[i + 5],
          c[i + 6],
        );
        i += 7;
      default:
        path.close();
        i += 1;
    }
  }
  return path;
}

class _ShapePainter extends CustomPainter {
  _ShapePainter({
    required this.path,
    required this.color,
    required this.stroke,
  });
  final Path path;
  final Color color;
  final bool stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    // Holes (a ring, a gear) wind the other way, so the default fill leaves them open.
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ShapePainter old) =>
      old.path != path || old.color != color || old.stroke != stroke;
}
