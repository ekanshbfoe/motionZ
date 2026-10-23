import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app/services.dart';
import 'features/preview/preview_demo_page.dart';
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  final services = await start();
  FlutterError.onError = (details) => services.crashes.record(details.exception, details.stack ?? StackTrace.current);
  PlatformDispatcher.instance.onError = (error, stack) {
    services.crashes.record(error, stack, fatal: true);
    return true;
  };
}

bool _engineReady = false;

/// Starts the engine and the app. Tests call this directly so the test framework keeps its own
/// error handlers.
Future<AppServices> start() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!_engineReady) {
    await RustLib.init();
    _engineReady = true;
  }
  final services = await AppServices.local();
  runApp(ServicesScope(services: services, child: const MotionZApp()));
  return services;
}

class MotionZApp extends StatelessWidget {
  const MotionZApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'motionZ',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF6C5CE7), brightness: Brightness.dark),
      home: const PreviewDemoPage(),
    );
  }
}
