import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../data/projects/editor_backend.dart';
import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../app/settings_scope.dart';
import '../../../l10n/l10n.dart';
import 'effect_catalog.dart';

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

/// The effect browser (Effects v3, canvas row 22). It opens on Looks (Popular, then Gold's
/// themed families) for beginners; Categories, Favourites and Recent are one tap away, and
/// search understands everyday words. Opening a Look or a category shows its effects; tapping
/// one previews it live on the canvas (`onPreview`), Add keeps it. Pops with the effect id that
/// was added, or null.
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

enum _Tab { looks, categories, favourites, recent }

class _EffectBrowserState extends State<EffectBrowser> {
  late final _all = [
    for (final e in widget.backend.effectsLibrary()) FxEntry(e),
  ];
  late final _byId = {for (final e in _all) e.id: e};
  late final _looks = [
    for (final k in looks)
      if (_all.any((e) => e.look == k)) k,
  ];
  late final _groups = [
    for (final g in groups)
      if (_all.any((e) => e.group == g)) g,
  ];
  final _query = TextEditingController();
  var _tab = _Tab.looks;

  /// The open Look or category (`look:glowUp`, `group:blur`), or null for the tabs.
  String? _open;
  String? _previewing;
  bool _textOnly = false, _lightOnly = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _preview(String id) async {
    setState(() => _previewing = id);
    await widget.onPreview?.call(id);
  }

  void _add() {
    final id = _previewing;
    if (id == null) return;
    SettingsScope.maybeOf(context)?.usedEffect(id);
    Navigator.of(context).pop(id);
  }

  List<FxEntry> _in(String open) {
    final (kind, key) = (open.split(':').first, open.split(':').last);
    return [
      for (final e in _all)
        if (kind == 'look' ? e.look == key : e.group == key)
          if ((!_textOnly || e.text) && (!_lightOnly || !e.heavy)) e,
    ];
  }

  String _openTitle(String open) {
    final l = context.l10n;
    final key = open.split(':').last;
    return open.startsWith('look:') ? lookLabel(l, key) : groupLabel(l, key);
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final q = _query.text.trim();
    final open = _open;
    final previewName = _byId[_previewing]?.name;
    // Inside a Look or category, its siblings are tabs; otherwise the browser's own tabs.
    final siblings = open == null
        ? null
        : open.startsWith('look:')
        ? [for (final k in _looks) 'look:$k']
        : [for (final g in _groups) 'group:$g'];
    return MzSheet(
      title: open == null ? l.propEffects : _openTitle(open),
      onBack: open == null ? null : () => setState(() => _open = null),
      search: MzSearchField(
        key: const Key('effectSearch'),
        hint: l.fxSearchEffects(_all.length),
        controller: _query,
        onChanged: (_) => setState(() {}),
      ),
      tabs: q.isNotEmpty
          ? null
          : siblings != null
          ? MzCategoryTabs(
              labels: [for (final s in siblings) _openTitle(s)],
              selected: siblings.indexOf(open!),
              onSelected: (i) => setState(() => _open = siblings[i]),
            )
          : MzCategoryTabs(
              key: const Key('effectTabs'),
              labels: [
                l.fxTabLooks,
                l.fxTabCategories,
                '★ ${l.fxTabFavourites}',
                l.fxTabRecent,
              ],
              selected: _tab.index,
              onSelected: (i) => setState(() => _tab = _Tab.values[i]),
            ),
      footer: _previewing == null ? null : _footer(p, l, previewName!),
      body: q.isNotEmpty
          ? _results(p, l, q)
          : open != null
          ? _grid(_in(open))
          : switch (_tab) {
              _Tab.looks => _looksHome(p, l),
              _Tab.categories => _categoryList(p, l),
              _Tab.favourites => _saved(
                SettingsScope.maybeOf(context)?.favouriteEffects ?? const [],
                l.fxNoFavourites,
              ),
              _Tab.recent => _saved(
                SettingsScope.maybeOf(context)?.recentEffects ?? const [],
                l.fxNoRecent,
              ),
            },
    );
  }

  Widget _footer(MzPalette p, AppLocalizations l, String name) => Row(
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
              Icon(Icons.visibility, size: MzSize.iconM, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.fxPreviewingLive(name),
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
          onTap: _add,
        ),
      ),
    ],
  );

  Widget _heading(MzPalette p, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Text(
      text.toUpperCase(),
      style: MzType.body(
        size: 11,
        color: p.textMuted,
        weight: FontWeight.w800,
      ).copyWith(letterSpacing: 1.2),
    ),
  );

  Widget _looksHome(MzPalette p, AppLocalizations l) {
    final pop = [for (final id in popular) ?_byId[id]];
    return ListView(
      key: const Key('effectLooks'),
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (pop.isNotEmpty) ...[
          _heading(p, l.fxPopular),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: pop.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) =>
                  SizedBox(width: 118, child: _card(pop[i], height: 84)),
            ),
          ),
        ],
        _heading(p, l.fxLooksHint),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.2,
          children: [
            for (final k in _looks)
              _bigTile(
                key: Key('effectLook-$k'),
                label: lookLabel(l, k),
                count: _all.where((e) => e.look == k).length,
                thumbId: _all.firstWhere((e) => e.look == k).id,
                onTap: () => setState(() => _open = 'look:$k'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _bigTile({
    required Key key,
    required String label,
    required int count,
    required String thumbId,
    required VoidCallback onTap,
  }) => GestureDetector(
    key: key,
    onTap: onTap,
    child: ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(18)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          EffectThumb(backend: widget.backend, id: thumbId),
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
            right: 10,
            bottom: 9,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.display(14, color: MzColors.onImage),
                  ),
                ),
                Text(
                  '$count',
                  style: MzType.body(
                    size: 11,
                    color: MzColors.onImage,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _categoryList(MzPalette p, AppLocalizations l) {
    final l10n = l;
    return ListView(
      key: const Key('effectCategories'),
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(
            spacing: 6,
            children: [
              MzChip(
                key: const Key('effectFilterText'),
                label: l10n.fxFilterText,
                selected: _textOnly,
                onTap: () => setState(() => _textOnly = !_textOnly),
              ),
              MzChip(
                key: const Key('effectFilterLight'),
                label: l10n.fxFilterLight,
                selected: _lightOnly,
                onTap: () => setState(() => _lightOnly = !_lightOnly),
              ),
            ],
          ),
        ),
        for (final g in _groups)
          if (_in('group:$g') case final inGroup when inGroup.isNotEmpty)
            _row(
              key: Key('effectCategory-$g'),
              thumbId: inGroup.first.id,
              title: groupLabel(l, g),
              trailing: '${inGroup.length}',
              onTap: () => setState(() => _open = 'group:$g'),
              chevron: true,
            ),
      ],
    );
  }

  Widget _row({
    required Key key,
    required String thumbId,
    required String title,
    String? subtitle,
    String? trailing,
    String? highlight,
    Widget? end,
    bool chevron = false,
    required VoidCallback onTap,
  }) {
    final p = MzPalette.of(context);
    final style = MzType.body(size: 14, color: p.text, weight: FontWeight.w800);
    return InkWell(
      key: key,
      onTap: onTap,
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.line)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(10)),
              child: SizedBox(
                width: 64,
                height: 44,
                child: EffectThumb(backend: widget.backend, id: thumbId),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlight(title, highlight, style, p.accent),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      maxLines: 1,
                      style: MzType.body(size: 11, color: p.textMuted),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: MzType.body(
                  size: 12,
                  color: p.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ?end,
            if (chevron)
              Icon(Icons.chevron_right, size: MzSize.iconM, color: p.textMuted),
          ],
        ),
      ),
    );
  }

  /// `text` with the first match of `q` in the accent colour.
  static TextSpan _highlight(String text, String? q, TextStyle s, Color c) {
    final at = q == null || q.isEmpty
        ? -1
        : text.toLowerCase().indexOf(q.toLowerCase());
    if (at < 0) return TextSpan(text: text, style: s);
    return TextSpan(
      style: s,
      children: [
        TextSpan(text: text.substring(0, at)),
        TextSpan(
          text: text.substring(at, at + q!.length),
          style: s.copyWith(color: c),
        ),
        TextSpan(text: text.substring(at + q.length)),
      ],
    );
  }

  Widget _star(FxEntry e, {double size = 20}) {
    final settings = SettingsScope.maybeOf(context);
    final on = settings?.favouriteEffects.contains(e.id) ?? false;
    final p = MzPalette.of(context);
    return IconButton(
      key: Key('effectStar-${e.id}'),
      tooltip: context.l10n.fxFavourite,
      iconSize: size,
      onPressed: settings == null
          ? null
          : () async {
              await settings.toggleFavouriteEffect(e.id);
              if (mounted) setState(() {});
            },
      icon: Icon(
        on ? Icons.star_rounded : Icons.star_outline_rounded,
        color: on ? p.accent : p.textMuted,
      ),
    );
  }

  Widget _results(MzPalette p, AppLocalizations l, String q) {
    final found = search(_all, q);
    final also = expand(q).skip(1).take(3).join(', ');
    return ListView(
      key: const Key('effectResults'),
      controller: widget.scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            also.isEmpty
                ? l.fxResults(found.length)
                : '${l.fxResults(found.length)} · ${l.fxAlsoMatching(also)}',
            style: MzType.body(size: 12, color: p.textMuted),
          ),
        ),
        for (final e in found)
          _row(
            key: Key('effect-${e.id}'),
            thumbId: e.id,
            title: e.name,
            subtitle: e.look != null
                ? lookLabel(l, e.look!)
                : groupLabel(l, e.group),
            highlight: q,
            end: _star(e),
            onTap: () => _preview(e.id),
          ),
      ],
    );
  }

  Widget _saved(List<String> ids, String empty) {
    final p = MzPalette.of(context);
    final items = [for (final id in ids) ?_byId[id]];
    if (items.isEmpty) {
      return ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.all(32),
        children: [
          Text(
            empty,
            textAlign: TextAlign.center,
            style: MzType.body(color: p.textMuted),
          ),
        ],
      );
    }
    return _grid(items);
  }

  Widget _card(FxEntry e, {double? height}) {
    final p = MzPalette.of(context);
    final on = e.id == _previewing;
    final thumb = Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(MzRadius.l),
        border: Border.all(
          color: on ? p.accent : Colors.transparent,
          width: 2.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            EffectThumb(backend: widget.backend, id: e.id),
            if (e.heavy)
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: const BoxDecoration(
                    color: MzColors.scrimDeep,
                    borderRadius: BorderRadius.all(Radius.circular(9)),
                  ),
                  child: Text(
                    context.l10n.fxHeavy,
                    style: MzType.body(
                      size: 9.5,
                      color: MzColors.onImage,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            Positioned(right: -4, top: -4, child: _star(e, size: 18)),
          ],
        ),
      ),
    );
    return GestureDetector(
      key: Key('effect-${e.id}'),
      onTap: () => _preview(e.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (height == null) Expanded(child: thumb) else thumb,
          const SizedBox(height: 6),
          Text(
            e.name,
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
  }

  Widget _grid(List<FxEntry> shown) => GridView.builder(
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
    itemBuilder: (context, i) => _card(shown[i]),
  );
}
