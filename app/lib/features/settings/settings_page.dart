import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/app_config.dart';
import '../../data/projects/editor_backend.dart' show ProjectInfo;
import '../../data/settings/app_settings.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../create/build_sheet.dart';
import '../export/export_options.dart' show formatBytes;
import '../projects/formats.dart';
import '../projects/project_actions.dart' show PageTitle;
import '../shell/app_shell.dart';
import 'feedback_page.dart';
import 'interface_scale.dart';
import 'legal_page.dart';

/// Languages offered, by code, in their own names.
const languages = {
  'en': 'English',
  'es': 'Español',
  'pt': 'Português',
  'fr': 'Français',
  'de': 'Deutsch',
  'id': 'Bahasa Indonesia',
  'hi': 'हिन्दी',
};

/// Settings (P15): the studio card, appearance, editor and new-project preferences, language,
/// storage, help and about.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.caches,
    required this.shareDiagnostics,
    this.replayIntro,
    this.deviceInfo,
  });

  final AppSettings settings;
  final CacheInspector caches;
  final Future<void> Function() shareDiagnostics;

  /// Shows the onboarding again; null hides the row.
  final VoidCallback? replayIntro;

  /// Device details offered for attaching to feedback.
  final String Function()? deviceInfo;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Map<String, int>? sizes;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  ValueListenable<ShellTab>? _tab;

  /// Sizes change while Settings sits hidden in the tab stack: measure again when it shows.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tab = ShellScope.maybeOf(context)?.currentTab;
    if (tab != _tab) {
      _tab?.removeListener(_onTab);
      _tab = tab?..addListener(_onTab);
    }
  }

  void _onTab() {
    if (_tab?.value == ShellTab.settings) _measure();
  }

  @override
  void dispose() {
    _tab?.removeListener(_onTab);
    super.dispose();
  }

  Future<void> _measure() async {
    final s = await widget.caches.sizes();
    if (mounted) setState(() => sizes = s);
  }

  Future<void> _clear(Iterable<String> keys) async {
    for (final k in keys) {
      if ((sizes?[k] ?? 0) > 0) await widget.caches.clear(k);
    }
    // Cards hold the paths of the covers just deleted.
    if (keys.contains('thumbnails') && mounted) {
      ShellScope.maybeOf(context)?.library.forgetThumbnails();
    }
    await _measure();
  }

  Future<void> _pickLanguage() async {
    final l = context.l10n;
    final s = widget.settings;
    final picked = await showMzSheet<String>(
      context: context,
      initial: 0.6,
      builder: (c, scroll) => MzSheet(
        title: l.language,
        body: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            MzGroup(
              children: [
                MzRow(
                  key: const Key('lang-system'),
                  title: l.systemLanguage,
                  value: s.language == null ? '✓' : null,
                  onTap: () => Navigator.pop(c, ''),
                ),
                for (final MapEntry(:key, :value) in languages.entries)
                  MzRow(
                    key: Key('lang-$key'),
                    title: value,
                    value: s.language == key ? '✓' : null,
                    onTap: () => Navigator.pop(c, key),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (picked != null) await s.setLanguage(picked.isEmpty ? null : picked);
  }

  Future<void> _pickDefaultFormat() async {
    final s = widget.settings;
    final r = await BuildSheet.show(
      context,
      initial: s.defaultFormat,
      defaults: true,
    );
    if (r != null) await s.setDefaultFormat(r.format);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.settings;
    final library = ShellScope.maybeOf(context)?.library;
    final previews = {
      'auto': (l.previewAuto, l.previewAutoHint),
      'smooth': (l.previewSmooth, l.previewSmoothHint),
      'balanced': (l.previewBalanced, l.previewBalancedHint),
      'sharp': (l.previewSharp, l.previewSharpHint),
    };
    final caches = {
      'proxies': l.storageProxies,
      'thumbnails': l.storageThumbnails,
      'audio': l.storageAudio,
      'exports': l.storageExports,
      'incoming': l.storageIncoming,
    };
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([s, ?library]),
          builder: (context, _) {
            final p = MzPalette.of(context);
            final f = s.defaultFormat;
            return ListView(
              padding: EdgeInsets.zero,
              children: [
                PageTitle(l.settings),
                if (library != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _StudioCard(
                      // The library's project list includes templates; the card counts
                      // them on their own.
                      projects: library.projects
                          .where((p) => p.kind == 'project')
                          .length,
                      elements: library.elements.length,
                      templates: library.templates.length,
                      bytes: [
                        for (final pr in library.all ?? const <ProjectInfo>[])
                          pr.sizeBytes.toInt(),
                      ].fold<int>(0, (a, b) => a + b),
                    ),
                  ),
                MzSectionLabel(l.appearance),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (final (k, name, icon) in [
                        ('system', l.themeSystem, Icons.brightness_auto),
                        ('dark', l.themeDark, Icons.dark_mode),
                        ('light', l.themeLight, Icons.light_mode),
                      ]) ...[
                        if (k != 'system') const SizedBox(width: 8),
                        Expanded(
                          child: SizedBox(
                            height: 64,
                            child: MzTile(
                              key: Key('theme-$k'),
                              label: name,
                              icon: icon,
                              selected: s.theme == k,
                              onTap: () => s.setTheme(k),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InterfaceScaleControl(settings: s),
                ),
                const SizedBox(height: 8),
                _group([
                  MzRow(
                    key: const Key('keepEditorDark'),
                    icon: Icons.contrast,
                    title: l.keepEditorDark,
                    subtitle: l.keepEditorDarkHint,
                    toggle: s.keepEditorDark,
                    onToggle: s.setKeepEditorDark,
                  ),
                  MzRow(
                    key: const Key('reduceMotion'),
                    icon: Icons.motion_photos_off_outlined,
                    title: l.reduceMotion,
                    subtitle: l.reduceMotionHint,
                    toggle: s.reduceMotion,
                    onToggle: s.setReduceMotion,
                  ),
                  MzRow(
                    key: const Key('language'),
                    icon: Icons.translate,
                    title: l.language,
                    value: s.language == null
                        ? l.systemLanguage
                        : languages[s.language] ?? s.language!,
                    onTap: _pickLanguage,
                  ),
                ]),
                MzSectionLabel(l.editorSection, caption: l.previewQuality),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<String>(
                    dense: true,
                    segments: [
                      for (final MapEntry(key: k, value: (name, _))
                          in previews.entries)
                        MzSegment(k, name, key: Key('preview-$k')),
                    ],
                    selected: s.preview,
                    onChanged: s.setPreview,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Text(
                    '${previews[s.preview]?.$2 ?? ''}\n${l.previewNote}',
                    style: MzType.body(size: 12, color: p.textMuted),
                  ),
                ),
                MzSectionLabel(l.newProjects),
                _group([
                  MzRow(
                    key: const Key('defaultFormat'),
                    icon: Icons.crop_portrait,
                    title: l.defaultFormat,
                    value:
                        '${aspectLabel(f.width, f.height)} · ${resolutionLabel(f.width, f.height)} · ${fpsLabel(f.fps)}',
                    onTap: _pickDefaultFormat,
                  ),
                  MzRow(
                    key: const Key('rememberLastUsed'),
                    icon: Icons.history,
                    title: l.rememberLastUsed,
                    subtitle: l.rememberLastUsedHint,
                    toggle: s.rememberLastUsed,
                    onToggle: s.setRememberLastUsed,
                  ),
                ]),
                MzSectionLabel(
                  l.storage,
                  caption: sizes == null
                      ? null
                      : l.storageUsed(
                          formatBytes(sizes!.values.fold(0, (a, b) => a + b)),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _StorageBar(sizes: sizes, keys: caches.keys.toList()),
                ),
                const SizedBox(height: 10),
                _group([
                  for (final (i, MapEntry(:key, :value))
                      in caches.entries.indexed)
                    _CacheRow(
                      key: Key('cache-$key'),
                      colour: _StorageBar.colours[i],
                      name: value,
                      size: sizes == null ? '…' : formatBytes(sizes![key] ?? 0),
                      clear: TextButton(
                        key: Key('clear-$key'),
                        onPressed: (sizes?[key] ?? 0) == 0
                            ? null
                            : () => _clear([key]),
                        child: Text(l.clear),
                      ),
                    ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.storageNote,
                          style: MzType.body(size: 12, color: p.textMuted),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        key: const Key('clearAll'),
                        onPressed:
                            (sizes?.values.fold(0, (a, b) => a + b) ?? 0) == 0
                            ? null
                            : () => _clear(caches.keys),
                        child: Text(l.clearAll),
                      ),
                    ],
                  ),
                ),
                MzSectionLabel(l.help),
                _group([
                  if (feedbackEmail.isNotEmpty)
                    MzRow(
                      key: const Key('feedback'),
                      icon: Icons.chat_bubble_outline,
                      title: l.sendFeedback,
                      subtitle: l.sendFeedbackHint,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              FeedbackPage(device: widget.deviceInfo?.call()),
                        ),
                      ),
                    ),
                  MzRow(
                    key: const Key('shareDiagnostics'),
                    icon: Icons.bug_report_outlined,
                    title: l.shareDiagnostics,
                    subtitle: l.diagnosticsNote,
                    onTap: widget.shareDiagnostics,
                  ),
                  if (widget.replayIntro != null)
                    MzRow(
                      key: const Key('replayIntro'),
                      icon: Icons.replay,
                      title: l.replayIntro,
                      onTap: widget.replayIntro,
                    ),
                ]),
                if (socialLinks.isNotEmpty) ...[
                  MzSectionLabel(l.followUs),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final MapEntry(:key, :value)
                            in socialLinks.entries)
                          MzChip(
                            label: key,
                            icon: Icons.open_in_new,
                            onTap: () => openLink(value),
                          ),
                      ],
                    ),
                  ),
                ],
                MzSectionLabel(l.about),
                _group([
                  MzRow(
                    key: const Key('privacy'),
                    icon: Icons.shield_outlined,
                    title: l.privacyTerms,
                    subtitle: l.privacyTermsHint,
                    value: legalDraft ? l.draft : null,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LegalPage(),
                      ),
                    ),
                  ),
                  MzRow(
                    key: const Key('licenses'),
                    icon: Icons.article_outlined,
                    title: l.licenses,
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'motionZ',
                      applicationVersion: appVersion,
                    ),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'motionZ · ${l.version(appVersion)}',
                    key: const Key('version'),
                    textAlign: TextAlign.center,
                    style: MzType.body(size: 12, color: p.textMuted),
                  ),
                ),
                SizedBox(height: MediaQuery.paddingOf(context).bottom + 96),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _group(List<Widget> rows) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: MzGroup(children: rows),
  );
}

class _StudioCard extends StatelessWidget {
  const _StudioCard({
    required this.projects,
    required this.elements,
    this.templates = 0,
    required this.bytes,
  });

  final int projects;
  final int elements;
  final int templates;
  final int bytes;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Container(
      key: const Key('studioCard'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.accent,
        borderRadius: const BorderRadius.all(MzRadius.l),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.yourStudio.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.display(16, color: p.onAccent),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    l.studioCounts(projects, elements),
                    if (templates > 0) l.studioTemplates(templates),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(
                    size: 12,
                    color: p.onAccent,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatBytes(bytes),
            style: MzType.display(16, color: p.onAccent),
          ),
        ],
      ),
    );
  }
}

/// How the caches split the space they use, one colour per cache.
class _StorageBar extends StatelessWidget {
  const _StorageBar({required this.sizes, required this.keys});

  final Map<String, int>? sizes;
  final List<String> keys;

  static final colours = [
    MzColors.accent,
    MzColors.clip('text'),
    MzColors.clip('audio'),
    MzColors.clip('video'),
    MzColors.clip('shape'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final total = sizes?.values.fold(0, (a, b) => a + b) ?? 0;
    return ClipRRect(
      borderRadius: const BorderRadius.all(MzRadius.pill),
      child: SizedBox(
        height: 8,
        child: total == 0
            ? ColoredBox(color: p.raised)
            : Row(
                children: [
                  for (final (i, k) in keys.indexed)
                    if ((sizes![k] ?? 0) > 0)
                      Expanded(
                        flex: (sizes![k]! * 1000 ~/ total).clamp(1, 1000),
                        child: ColoredBox(color: colours[i]),
                      ),
                ],
              ),
      ),
    );
  }
}

class _CacheRow extends StatelessWidget {
  const _CacheRow({
    super.key,
    required this.colour,
    required this.name,
    required this.size,
    required this.clear,
  });

  final Color colour;
  final String name;
  final String size;
  final Widget clear;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(
                    size: 14,
                    color: p.text,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(size, style: MzType.body(size: 12, color: p.textMuted)),
              ],
            ),
          ),
          clear,
        ],
      ),
    );
  }
}
