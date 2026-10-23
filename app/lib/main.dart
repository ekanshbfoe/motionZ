import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app/services.dart';
import 'src/rust/api/engine.dart' as engine;
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init();
  final services = await AppServices.local();
  FlutterError.onError = (details) => services.crashes.record(details.exception, details.stack ?? StackTrace.current);
  PlatformDispatcher.instance.onError = (error, stack) {
    services.crashes.record(error, stack, fatal: true);
    return true;
  };
  runApp(ServicesScope(services: services, child: const MotionZApp()));
}

class MotionZApp extends StatelessWidget {
  const MotionZApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'motionZ',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF6C5CE7), brightness: Brightness.dark),
      home: Scaffold(
        body: Center(child: Text('motionZ engine ${engine.engineVersion()}')),
      ),
    );
  }
}
