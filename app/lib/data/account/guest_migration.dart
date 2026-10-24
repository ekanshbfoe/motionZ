import 'dart:convert';
import 'dart:io';

import '../storage/storage_layout.dart';

/// Moves a guest's projects and media into a signed-in account's directory on first sign-in
/// (ADR-0010). Media merge by content hash; a project present on both sides keeps the newer
/// revision. Nothing in the engine or UI changes: the project store simply opens the account's
/// directory afterwards.
class GuestMigration {
  GuestMigration(this.storage);
  final StorageLayout storage;

  /// Returns how many projects moved.
  Future<int> migrate({
    required String fromUser,
    required String toUser,
  }) async {
    final fromProjects = storage.projectsDir(fromUser);
    final toProjects = storage.projectsDir(toUser);
    final fromMedia = storage.mediaDir(fromUser);
    final toMedia = storage.mediaDir(toUser);
    await toProjects.create(recursive: true);
    await toMedia.create(recursive: true);
    if (await fromMedia.exists()) {
      await for (final f in fromMedia.list()) {
        if (f is! File) continue;
        final dst = File('${toMedia.path}/${f.uri.pathSegments.last}');
        // The same name is the same content (named by SHA-256).
        if (await dst.exists()) {
          await f.delete();
        } else {
          await _move(f, dst);
        }
      }
    }
    var moved = 0;
    if (await fromProjects.exists()) {
      await for (final d in fromProjects.list()) {
        if (d is! Directory) continue;
        final dst = Directory(
          '${toProjects.path}/${d.uri.pathSegments.where((s) => s.isNotEmpty).last}',
        );
        if (await dst.exists()) {
          if (await _revision(d) <= await _revision(dst)) {
            await d.delete(recursive: true);
            continue;
          }
          await dst.delete(recursive: true);
        }
        await d.rename(dst.path);
        moved++;
      }
    }
    return moved;
  }

  static Future<void> _move(File f, File dst) async {
    try {
      await f.rename(dst.path);
    } on FileSystemException {
      // Another file system: copy, then remove.
      await f.copy(dst.path);
      await f.delete();
    }
  }

  static Future<int> _revision(Directory project) async {
    try {
      final j = jsonDecode(
        await File('${project.path}/summary.json').readAsString(),
      ) as Map;
      return (j['revision'] as num).toInt();
    } catch (_) {
      return -1;
    }
  }
}
