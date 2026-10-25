import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/components/components.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/export/export_options.dart';
import 'package:motionz/features/export/export_page.dart'
    show choiceFromOptions;

import 'package:motionz/data/export/export_platform.dart';

import '../support/fake_backend.dart';

/// Scrolls the export options until `f` is built and visible.
Future<void> reveal(WidgetTester tester, Finder f, {bool up = false}) async {
  final list = find.descendant(
    of: find.byKey(const Key('exportOptions')),
    matching: find.byType(Scrollable),
  );
  if (list.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(f, up ? -120 : 120, scrollable: list.first);
  } else {
    await tester.ensureVisible(f);
  }
  await tester.pumpAndSettle();
}

void main() {
  test('options follow the choices and sizes keep the aspect', () {
    expect(sizeFor(1080, 1920, 720), (720, 1280));
    expect(sizeFor(1920, 1080, 480), (854, 480));
    const gif = ExportChoice(
      kind: ExportKind.gif,
      shortSide: 480,
      fps: 15,
      loop: false,
    );
    expect(gif.toOptions(width: 1080, height: 1920), {
      'width': 480,
      'height': 854,
      'fps': 15.0,
      'transparent': false,
      'format': 'gif',
      'gifGlobalPalette': true,
      'gifDither': true,
      'repeat': 0,
    });
    const webm = ExportChoice(
      container: 'webm',
      codec: 'vp9',
      transparent: true,
    );
    expect(webm.toOptions(width: 100, height: 100)['transparent'], true);
    const mp4 = ExportChoice(transparent: true);
    expect(mp4.toOptions(width: 100, height: 100)['transparent'], false);
    expect(formatBytes(3 * 1024 * 1024), '3.0 MB');
    expect(formatSeconds(75), '1 min 15 s');
  });

  test('every option survives a preset or resume round trip', () {
    const choices = [
      ExportChoice(container: 'webm', codec: 'vp9', transparent: true),
      ExportChoice(codec: 'hevc', tenBit: true, quality: 1.6),
      ExportChoice(
        kind: ExportKind.gif,
        gifGlobalPalette: false,
        gifDither: false,
        loop: false,
      ),
      ExportChoice(kind: ExportKind.webp, loop: false),
      ExportChoice(kind: ExportKind.image, still: 'jpeg', jpegQuality: 70),
    ];
    for (final c in choices) {
      final o = c.toOptions(width: 1080, height: 1920);
      final back = choiceFromOptions(o, const ExportChoice());
      expect(back.toOptions(width: 1080, height: 1920), o, reason: '$o');
    }
  });

  Future<(FakeBackend, FakeExportPlatform)> open(
    WidgetTester tester, {
    MemoryPendingExports? pending,
    FakeExportPlatform? platform,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final backend = FakeBackend();
    platform ??= FakeExportPlatform();
    final id = await backend.create(
      title: 'Promo',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 3000,
      backgroundRgba: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: backend,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
          exportPlatform: platform,
          exportsDir: () async => Directory.systemTemp,
          pendingExports: pending ?? MemoryPendingExports(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export')));
    await tester.pumpAndSettle();
    return (backend, platform);
  }

  testWidgets('exports a GIF in the background, then saves and shares it', (
    tester,
  ) async {
    final (backend, platform) = await open(tester);
    expect(find.byKey(const Key('exportOptions')), findsOneWidget);
    // Video by default: AV1 is not offered on this device, 10-bit only with HEVC.
    await tester.scrollUntilVisible(
      find.byKey(const Key('advanced')),
      120,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('exportOptions')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('advanced')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const Key('container-mkv')));
    await tester.tap(find.byKey(const Key('container-mkv')));
    await tester.pumpAndSettle();
    final av1 = tester.widget<MzChip>(find.byKey(const Key('codec-av1')));
    expect(av1.onTap, isNull);
    expect(find.byKey(const Key('tenBit')), findsNothing);
    await reveal(tester, find.byKey(const Key('codec-hevc')));
    await tester.tap(find.byKey(const Key('codec-hevc')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tenBit')), findsOneWidget);
    // 4K needs the HEVC encoder; it is offered.
    await reveal(tester, find.byKey(const Key('size-1080')), up: true);
    expect(find.byKey(const Key('size-2160')), findsOneWidget);
    await reveal(tester, find.byKey(const Key('codec-avc')));
    await tester.tap(find.byKey(const Key('codec-avc')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const Key('size-1080')), up: true);
    expect(
      find.byKey(const Key('size-2160')),
      findsNothing,
      reason: 'H.264 tops out at 1080p here',
    );

    await reveal(tester, find.byKey(const Key('kind-gif')), up: true);
    await tester.tap(find.byKey(const Key('kind-gif')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const Key('exportEstimate')));
    expect(find.text('≈ 3.0 MB'), findsOneWidget);
    expect(find.text('≈ 42 s to export'), findsOneWidget);
    await reveal(tester, find.byKey(const Key('gifDither')));
    await tester.tap(find.byKey(const Key('gifDither')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    await tester.pump();
    expect(backend.calls, contains('exportStart gif'));
    expect(backend.exports.last['gifDither'], false);
    expect(backend.exports.last['width'], 480);
    expect(platform.calls.first, 'start Exporting Promo');
    expect(find.byKey(const Key('exportProgress')), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exportDone')), findsOneWidget);
    expect(platform.calls, contains('stop Promo exported'));
    await tester.tap(find.byKey(const Key('saveExport')));
    await tester.pumpAndSettle();
    expect(platform.calls, contains('save Promo.gif image/gif'));
    await tester.tap(find.byKey(const Key('shareExport')));
    await tester.pumpAndSettle();
    expect(platform.calls, contains('share image/gif'));
    expect(backend.exports, hasLength(1));
  });

  testWidgets('cancel from the notification, and a failure shows its reason', (
    tester,
  ) async {
    final (backend, platform) = await open(tester);
    backend.exportPolls = 100;
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    platform.cancel!();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('exportCancel'));
    expect(find.byKey(const Key('exportOptions')), findsOneWidget);

    backend
      ..exportPolls = 2
      ..exportFails = true;
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.text('encoder exploded'), findsOneWidget);

    // A fix restarts the export with the change applied.
    backend.exportFails = false;
    await tester.tap(find.byKey(const Key('fix-lowerTo1080p')));
    await tester.pump();
    await tester.pump();
    expect(backend.exports.last['width'], 1080);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exportDone')), findsOneWidget);
  });

  testWidgets('an interrupted export resumes with its file and options', (
    tester,
  ) async {
    final pending = MemoryPendingExports()
      ..value = const PendingExport(
        outPath: '/cache/exports/export-1.mov',
        options: {'format': 'mov', 'codec': 'hevc', 'quality': 1.6},
        title: 'Promo',
        projectId: 'id-0',
      );
    final (backend, platform) = await open(tester, pending: pending);
    expect(find.byKey(const Key('interruptedExport')), findsOneWidget);
    // Chosen GIF on the setup screen; the resumed export is still a video.
    await tester.tap(find.byKey(const Key('kind-gif')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('resumeExport')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('resumeExport')));
    await tester.pump();
    await tester.pump();
    expect(backend.exports.single, {
      'format': 'mov',
      'codec': 'hevc',
      'quality': 1.6,
    });
    expect(pending.value?.outPath, '/cache/exports/export-1.mov');
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(pending.value, isNull, reason: 'finished exports are forgotten');
    // "Export again as" offers GIF: the finished export was a video, whatever was chosen.
    expect(find.byKey(const Key('again-gif')), findsOneWidget);
    expect(find.byKey(const Key('again-video')), findsNothing);
    await tester.tap(find.byKey(const Key('shareExport')));
    await tester.pumpAndSettle();
    expect(platform.calls, contains('share video/quicktime'));
  });

  testWidgets('another project\'s interrupted export is not offered', (
    tester,
  ) async {
    final pending = MemoryPendingExports()
      ..value = const PendingExport(
        outPath: '/cache/exports/export-1.mov',
        options: {'format': 'mov'},
        title: 'Other',
        projectId: 'someone-else',
      );
    await open(tester, pending: pending);
    expect(find.byKey(const Key('interruptedExport')), findsNothing);
  });

  testWidgets('an export runs even when its notification cannot start', (
    tester,
  ) async {
    final (backend, platform) = await open(tester);
    platform.serviceFails = true;
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(backend.exports, hasLength(1));
    expect(find.byKey(const Key('exportDone')), findsOneWidget);
  });

  testWidgets('60 fps is offered where the encoder can do it', (tester) async {
    await open(tester);
    expect(find.byKey(const Key('fps-60.0')), findsOneWidget);
  });

  testWidgets('60 fps is not offered where the encoder tops out lower', (
    tester,
  ) async {
    final platform = FakeExportPlatform()
      ..list = const [
        EncoderInfo(
          mime: 'video/avc',
          name: 'hw.avc',
          hardware: true,
          maxWidth: 1920,
          maxHeight: 1088,
          maxFps1080: 30,
        ),
      ];
    await open(tester, platform: platform);
    expect(find.byKey(const Key('fps-60.0')), findsNothing);
  });

  testWidgets('starting an export clears abandoned journals', (tester) async {
    final dir = Directory.systemTemp;
    final stale = File('${dir.path}/export-abandoned.mp4.mzj')
      ..writeAsBytesSync([1, 2, 3]);
    final part = File('${dir.path}/export-abandoned.gif.part')
      ..writeAsBytesSync([1]);
    addTearDown(() {
      for (final f in [stale, part]) {
        if (f.existsSync()) f.deleteSync();
      }
    });
    await open(tester);
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(stale.existsSync(), isFalse);
    expect(part.existsSync(), isFalse);
  });

  testWidgets('a double tap on Save saves once', (tester) async {
    final (_, platform) = await open(tester);
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('saveExport')));
    await tester.tap(find.byKey(const Key('saveExport')));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.tap(find.byKey(const Key('saveExport')));
    await tester.pumpAndSettle();
    expect(platform.calls.where((c) => c.startsWith('save ')), hasLength(1));
  });

  testWidgets('audio exports show no frame counts', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('kind-audio')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('exportPercent')), findsOneWidget);
    expect(find.textContaining('FRAME'), findsNothing);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
  });

  testWidgets('an identical export is reused', (tester) async {
    final (backend, _) = await open(tester);
    await tester.tap(find.byKey(const Key('kind-gif')));
    await tester.pumpAndSettle();
    final opts = <String, Object?>{
      'width': 480,
      'height': 854,
      'fps': 15.0,
      'transparent': false,
      'format': 'gif',
      'gifGlobalPalette': true,
      'gifDither': true,
    };
    final file = File(
      '${Directory.systemTemp.path}/export-${backend.exportKey(opts)}.gif',
    )..writeAsBytesSync(List.filled(2048, 7));
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);
    await tester.ensureVisible(find.byKey(const Key('startExport')));
    await tester.tap(find.byKey(const Key('startExport')));
    await tester.pumpAndSettle();
    expect(backend.exports, isEmpty, reason: 'nothing re-rendered');
    expect(find.text('Already exported · 2 KB'), findsOneWidget);
  });
}
