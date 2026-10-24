import 'dart:io';

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';
import '../../projects/formats.dart';

/// My elements (P15): the user's reusable pieces on a transparency checkerboard. Pops with the
/// element's id to insert.
class ElementsSheet extends StatelessWidget {
  const ElementsSheet({
    super.key,
    required this.backend,
    required this.elements,
    this.scroll,
  });

  final EditorBackend backend;
  final List<ProjectInfo> elements;
  final ScrollController? scroll;

  static Future<String?> show(
    BuildContext context, {
    required EditorBackend backend,
    String? except,
  }) async {
    final all = await backend.list();
    final elements = [
      for (final p in all)
        if (p.kind == 'element' && p.id != except) p,
    ];
    if (!context.mounted) return null;
    return showMzSheet<String>(
      context: context,
      initial: 0.6,
      builder: (_, scroll) =>
          ElementsSheet(backend: backend, elements: elements, scroll: scroll),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return MzSheet(
      title: l.myElements,
      body: elements.isEmpty
          ? ListView(
              controller: scroll,
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  l.noElements,
                  textAlign: TextAlign.center,
                  style: MzType.title(color: p.text),
                ),
                const SizedBox(height: 6),
                Text(
                  l.newElementHint,
                  textAlign: TextAlign.center,
                  style: MzType.body(color: p.textMuted),
                ),
              ],
            )
          : GridView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 10,
                childAspectRatio: 1.05,
              ),
              itemCount: elements.length,
              itemBuilder: (context, i) {
                final e = elements[i];
                return GestureDetector(
                  key: Key('element-${e.id}'),
                  onTap: () => Navigator.of(context).pop(e.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(MzRadius.xl),
                          child: CustomPaint(
                            painter: _Checker(p),
                            child: FutureBuilder<String>(
                              future: backend.thumbnail(e.id, 240),
                              builder: (_, snap) => snap.hasData
                                  ? Image.file(
                                      File(snap.data!),
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox(),
                                    )
                                  : const SizedBox(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.body(
                                size: 13,
                                color: p.text,
                                weight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            durationLabel(e.durationMs),
                            style: MzType.body(size: 11, color: p.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _Checker extends CustomPainter {
  _Checker(this.p);
  final MzPalette p;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final a = Paint()..color = p.raised;
    final b = Paint()..color = p.card;
    for (var y = 0.0; y < size.height; y += cell) {
      for (var x = 0.0; x < size.width; x += cell) {
        final odd = ((x / cell).floor() + (y / cell).floor()).isOdd;
        canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), odd ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(_Checker old) => old.p != p;
}
