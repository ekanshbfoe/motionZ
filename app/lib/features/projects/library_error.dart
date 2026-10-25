import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'library.dart';

/// Shown instead of "no projects" when the library could not be read, with a way to try again.
class LibraryErrorNote extends StatelessWidget {
  const LibraryErrorNote({super.key, required this.library});
  final ProjectLibrary library;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return Container(
      key: const Key('libraryError'),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        border: Border.all(color: p.line, width: 1.5),
        borderRadius: const BorderRadius.all(MzRadius.l),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: p.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.libraryLoadFailed,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: MzType.body(size: 13, color: p.text),
            ),
          ),
          TextButton(
            key: const Key('libraryRetry'),
            onPressed: library.refresh,
            child: Text(l.retry),
          ),
        ],
      ),
    );
  }
}
