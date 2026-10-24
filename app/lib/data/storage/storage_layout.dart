import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// On-device directory layout, namespaced per user so a guest's data can later move to an account (ADR-0010).
class StorageLayout {
  StorageLayout({required this.root, required this.cacheRoot});

  /// Durable app files (`<files>/`).
  final Directory root;

  /// Disposable caches (`<cache>/`): proxies, thumbnails, render caches.
  final Directory cacheRoot;

  static Future<StorageLayout> resolve() async => StorageLayout(
    root: await getApplicationSupportDirectory(),
    cacheRoot: await getApplicationCacheDirectory(),
  );

  Directory userDir(String userId) =>
      Directory('${root.path}/users/${_safe(userId)}');
  Directory projectsDir(String userId) =>
      Directory('${userDir(userId).path}/projects');
  Directory mediaDir(String userId) =>
      Directory('${userDir(userId).path}/media');
  Directory userSettingsDir(String userId) =>
      Directory('${userDir(userId).path}/settings');
  Directory deviceSettingsDir() => Directory('${root.path}/device');
  Directory diagnosticsDir() => Directory('${root.path}/diagnostics');

  /// Downloaded fonts, shared by every user on the device (they are public files).
  Directory fontsDir() => Directory('${root.path}/fonts');
  Directory proxiesDir() => Directory('${cacheRoot.path}/proxies');
  Directory thumbnailsDir() => Directory('${cacheRoot.path}/thumbnails');

  static String _safe(String id) {
    if (id.isEmpty || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError.value(
        id,
        'userId',
        'must be non-empty [A-Za-z0-9_-]',
      );
    }
    return id;
  }
}
