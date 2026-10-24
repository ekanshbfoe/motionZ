import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/export/export_platform.dart';
import '../../data/projects/editor_backend.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../../src/rust/api/export.dart' as rust_export;
import 'export_options.dart';

enum _Phase { choose, running, done, failed }

/// Choose a format, export in the background with progress, then save or share.
class ExportPage extends StatefulWidget {
  const ExportPage({
    super.key,
    required this.backend,
    required this.platform,
    required this.title,
    required this.width,
    required this.height,
    required this.fps,
    required this.playheadMs,
    required this.exportsDir,
    required this.pending,
    this.poll = const Duration(milliseconds: 200),
  });

  final EditorBackend backend;
  final ExportPlatform platform;
  final String title;
  final int width;
  final int height;
  final double fps;
  final int playheadMs;

  /// Where finished exports are kept (the share sheet reads from here); it must exist.
  final Future<Directory> Function() exportsDir;

  /// The interrupted export, if any, offered for resuming.
  final PendingExports pending;
  final Duration poll;

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  var choice = const ExportChoice();
  var phase = _Phase.choose;
  List<EncoderInfo> encoders = const [];
  rust_export.ExportStatus? status;
  String? outPath;
  String? error;
  String? savedTo;
  Timer? _timer;
  DateTime _lastNotified = DateTime(0);
  PendingExport? interrupted;

  /// Set when an earlier identical export was reused.
  int? cachedBytes;

  @override
  void initState() {
    super.initState();
    widget.platform.onCancel = _cancel;
    widget.pending.load().then((p) {
      if (mounted && p != null) setState(() => interrupted = p);
    });
    widget.platform.encoders().then((e) {
      if (!mounted) return;
      setState(() {
        encoders = e;
        _fixCodec();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.platform.onCancel = null;
    super.dispose();
  }

  /// Keeps the codec one this device can encode in the chosen container.
  void _fixCodec() {
    final codecs = availableCodecs(encoders, choice.container);
    if (codecs.isNotEmpty && !codecs.contains(choice.codec)) {
      choice = choice.copyWith(codec: codecs.first);
    }
  }

  Map<String, Object?> get options => choice.toOptions(
    width: widget.width,
    height: widget.height,
    atMs: widget.playheadMs,
  );

  rust_export.ExportEstimate? get estimate {
    try {
      return widget.backend.exportEstimate(options);
    } catch (_) {
      return null;
    }
  }

  /// Finished exports kept for reuse.
  static const keep = 6;

  Future<void> _start() async {
    final est = estimate;
    if (est == null) return;
    final dir = await widget.exportsDir();
    final key = widget.backend.exportKey(options);
    final path = '${dir.path}/export-$key.${est.extension_}';
    // The same project with the same options was exported before: reuse it.
    final done = File(path);
    if (done.existsSync() && !File('$path.mzj').existsSync()) {
      done.setLastModifiedSync(DateTime.now());
      setState(() {
        outPath = path;
        status = null;
        cachedBytes = done.lengthSync();
        savedTo = null;
        phase = _Phase.done;
      });
      return;
    }
    _prune(dir);
    await _run(options, path);
  }

  /// Keeps the newest finished exports (and any journal being resumed).
  void _prune(Directory dir) {
    try {
      final files =
          dir.listSync().whereType<File>().where((f) {
            final n = f.uri.pathSegments.last;
            return n.startsWith('export-') && !n.endsWith('.mzj');
          }).toList()..sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
          );
      for (final f in files.skip(keep - 1)) {
        f.deleteSync();
      }
    } catch (_) {}
  }

  /// Resumes an interrupted export: same options and file, so the engine continues its journal
  /// (or starts over when the project changed since).
  Future<void> _resume() async {
    final p = interrupted!;
    setState(() => interrupted = null);
    await _run(p.options, p.outPath);
  }

  Future<void> _run(Map<String, Object?> options, String path) async {
    try {
      await widget.pending.save(
        PendingExport(outPath: path, options: options, title: widget.title),
      );
      widget.backend.exportStart(options, path);
    } catch (e) {
      setState(() {
        phase = _Phase.failed;
        error = e.toString();
      });
      return;
    }
    if (!mounted) return;
    await widget.platform.startService(
      context.l10n.exportingTitle(widget.title),
    );
    setState(() {
      phase = _Phase.running;
      outPath = path;
      error = null;
      savedTo = null;
    });
    _timer = Timer.periodic(widget.poll, (_) => _tick());
  }

  void _tick() {
    final s = widget.backend.exportStatus();
    final now = DateTime.now();
    if (s.state == 'running') {
      if (now.difference(_lastNotified) > const Duration(milliseconds: 500)) {
        _lastNotified = now;
        widget.platform.progress(s.done, s.total, _progressText(s));
      }
      setState(() => status = s);
      return;
    }
    _timer?.cancel();
    _timer = null;
    widget.pending.clear();
    final ok = s.state == 'done';
    widget.platform.stopService(
      text: ok
          ? context.l10n.exportedNotice(widget.title)
          : s.state == 'failed'
          ? context.l10n.exportFailed
          : null,
    );
    setState(() {
      status = s;
      cachedBytes = null;
      phase = switch (s.state) {
        'done' => _Phase.done,
        'failed' => _Phase.failed,
        _ => _Phase.choose,
      };
      error = s.error;
    });
  }

  void _cancel() => widget.backend.exportCancel();

  String _progressText(rust_export.ExportStatus s) => switch (choice.kind) {
    ExportKind.audio =>
      '${(s.done / (s.total == 0 ? 1 : s.total) * 100).round()} %',
    _ => context.l10n.frameOf(s.done, s.total),
  };

  String get _fileName {
    final ext = outPath?.split('.').last ?? 'mp4';
    final safe = widget.title.replaceAll(RegExp(r'[^\w\- ]'), '').trim();
    return '${safe.isEmpty ? 'motionZ' : safe}.$ext';
  }

  String get _mime => mimeOf(outPath ?? '');

  Future<void> _save() async {
    try {
      final where = await widget.platform.save(outPath!, _mime, _fileName);
      if (!mounted || where == null) return;
      setState(() => savedTo = where);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.savedToDevice)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotSave('$e'))));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: phase != _Phase.running,
    child: Scaffold(
      appBar: AppBar(title: Text(context.l10n.export)),
      body: switch (phase) {
        _Phase.choose => _chooser(context),
        _Phase.running => _running(context),
        _Phase.done => _done(context),
        _Phase.failed => _failed(context),
      },
    ),
  );

  // -------------------------------------------------------------- choosing

  Widget _chips<T>(
    String key,
    Map<T, String> options,
    T value,
    ValueChanged<T> onPick, {
    Set<T> enabled = const {},
  }) => Wrap(
    spacing: MzSpace.s,
    runSpacing: MzSpace.s,
    children: [
      for (final MapEntry(key: v, value: label) in options.entries)
        ChoiceChip(
          key: Key('$key-${v is Enum ? v.name : v}'),
          label: Text(label),
          selected: v == value,
          onSelected: enabled.isEmpty || enabled.contains(v)
              ? (_) => setState(() => onPick(v))
              : null,
        ),
    ],
  );

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(top: MzSpace.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: MzSpace.s),
        child,
      ],
    ),
  );

  Widget _chooser(BuildContext context) {
    final l = context.l10n;
    final c = choice;
    final est = estimate;
    final sizes = <int, String>{};
    for (final s in shortSides) {
      final (w, h) = sizeFor(widget.width, widget.height, s);
      final fits =
          c.kind != ExportKind.video ||
          encoders.isEmpty ||
          sizeSupported(encoders, c.codec, w, h);
      if (fits) sizes[s] = s == 0 ? l.projectSize(w, h) : '${s}p';
    }
    final fpsOptions = <double?, String>{
      null: l.projectRate(
        widget.fps.toStringAsFixed(widget.fps % 1 == 0 ? 0 : 2),
      ),
      if (c.kind == ExportKind.gif || c.kind == ExportKind.webp) ...{
        10.0: '10',
        15.0: '15',
      },
      24.0: '24',
      30.0: '30',
      if (c.kind == ExportKind.video) 60.0: '60',
    };
    final codecs = encoders.isEmpty
        ? containerCodecs[c.container]!
        : availableCodecs(encoders, c.container);
    final tenBitAvailable = encodersFor(encoders, 'hevc').any((e) => e.tenBit);
    return ListView(
      key: const Key('exportOptions'),
      padding: const EdgeInsets.all(MzSpace.l),
      children: [
        if (interrupted != null)
          Card(
            key: const Key('interruptedExport'),
            child: ListTile(
              leading: const Icon(Icons.history),
              title: Text(l.interrupted),
              subtitle: Text(l.interruptedHint),
              trailing: FilledButton(
                key: const Key('resumeExport'),
                onPressed: _resume,
                child: Text(l.resume),
              ),
            ),
          ),
        _chips(
          'kind',
          {
            ExportKind.video: l.kindVideo,
            ExportKind.gif: l.kindGif,
            ExportKind.webp: l.kindWebp,
            ExportKind.image: l.kindImage,
            ExportKind.frames: l.kindFrames,
            ExportKind.audio: l.kindAudio,
          },
          c.kind,
          (k) {
            choice = c.copyWith(
              kind: k,
              shortSide: k == ExportKind.gif ? 480 : 0,
              clearFps: k != ExportKind.gif,
              fps: k == ExportKind.gif ? 15 : null,
            );
          },
        ),
        if (c.kind == ExportKind.video) ...[
          _section(
            l.format,
            _chips('container', containerLabels, c.container, (v) {
              choice = c.copyWith(container: v);
              _fixCodec();
            }),
          ),
          _section(
            l.codec,
            _chips(
              'codec',
              {
                for (final k in containerCodecs[c.container]!)
                  k: codecLabels[k]!,
              },
              c.codec,
              (v) => choice = c.copyWith(codec: v),
              enabled: codecs.toSet(),
            ),
          ),
          _section(
            l.quality,
            _chips(
              'quality',
              {
                1.0: l.qualityStandard,
                1.6: l.qualityHigh,
                3.0: l.qualityMaster,
              },
              c.quality,
              (v) => choice = c.copyWith(quality: v),
            ),
          ),
          if (c.codec == 'hevc' && tenBitAvailable)
            SwitchListTile(
              key: const Key('tenBit'),
              contentPadding: EdgeInsets.zero,
              title: Text(l.tenBit),
              value: c.tenBit,
              onChanged: (v) => setState(() => choice = c.copyWith(tenBit: v)),
            ),
        ],
        if (c.kind == ExportKind.gif)
          _section(
            l.colours,
            Column(
              children: [
                SwitchListTile(
                  key: const Key('gifGlobal'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.gifGlobal),
                  value: c.gifGlobalPalette,
                  onChanged: (v) =>
                      setState(() => choice = c.copyWith(gifGlobalPalette: v)),
                ),
                SwitchListTile(
                  key: const Key('gifDither'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.gifDither),
                  value: c.gifDither,
                  onChanged: (v) =>
                      setState(() => choice = c.copyWith(gifDither: v)),
                ),
              ],
            ),
          ),
        if (c.kind == ExportKind.gif || c.kind == ExportKind.webp)
          SwitchListTile(
            key: const Key('loop'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.loopForever),
            value: c.loop,
            onChanged: (v) => setState(() => choice = c.copyWith(loop: v)),
          ),
        if (c.kind == ExportKind.image)
          _section(
            l.imageAtPlayhead,
            _chips(
              'still',
              const {'png': 'PNG', 'jpeg': 'JPEG'},
              c.still,
              (v) => choice = c.copyWith(still: v),
            ),
          ),
        if (c.kind == ExportKind.audio)
          _section(
            l.audioFormat,
            _chips(
              'audio',
              {'aac': l.audioAac, 'flac': l.audioFlac, 'wav': 'WAV'},
              c.audio,
              (v) => choice = c.copyWith(audio: v),
            ),
          ),
        if (c.hasPicture)
          _section(
            l.size,
            _chips(
              'size',
              sizes,
              sizes.containsKey(c.shortSide) ? c.shortSide : 0,
              (v) => choice = c.copyWith(shortSide: v),
            ),
          ),
        if (c.hasPicture && c.kind != ExportKind.image)
          _section(
            l.frameRate,
            _chips(
              'fps',
              fpsOptions,
              c.fps,
              (v) => choice = v == null
                  ? c.copyWith(clearFps: true)
                  : c.copyWith(fps: v),
            ),
          ),
        if (c.canBeTransparent)
          SwitchListTile(
            key: const Key('transparent'),
            contentPadding: EdgeInsets.zero,
            title: Text(l.transparentBackground),
            value: c.transparent,
            onChanged: (v) =>
                setState(() => choice = c.copyWith(transparent: v)),
          ),
        const SizedBox(height: MzSpace.l),
        Text(
          est == null
              ? l.cannotExport
              : l.estimate(
                  formatBytes(est.bytes.toInt()),
                  formatSeconds(est.seconds),
                ),
          key: const Key('exportEstimate'),
          style: const TextStyle(color: MzColors.textMuted),
        ),
        const SizedBox(height: MzSpace.m),
        FilledButton.icon(
          key: const Key('startExport'),
          onPressed: est == null ? null : _start,
          icon: const Icon(Icons.file_upload_outlined),
          label: Text(l.export),
        ),
      ],
    );
  }

  // -------------------------------------------------------------- running and after

  Widget _running(BuildContext context) {
    final s = status;
    final value = s == null || s.total == 0 ? null : s.done / s.total;
    return Padding(
      padding: const EdgeInsets.all(MzSpace.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            key: const Key('exportProgress'),
            value: value,
          ),
          const SizedBox(height: MzSpace.m),
          Text(
            s == null ? context.l10n.starting : _progressText(s),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: MzSpace.xl),
          OutlinedButton(
            key: const Key('cancelExport'),
            onPressed: _cancel,
            child: Text(context.l10n.cancel),
          ),
        ],
      ),
    );
  }

  Widget _done(BuildContext context) {
    final sum = status?.summary;
    return Padding(
      padding: const EdgeInsets.all(MzSpace.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.check_circle_outline,
            size: 56,
            color: MzColors.accent,
          ),
          const SizedBox(height: MzSpace.m),
          Text(
            cachedBytes != null
                ? context.l10n.alreadyExported(formatBytes(cachedBytes!))
                : sum == null
                ? context.l10n.exported
                : context.l10n.exportedSummary(
                    formatBytes(sum.bytes.toInt()),
                    formatSeconds(sum.elapsedMs.toInt() / 1000),
                  ),
            key: const Key('exportDone'),
            textAlign: TextAlign.center,
          ),
          if (sum != null && sum.mediaErrors.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: MzSpace.s),
              child: Text(
                sum.mediaErrors.join('\n'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: MzColors.textMuted, fontSize: 12),
              ),
            ),
          const SizedBox(height: MzSpace.xl),
          FilledButton.icon(
            key: const Key('saveExport'),
            onPressed: savedTo == null ? _save : null,
            icon: const Icon(Icons.download_outlined),
            label: Text(
              savedTo == null ? context.l10n.saveToDevice : context.l10n.saved,
            ),
          ),
          const SizedBox(height: MzSpace.s),
          OutlinedButton.icon(
            key: const Key('shareExport'),
            onPressed: () => widget.platform.share(outPath!, _mime),
            icon: const Icon(Icons.share_outlined),
            label: Text(context.l10n.share),
          ),
          const SizedBox(height: MzSpace.s),
          TextButton(
            key: const Key('exportAgain'),
            onPressed: () => setState(() => phase = _Phase.choose),
            child: Text(context.l10n.exportAnother),
          ),
        ],
      ),
    );
  }

  Widget _failed(BuildContext context) => Padding(
    padding: const EdgeInsets.all(MzSpace.xl),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.error_outline, size: 56, color: MzColors.danger),
        const SizedBox(height: MzSpace.m),
        Text(
          error ?? context.l10n.exportFailed,
          key: const Key('exportError'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: MzSpace.xl),
        FilledButton(
          key: const Key('exportRetry'),
          onPressed: () => setState(() => phase = _Phase.choose),
          child: Text(context.l10n.backToOptions),
        ),
      ],
    ),
  );
}
