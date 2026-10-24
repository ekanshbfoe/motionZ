import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/fonts/font_catalog.dart';
import '../../data/fonts/font_manager.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../editor/style/style_json.dart' as sj;

/// Picks a font: families on the device first, then the Google Fonts catalog (downloaded on
/// tap), or a font file imported into the project. Pops with document `FontRef` JSON.
class FontBrowserPage extends StatefulWidget {
  const FontBrowserPage({
    super.key,
    required this.manager,
    required this.backend,
    this.catalog,
    this.current,
  });

  final FontManager manager;
  final EditorBackend backend;

  /// Loaded from the bundled asset when not given.
  final FontCatalog? catalog;
  final String? current;

  @override
  State<FontBrowserPage> createState() => _FontBrowserPageState();
}

class _FontBrowserPageState extends State<FontBrowserPage> {
  FontCatalog? _catalog;
  String _query = '';
  String? _category;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _catalog = widget.catalog;
    if (_catalog == null) {
      FontCatalog.load().then((c) {
        if (mounted) setState(() => _catalog = c);
      });
    }
  }

  void _pick(String family, int weight, String source) =>
      Navigator.of(context)
          .pop(sj.font(family, weight: weight, source: source));

  Future<void> _download(CatalogFont f) async {
    setState(() => _busy = f.family);
    final weight = f.nearestWeight(400);
    try {
      await widget.manager.download(f.family, weight);
      if (mounted) _pick(f.family, weight, 'google');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not download ${f.family}: $e')),
      );
    }
  }

  Future<void> _importFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['ttf', 'otf', 'ttc'],
    );
    if (files.isEmpty || files.first.path == null) return;
    final f = files.first;
    try {
      final families = await widget.backend.importFont(f.path!, f.name);
      if (mounted && families.isNotEmpty) _pick(families.first, 400, 'user');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not import ${f.name}: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final local = [
      for (final f in widget.backend.fontFamilies())
        if (f.name.toLowerCase().contains(q) && f.name != 'Noto Color Emoji') f,
    ];
    final localNames = {for (final f in local) f.name.toLowerCase()};
    final remote = [
      for (final f
          in _catalog?.search(_query, category: _category) ?? <CatalogFont>[])
        if (!localNames.contains(f.family.toLowerCase())) f,
    ];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          key: const Key('fontSearch'),
          autofocus: false,
          decoration: const InputDecoration(
            hintText: 'Search fonts',
            border: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        actions: [
          IconButton(
            key: const Key('importFont'),
            tooltip: 'Import a font file',
            icon: const Icon(Icons.file_open_outlined),
            onPressed: _importFile,
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: MzSpace.m),
              children: [
                for (final c in [null, ...?_catalog?.categories])
                  Padding(
                    padding: const EdgeInsets.only(right: MzSpace.s),
                    child: ChoiceChip(
                      key: Key('category-${c ?? 'all'}'),
                      label: Text(c ?? 'All'),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              key: const Key('fontList'),
              slivers: [
                if (local.isNotEmpty && _category == null) ...[
                  const _SectionTitle('On this device'),
                  SliverList.builder(
                    itemCount: local.length,
                    itemBuilder: (_, i) {
                      final f = local[i];
                      return ListTile(
                        key: Key('font-${f.name}'),
                        title: Text(f.name),
                        subtitle: Text(_sourceLabel(f.source)),
                        trailing: f.name == widget.current
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => _pick(
                          f.name,
                          400.clamp(f.minWeight, f.maxWeight),
                          f.source,
                        ),
                      );
                    },
                  ),
                ],
                const _SectionTitle('Google Fonts'),
                if (_catalog == null)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(MzSpace.l),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                SliverList.builder(
                  itemCount: remote.length,
                  itemBuilder: (_, i) {
                    final f = remote[i];
                    return ListTile(
                      key: Key('font-${f.family}'),
                      title: Text(f.family),
                      subtitle: Text(f.category),
                      trailing: _busy == f.family
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : widget.manager.isDownloaded(
                              f.family,
                              f.nearestWeight(400),
                            )
                          ? const Icon(Icons.download_done, size: 18)
                          : const Icon(Icons.cloud_download_outlined, size: 18),
                      onTap: _busy == null ? () => _download(f) : null,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _sourceLabel(String source) => switch (source) {
    'bundled' => 'Built in',
    'google' => 'Google Fonts',
    'user' => 'Imported',
    _ => source,
  };
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        MzSpace.l,
        MzSpace.m,
        MzSpace.l,
        MzSpace.xs,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: MzColors.textMuted),
      ),
    ),
  );
}
