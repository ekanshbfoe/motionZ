import 'dart:async';

import 'package:flutter/material.dart';

import '../../src/rust/api/engine.dart' as engine;
import '../../src/rust/api/perf.dart' as perf;
import '../../src/rust/api/preview.dart' as preview;
import 'engine_preview.dart';

/// Temporary home screen until P8: the engine's animated demo scene with live frame timing.
class PreviewDemoPage extends StatefulWidget {
  const PreviewDemoPage({super.key});

  @override
  State<PreviewDemoPage> createState() => _PreviewDemoPageState();
}

class _PreviewDemoPageState extends State<PreviewDemoPage> {
  Timer? _poll;
  preview.PreviewStats? _stats;
  perf.PerfSnapshot? _perf;
  bool _playing = true;

  @override
  void initState() {
    super.initState();
    preview.previewLoadDemo();
    preview.previewPlay();
    _poll = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) {
        setState(() {
          _stats = preview.previewStats();
          _perf = perf.perfSnapshot();
        });
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _toggle() {
    setState(() => _playing = !_playing);
    _playing ? preview.previewPlay() : preview.previewPause();
  }

  String _perfLine() {
    final p = _perf;
    if (p == null || !p.hasProfile) return '\nperf: no device profile yet';
    return '\nperf: gpu ${p.scoreGpu.toStringAsFixed(2)} · decode ${p.scoreDecode.toStringAsFixed(2)} · '
        'cpu ${p.scoreCpu.toStringAsFixed(2)} · mem ${p.scoreMemory.toStringAsFixed(2)} → '
        'start scale ${p.previewScale.toStringAsFixed(2)} (min ${p.minPreviewScale}), cap ${p.fpsCap.toStringAsFixed(0)} fps, '
        '${p.maxLiveDecoders} decoders · ${p.thermal}/${p.memoryPressure}';
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      appBar: AppBar(title: Text('motionZ · engine ${engine.engineVersion()}')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: EnginePreview(
              key: Key('enginePreview'),
              aspectRatio: 16 / 9,
            ),
          ),
          if (s != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                key: const Key('previewStats'),
                'frames ${s.framesRendered} · ${s.width}×${s.height} · '
                'render ${s.renderMsMean.toStringAsFixed(1)} ms (p95 ${s.renderMsP95.toStringAsFixed(1)}) · '
                'interval ${s.intervalMsMean.toStringAsFixed(1)} ms\n${s.gpuRenderer}'
                '${_perfLine()}'
                '${s.lastError == null ? '' : '\nerror: ${s.lastError}'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _toggle,
        child: Icon(_playing ? Icons.pause : Icons.play_arrow),
      ),
    );
  }
}
