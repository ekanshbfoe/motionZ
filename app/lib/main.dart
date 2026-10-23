import 'package:flutter/material.dart';

import 'src/rust/api/engine.dart' as engine;
import 'src/rust/frb_generated.dart';

Future<void> main() async {
  await RustLib.init();
  runApp(const MotionZApp());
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
