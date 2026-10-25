import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../editor/editor_controller.dart' show EditorController;
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../shell/app_shell.dart';
import '../templates/your_templates_page.dart';
import 'library.dart';

/// The ⋯ menu of a project card: open, rename, duplicate, save as a template, share as a
/// package, delete.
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
        leading: Icon(
          icon,
          color: danger ? MzPalette.of(context).danger : null,
        ),
        title: Text(
          title,
          style: MzType.body(
            size: 15,
            weight: FontWeight.w600,
            color: danger ? MzPalette.of(context).danger : null,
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
            if (project.kind != 'element')
              row('group', Icons.drive_file_move_outline, l.moveToGroup),
            row('duplicate', Icons.copy_all_outlined, l.duplicate),
            if (project.kind == 'project')
              row('template', Icons.bookmark_add_outlined, l.saveAsTemplate),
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
      case 'group':
        await _moveToGroup(context, library, project);
      case 'duplicate':
        await library.duplicate(project, l.copyOf(project.title));
      case 'template':
        await library.saveAsTemplate(project);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              key: const Key('savedAsTemplate'),
              // A snackbar with an action stays until dismissed unless told otherwise.
              persist: false,
              duration: const Duration(seconds: 4),
              content: Text(l.savedAsTemplate(project.title)),
              action: shell == null
                  ? null
                  : SnackBarAction(
                      label: l.viewTemplates,
                      onPressed: () {
                        if (context.mounted) openYourTemplates(context);
                      },
                    ),
            ),
          );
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
      // Only sharing makes a package; every other action reports its own reason.
      final reason = EditorController.describeError(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'package'
                ? l.packageFailed(reason)
                : l.editFailed(reason),
          ),
        ),
      );
    }
  }
}

/// Asks for a name in a small dialog; null when cancelled or empty.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(title: title, initial: initial),
  );
  final t = name?.trim();
  return t == null || t.isEmpty ? null : t;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});
  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('nameField'),
      controller: _ctrl,
      autofocus: true,
      decoration: InputDecoration(hintText: context.l10n.name),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(
        key: const Key('saveName'),
        onPressed: () => Navigator.pop(context, _ctrl.text),
        child: Text(context.l10n.save),
      ),
    ],
  );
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
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MzType.display(16, color: p.text),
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
                      size: 12,
                      color: p.accentText,
                      weight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.arrow_forward,
                    size: MzSize.iconS,
                    color: p.accentText,
                  ),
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
    padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MzType.display(24, color: MzPalette.of(context).text),
          ),
        ),
        ...trailing,
      ],
    ),
  );
}

/// Picks a group for the project (or none, or a new one).
Future<void> _moveToGroup(
  BuildContext context,
  ProjectLibrary library,
  ProjectInfo project,
) async {
  final l = context.l10n;
  const none = '';
  const fresh = '+';
  final pick = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            key: const Key('group-none'),
            leading: const Icon(Icons.block),
            title: Text(l.noGroup),
            selected: project.group == null,
            onTap: () => Navigator.pop(c, none),
          ),
          for (final g in library.groups)
            ListTile(
              key: Key('pick-group-${g.id}'),
              leading: const Icon(Icons.folder),
              title: Text(g.name),
              selected: project.group == g.id,
              onTap: () => Navigator.pop(c, g.id),
            ),
          ListTile(
            key: const Key('group-new'),
            leading: const Icon(Icons.create_new_folder_outlined),
            title: Text(l.newGroup),
            onTap: () => Navigator.pop(c, fresh),
          ),
        ],
      ),
    ),
  );
  if (pick == null || !context.mounted) return;
  if (pick == fresh) {
    final name = await askName(context, title: l.newGroup);
    if (name == null) return;
    final g = await library.createGroup(name);
    await library.assignGroup(project, g.id);
  } else {
    await library.assignGroup(project, pick == none ? null : pick);
  }
}
