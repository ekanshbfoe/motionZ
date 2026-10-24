import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/settings/app_settings.dart';
import '../home/create_project_sheet.dart';
import '../shell/app_shell.dart';

/// Asks for a new project's settings, creates it (in `groupId` when given), remembers its
/// format and opens it in the editor.
Future<void> createProjectFlow(BuildContext context, {String? groupId}) async {
  final shell = ShellScope.of(context);
  final settings = SettingsScope.maybeOf(context);
  final spec = await CreateProjectSheet.show(context);
  if (spec == null || !context.mounted) return;
  final backend = shell.library.backend;
  final id = await backend.create(
    title: spec.title,
    width: spec.width,
    height: spec.height,
    fps: spec.fps,
    durationMs: spec.durationMs,
    backgroundRgba: spec.backgroundRgba,
  );
  if (groupId != null) await backend.assignGroup(id, groupId);
  await settings?.usedFormat(
    ProjectFormat(
      width: spec.width,
      height: spec.height,
      fps: spec.fps,
      backgroundRgba: spec.backgroundRgba,
    ),
  );
  await shell.library.refresh();
  await shell.openEditor(id);
}
