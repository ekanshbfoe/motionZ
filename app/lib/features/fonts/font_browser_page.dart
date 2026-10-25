import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/fonts/font_catalog.dart';
import '../../data/fonts/font_manager.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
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
    this.scroll,
  });

  /// Set when shown in a sheet, so dragging the list resizes it.
  final ScrollController? scroll;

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
    final p = MzPalette.of(context);
    final categories = [null, ...?_catalog?.categories];
    Widget row(
      Key key,
      String name,
      String sub,
      Widget? trailing,
      VoidCallback? onTap,
    ) => ListTile(
      key: key,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        name,
        style: MzType.body(size: 16, color: p.text, weight: FontWeight.w700),
      ),
      subtitle: Text(sub, style: MzType.body(size: 12, color: p.textMuted)),
      trailing: trailing,
      onTap: onTap,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: MzSheet(
        title: 'Fonts',
        actions: [
          MzIconButton(
            key: const Key('importFont'),
            icon: Icons.upload_file,
            tooltip: 'Import a font file',
            size: MzSize.compact,
            onPressed: _importFile,
          ),
          const SizedBox(width: 4),
        ],
        search: MzSearchField(
          key: const Key('fontSearch'),
          hint: 'Search fonts',
          onChanged: (v) => setState(() => _query = v),
        ),
        tabs: SizedBox(
          height: mzMinTouch,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final c in categories)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: MzChip(
                    key: Key('category-${c ?? 'all'}'),
                    label: c ?? 'All',
                    selected: _category == c,
                    onTap: () => setState(() => _category = c),
                  ),
                ),
            ],
          ),
        ),
        body: CustomScrollView(
          key: const Key('fontList'),
          controller: widget.scroll,
          slivers: [
            if (local.isNotEmpty && _category == null) ...[
              const _SectionTitle('On this device'),
              SliverList.builder(
                itemCount: local.length,
                itemBuilder: (_, i) {
                  final f = local[i];
                  return row(
                    Key('font-${f.name}'),
                    f.name,
                    _sourceLabel(f.source),
                    f.name == widget.current
                        ? Icon(Icons.check_circle, color: p.accent)
                        : null,
                    () => _pick(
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
                return row(
                  Key('font-${f.family}'),
                  f.family,
                  f.category,
                  _busy == f.family
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : widget.manager.isDownloaded(
                          f.family,
                          f.nearestWeight(400),
                        )
                      ? Icon(Icons.download_done, size: 20, color: p.accent)
                      : Icon(Icons.download, size: 20, color: p.textMuted),
                  _busy == null ? () => _download(f) : null,
                );
              },
            ),
          ],
        ),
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
        title.toUpperCase(),
        style: MzType.label(color: MzPalette.of(context).textMuted),
      ),
    ),
  );
}
