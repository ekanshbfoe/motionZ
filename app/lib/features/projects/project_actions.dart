import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../shell/app_shell.dart';
import 'library.dart';

/// The ⋯ menu of a project card: open, rename, duplicate, share as a package, delete.
Future<void> showProjectActions(
  BuildContext context,
  ProjectLibrary library,
  ProjectInfo project,
) async {
  final l = context.l10n;
  final shell = ShellScope.maybeOf(context);
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) {
      Widget row(
        String key,
        IconData icon,
        String title, {
        bool danger = false,
      }) => ListTile(
        key: Key('action-$key'),
        leading: Icon(icon, color: danger ? MzColors.danger : null),
        title: Text(
          title,
          style: MzType.body(
            size: 15,
            weight: FontWeight.w600,
            color: danger ? MzColors.danger : null,
          ),
        ),
        onTap: () => Navigator.pop(c, key),
      );
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                project.title,
                style: MzType.title(color: MzPalette.of(c).text),
              ),
            ),
            if (shell != null) row('open', Icons.edit_outlined, l.open),
            row('rename', Icons.drive_file_rename_outline, l.rename),
            row('duplicate', Icons.copy_all_outlined, l.duplicate),
            row('package', Icons.ios_share, l.sharePackage),
            row('delete', Icons.delete_outline, l.delete, danger: true),
          ],
        ),
      );
    },
  );
  if (action == null || !context.mounted) return;
  try {
    switch (action) {
      case 'open':
        await shell?.openEditor(project.id);
      case 'rename':
        final name = await askName(
          context,
          title: l.renameTitle,
          initial: project.title,
        );
        if (name != null) await library.rename(project, name);
      case 'duplicate':
        await library.duplicate(project, '${project.title} copy');
      case 'package':
        await library.sharePackage(project);
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(c.l10n.deleteTitle(project.title)),
            content: Text(c.l10n.cannotUndo),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(c.l10n.cancel),
              ),
              FilledButton(
                key: const Key('confirmDelete'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(c.l10n.delete),
              ),
            ],
          ),
        );
        if (ok == true) await library.delete(project);
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.packageFailed('$e'))));
    }
  }
}

/// Asks for a name in a small dialog; null when cancelled or empty.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final ctrl = TextEditingController(text: initial);
  final name = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        key: const Key('nameField'),
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: c.l10n.name),
        onSubmitted: (v) => Navigator.pop(c, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(c.l10n.cancel),
        ),
        FilledButton(
          key: const Key('saveName'),
          onPressed: () => Navigator.pop(c, ctrl.text),
          child: Text(c.l10n.save),
        ),
      ],
    ),
  );
  ctrl.dispose();
  final t = name?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Reused by Home and Projects: a row "TITLE ····· View all →".
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
    this.actionKey,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: MzType.display(22, color: p.text),
            ),
          ),
          if (action != null)
            TextButton(
              key: actionKey,
              onPressed: onAction,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action!,
                    style: MzType.body(
                      size: 14,
                      color: p.accentText,
                      weight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_forward, size: 20, color: p.accentText),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A page title in display type, with optional buttons on the right.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.trailing = const []});
  final String title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: MzType.display(34, color: MzPalette.of(context).text),
          ),
        ),
        ...trailing,
      ],
    ),
  );
}
