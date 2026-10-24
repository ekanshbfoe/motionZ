import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/tokens.dart';

/// Picks an effect: search, categories, and a thumbnail of each effect rendered by the engine
/// on a sample image. Pops with the effect id.
class EffectBrowserPage extends StatefulWidget {
  const EffectBrowserPage({super.key, required this.backend});
  final EditorBackend backend;

  @override
  State<EffectBrowserPage> createState() => _EffectBrowserPageState();
}

/// Thumbnails rendered this session, by effect id.
final _thumbs = <String, Future<ui.Image?>>{};

const _thumbW = 160, _thumbH = 90;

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

class _EffectBrowserPageState extends State<EffectBrowserPage> {
  late final _all = widget.backend.effectsLibrary();
  String _query = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final categories = {for (final e in _all) e['category'] as String}.toList();
    final q = _query.toLowerCase();
    final shown = [
      for (final e in _all)
        if ((_category == null || e['category'] == _category) &&
            (q.isEmpty || (e['name'] as String).toLowerCase().contains(q)))
          e,
    ];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('effectSearch'),
          decoration: const InputDecoration(
            hintText: 'Search effects',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: MzSpace.m),
              children: [
                for (final c in [null, ...categories])
                  Padding(
                    padding: const EdgeInsets.only(right: MzSpace.s),
                    child: ChoiceChip(
                      key: Key('effectCategory-${c ?? 'all'}'),
                      label: Text(c ?? 'All'),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              key: const Key('effectGrid'),
              padding: const EdgeInsets.all(MzSpace.m),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: MzSpace.m,
                crossAxisSpacing: MzSpace.m,
                childAspectRatio: 1.2,
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final e = shown[i];
                final id = e['id'] as String;
                return InkWell(
                  key: Key('effect-$id'),
                  borderRadius: const BorderRadius.all(MzRadius.m),
                  onTap: () => Navigator.of(context).pop(id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(MzRadius.s),
                          child: FutureBuilder<ui.Image?>(
                            future: _thumbnail(widget.backend, id),
                            builder: (_, snap) => snap.data == null
                                ? const ColoredBox(
                                    color: MzColors.surfaceRaised,
                                  )
                                : RawImage(image: snap.data, fit: BoxFit.cover),
                          ),
                        ),
                      ),
                      const SizedBox(height: MzSpace.xs),
                      Text(
                        e['name'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
