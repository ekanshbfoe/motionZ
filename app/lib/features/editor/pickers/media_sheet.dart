import 'package:flutter/material.dart';

import '../../../design/components/components.dart';
import '../../../design/tokens.dart';
import '../../../l10n/l10n.dart';

/// Where new media comes from: the phone's photo picker or any file (P15).
class MediaSheet extends StatelessWidget {
  const MediaSheet({super.key, this.scroll});
  final ScrollController? scroll;

  /// Returns `photos` or `files`, or null.
  static Future<String?> show(BuildContext context) => showMzSheet<String>(
    context: context,
    initial: 0.42,
    min: 0.3,
    max: 0.6,
    builder: (_, scroll) => MediaSheet(scroll: scroll),
  );

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    Widget option(String key, IconData icon, String title, String sub) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: p.card,
            borderRadius: const BorderRadius.all(MzRadius.l),
            child: InkWell(
              key: Key('media-$key'),
              borderRadius: const BorderRadius.all(MzRadius.l),
              onTap: () => Navigator.of(context).pop(key),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.raised,
                        borderRadius: const BorderRadius.all(MzRadius.m),
                      ),
                      child: Icon(icon, size: MzSize.iconM, color: p.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: MzType.title(size: 14, color: p.text),
                          ),
                          Text(
                            sub,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: MzType.body(size: 12, color: p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: p.textMuted),
                  ],
                ),
              ),
            ),
          ),
        );
    return MzSheet(
      title: l.addMedia,
      body: ListView(
        controller: scroll,
        children: [
          option(
            'photos',
            Icons.photo_library_outlined,
            l.photosVideos,
            l.photosVideosHint,
          ),
          option('files', Icons.folder_open, l.filesSource, l.filesHint),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              l.mediaNote,
              style: MzType.body(size: 12, color: p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
