import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';

/// Thumbnails rendered this session, by effect id.
final _thumbs = <String, Future<ui.Image?>>{};

const _thumbW = 160, _thumbH = 120;

Future<ui.Image?> _thumbnail(EditorBackend b, String id) =>
    _thumbs[id] ??= () async {
      try {
        final Uint8List px = await b.effectThumbnail(id, _thumbW, _thumbH);
        final c = Completer<ui.Image>();
        ui.decodeImageFromPixels(
          px,
          _thumbW,
          _thumbH,
          ui.PixelFormat.rgba8888,
          c.complete,
        );
        return await c.future;
      } catch (_) {
        return null;
      }
    }();

/// An effect's engine-rendered thumbnail.
class EffectThumb extends StatelessWidget {
  const EffectThumb({super.key, required this.backend, required this.id});
  final EditorBackend backend;
  final String id;

  @override
  Widget build(BuildContext context) => FutureBuilder<ui.Image?>(
    future: _thumbnail(backend, id),
    builder: (_, snap) => snap.data == null
        ? ColoredBox(color: MzPalette.of(context).raised)
        : RawImage(image: snap.data, fit: BoxFit.cover),
  );
}

/// The effect browser (P15): picture tiles per category, then the category's effects. Tapping
/// an effect previews it live on the canvas (`onPreview`); Add keeps it. Pops with the effect
/// id that was added, or null.
class EffectBrowser extends StatefulWidget {
  const EffectBrowser({
    super.key,
    required this.backend,
    this.onPreview,
    this.scroll,
  });

  final EditorBackend backend;

  /// Shows an effect on the canvas while browsing (null id: stop previewing).
  final Future<void> Function(String? id)? onPreview;
  final ScrollController? scroll;

  /// Opens the browser as a sheet.
  static Future<String?> show(
    BuildContext context, {
    required EditorBackend backend,
    Future<void> Function(String? id)? onPreview,
  }) async {
    final picked = await showMzSheet<String>(
      context: context,
      initial: 0.62,
      min: 0.4,
      max: 0.95,
      builder: (context, scroll) =>
          EffectBrowser(backend: backend, onPreview: onPreview, scroll: scroll),
    );
    if (picked == null) await onPreview?.call(null);
    return picked;
  }

  @override
  State<EffectBrowser> createState() => _EffectBrowserState();
}

class _EffectBrowserState extends State<EffectBrowser> {
  late final _all = widget.backend.effectsLibrary();
  late final _categories = {for (final e in _all) e['category'] as String}
      .toList();
  final _query = TextEditingController();

  /// The open category, or null for the category tiles.
  String? _category;
  String? _previewing;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _preview(String id) async {
    setState(() => _previewing = id);
    await widget.onPreview?.call(id);
  }

  List<Map<String, Object?>> get _shown {
    final q = _query.text.trim().toLowerCase();
    return [
      for (final e in _all)
        if ((q.isNotEmpty || e['category'] == _category) &&
            (q.isEmpty || (e['name'] as String).toLowerCase().contains(q)))
          e,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final browsing = _category != null || _query.text.trim().isNotEmpty;
    final previewName = _previewing == null
        ? null
        : _all.firstWhere((e) => e['id'] == _previewing)['name'] as String;
    return MzSheet(
      title: _category ?? l.propEffects,
      onBack: _category == null ? null : () => setState(() => _category = null),
      search: MzSearchField(
        key: const Key('effectSearch'),
        hint: l.fxSearchEffects(_all.length),
        controller: _query,
        onChanged: (_) => setState(() {}),
      ),
      tabs: browsing && _query.text.trim().isEmpty
          ? MzCategoryTabs(
              labels: _categories,
              selected: _categories.indexOf(_category!),
              onSelected: (i) => setState(() => _category = _categories[i]),
            )
          : null,
      footer: _previewing == null
          ? null
          : Row(
              children: [
                Expanded(
                  child: Container(
                    height: MzSize.prominent,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: const BorderRadius.all(MzRadius.l),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.visibility,
                          size: MzSize.iconM,
                          color: p.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l.fxPreviewingLive(previewName!),
                            maxLines: 2,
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
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 112,
                  child: MzSlabButton(
                    key: const Key('effectAdd'),
                    label: l.add,
                    icon: Icons.add,
                    onTap: () => Navigator.of(context).pop(_previewing),
                  ),
                ),
              ],
            ),
      body: browsing ? _grid(p) : _categoryTiles(p),
    );
  }

  Widget _categoryTiles(MzPalette p) => GridView.builder(
    key: const Key('effectCategories'),
    controller: widget.scroll,
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.4,
    ),
    itemCount: _categories.length,
    itemBuilder: (context, i) {
      final cat = _categories[i];
      final inCat = [
        for (final e in _all)
          if (e['category'] == cat) e,
      ];
      return GestureDetector(
        key: Key('effectCategory-$cat'),
        onTap: () => setState(() => _category = cat),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              EffectThumb(
                backend: widget.backend,
                id: inCat.first['id'] as String,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [MzColors.scrimClear, MzColors.scrimDeep],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        cat.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.display(14, color: MzColors.onImage),
                      ),
                    ),
                    Text(
                      '${inCat.length}',
                      style: MzType.body(
                        size: 12,
                        color: MzColors.onImage,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _grid(MzPalette p) {
    final shown = _shown;
    return GridView.builder(
      key: const Key('effectGrid'),
      controller: widget.scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemCount: shown.length,
      itemBuilder: (context, i) {
        final e = shown[i];
        final id = e['id'] as String;
        final on = id == _previewing;
        return GestureDetector(
          key: Key('effect-$id'),
          onTap: () => _preview(id),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.all(MzRadius.l),
                    border: Border.all(
                      color: on ? p.accent : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    child: EffectThumb(backend: widget.backend, id: id),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e['name'] as String,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: MzType.body(
                  size: 12,
                  color: on ? p.text : p.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
