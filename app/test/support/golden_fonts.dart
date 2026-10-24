import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real fonts so goldens show type and icons instead of test boxes: the bundled
/// Archivo and the SDK's Material Icons.
Future<void> loadGoldenFonts() async {
  final archivo = FontLoader('Archivo')
    ..addFont(rootBundle.load('assets/fonts/Archivo.ttf'));
  await archivo.load();
  final sdk =
      Platform.environment['FLUTTER_ROOT'] ??
      File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final icons = File(
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

/// A phone-sized surface (390×844 logical px) for goldens; `tablet` is 800×1280.
void phoneView(WidgetTester tester, {bool tablet = false}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = tablet
      ? const Size(1600, 2560)
      : const Size(780, 1688);
  addTearDown(tester.view.reset);
}
