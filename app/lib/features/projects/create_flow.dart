import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/settings/app_settings.dart';
import '../create/build_sheet.dart';
import '../shell/app_shell.dart';

/// Opens the Build Sheet, creates the project or element it describes (in its group, making a
/// new group first when asked), remembers the format and opens it in the editor.
Future<void> createProjectFlow(
  BuildContext context, {
  String? groupId,
  String kind = 'project',
}) async {
  final shell = ShellScope.of(context);
  final settings = SettingsScope.maybeOf(context);
  final library = shell.library;
  final r = await BuildSheet.show(
    context,
    initial: settings?.nextFormat ?? const ProjectFormat(),
    kind: kind,
    groups: library.groups,
    groupId: groupId,
    elementCount: library.elements.length,
  );
  if (r == null || !context.mounted) return;
  final backend = library.backend;
  final id = await backend.create(
    title: r.title,
    width: r.width,
    height: r.height,
    fps: r.fps,
    durationMs: r.durationMs,
    backgroundRgba: r.backgroundRgba,
    kind: r.kind,
  );
  final group = r.newGroup != null
      ? (await backend.createGroup(r.newGroup!)).id
      : r.groupId;
  if (group != null) await backend.assignGroup(id, group);
  if (r.kind == 'project') await settings?.usedFormat(r.format);
  await library.refresh();
  await shell.openEditor(id);
}
