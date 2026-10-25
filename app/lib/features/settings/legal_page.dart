import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_config.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';

/// Privacy and terms (P15): a plain-words summary, then the bundled text. Marked DRAFT until
/// the owner approves the wording.
class LegalPage extends StatefulWidget {
  const LegalPage({super.key, this.bundle});

  /// Where the texts are read from (tests pass their own).
  final AssetBundle? bundle;

  @override
  State<LegalPage> createState() => _LegalPageState();
}

class _LegalPageState extends State<LegalPage> {
  var _doc = 'privacy';
  final _texts = <String, Future<String>>{};

  Future<String> _text(String doc) => _texts[doc] ??=
      (widget.bundle ?? rootBundle).loadString('assets/legal/$doc.md');

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.privacyTerms),
        actions: [
          if (legalDraft)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  key: const Key('legalDraft'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: p.accent),
                    borderRadius: const BorderRadius.all(MzRadius.pill),
                  ),
                  child: Text(
                    l.draft,
                    style: MzType.label(color: p.accentText),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.raised,
              border: Border.all(color: p.accent, width: 1.5),
              borderRadius: const BorderRadius.all(MzRadius.l),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: MzSize.iconM,
                  color: p.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.privacySummary,
                    style: MzType.body(
                      size: 13,
                      color: p.text,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MzSegmented<String>(
            segments: [
              MzSegment('privacy', l.privacy, key: const Key('doc-privacy')),
              MzSegment('terms', l.terms, key: const Key('doc-terms')),
            ],
            selected: _doc,
            onChanged: (d) => setState(() => _doc = d),
          ),
          const SizedBox(height: 8),
          FutureBuilder<String>(
            future: _text(_doc),
            builder: (context, snap) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final line in (snap.data ?? '').split('\n'))
                  if (line.trim().isNotEmpty) _line(p, line),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A tiny Markdown subset: `#` and `##` headings, `-` bullets, paragraphs.
  Widget _line(MzPalette p, String line) {
    if (line.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Text(
          line.substring(3),
          style: MzType.title(size: 15, color: p.text),
        ),
      );
    }
    if (line.startsWith('# ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(
          line.substring(2).toUpperCase(),
          style: MzType.display(18, color: p.text),
        ),
      );
    }
    final bullet = line.startsWith('- ');
    return Padding(
      padding: EdgeInsets.only(top: 4, left: bullet ? 4 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bullet)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('•', style: MzType.body(color: p.accent)),
            ),
          Expanded(
            child: Text(
              bullet ? line.substring(2) : line,
              style: MzType.body(size: 14, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
