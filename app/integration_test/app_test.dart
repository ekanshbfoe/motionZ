import 'dart:typed_data';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:motionz/data/export/export_platform.dart';
import 'package:motionz/features/preview/preview_demo_page.dart';
import 'package:motionz/features/editor/timeline/timeline_layout.dart';
import 'package:motionz/main.dart' as app;
import 'package:motionz/src/rust/api/compose.dart' as compose;
import 'package:motionz/src/rust/api/effects.dart' as effects;
import 'package:motionz/src/rust/api/engine.dart' as engine;
import 'package:motionz/src/rust/api/export.dart' as exporter;
import 'package:motionz/src/rust/api/media.dart' as media;
import 'package:motionz/src/rust/api/perf.dart' as perf;
import 'package:motionz/src/rust/api/preview.dart' as preview;
import 'package:motionz/src/rust/api/project.dart' as projects;
import 'package:motionz/src/rust/api/script.dart' as script;
import 'package:motionz/src/rust/api/style.dart' as style;

import 'package:path_provider/path_provider.dart';

import 'support/report.dart';

/// A fresh install opens on the intro; tap through it to the app.
Future<void> skipIntro(WidgetTester tester) async {
  final skip = find.byKey(const Key('introSkip'));
  if (skip.evaluate().isEmpty) return;
  await tester.tap(skip);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app boots, engine answers, preview renders the animated demo', (
    tester,
  ) async {
    final started = DateTime.now();
    await app.start(home: const PreviewDemoPage());
    await tester.pump(const Duration(milliseconds: 500));
    final bootMs = DateTime.now().difference(started).inMilliseconds;

    expect(engine.ping(value: 7), 7);
    expect(find.byKey(const Key('enginePreview')), findsOneWidget);

    // Let the render thread play for three seconds while Flutter keeps compositing.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final s = preview.previewStats();
    final centre = await preview.previewProbe(
      x: s.width ~/ 2,
      y: s.height ~/ 2,
    );
    final corner = await preview.previewProbe(x: 2, y: 2);

    final fill = await perf.perfRunGpuBenchmark();
    final p = perf.perfSnapshot();
    await Report.write(binding, 'perf', {
      'hasProfile': p.hasProfile,
      'sdk': p.sdk,
      'ramMb': p.ramMb,
      'lowRam': p.lowRam,
      'bigCores': p.bigCores,
      'maxMhz': p.maxMhz,
      'gpu': p.gpuRenderer,
      'hwVideoDecoders': p.hwVideoDecoders,
      'hwVideoEncoders': p.hwVideoEncoders,
      'gpuFillMpixS': fill,
      'scores': {
        'gpu': p.scoreGpu,
        'decode': p.scoreDecode,
        'cpu': p.scoreCpu,
        'memory': p.scoreMemory,
      },
      'knobs': {
        'previewScale': p.previewScale,
        'minPreviewScale': p.minPreviewScale,
        'fpsCap': p.fpsCap,
        'maxLiveDecoders': p.maxLiveDecoders,
        'proxyAboveShortSide': p.proxyAboveShortSide,
        'texturePoolMb': p.texturePoolMb,
        'effectLod': p.effectLod,
        'msaa': p.msaaSamples,
        'halfFloat': p.halfFloat,
      },
      'thermal': p.thermal,
      'memoryPressure': p.memoryPressure,
    });
    expect(
      p.hasProfile,
      isTrue,
      reason: 'Kotlin DeviceProbe should have sent a profile',
    );
    expect(p.sdk, greaterThanOrEqualTo(26));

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
      'previewScale': s.previewScale,
      'scaleChanges': s.scaleChanges,
      'error': s.lastError,
      'centrePixel': centre,
      'cornerPixel': corner,
    });

    expect(s.lastError, isNull);
    expect(s.attached, isTrue);
    expect(
      s.framesRendered,
      greaterThan(60),
      reason: 'at least ~20 fps over 3 s',
    );
    expect(centre, isNotNull);
    expect(centre![3], 255, reason: 'scene is opaque');
    expect(corner, isNotNull);
  });

  testWidgets(
    'exports the demo to MP4 with exact frames, decodes it back, re-exports a video project',
    (tester) async {
      final dir = await getTemporaryDirectory();
      final demo = '${dir.path}/demo.mp4';
      final copy = '${dir.path}/copy.mp4';
      final proxy = '${dir.path}/proxy.mp4';
      // Frame start times (frames start on the first whole ms at or after their exact time), so the
      // direct render and the decoded frame show the same frame. Frame 89 starts at 2967 ms.
      final timesMs = [0.0, 1000.0, 2000.0, 2967.0];
      final report = <String, Object?>{};
      try {
        final e1 = await media.exportDemoMp4(
          outPath: demo,
          width: 1280,
          height: 720,
          fps: 30,
          durationMs: 3000,
        );
        report['demoExport'] = {
          'frames': e1.frames,
          'encoder': e1.encoder,
          'ms': e1.elapsedMs,
          'bytes': e1.bytes,
          'bitrate': e1.bitrate,
        };
        final p1 = await media.checkExportPts(
          path: demo,
          fps: 30,
          durationMs: 3000,
        );
        report['demoPts'] = {
          'frames': p1.frames,
          'expected': p1.expectedFrames,
          'maxErrorUs': p1.maxErrorUs,
          'monotonic': p1.monotonic,
          'ok': p1.ok,
        };
        final psnr = await media.compareDemoExport(
          path: demo,
          width: 640,
          height: 360,
          timesMs: timesMs,
        );
        report['decodePsnrDb'] = {
          for (var i = 0; i < timesMs.length; i++)
            '${timesMs[i].toInt()}ms': psnr[i].isFinite
                ? double.parse(psnr[i].toStringAsFixed(2))
                : 'inf',
        };
        final e2 = await media.exportVideoCopy(
          srcPath: demo,
          outPath: copy,
          durationMs: 3000,
        );
        report['copyExport'] = {
          'frames': e2.frames,
          'encoder': e2.encoder,
          'ms': e2.elapsedMs,
          'bytes': e2.bytes,
          'mediaErrors': e2.mediaErrors,
        };
        final p2 = await media.checkExportPts(
          path: copy,
          fps: 30,
          durationMs: 3000,
        );
        report['copyPts'] = {
          'frames': p2.frames,
          'expected': p2.expectedFrames,
          'maxErrorUs': p2.maxErrorUs,
          'monotonic': p2.monotonic,
          'ok': p2.ok,
        };
        final e3 = await media.makeProxy(
          srcPath: demo,
          dstPath: proxy,
          shortSide: 360,
        );
        final pv = await media.probeVideo(path: proxy);
        final p3 = await media.checkExportPts(
          path: proxy,
          fps: 30,
          durationMs: 3000,
        );
        report['proxy'] = {
          'frames': e3.frames,
          'ms': e3.elapsedMs,
          'bytes': e3.bytes,
          'size': '${pv.width}x${pv.height}',
          'ptsOk': p3.ok,
        };

        expect(e1.frames, 90);
        expect(p1.ok, isTrue);
        for (final p in psnr) {
          expect(
            p,
            greaterThan(30),
            reason: 'decoded frames should match direct renders (lossy H.264)',
          );
        }
        expect(e2.frames, 90);
        expect(e2.mediaErrors, isEmpty);
        expect(p2.ok, isTrue);
        expect([pv.width, pv.height], [640, 360]);
        expect(p3.ok, isTrue);
      } catch (e) {
        report['error'] = e.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'export', report);
        for (final f in [demo, copy, proxy]) {
          final file = File(f);
          if (file.existsSync()) file.deleteSync();
        }
      }
    },
  );

  testWidgets(
    'exported audio stays in sync with video (flash + beep every second)',
    (tester) async {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/avsync.mp4';
      final report = <String, Object?>{};
      try {
        final e = await media.exportAvSync(outPath: path, fps: 30, seconds: 5);
        report['export'] = {
          'frames': e.frames,
          'audioFrames': e.audioFrames.toInt(),
          'ms': e.elapsedMs,
          'bytes': e.bytes,
        };
        final a = await media.analyzeAvSync(path: path, fps: 30, seconds: 5);
        report['flashesMs'] = a.flashesMs;
        report['onsetsMs'] = a.onsetsMs
            .map((v) => double.parse(v.toStringAsFixed(2)))
            .toList();
        report['offsetsMs'] = a.offsetsMs
            .map((v) => double.parse(v.toStringAsFixed(2)))
            .toList();
        report['maxAbsOffsetMs'] = a.maxAbsOffsetMs;
        expect(e.audioFrames.toInt(), greaterThanOrEqualTo(5 * 48000));
        expect(a.flashesMs.length, 4);
        expect(a.onsetsMs.length, greaterThanOrEqualTo(4));
        expect(
          a.maxAbsOffsetMs,
          lessThanOrEqualTo(1000 / 30 / 2),
          reason: 'export A/V sync within half a frame',
        );
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'avsync', report);
        final f = File(path);
        if (f.existsSync()) f.deleteSync();
      }
    },
  );

  testWidgets(
    'rotated video is shown upright, and CPU decoding matches zero-copy frames',
    (tester) async {
      final dir = await getTemporaryDirectory();
      final plain = '${dir.path}/plain.mp4';
      final rotated = '${dir.path}/rotated.mp4';
      final report = <String, Object?>{};
      // Mean absolute difference per channel between two RGBA frames, with `map` giving the
      // index in `b` for each pixel index of `a`.
      double diff(List<int> a, List<int> b, int Function(int) map) {
        var sum = 0;
        for (var i = 0; i < a.length ~/ 4; i++) {
          final j = map(i);
          for (var k = 0; k < 3; k++) {
            sum += (a[i * 4 + k] - b[j * 4 + k]).abs();
          }
        }
        return sum / (a.length ~/ 4 * 3);
      }

      try {
        await media.exportDemoMp4(
          outPath: plain,
          width: 320,
          height: 180,
          fps: 30,
          durationMs: 1000,
        );
        const times = [0.0, 500.0];
        // CPU conversion (GPUs without external images, and the fallback decoder setups).
        final zero = await media.decodeFramesRgba(
          path: plain,
          timesMs: times,
          width: 320,
          height: 180,
        );
        final cpu = await media.decodeFramesRgbaCpu(
          path: plain,
          timesMs: times,
          width: 320,
          height: 180,
        );
        final cpuDiff = [
          for (var i = 0; i < times.length; i++)
            diff(cpu[i], zero[i], (j) => j),
        ];
        report['cpuVsZeroCopy'] = cpuDiff;
        report['cpuMeanLevel'] =
            cpu[1].fold<int>(0, (s, v) => s + v) / cpu[1].length;

        // A phone-style portrait clip: the same pixels with a 90° rotation tag.
        File(plain).copySync(rotated);
        await media.tagMp4Rotation(path: rotated, degrees: 90);
        final probe = await media.probeVideo(path: rotated);
        report['probe'] = {
          'width': probe.width,
          'height': probe.height,
          'rotation': probe.rotation,
        };
        final upright = await media.decodeFramesRgba(
          path: rotated,
          timesMs: const [500.0],
          width: 180,
          height: 320,
        );
        // Display pixel (x, y) of the clockwise-rotated frame comes from source (y, 179 - x).
        final cw = diff(upright[0], zero[1], (i) {
          final x = i % 180, y = i ~/ 180;
          return (179 - x) * 320 + y;
        });
        final ccw = diff(upright[0], zero[1], (i) {
          final x = i % 180, y = i ~/ 180;
          return x * 320 + (319 - y);
        });
        report['rotatedDiff'] = {'clockwise': cw, 'counterClockwise': ccw};

        expect(
          cpuDiff.every((d) => d < 8),
          isTrue,
          reason: 'CPU frames: $cpuDiff',
        );
        expect(
          report['cpuMeanLevel'] as double,
          greaterThan(8),
          reason: 'CPU frame is not black',
        );
        expect(probe.rotation, 90);
        expect(cw, lessThan(12), reason: 'rotated clip shown upright');
        expect(cw, lessThan(ccw), reason: 'rotated the right way');
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'rotationCpu', report);
        for (final f in [plain, rotated]) {
          if (File(f).existsSync()) File(f).deleteSync();
        }
      }
    },
  );

  testWidgets('a short clip loops its audio without gaps or reopening', (
    tester,
  ) async {
    final dir = await getTemporaryDirectory();
    await app.start(home: const PreviewDemoPage());
    await tester.pump(const Duration(milliseconds: 500));
    // One second of content played for four: the preview loops it three times.
    await preview.previewLoadAvSync(cacheDir: dir.path, seconds: 1);
    preview.previewPlay();
    final times = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      times.add(preview.previewStats().timeMs);
    }
    final s = preview.previewStats();
    final wraps = [
      for (var i = 1; i < times.length; i++)
        if (times[i] < times[i - 1]) i,
    ];
    await Report.write(binding, 'audioLoop', {
      'audioActive': s.audioActive,
      'underruns': s.audioUnderruns,
      'avOffsetMsP95': s.avOffsetMsP95,
      'wraps': wraps.length,
      'error': s.lastError,
      'debug': jsonDecode(preview.previewDebug()),
    });
    preview.previewPause();
    expect(wraps.length, greaterThanOrEqualTo(2), reason: 'playback looped');
    expect(
      s.audioActive,
      isTrue,
      reason: s.lastError ?? 'audio stopped at the loop',
    );
    // Emulated audio (SwiftShader devices) may drop a block; real devices may not.
    expect(
      s.audioUnderruns,
      s.gpuRenderer.contains('SwiftShader') ? lessThanOrEqualTo(1) : 0,
      reason: 'no gap at the loop point',
    );
    expect(
      s.avOffsetMsP95,
      lessThan(50),
      reason: 'video still follows the audio clock',
    );
  });

  testWidgets('preview plays audio clocked by the audio device', (
    tester,
  ) async {
    final dir = await getTemporaryDirectory();
    await app.start(home: const PreviewDemoPage());
    await tester.pump(const Duration(milliseconds: 500));
    await preview.previewLoadAvSync(cacheDir: dir.path, seconds: 5);
    preview.previewPlay();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final s = preview.previewStats();
    await Report.write(binding, 'previewAudio', {
      'attached': s.attached,
      'audioActive': s.audioActive,
      'underruns': s.audioUnderruns,
      'avOffsetMsMean': s.avOffsetMsMean,
      'avOffsetMsP95': s.avOffsetMsP95,
      'framesRendered': s.framesRendered,
      'error': s.lastError,
      'debug': jsonDecode(preview.previewDebug()),
    });
    expect(s.attached, isTrue);
    expect(s.audioActive, isTrue, reason: s.lastError ?? 'audio did not start');
    expect(
      s.framesRendered,
      greaterThan(20),
      reason: 'video advances with the audio clock',
    );
    expect(
      s.avOffsetMsP95,
      lessThan(50),
      reason: 'video follows the audio clock',
    );
  });

  testWidgets(
    'end to end: create a project in the UI, add and animate a shape, preview it, export it',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('aspect-16:9')));
        await settle(300);
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);
        expect(find.byKey(const Key('enginePreview')), findsOneWidget);

        await tester.tap(find.byKey(const Key('add-shape')));
        await settle();
        await tester.tap(find.byKey(const Key('add-rectangle')));
        await settle(1500);
        final view = projects.projectView();
        report['elements'] = view.elements.length;
        expect(view.elements.single.kind, 'shape');
        final id = view.elements.single.id;

        // Keyframe the position: centre at 0 ms, moved right at 2 s.
        await projects.editSetProperty(
          elementId: id,
          name: 'position',
          values: [view.width / 2, view.height / 2],
          atMs: 0,
          animate: true,
          gesture: false,
        );
        await projects.editSetProperty(
          elementId: id,
          name: 'position',
          values: [view.width * 0.8, view.height / 2],
          atMs: 2000,
          animate: true,
          gesture: false,
        );
        final v2 = projects.projectView();
        report['keyframesMs'] = v2.elements.single.keyframesMs
            .map((b) => b.toInt())
            .toList();
        expect(v2.elements.single.keyframesMs.length, 2);

        // Opening a project starts paused; pause anyway so the probe sees t = 0.
        preview.previewPause();
        preview.previewSeek(ms: 0);
        await settle(1000);
        final s = preview.previewStats();
        report['previewDebug'] = jsonDecode(preview.previewDebug());
        report['previewStats'] = {
          'attached': s.attached,
          'width': s.width,
          'height': s.height,
          'frames': s.framesRendered,
          'timeMs': s.timeMs,
          'lastError': s.lastError,
        };
        final probes = <String, Object?>{};
        for (final (fx, fy) in [
          (0.25, 0.25),
          (0.5, 0.25),
          (0.75, 0.5),
          (0.5, 0.75),
        ]) {
          probes['${fx}x$fy'] = await preview.previewProbe(
            x: (s.width * fx).toInt(),
            y: (s.height * fy).toInt(),
          );
        }
        report['previewProbes'] = probes;
        final centre = await preview.previewProbe(
          x: s.width ~/ 2,
          y: s.height ~/ 2,
        );
        report['previewCentre'] = centre;
        expect(centre, isNotNull);
        // The default shape fill is #6B5CE8-ish; the black background would read near 0.
        expect(
          centre![2],
          greaterThan(150),
          reason: 'the shape is drawn at the canvas centre',
        );

        final dir = await getTemporaryDirectory();
        final out = '${dir.path}/e2e.mp4';
        final e = await projects.projectExportMp4(outPath: out);
        final pts = await media.checkExportPts(
          path: out,
          fps: 30,
          durationMs: view.durationMs,
        );
        report['export'] = {
          'frames': e.frames,
          'ms': e.elapsedMs,
          'bytes': e.bytes,
          'ptsOk': pts.ok,
          'maxPtsErrorUs': pts.maxErrorUs,
        };
        expect(pts.ok, isTrue);
        File(out).deleteSync();
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'e2e', report);
      }
    },
  );

  testWidgets('styles, colour emoji and drawings render in preview and export', (
    tester,
  ) async {
    final report = <String, Object?>{};
    Future<void> settle([int ms = 800]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    try {
      await app.start();
      await settle();
      await skipIntro(tester);
      await tester.tap(find.byKey(const Key('newProject')));
      await settle();
      await tester.tap(find.byKey(const Key('aspect-16:9')));
      await settle(300);
      await tester.tap(find.byKey(const Key('createProject')));
      await settle(2000);
      preview.previewPause();

      // A shape with every decoration (layers, blur and distance fields on this GPU).
      var view = await style.editAddLibraryShape(shapeId: 'star', atMs: 0);
      final star = view.elements.last.id;
      await style.editSetStyle(
        elementId: star,
        patchJson: jsonEncode({
          'fill': {
            'type': 'gradient',
            'kind': 'radial',
            'stops': [
              {
                'at': 0,
                'color': {
                  'value': {'r': 1, 'g': 0.8, 'b': 0.2, 'a': 1},
                },
              },
              {
                'at': 1,
                'color': {
                  'value': {'r': 1, 'g': 0.2, 'b': 0.4, 'a': 1},
                },
              },
            ],
            'start': {
              'value': {'x': 0.5, 'y': 0.5},
            },
            'end': {
              'value': {'x': 1, 'y': 0.5},
            },
          },
          'stroke': {
            'color': {
              'value': {'r': 1, 'g': 1, 'b': 1, 'a': 1},
            },
            'width': {'value': 12},
            'align': 'inside',
          },
          'shadow': {
            'color': {
              'value': {'r': 0, 'g': 0, 'b': 0, 'a': 0.8},
            },
            'offset': {
              'value': {'x': 30, 'y': 30},
            },
            'blur': {'value': 24},
            'spread': {'value': 6},
          },
          'glow': {
            'color': {
              'value': {'r': 0.2, 'g': 0.9, 'b': 1, 'a': 1},
            },
            'radius': {'value': 20},
            'intensity': {'value': 1.5},
          },
          'borders': [
            {
              'color': {
                'value': {'r': 0.5, 'g': 0.4, 'b': 1, 'a': 1},
              },
              'width': {'value': 8},
              'align': 'outside',
              'softness': {'value': 0},
            },
          ],
        }),
        gesture: false,
      );
      view = await projects.editAddText(text: 'Hi 👋🏽 🎉', atMs: 0);
      final text = view.elements.last.id;
      await projects.editSetProperty(
        elementId: text,
        name: 'position',
        values: [view.width * 0.5, view.height * 0.85],
        atMs: 0,
        animate: false,
        gesture: false,
      );
      view = await style.editAddDrawing(atMs: 0);
      final drawing = view.elements.last.id;
      for (final tool in ['brush', 'marker', 'eraser']) {
        await style.editAddBrushStroke(
          elementId: drawing,
          strokeJson: jsonEncode({
            'tool': tool,
            'color': {'r': 0.2, 'g': 1, 'b': 0.5, 'a': 1},
            'width': 30,
            'points': [
              for (var i = 0; i <= 20; i++)
                {
                  'x': -700 + i * 30.0,
                  'y': -350.0 + (tool == 'eraser' ? 0 : i * 4),
                  'pressure': i / 20,
                },
            ],
          }),
        );
      }
      // A shader blend mode (backdrop copy) and an adjustment layer at the top.
      await effects.editSetBlend(elementId: text, mode: 'overlay');
      view = await effects.editAddAdjustment(atMs: 0);
      await effects.editAddEffect(
        elementId: view.elements.last.id,
        effectId: 'stylize.vignette',
      );
      preview.previewSeek(ms: 0);
      await settle(1500);

      final s = preview.previewStats();
      report['previewDebug'] = jsonDecode(preview.previewDebug());
      final centre = await preview.previewProbe(
        x: s.width ~/ 2,
        y: s.height ~/ 2,
      );
      report['starCentre'] = centre;
      report['lastError'] = s.lastError;
      expect(s.lastError, isNull);
      // The gradient's warm centre, not the black background.
      expect(centre![0], greaterThan(150), reason: 'decorated star renders');

      final dir = await getTemporaryDirectory();
      final out = '${dir.path}/styles.mp4';
      final e = await projects.projectExportMp4(outPath: out);
      report['export'] = {
        'frames': e.frames,
        'ms': e.elapsedMs,
        'bytes': e.bytes,
      };
      expect(e.frames, greaterThan(0));
      final frames = await media.decodeFramesRgba(
        path: out,
        timesMs: [0],
        width: 160,
        height: 90,
      );
      final px = frames.single;
      int at(int x, int y) => (y * 160 + x) * 4;
      final c = at(80, 45);
      report['exportCentre'] = [px[c], px[c + 1], px[c + 2]];
      expect(
        px[c],
        greaterThan(150),
        reason: 'export renders the decorated star',
      );
      File(out).deleteSync();
    } catch (err) {
      report['error'] = err.toString();
      rethrow;
    } finally {
      await Report.write(binding, 'styles', report);
    }
  });

  testWidgets(
    'deep groups, a 3D camera and text animators stay within budget',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('aspect-16:9')));
        await settle(300);
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);
        preview.previewPause();

        // A shape nested six groups deep, each isolated (its own layer).
        var view = await projects.editAddShape(kind: 'ellipse', atMs: 0);
        var top = view.elements.last.id;
        const depth = 6;
        for (var i = 0; i < depth; i++) {
          view = await compose.editGroup(elementIds: [top]);
          top = view.elements.last.id;
        }
        await style.editSetStyle(
          elementId: top,
          patchJson: jsonEncode({
            'retime': {'method': 'loop'},
          }),
          gesture: false,
        );
        await projects.editSetProperty(
          elementId: top,
          name: 'tilt',
          values: [20, 25],
          atMs: 0,
          animate: false,
          gesture: false,
        );
        // A camera with fog and depth of field.
        view = await compose.editAddCamera(atMs: 0);
        await style.editSetStyle(
          elementId: view.elements.last.id,
          patchJson: jsonEncode({
            'camera': {
              'projection': 'perspective',
              'fov': {'value': 50},
              'fog': {
                'color': {
                  'value': {'r': 0, 'g': 0, 'b': 0, 'a': 1},
                },
                'near': {'value': 0},
                'far': {'value': 3000},
              },
              'focus': {
                'distance': {'value': 0},
                'depth': {'value': 200},
                'strength': {'value': 1},
              },
            },
          }),
          gesture: false,
        );
        // Text revealed by a typewriter animator.
        view = await projects.editAddText(text: 'Composition', atMs: 0);
        final text = view.elements.last.id;
        await projects.editSetProperty(
          elementId: text,
          name: 'position',
          values: [view.width * 0.5, view.height * 0.85],
          atMs: 0,
          animate: false,
          gesture: false,
        );
        await style.editSetStyle(
          elementId: text,
          patchJson: jsonEncode({
            'animators': [
              {
                'name': 'Typewriter',
                'selector': {
                  'start': {
                    'value': 0.0,
                    'keys': [
                      {'t': 0.0, 'value': 0.0},
                      {'t': 0.3, 'value': 1.0},
                    ],
                  },
                },
                'props': {
                  'opacity': {'value': 0.0},
                  'position': {
                    'value': {'x': 0, 'y': 30},
                  },
                },
              },
            ],
          }),
          gesture: false,
        );
        preview.previewSeek(ms: 2000);
        await settle(1500);
        var s = preview.previewStats();
        report['still'] = jsonDecode(preview.previewDebug());
        expect(s.lastError, isNull);
        final centre = await preview.previewProbe(
          x: s.width ~/ 2,
          y: s.height ~/ 2,
        );
        report['centre'] = centre;
        expect(
          centre![0] + centre[1] + centre[2],
          greaterThan(90),
          reason: 'the nested shape renders through the camera',
        );

        // Playback cost: the governor may lower the preview scale, but frames must keep coming.
        preview.previewPlay();
        await settle(4000);
        s = preview.previewStats();
        preview.previewPause();
        report['playback'] = {
          'renderMeanMs': s.renderMsMean,
          'renderP95Ms': s.renderMsP95,
          'intervalP95Ms': s.intervalMsP95,
          'scale': s.previewScale,
          'gpu': s.gpuRenderer,
        };
        expect(s.lastError, isNull);
        // The budget is for real GPUs: emulators draw with SwiftShader on an emulated CPU.
        if (!s.gpuRenderer.contains('SwiftShader')) {
          expect(
            s.renderMsP95,
            lessThan(66),
            reason: 'at least 15 fps preview',
          );
        }

        final dir = await getTemporaryDirectory();
        final out = '${dir.path}/compose.mp4';
        final e = await projects.projectExportMp4(outPath: out);
        report['export'] = {
          'frames': e.frames,
          'ms': e.elapsedMs,
          'msPerFrame': e.frames == 0 ? null : e.elapsedMs.toInt() / e.frames,
        };
        expect(e.frames, greaterThan(0));
        File(out).deleteSync();
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'compose', report);
      }
    },
  );

  testWidgets(
    'Editor v3: layer rows, Layer sheet, control bar, full screen and Back',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      List<String> order() =>
          projects.projectView().elements.map((e) => e.id).toList();
      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        await tester.ensureVisible(f);
        await tester.tap(f);
        await settle();
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await settle();
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('aspect-16:9')));
        await settle(300);
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);

        // Three layers from the Add toolbar; each add selects the new layer.
        for (final shape in ['add-rectangle', 'add-ellipse', 'add-rounded']) {
          if (find.byKey(const Key('deselect')).evaluate().isNotEmpty) {
            await tapKey('deselect');
          }
          await tapKey('add-shape');
          // Once a shape was added the sheet opens on Recent.
          await tapKey('shapeGroup-basic');
          await tapKey(shape);
          await settle(700);
        }
        final ids = order(); // bottom to top
        report['added'] = ids.length;
        expect(ids.length, 3);
        final (a, b, top) = (ids[0], ids[1], ids[2]);

        // Grip: drag the top row two rows down, to the bottom. Rows grow with the interface
        // scale, so the distance comes from where the bottom row really is.
        final gripTop = tester.getCenter(find.byKey(Key('layerGrip-$top')));
        final gripBottom = tester.getCenter(find.byKey(Key('layerGrip-$a')));
        await tester.drag(
          find.byKey(Key('layerGrip-$top')),
          Offset(0, gripBottom.dy - gripTop.dy + 4),
        );
        await settle();
        report['afterGrip'] = order();
        expect(order(), [top, a, b]);

        // Eye: hide and show.
        await tapKey('layerEye-$a');
        expect(projects.projectView().elements[1].hidden, isTrue);
        await tapKey('layerEye-$a');
        expect(projects.projectView().elements[1].hidden, isFalse);

        // Long-press a name: Rename.
        await tester.longPress(find.byKey(Key('layerName-$b')));
        await settle();
        await tapKey('layer-rename');
        await tester.enterText(find.byKey(const Key('nameField')), 'Badge');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await settle();
        final renamed = projects.projectView().elements.firstWhere(
          (e) => e.id == b,
        );
        expect(renamed.name, 'Badge');

        // Layer sheet: to back, then to front, and the Show switch.
        await tester.tap(find.byKey(Key('layerName-$b')));
        await settle();
        await tapKey('tool-layer');
        await tapKey('layer-back');
        expect(order().first, b);
        await tapKey('layer-front');
        expect(order().last, b);
        await tapKey('layer-show');
        expect(projects.projectView().elements.last.hidden, isTrue);
        await tapKey('layer-show');
        await back(); // closes the sheet
        report['afterSheet'] = order();

        // Control bar: key at 0, play a little, key again, step back to the first key.
        preview.previewPause();
        await tapKey('addKey');
        await tapKey('play');
        await settle(1200);
        await tapKey('play');
        await tapKey('addKey');
        final keys = projects.projectView().elements.last.keyframesMs;
        report['keyframesMs'] = keys.map((k) => k.toInt()).toList();
        expect(keys.length, greaterThanOrEqualTo(2));
        await tapKey('prevKey');
        await settle(500);
        report['afterPrevKeyMs'] = preview.previewStats().timeMs;
        await tapKey('loop');
        await tapKey('loop');

        // Full screen: open, play, pause, leave with Back.
        await tapKey('fullscreen');
        expect(find.byKey(const Key('fullscreenView')), findsOneWidget);
        await tapKey('fullscreenPlay');
        await settle(600);
        await tapKey('fullscreenPlay');
        await back();
        expect(find.byKey(const Key('fullscreenView')), findsNothing);
        expect(find.byKey(const Key('enginePreview')), findsOneWidget);

        // Back steps out one level at a time: panel, selection, editor.
        await tapKey('prop-transform');
        expect(find.byKey(const Key('panel')), findsOneWidget);
        await back();
        expect(find.byKey(const Key('panel')), findsNothing);
        expect(find.byKey(const Key('deselect')), findsOneWidget);
        await back();
        expect(find.byKey(const Key('deselect')), findsNothing);
        expect(find.byKey(const Key('add-shape')), findsOneWidget);
        await back();
        await settle(1500);
        expect(find.byKey(const Key('enginePreview')), findsNothing);
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'editorV3', report);
      }
    },
  );

  testWidgets('Transform v2 and the easing editor change the real document', (
    tester,
  ) async {
    final report = <String, Object?>{};
    Future<void> settle([int ms = 800]) async {
      for (var i = 0; i < ms ~/ 100; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tapKey(String key) async {
      final f = find.byKey(Key(key));
      await tester.ensureVisible(f);
      await tester.tap(f);
      await settle();
    }

    try {
      await app.start();
      await settle();
      await skipIntro(tester);
      await tester.tap(find.byKey(const Key('newProject')));
      await settle();
      await tester.tap(find.byKey(const Key('aspect-16:9')));
      await settle(300);
      await tester.tap(find.byKey(const Key('createProject')));
      await settle(2000);
      await tapKey('add-shape');
      await tapKey('add-rectangle');
      await settle(700);
      final id = projects.projectView().elements.last.id;
      projects.ElementProps props() =>
          projects.projectElementProps(elementId: id, atMs: 0);

      await tapKey('prop-transform');
      await tapKey('trTab-move');
      final x0 = props().x;
      await tester.drag(
        find.byKey(const Key('tr-movePad')),
        const Offset(80, 0),
      );
      await settle();
      report['moved'] = props().x - x0;
      expect(props().x, greaterThan(x0));

      await tapKey('trTab-skew');
      await tester.drag(
        find.byKey(const Key('tr-skewRulerX')),
        const Offset(-60, 0),
      );
      await settle();
      report['skew'] = props().skew.toList();
      expect(props().skew[0], lessThan(0));

      await tapKey('trTab-threeD');
      await tester.drag(
        find.byKey(const Key('tr-tiltPad')),
        const Offset(60, 0),
      );
      await settle();
      expect(props().tilt[1], isNot(0));
      await tapKey('tr-flat');
      expect(props().tilt.toList(), [0, 0]);

      // Rotation keyed at 0 here and at 1 s through the engine, then eased.
      await tapKey('trTab-rotate');
      await tapKey('tr-key');
      await projects.editSetProperty(
        elementId: id,
        name: 'rotation',
        values: Float32List.fromList([90]),
        atMs: 1000,
        animate: true,
        gesture: false,
      );
      await tapKey('trTab-move');
      await tapKey('trTab-rotate');
      await tapKey('tr-ease');
      expect(find.text('Into keyframe 2 of 2'), findsOneWidget);
      await tapKey('ease-preset-3');
      String easing() =>
          projects.editKeyframes(elementId: id, name: 'rotation')[1].easingJson;
      report['bezier'] = easing();
      expect(easing(), contains('"x1":0.42'));
      await tapKey('ease-family-spring');
      expect(easing(), contains('"type":"bounce"'));
      await tapKey('ease-more');
      await tapKey('ease-mirror');
      report['mirrored'] = easing();
      expect(easing(), contains('"type":"reverse"'));
      // The curve is drawn from the engine's own samples.
      report['samples'] = projects
          .easingSample(easingJson: easing(), n: 5)
          .toList();
      await tapKey('ease-back');
      expect(find.byKey(const Key('tr-dial')), findsOneWidget);
    } catch (err) {
      report['error'] = err.toString();
      rethrow;
    } finally {
      await Report.write(binding, 'transformV2', report);
    }
  });

  testWidgets(
    'Project settings reframe in place; timeline split, select, align, copy and paste',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> tapKey(String key) async {
        final f = find.byKey(Key(key));
        await tester.ensureVisible(f);
        await tester.tap(f);
        await settle();
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('aspect-9:16')));
        await settle(300);
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);
        await tapKey('add-shape');
        await tapKey('add-rectangle');
        await settle(700);
        String top() => projects.projectView().elements.last.id;
        final id = top();
        projects.ElementProps props(String e) =>
            projects.projectElementProps(elementId: e, atMs: 0);
        final v0 = projects.projectView();
        final p0 = props(id);
        // Its offset from the centre, which Fit scales with the frame.
        final off = (p0.x - v0.width / 2, p0.y - v0.height / 2);

        // Project settings: 9:16 → 16:9, Fit keeps the layer where it was relative to the
        // centre (their app pins it to the corner).
        await tapKey('projectSettings');
        await tapKey('ps-aspect-16:9');
        await tapKey('ps-apply');
        final v1 = projects.projectView();
        final p1 = props(id);
        final k = (v1.width / v0.width) < (v1.height / v0.height)
            ? v1.width / v0.width
            : v1.height / v0.height;
        report['canvas'] = [v1.width, v1.height];
        report['position'] = [p1.x, p1.y];
        expect(v1.width, greaterThan(v1.height));
        expect((p1.x - (v1.width / 2 + off.$1 * k)).abs(), lessThan(1));
        expect((p1.y - (v1.height / 2 + off.$2 * k)).abs(), lessThan(1));
        await tester.binding.handlePopRoute();
        await settle();
        await tester.tap(find.byKey(Key('layerName-$id')));
        await settle();

        // Split here at a point inside the clip: two layers, one row.
        final e = projects.projectView().elements.last;
        // A tap on the ruler right of the centred playhead moves the playhead there.
        final t = tester.getRect(find.byKey(const Key('timeline')));
        await tester.tapAt(Offset(t.center.dx + 40, t.top + 10));
        await settle();
        if (find.byKey(const Key('splitHere')).evaluate().isNotEmpty) {
          await tapKey('splitHere');
          final els = projects.projectView().elements;
          report['afterSplit'] = els.length;
          expect(els.length, 2);
          expect(els[0].lane, els[1].lane, reason: 'both halves on one row');

          // Timeline v3: the right half is picked; slide it right by its body.
          final right = els.firstWhere((x) => x.selected);
          report['pickedRightHalf'] = right.startMs;
          final r = tester.getRect(find.byKey(const Key('timeline')));
          await tester.dragFrom(
            Offset(
              r.center.dx + 30,
              r.top + TimelineLayout.rulerHeight + TimelineLayout.rowHeight / 2,
            ),
            const Offset(48, 0),
          );
          await settle();
          final slid = projects.projectView().elements.firstWhere(
            (x) => x.id == right.id,
          );
          report['slid'] = slid.startMs - right.startMs;
          expect(slid.startMs, greaterThan(right.startMs));
        } else {
          report['splitHere'] = 'not shown at ${e.startMs}-${e.endMs}';
        }

        // Layers menu → select all → align left → copy → paste.
        await tapKey('layersMenu');
        await tapKey('menu-selectAll');
        expect(find.byKey(const Key('selectDone')), findsOneWidget);
        await tapKey('align-left');
        await tapKey('selCopy');
        await tapKey('selectDone');
        final before = projects.projectView().elements.length;
        await tapKey('layersMenu');
        await tapKey('menu-paste');
        report['pasted'] = projects.projectView().elements.length - before;
        expect(projects.projectView().elements.length, greaterThan(before));

        // Canvas rail: zoom out and back.
        await tapKey('canvasRail');
        await tapKey('canvasZoomOut');
        expect(find.text('80%'), findsOneWidget);
        await tapKey('canvasFit');
        expect(find.text('100%'), findsOneWidget);
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'timelineV2', report);
      }
    },
  );

  testWidgets(
    'every export format, a 4K encode where offered, and resume after a kill',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<exporter.ExportStatus> run(
        Map<String, Object?> o,
        String path,
      ) async {
        exporter.exportStart(optionsJson: jsonEncode(o), outPath: path);
        final until = DateTime.now().add(const Duration(minutes: 4));
        while (true) {
          final s = exporter.exportStatus();
          if (s.state != 'running' || DateTime.now().isAfter(until)) return s;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('aspect-16:9')));
        await settle(300);
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);
        preview.previewPause();
        var view = await projects.editAddShape(kind: 'ellipse', atMs: 0);
        await projects.editSetProperty(
          elementId: view.elements.last.id,
          name: 'position',
          values: [view.width * 0.8, view.height * 0.5],
          atMs: 2000,
          animate: true,
          gesture: false,
        );
        view = await projects.editAddText(text: 'Export', atMs: 0);
        final encoders = await MethodChannelExportPlatform().encoders();
        report['encoders'] = [
          for (final e in encoders)
            '${e.mime} ${e.name} hw=${e.hardware} ${e.maxWidth}x${e.maxHeight} 10bit=${e.tenBit}',
        ];
        bool has(String mime) => encoders.any((e) => e.mime == mime);
        final dir = await getTemporaryDirectory();
        const range = {'endMs': 2000};
        final formats = <String, Map<String, Object?>>{
          'mp4-avc-720': {
            'format': 'mp4',
            'codec': 'avc',
            'width': 1280,
            'height': 720,
          },
          'mp4-avc-1080': {'format': 'mp4', 'codec': 'avc'},
          if (has('video/hevc'))
            'mp4-hevc-1080': {'format': 'mp4', 'codec': 'hevc'},
          if (encoders.any((e) => e.mime == 'video/hevc' && e.tenBit))
            'mp4-hevc-10bit': {
              'format': 'mp4',
              'codec': 'hevc',
              'tenBit': true,
            },
          if (encoders.any(
            (e) =>
                e.mime == 'video/hevc' && e.maxHeight >= 2160 ||
                e.maxWidth >= 3840 && e.mime == 'video/hevc',
          ))
            'mp4-hevc-2160': {
              'format': 'mp4',
              'codec': 'hevc',
              'width': 3840,
              'height': 2160,
            },
          'mov-avc': {'format': 'mov', 'codec': 'avc'},
          'mkv-avc': {'format': 'mkv', 'codec': 'avc'},
          if (has('video/x-vnd.on2.vp9'))
            'webm-vp9': {
              'format': 'webm',
              'codec': 'vp9',
              'width': 1280,
              'height': 720,
            },
          if (has('video/x-vnd.on2.vp9'))
            'webm-vp9-alpha': {
              'format': 'webm',
              'codec': 'vp9',
              'transparent': true,
              'width': 640,
              'height': 360,
            },
          if (has('video/av01'))
            'webm-av1': {
              'format': 'webm',
              'codec': 'av1',
              'width': 1280,
              'height': 720,
            },
          'gif': {'format': 'gif', 'width': 480, 'height': 270, 'fps': 15},
          'webp': {'format': 'webp', 'width': 320, 'height': 180, 'fps': 10},
          'png-frames': {
            'format': 'pngSequence',
            'width': 320,
            'height': 180,
            'fps': 10,
            'transparent': true,
          },
          'png': {'format': 'png', 'atMs': 1000},
          'jpeg': {'format': 'jpeg', 'atMs': 1000},
          'aac': {'format': 'aac'},
          'flac': {'format': 'flac'},
          'wav': {'format': 'wav'},
        };
        final failures = <String>[];
        final results = <String, Object?>{};
        for (final MapEntry(key: name, value: o) in formats.entries) {
          final est = exporter.exportEstimate(
            optionsJson: jsonEncode({...o, ...range}),
          );
          final path = '${dir.path}/dev-$name.${est.extension_}';
          final s = await run({...o, ...range}, path);
          final f = File(path);
          final bytes = f.existsSync() ? f.lengthSync() : 0;
          results[name] = {
            'state': s.state,
            'error': s.error,
            'bytes': bytes,
            'ms': s.summary?.elapsedMs.toInt(),
            'encoder': s.summary?.encoder,
            'notes': s.summary?.mediaErrors,
          };
          if (s.state != 'done' || bytes == 0) {
            failures.add('$name: ${s.state} ${s.error}');
          }
          // Video files must decode back on the device.
          if (s.state == 'done' &&
              ['mp4', 'mkv', 'webm'].contains(est.extension_)) {
            try {
              final frames = await media.decodeFramesRgba(
                path: path,
                timesMs: [100, 1500],
                width: 64,
                height: 36,
              );
              if (frames.length != 2) {
                failures.add('$name: decoded ${frames.length} frames');
              }
            } catch (e) {
              failures.add('$name: decode $e');
            }
          }
          if (f.existsSync()) f.deleteSync();
        }
        report['formats'] = results;

        // Kill an export part way, then start the same one again: it resumes from the journal.
        final o = {'format': 'mp4', 'codec': 'avc', 'endMs': 3000};
        final path = '${dir.path}/dev-resume.mp4';
        exporter.exportDebugKillAfter(frames: 50);
        final killed = await run(o, path);
        final journal = File('$path.mzj');
        report['killed'] = {
          'state': killed.state,
          'done': killed.done,
          'journal': journal.existsSync() ? journal.lengthSync() : 0,
        };
        expect(
          journal.existsSync(),
          isTrue,
          reason: 'a killed export keeps its journal',
        );
        exporter.exportStart(optionsJson: jsonEncode(o), outPath: path);
        var resumedFrom = 0;
        while (exporter.exportStatus().state == 'running') {
          final d = exporter.exportStatus().done;
          if (resumedFrom == 0 && d > 0) resumedFrom = d;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final resumed = exporter.exportStatus();
        report['resumed'] = {
          'state': resumed.state,
          'from': resumedFrom,
          'total': resumed.total,
          'error': resumed.error,
        };
        expect(resumed.state, 'done');
        expect(
          resumedFrom,
          greaterThan(1),
          reason: 'started from a key frame, not frame 0',
        );
        expect(journal.existsSync(), isFalse);
        final frames = await media.decodeFramesRgba(
          path: path,
          timesMs: [0, 1500, 2900],
          width: 64,
          height: 36,
        );
        expect(frames, hasLength(3));
        File(path).deleteSync();
        report['failures'] = failures;
        expect(failures, isEmpty);
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        // Not 'export': that report belongs to the demo export test above, and sharing the name
        // overwrote its JSON on the device.
        await Report.write(binding, 'formats', report);
      }
    },
  );

  testWidgets('templates build, and a project travels as a package', (
    tester,
  ) async {
    final report = <String, Object?>{};
    try {
      await app.start();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final starters = projects.projectsStarters();
      report['starters'] = [for (final s in starters) s.id];
      final ids = <String>[];
      for (final s in starters) {
        ids.add(await projects.projectsCreateStarter(starterId: s.id));
      }
      final v = await projects.projectOpen(
        projectId: ids.first,
        undoBudgetMb: 32,
      );
      report['firstElements'] = v.elements.length;
      expect(v.elements, isNotEmpty);
      final dir = await getTemporaryDirectory();
      final pkg = '${dir.path}/device-test.mzp';
      await projects.projectsExportPackage(projectId: ids.first, outPath: pkg);
      final imported = await projects.projectsImportPackage(path: pkg);
      final w = await projects.projectOpen(
        projectId: imported,
        undoBudgetMb: 32,
      );
      report['importedElements'] = w.elements.length;
      expect(w.elements.length, v.elements.length);
      await projects.projectClose();
      for (final id in [...ids, imported]) {
        await projects.projectsDelete(projectId: id);
      }
      File(pkg).deleteSync();
    } catch (err) {
      report['error'] = err.toString();
      rethrow;
    } finally {
      await Report.write(binding, 'packages', report);
    }
  });

  testWidgets('scripting engines benchmark (ADR-0019)', (tester) async {
    final report = <String, Object?>{};
    try {
      await app.start();
      await tester.pump(const Duration(milliseconds: 300));
      final results = jsonDecode(await script.scriptBenchmark()) as List;
      report['results'] = results;
      expect(results, isNotEmpty);
      final q = results.first as Map;
      expect(q['engine'], 'quickjs');
      expect((q['frameUsMean'] as num) > 0, isTrue);
      if (results.length > 1) {
        expect(
          (results[1] as Map)['checksum'],
          q['checksum'],
          reason: 'engines agree',
        );
      }
    } catch (err) {
      report['error'] = err.toString();
      rethrow;
    } finally {
      await Report.write(binding, 'script-bench', report);
    }
  });

  testWidgets(
    'an effect from each category applies, takes a preset, keys and exports',
    (tester) async {
      final report = <String, Object?>{};
      Future<void> settle([int ms = 800]) async {
        for (var i = 0; i < ms ~/ 100; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      try {
        await app.start();
        await settle();
        await skipIntro(tester);
        await tester.tap(find.byKey(const Key('newProject')));
        await settle();
        await tester.tap(find.byKey(const Key('createProject')));
        await settle(2000);
        preview.previewPause();
        final view = await projects.editAddShape(kind: 'rectangle', atMs: 0);
        final layer = view.elements.last.id;
        List<Map> stack() => (jsonDecode(
          effects.projectElementEffects(elementId: layer, atMs: 0),
        ) as List).cast<Map>();

        // The first light, non-text effect of every category.
        final lib = (jsonDecode(effects.effectsLibrary()) as List).cast<Map>();
        final picks = <String, String>{};
        for (final e in lib) {
          if (e['text'] == true || e['cost'] == 'heavy') continue;
          picks.putIfAbsent(e['category'] as String, () => e['id'] as String);
        }
        final results = <String, Object?>{};
        final kept = <String>[];
        for (final MapEntry(key: category, value: id) in picks.entries) {
          final r = <String, Object?>{'effect': id};
          results[category] = r;
          await effects.editAddEffect(elementId: layer, effectId: id);
          final fx = stack().last;
          final fxId = fx['id'] as String;
          final presets = (fx['presets'] as List? ?? const []).cast<Map>();
          if (presets.isNotEmpty) {
            await effects.editApplyEffectPreset(
              elementId: layer,
              effectInstance: fxId,
              preset: presets.first['id'] as String,
            );
            r['preset'] = presets.first['id'];
          }
          final float = (fx['params'] as List).cast<Map>().where(
            (p) => p['kind'] == 'float' && p['min'] != null && p['max'] != null,
          );
          if (float.isNotEmpty) {
            final p = float.first;
            for (final (at, v) in [(0, p['min']), (900, p['max'])]) {
              await effects.editSetEffectParam(
                elementId: layer,
                effectInstance: fxId,
                name: p['name'] as String,
                valueJson: jsonEncode({'type': 'float', 'v': v}),
                atMs: at,
                animate: true,
                gesture: false,
              );
            }
            r['keyed'] = p['name'];
          }
          for (final t in [0, 450, 900]) {
            preview.previewSeek(ms: t.toDouble());
            await settle(300);
          }
          final s = preview.previewStats();
          r['error'] = s.lastError;
          // Three stay on for the export; the others come off again.
          if (kept.length < 3) {
            kept.add(fxId);
          } else {
            await effects.editRemoveEffect(
              elementId: layer,
              effectInstance: fxId,
            );
          }
        }
        report['categories'] = results;
        final dir = await getTemporaryDirectory();
        final out = '${dir.path}/effects.mp4';
        final e = await projects.projectExportMp4(outPath: out);
        report['export'] = {'frames': e.frames, 'ms': e.elapsedMs};
        expect(e.frames, greaterThan(0));
        File(out).deleteSync();
        final failed = {
          for (final MapEntry(:key, :value) in results.entries)
            if ((value! as Map)['error'] != null) key: (value as Map)['error'],
        };
        expect(failed, isEmpty);
        expect(picks.length, greaterThanOrEqualTo(8));
      } catch (err) {
        report['error'] = err.toString();
        rethrow;
      } finally {
        await Report.write(binding, 'effect_flows', report);
      }
    },
  );

  testWidgets('every effect compiles and renders on this GPU', (tester) async {
    await app.start(home: const PreviewDemoPage());
    await tester.pump(const Duration(milliseconds: 300));
    final report = <String, Object?>{};
    final failures = <String, String>{};
    final lib = (jsonDecode(effects.effectsLibrary()) as List).cast<Map>();
    final sw = Stopwatch()..start();
    for (final e in lib) {
      final id = e['id'] as String;
      try {
        final px = await effects.effectThumbnail(
          effectId: id,
          width: 96,
          height: 54,
        );
        // Something visible: not all transparent.
        var lit = false;
        for (var i = 3; i < px.length; i += 4) {
          if (px[i] > 0) {
            lit = true;
            break;
          }
        }
        if (!lit) failures[id] = 'blank';
      } catch (err) {
        failures[id] = err.toString();
      }
    }
    report['effects'] = lib.length;
    report['ms'] = sw.elapsedMilliseconds;
    report['failures'] = failures;
    await Report.write(binding, 'effects', report);
    expect(lib.length, greaterThanOrEqualTo(60));
    expect(failures, isEmpty);
  });
}
