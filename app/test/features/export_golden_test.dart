import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/scale.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/export/export_page.dart';

import '../support/devices.dart';
import '../support/fake_backend.dart';
import '../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  /// The export screen on a small phone, as the app scales it.
  Future<FakeBackend> page(WidgetTester tester, {double text = 1}) async {
    deviceView(tester, MzDevice.small, text: text);
    final backend = FakeBackend();
    final id = await backend.create(
      title: 'Summer promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0,
    );
    await backend.open(id);
    await backend.addShape('rectangle', 0);
    final view = await backend.addText('Title', 2000);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: motionZTheme(),
        builder: (_, child) => MzScaledApp(child: child!),
        home: ExportPage(
          backend: backend,
          platform: FakeExportPlatform(),
          title: 'Summer promo',
          width: 1080,
          height: 1920,
          fps: 30,
          playheadMs: 0,
          exportsDir: () async => Directory.systemTemp.createTempSync('mz-ex'),
          pending: MemoryPendingExports(),
          projectId: id,
          clips: view.elements,
          durationMs: 10000,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> shot(WidgetTester tester, String name) => expectLater(
    find.byType(MzScaledApp),
    matchesGoldenFile('goldens/export_$name.png'),
  );

  testWidgets('export · setup', (tester) async {
    await page(tester);
    await shot(tester, 'setup');
  });

  testWidgets('export · rendering', (tester) async {
    final b = await page(tester);
    b.exportPolls = 10;
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await shot(tester, 'progress');
    b.exportPolls = 0;
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
  });

  testWidgets('export · done', (tester) async {
    final b = await page(tester);
    b.exportPolls = 2;
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    await shot(tester, 'done');
  });

  testWidgets('export · failed', (tester) async {
    final b = await page(tester);
    b
      ..exportPolls = 2
      ..exportFails = true;
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    await shot(tester, 'failed');
  });

  testWidgets('export fits a small phone at 130% text', (tester) async {
    final b = await page(tester, text: 1.3);
    await tester.drag(
      find.byKey(const Key('exportOptions')),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    b.exportPolls = 2;
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shareExport')), findsOneWidget);
  });
}
