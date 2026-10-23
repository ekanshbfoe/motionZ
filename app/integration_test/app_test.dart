import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motionz/main.dart' as app;
import 'package:motionz/src/rust/api/engine.dart' as engine;

import 'support/report.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots and the engine answers', (tester) async {
    final started = DateTime.now();
    await app.main();
    await tester.pumpAndSettle();

    expect(engine.ping(value: 7), 7);
    expect(find.textContaining('motionZ engine'), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);

    await Report.write(binding, 'boot', {
      'engineVersion': engine.engineVersion(),
      'bootMs': DateTime.now().difference(started).inMilliseconds,
    });
  });
}
