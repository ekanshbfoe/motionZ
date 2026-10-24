import 'data/platform/incoming_files.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app/services.dart';
import 'data/fonts/font_manager.dart';
import 'data/projects/editor_backend.dart';
import 'design/theme.dart';
import 'features/home/home_page.dart';
import 'src/rust/api/project.dart' as projects;
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  final services = await start();
  FlutterError.onError = (details) => services.crashes.record(
    details.exception,
    details.stack ?? StackTrace.current,
  );
  PlatformDispatcher.instance.onError = (error, stack) {
    services.crashes.record(error, stack, fatal: true);
    return true;
  };
}

bool _engineReady = false;

/// Starts the engine and the app. Tests call this directly (optionally with another home screen)
/// so the test framework keeps its own error handlers.
Future<AppServices> start({Widget? home}) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!_engineReady) {
    await RustLib.init();
    _engineReady = true;
  }
  final services = await AppServices.local();
  final user = services.auth.currentUser;
  await projects.projectsInit(
    userRoot: services.storage.userDir(user.id).path,
    cacheDir: services.storage.cacheRoot.path,
    deviceId: await _deviceId(services),
  );
  final fonts = FontManager(
    dir: services.storage.fontsDir(),
    backend: const EngineBackend(),
  );
  // Fonts downloaded earlier render from the first frame.
  await fonts.registerDownloaded();
  runApp(
    ServicesScope(
      services: services,
      child: MotionZApp(home: home, fonts: fonts),
    ),
  );
  return services;
}

/// A random id for this installation, kept in device settings (identifies edits for future sync).
Future<String> _deviceId(AppServices services) async {
  final f = File('${services.storage.deviceSettingsDir().path}/device_id');
  try {
    if (await f.exists()) return (await f.readAsString()).trim();
    await f.parent.create(recursive: true);
    final r = Random.secure();
    final id = List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await f.writeAsString(id, flush: true);
    return id;
  } on FileSystemException {
    return 'unknown';
  }
}

class MotionZApp extends StatelessWidget {
  const MotionZApp({super.key, this.home, this.fonts});
  final Widget? home;
  final FontManager? fonts;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'motionZ',
      theme: motionZTheme(),
      home:
          home ??
          HomePage(
            backend: const EngineBackend(),
            fonts: fonts,
            incoming: MethodChannelIncomingFiles(),
          ),
    );
  }
}
