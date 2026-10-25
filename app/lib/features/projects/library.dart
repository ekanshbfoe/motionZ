import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/export/export_platform.dart';
import '../../data/platform/incoming_files.dart';
import '../../data/projects/editor_backend.dart';
import 'formats.dart' show safeFileName;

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

  /// The workspace: projects and Your templates, so a template can be opened and edited as soon
  /// as it is added.
  List<ProjectInfo> get projects => [
    for (final p in _all ?? const <ProjectInfo>[])
      if (p.kind == 'project' || p.kind == 'template') p,
  ];

  List<ProjectInfo> get elements => [
    for (final p in _all ?? const <ProjectInfo>[])
      if (p.kind == 'element') p,
  ];

  /// Your templates (ADR-0022), most recently added first.
  List<ProjectInfo> get templates => [
    for (final p in _all ?? const <ProjectInfo>[])
      if (p.kind == 'template') p,
  ]..sort((a, b) => b.addedAt.compareTo(a.addedAt));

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

  /// Projects and templates by when they were last added, opened or edited, newest first.
  List<ProjectInfo> get recent {
    final l = [...projects];
    l.sort((a, b) => lastTouched(b).compareTo(lastTouched(a)));
    return l;
  }

  static int lastTouched(ProjectInfo p) =>
      [p.openedAt, p.modifiedAt, p.addedAt].reduce((a, b) => a > b ? a : b);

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
    _dropCopy(path);
    await refresh();
    return id;
  }

  /// Packages handed over by other apps or the picker are copied into `cache/incoming/` first;
  /// once imported, their media lives in the store and the copy only takes space.
  static void _dropCopy(String path) {
    if (!path.contains('/incoming/')) return;
    try {
      File(path).deleteSync();
    } on FileSystemException {
      // Only space: the cache is cleared from Settings too.
    }
  }

  /// Lets the user pick a `.mzp` package and keeps it in Your templates; returns the template's
  /// id, or null when they backed out. Anything that is not a package throws [NotAPackage].
  Future<String?> pickTemplate() async {
    final path = await (pickPackage ?? _pickPackage)();
    if (path == null) return null;
    final name = packageName(path);
    // The picker cannot filter by extension everywhere, so the name and contents are checked.
    if (!name.toLowerCase().endsWith('.mzp')) throw NotAPackage(name);
    final String id;
    try {
      id = await backend.importTemplate(path);
    } catch (e) {
      // Only a file that is not a readable package is "not a .mzp"; a full disk or a
      // package from a newer app keeps its own reason.
      if (isPackageError(e)) throw NotAPackage(name);
      rethrow;
    }
    _dropCopy(path);
    await refresh();
    return id;
  }

  /// The file's own name: the platform side prefixes copies with a time stamp.
  static String packageName(String path) =>
      path.split(RegExp(r'[/\\]')).last.replaceFirst(RegExp(r'^\d+-'), '');

  /// Copies a project into Your templates; returns the template's id.
  Future<String> saveAsTemplate(ProjectInfo p) async {
    final id = await backend.saveAsTemplate(p.id);
    await refresh();
    return id;
  }

  /// Starts a new project from a template; returns the project's id.
  Future<String> useTemplate(ProjectInfo t) async {
    final id = await backend.useTemplate(t.id);
    await refresh();
    return id;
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
    final safe = safeFileName(p.title);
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
  /// A failure is not remembered: the next look tries again.
  Future<String?> thumbnail(ProjectInfo p, {int maxSide = 360}) {
    final key = '${p.id}-${p.modifiedAt}-$maxSide';
    return _thumbs.putIfAbsent(
      key,
      () => backend
          .thumbnail(p.id, maxSide)
          .then<String?>(
            (v) => v,
            onError: (Object _) {
              _thumbs.remove(key);
              return null;
            },
          ),
    );
  }

  /// Forgets every cover path, after their files were deleted (Settings → Clear thumbnails).
  void forgetThumbnails() {
    _thumbs.clear();
    notifyListeners();
  }
}

/// Whether an engine error means the file is not a usable motionZ package.
bool isPackageError(Object e) {
  final m = e.toString().toLowerCase();
  return m.contains('package:') ||
      m.contains('malformed') ||
      m.contains('no format version') ||
      m.contains('not a package');
}

/// A picked file that is not a motionZ package (or a damaged one).
class NotAPackage implements Exception {
  const NotAPackage(this.name);
  final String name;

  @override
  String toString() => 'not a motionZ package: $name';
}
