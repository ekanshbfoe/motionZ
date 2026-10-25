import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/export/export_platform.dart';
import '../../data/platform/incoming_files.dart';
import '../../data/projects/editor_backend.dart';

/// The user's projects, groups and elements as the Home, Projects and Templates tabs see them
/// (ADR-0020), with the actions they share: import, share as a package, duplicate, delete,
/// groups and thumbnails.
class ProjectLibrary extends ChangeNotifier {
  ProjectLibrary({
    required this.backend,
    this.exportPlatform,
    this.exportsDir,
    this.pickPackage,
  });

  final EditorBackend backend;

  /// Sharing packages (the platform channel by default).
  final ExportPlatform? exportPlatform;
  final Future<Directory> Function()? exportsDir;

  /// Picks a package file to import (the system file picker by default).
  final Future<String?> Function()? pickPackage;

  List<ProjectInfo>? _all;
  List<GroupInfo> _groups = const [];
  Object? error;

  /// Everything in the store (projects and elements), or null before the first load.
  List<ProjectInfo>? get all => _all;

  List<ProjectInfo> get projects => [
    for (final p in _all ?? const <ProjectInfo>[])
      if (p.kind == 'project') p,
  ];

  List<ProjectInfo> get elements => [
    for (final p in _all ?? const <ProjectInfo>[])
      if (p.kind == 'element') p,
  ];

  List<GroupInfo> get groups => _groups;

  /// Projects in a group.
  List<ProjectInfo> inGroup(String groupId) => [
    for (final p in projects)
      if (p.group == groupId) p,
  ];

  GroupInfo? groupOf(ProjectInfo p) {
    for (final g in _groups) {
      if (g.id == p.group) return g;
    }
    return null;
  }

  /// Projects by when they were last opened or edited, newest first.
  List<ProjectInfo> get recent {
    final l = [...projects];
    l.sort((a, b) => lastTouched(b).compareTo(lastTouched(a)));
    return l;
  }

  static int lastTouched(ProjectInfo p) =>
      p.openedAt > p.modifiedAt ? p.openedAt : p.modifiedAt;

  Future<void> refresh() async {
    try {
      final all = await backend.list();
      final groups = await backend.groups();
      _all = all;
      _groups = groups;
      error = null;
    } catch (e) {
      error = e;
    }
    notifyListeners();
  }

  /// Imports a `.mzp` package; returns the new project's id.
  Future<String> importPackage(String path) async {
    final id = await backend.importPackage(path);
    await refresh();
    return id;
  }

  /// Lets the user pick a package and imports it; null when they backed out.
  Future<String?> pickAndImport() async {
    final path = await (pickPackage ?? _pickPackage)();
    return path == null ? null : importPackage(path);
  }

  /// Android's own picker asks for `.mzp` types only; elsewhere the plugin filters by extension.
  static Future<String?> _pickPackage() async {
    if (Platform.isAndroid) return MethodChannelIncomingFiles.pickPackage();
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mzp'],
    );
    if (files.isEmpty) return null;
    final f = files.single;
    if (f.path != null) return f.path;
    // A content URI: copy it somewhere the engine can read.
    final tmp = '${(await getTemporaryDirectory()).path}/import-${f.name}';
    await f.xFile.saveTo(tmp);
    return tmp;
  }

  /// Writes the project as a `.mzp` package and opens the share sheet.
  Future<void> sharePackage(ProjectInfo p) async {
    final dir =
        await (exportsDir ??
            () async =>
                Directory('${(await getTemporaryDirectory()).path}/exports')
                    .create(recursive: true))();
    final safe = p.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    final path = '${dir.path}/${safe.isEmpty ? 'project' : safe}.mzp';
    await backend.exportPackage(p.id, path);
    await (exportPlatform ?? MethodChannelExportPlatform()).share(
      path,
      'application/x-motionz',
    );
  }

  Future<void> duplicate(ProjectInfo p, String title) async {
    await backend.duplicate(p.id, title);
    await refresh();
  }

  Future<void> rename(ProjectInfo p, String title) async {
    await backend.rename(p.id, title);
    await refresh();
  }

  Future<void> delete(ProjectInfo p) async {
    await backend.delete(p.id);
    await refresh();
  }

  Future<GroupInfo> createGroup(String name) async {
    final g = await backend.createGroup(name);
    await refresh();
    return g;
  }

  Future<void> renameGroup(GroupInfo g, String name) async {
    await backend.renameGroup(g.id, name);
    await refresh();
  }

  Future<void> deleteGroup(GroupInfo g) async {
    await backend.deleteGroup(g.id);
    await refresh();
  }

  Future<void> assignGroup(ProjectInfo p, String? groupId) async {
    await backend.assignGroup(p.id, groupId);
    await refresh();
  }

  final _thumbs = <String, Future<String?>>{};

  /// The path of the project's cover, rendered once per edit; null when it cannot be made.
  Future<String?> thumbnail(ProjectInfo p, {int maxSide = 360}) =>
      _thumbs.putIfAbsent(
        '${p.id}-${p.modifiedAt}-$maxSide',
        () => backend
            .thumbnail(p.id, maxSide)
            .then<String?>((v) => v, onError: (Object _) => null),
      );
}
