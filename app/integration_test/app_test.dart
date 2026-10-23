import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motionz/main.dart' as app;
import 'package:motionz/src/rust/api/engine.dart' as engine;
import 'package:motionz/src/rust/api/preview.dart' as preview;

import 'support/report.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots, engine answers, preview renders the animated demo', (tester) async {
    final started = DateTime.now();
    await app.start();
    await tester.pump(const Duration(milliseconds: 500));
    final bootMs = DateTime.now().difference(started).inMilliseconds;

    expect(engine.ping(value: 7), 7);
    expect(find.byKey(const Key('enginePreview')), findsOneWidget);

    // Let the render thread play for three seconds while Flutter keeps compositing.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final s = preview.previewStats();
    final centre = await preview.previewProbe(x: s.width ~/ 2, y: s.height ~/ 2);
    final corner = await preview.previewProbe(x: 2, y: 2);

    await Report.write(binding, 'preview', {
      'engineVersion': engine.engineVersion(),
      'bootMs': bootMs,
      'attached': s.attached,
      'framesRendered': s.framesRendered,
      'output': '${s.width}x${s.height}',
      'renderMsMean': s.renderMsMean,
      'renderMsP95': s.renderMsP95,
      'intervalMsMean': s.intervalMsMean,
      'intervalMsP95': s.intervalMsP95,
      'gpu': s.gpuRenderer,
      'error': s.lastError,
      'centrePixel': centre,
      'cornerPixel': corner,
    });

    expect(s.lastError, isNull);
    expect(s.attached, isTrue);
    expect(s.framesRendered, greaterThan(60), reason: 'at least ~20 fps over 3 s');
    expect(centre, isNotNull);
    expect(centre![3], 255, reason: 'scene is opaque');
    expect(corner, isNotNull);
  });
}
