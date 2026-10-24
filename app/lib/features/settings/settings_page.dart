import 'package:flutter/material.dart';

import '../../data/settings/app_settings.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../export/export_options.dart' show formatBytes;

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

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.settings,
    required this.caches,
    required this.shareDiagnostics,
  });

  final AppSettings settings;
  final CacheInspector caches;
  final Future<void> Function() shareDiagnostics;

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

  Future<void> _measure() async {
    final s = await widget.caches.sizes();
    if (mounted) setState(() => sizes = s);
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(
      MzSpace.l,
      MzSpace.xl,
      MzSpace.l,
      MzSpace.s,
    ),
    child: Text(t, style: Theme.of(context).textTheme.labelLarge),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = widget.settings;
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
      appBar: AppBar(title: Text(l.settings)),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          children: [
            _title(l.previewQuality),
            RadioGroup<String>(
              groupValue: s.preview,
              onChanged: (v) => s.setPreview(v!),
              child: Column(
                children: [
                  for (final MapEntry(key: k, value: (name, hint))
                      in previews.entries)
                    RadioListTile<String>(
                      key: Key('preview-$k'),
                      value: k,
                      title: Text(name),
                      subtitle: Text(hint),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MzSpace.l),
              child: Text(
                l.previewNote,
                style: const TextStyle(color: MzColors.textMuted),
              ),
            ),
            _title(l.language),
            ListTile(
              key: const Key('language'),
              title: Text(
                s.language == null
                    ? l.systemLanguage
                    : languages[s.language] ?? s.language!,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showModalBottomSheet<String>(
                  context: context,
                  builder: (c) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ListTile(
                          key: const Key('lang-system'),
                          title: Text(l.systemLanguage),
                          onTap: () => Navigator.pop(c, ''),
                        ),
                        for (final MapEntry(:key, :value) in languages.entries)
                          ListTile(
                            key: Key('lang-$key'),
                            title: Text(value),
                            onTap: () => Navigator.pop(c, key),
                          ),
                      ],
                    ),
                  ),
                );
                if (picked != null) {
                  await s.setLanguage(picked.isEmpty ? null : picked);
                }
              },
            ),
            _title(l.storage),
            for (final MapEntry(:key, :value) in caches.entries)
              ListTile(
                key: Key('cache-$key'),
                title: Text(value),
                subtitle: Text(
                  sizes == null ? '…' : formatBytes(sizes![key] ?? 0),
                ),
                trailing: TextButton(
                  key: Key('clear-$key'),
                  onPressed: (sizes?[key] ?? 0) == 0
                      ? null
                      : () async {
                          await widget.caches.clear(key);
                          await _measure();
                        },
                  child: Text(l.clear),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: MzSpace.l),
              child: Text(
                l.storageNote,
                style: const TextStyle(color: MzColors.textMuted),
              ),
            ),
            _title(l.diagnostics),
            ListTile(
              key: const Key('shareDiagnostics'),
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(l.shareDiagnostics),
              subtitle: Text(l.diagnosticsNote),
              onTap: widget.shareDiagnostics,
            ),
            _title(l.about),
            ListTile(
              key: const Key('licenses'),
              title: Text(l.licenses),
              onTap: () =>
                  showLicensePage(context: context, applicationName: 'motionZ'),
            ),
            const SizedBox(height: MzSpace.xl),
          ],
        ),
      ),
    );
  }
}
