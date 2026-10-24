import 'dart:io';

import 'package:flutter/widgets.dart';

import '../data/auth/auth_service.dart';
import '../data/config/remote_config.dart';
import '../data/diagnostics/diagnostics.dart';
import '../data/entitlements/entitlement_service.dart';
import '../data/storage/storage_layout.dart';
import '../data/sync/sync_service.dart';

/// Every account- or cloud-shaped service, created once at the app root (ADR-0010).
/// Swapping a local implementation for a backed one happens only here.
class AppServices {
  AppServices({
    required this.storage,
    required this.auth,
    required this.sync,
    required this.entitlements,
    required this.config,
    required this.analytics,
    required this.crashes,
  });

  final StorageLayout storage;
  final AuthService auth;
  final SyncService sync;
  final EntitlementService entitlements;
  final RemoteConfig config;
  final Analytics analytics;
  final CrashReporter crashes;

  /// The v1 offline configuration.
  static Future<AppServices> local() async {
    final storage = await StorageLayout.resolve();
    return AppServices(
      storage: storage,
      auth: LocalGuestAuth(),
      sync: NoopSync(),
      entitlements: AllFeaturesUnlocked(),
      config: const LocalDefaultsConfig(),
      analytics: const NoAnalytics(),
      crashes: LocalLogCrashReporter(
        storage.diagnosticsDir().file('crash.log'),
      ),
    );
  }
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    super.key,
    required this.services,
    required super.child,
  });
  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ServicesScope>();
    assert(scope != null, 'ServicesScope missing above $context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(ServicesScope oldWidget) =>
      !identical(services, oldWidget.services);
}

extension on Directory {
  File file(String name) => File('$path/$name');
}
