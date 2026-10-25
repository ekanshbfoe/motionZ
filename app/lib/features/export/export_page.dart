import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../data/export/export_platform.dart';
import '../../data/projects/editor_backend.dart';
import '../../data/settings/app_settings.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../projects/formats.dart' show safeFileName;
import '../../src/rust/api/export.dart' as rust_export;
import 'export_options.dart';
import 'render_bay.dart';

enum _Phase { choose, running, done, failed }

/// Export (P15): pick a format with tiles and pills, watch it render in the Render Bay, then
/// save or share it. Interrupted exports resume; failures come with fixes.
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
    this.projectId,
    this.clips = const [],
    this.durationMs = 0,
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

  /// For exporting the project as a package.
  final String? projectId;

  /// The project's layers and length, drawn as the progress bar.
  final List<ElementInfo> clips;
  final int durationMs;
  final Duration poll;

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  var choice = const ExportChoice();
  bool package = false;
  var phase = _Phase.choose;
  List<EncoderInfo> encoders = const [];
  rust_export.ExportStatus? status;
  String? outPath;
  String? error;
  String? savedTo;
  Timer? _timer;
  DateTime _lastNotified = DateTime(0);
  PendingExport? interrupted;
  bool advanced = false;
  bool turbo = false;
  ui.Image? preview;
  int _previewSeq = 0;
  bool _decoding = false;

  /// Set when an earlier identical export was reused.
  int? cachedBytes;

  @override
  void initState() {
    super.initState();
    widget.platform.onCancel = _cancel;
    widget.pending.load().then((p) {
      // Only this project's own interrupted export can be resumed here.
      if (mounted && p != null && p.projectId == widget.projectId) {
        setState(() => interrupted = p);
      }
    });
    widget.platform
        .encoders()
        .then((e) {
          if (!mounted) return;
          setState(() {
            encoders = e;
            _fixCodec();
          });
        })
        // Without the list every codec stays on offer, as before it arrives.
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.platform.onCancel = null;
    super.dispose();
  }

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
    if (package) return null;
    try {
      return widget.backend.exportEstimate(options);
    } catch (_) {
      return null;
    }
  }

  /// Finished exports kept for reuse.
  static const keep = 6;

  Future<void> _start() async {
    if (package) return _exportPackage();
    final est = estimate;
    if (est == null) return;
    SettingsScope.maybeOf(context)?.setLastExport(options);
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
    _prune(dir, path);
    await _run(options, path);
  }

  Future<void> _exportPackage() async {
    final id = widget.projectId;
    if (id == null) return;
    final dir = await widget.exportsDir();
    final safe = safeFileName(widget.title);
    final path = '${dir.path}/${safe.isEmpty ? 'project' : safe}.mzp';
    try {
      await widget.backend.exportPackage(id, path);
      setState(() {
        outPath = path;
        status = null;
        cachedBytes = File(path).existsSync() ? File(path).lengthSync() : null;
        savedTo = null;
        phase = _Phase.done;
      });
    } catch (e) {
      setState(() {
        error = '$e';
        phase = _Phase.failed;
      });
    }
  }

  void _prune(Directory dir, String starting) {
    try {
      // Journals and partial files of exports that will not be resumed: a video journal can
      // be gigabytes. The export starting now and the interrupted one stay.
      final keepPaths = {starting, ?interrupted?.outPath};
      for (final f in dir.listSync().whereType<File>()) {
        final n = f.path;
        final base = n.endsWith('.mzj')
            ? n.substring(0, n.length - 4)
            : n.endsWith('.part')
            ? n.substring(0, n.length - 5)
            : null;
        if (base != null && !keepPaths.contains(base)) f.deleteSync();
      }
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
    setState(() {
      interrupted = null;
      // Progress text, fixes and "export again" follow the export being resumed.
      choice = choiceFromOptions(p.options, choice);
    });
    await _run(p.options, p.outPath);
  }

  Future<void> _run(Map<String, Object?> options, String path) async {
    try {
      await widget.pending.save(
        PendingExport(
          outPath: path,
          options: options,
          title: widget.title,
          projectId: widget.projectId,
        ),
      );
      widget.backend.exportSetPreview(turbo ? 0 : 270);
      widget.backend.exportStart(options, path);
    } catch (e) {
      setState(() {
        phase = _Phase.failed;
        error = e.toString();
      });
      return;
    }
    if (!mounted) return;
    try {
      // Only keeps the app alive in the background with a notification; the export runs
      // either way.
      await widget.platform.startService(
        context.l10n.exportingTitle(widget.title),
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      phase = _Phase.running;
      outPath = path;
      error = null;
      savedTo = null;
      preview = null;
      _previewSeq = 0;
    });
    _timer = Timer.periodic(widget.poll, (_) => _tick());
  }

  void _tick() {
    final s = widget.backend.exportStatus();
    final now = DateTime.now();
    _pullPreview();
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

  /// Fetches the newest frame preview and decodes it for the Render Bay.
  void _pullPreview() {
    if (turbo || _decoding) return;
    final p = widget.backend.exportPreview(_previewSeq);
    if (p == null) return;
    _previewSeq = p.seq;
    _decoding = true;
    ui.decodeImageFromPixels(
      p.rgba,
      p.width,
      p.height,
      ui.PixelFormat.rgba8888,
      (img) {
        _decoding = false;
        if (mounted) setState(() => preview = img);
      },
    );
  }

  void _cancel() => widget.backend.exportCancel();

  String _progressText(rust_export.ExportStatus s) => switch (choice.kind) {
    ExportKind.audio =>
      '${(s.done / (s.total == 0 ? 1 : s.total) * 100).round()} %',
    _ => context.l10n.frameOf(s.done, s.total),
  };

  String get _fileName {
    final ext = outPath?.split('.').last ?? 'mp4';
    final safe = safeFileName(widget.title);
    return '${safe.isEmpty ? 'motionZ' : safe}.$ext';
  }

  String get _mime => package ? 'application/x-motionz' : mimeOf(outPath ?? '');

  /// Whether this phone can encode `codec` at 60 fps (in 1080p); unknown counts as yes.
  bool _sixtyFps(String codec) {
    final list = encodersFor(encoders, codec);
    return list.isEmpty ||
        list.any((e) => e.maxFps1080 == 0 || e.maxFps1080 >= 59);
  }

  /// A save is under way: a second tap would save a second copy to the gallery.
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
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
    } finally {
      _saving = false;
    }
  }

  /// Applies a fix from the failure screen and exports again.
  void _fix(String fix) {
    switch (fix) {
      case 'softwareEncoder':
        final soft = encodersFor(
          encoders,
          choice.codec,
        ).where((e) => !e.hardware).firstOrNull;
        if (soft != null) choice = choice.copyWith(encoder: soft.name);
      case 'lowerTo1080p':
        choice = choice.copyWith(shortSide: 1080);
      case 'switchToH264':
        choice = choice.copyWith(
          container: 'mp4',
          codec: 'avc',
          clearEncoder: true,
        );
    }
    setState(() => phase = _Phase.choose);
    if (fix != 'freeSpace') _start();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final title = switch (phase) {
      _Phase.choose => l.export,
      _Phase.running => l.exporting,
      _Phase.done => l.doneTitle,
      _Phase.failed => l.exportFailed,
    };
    return PopScope(
      canPop: phase != _Phase.running,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onPressed: phase == _Phase.running
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      icon: Icon(
                        phase == _Phase.running
                            ? Icons.expand_more
                            : Icons.close,
                        size: MzSize.iconM,
                        color: p.text,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: MzType.display(18, color: p.text),
                      ),
                    ),
                    if (phase == _Phase.done && savedTo != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Chip(
                          avatar: Icon(
                            Icons.check_circle,
                            color: p.onAccent,
                            size: 16,
                          ),
                          label: Text(l.saved),
                          backgroundColor: p.accent,
                          labelStyle: MzType.body(
                            size: 12,
                            color: p.onAccent,
                            weight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: switch (phase) {
                  _Phase.choose => _chooser(context),
                  _Phase.running => RenderBay(
                    status: status,
                    preview: preview,
                    clips: widget.clips,
                    durationMs: widget.durationMs,
                    aspect: widget.width / widget.height,
                    turbo: turbo,
                    audioOnly: choice.kind == ExportKind.audio,
                    onTurbo: (v) {
                      setState(() => turbo = v);
                      widget.backend.exportSetPreview(v ? 0 : 270);
                    },
                    onCancel: _cancel,
                  ),
                  _Phase.done => _done(context),
                  _Phase.failed => _failed(context),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- choosing

  Widget _chips<T>(
    String key,
    Map<T, String> options,
    T value,
    ValueChanged<T> onPick, {
    Set<T> enabled = const {},
  }) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final MapEntry(key: v, value: label) in options.entries)
        Opacity(
          opacity: enabled.isEmpty || enabled.contains(v) ? 1 : 0.35,
          child: MzChip(
            key: Key('$key-${v is Enum ? v.name : v}'),
            label: label,
            selected: v == value,
            onTap: enabled.isEmpty || enabled.contains(v)
                ? () => setState(() => onPick(v))
                : null,
          ),
        ),
    ],
  );

  Widget _section(String title, Widget child, {String? caption}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MzSectionLabel(
        title,
        caption: caption,
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
      ),
      child,
    ],
  );

  Widget _toggle(
    String key,
    String title,
    bool value,
    ValueChanged<bool>? onChanged, {
    String? hint,
  }) => MzRow(
    key: Key(key),
    title: title,
    subtitle: hint,
    toggle: value,
    onToggle: onChanged == null ? null : (v) => setState(() => onChanged(v)),
  );

  Widget _chooser(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = choice;
    final est = estimate;
    final settings = SettingsScope.maybeOf(context);
    final sizes = <int, String>{};
    for (final s in shortSides) {
      final (w, h) = sizeFor(widget.width, widget.height, s);
      final fits =
          c.kind != ExportKind.video ||
          encoders.isEmpty ||
          sizeSupported(encoders, c.codec, w, h);
      if (fits) {
        sizes[s] = s == 0 ? l.projectSize(w, h) : (s == 2160 ? '4K' : '${s}p');
      }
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
      if (c.kind == ExportKind.video && _sixtyFps(c.codec)) 60.0: '60',
    };
    final codecs = encoders.isEmpty
        ? containerCodecs[c.container]!
        : availableCodecs(encoders, c.container);
    final tenBitAvailable = encodersFor(encoders, 'hevc').any((e) => e.tenBit);
    final (ow, oh) = sizeFor(widget.width, widget.height, c.shortSide);
    final tiles = <(String, IconData, String, String, bool, VoidCallback)>[
      for (final (k, icon, label, sub) in [
        (
          ExportKind.video,
          Icons.movie_outlined,
          l.kindVideo,
          containerLabels[c.container]!,
        ),
        (ExportKind.gif, Icons.gif_box_outlined, l.kindGif, 'loop'),
        (ExportKind.webp, Icons.animation, l.kindWebp, 'animated'),
        (
          ExportKind.image,
          Icons.image_outlined,
          l.kindFrame,
          c.still.toUpperCase(),
        ),
        (ExportKind.frames, Icons.burst_mode_outlined, l.kindFrames, 'ZIP'),
        (
          ExportKind.audio,
          Icons.graphic_eq,
          l.kindAudio,
          c.audio.toUpperCase(),
        ),
      ])
        (
          'kind-${k.name}',
          icon,
          label,
          sub,
          !package && c.kind == k,
          () => setState(() {
            package = false;
            choice = c.copyWith(
              kind: k,
              shortSide: k == ExportKind.gif ? 480 : 0,
              clearFps: k != ExportKind.gif,
              fps: k == ExportKind.gif ? 15 : null,
            );
          }),
        ),
      if (widget.projectId != null)
        (
          'kind-package',
          Icons.inventory_2_outlined,
          l.kindPackage,
          '.mzp',
          package,
          () => setState(() => package = true),
        ),
    ];
    final kindName = package
        ? l.kindPackage
        : switch (c.kind) {
            ExportKind.video => l.kindVideo,
            ExportKind.gif => l.kindGif,
            ExportKind.webp => l.kindWebp,
            ExportKind.image => l.kindFrame,
            ExportKind.frames => l.kindFrames,
            ExportKind.audio => l.kindAudio,
          };
    final presets = <(String, Map<String, Object?>)>[
      if (settings?.lastExport case final last?) (l.lastUsed, last),
      for (final pr in settings?.exportPresets ?? const <ExportPreset>[])
        (pr.name, pr.options),
    ];
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('exportOptions'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              if (interrupted != null)
                Container(
                  key: const Key('interruptedExport'),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.raised,
                    border: Border.all(color: p.accent, width: 1.5),
                    borderRadius: const BorderRadius.all(MzRadius.l),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.history, size: MzSize.iconM, color: p.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.interrupted,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.title(size: 14, color: p.text),
                            ),
                            Text(
                              l.interruptedHint,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: MzType.body(size: 12, color: p.textMuted),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        key: const Key('resumeExport'),
                        onPressed: _resume,
                        child: Text(l.resume),
                      ),
                    ],
                  ),
                ),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.1,
                children: [
                  for (final (key, icon, label, sub, on, tap) in tiles)
                    MzTile(
                      key: Key(key),
                      label: label,
                      sublabel: sub,
                      icon: icon,
                      selected: on,
                      onTap: tap,
                    ),
                ],
              ),
              if (!package) ...[
                if (c.hasPicture)
                  _section(
                    l.size,
                    _chips(
                      'size',
                      sizes,
                      sizes.containsKey(c.shortSide) ? c.shortSide : 0,
                      (v) => choice = c.copyWith(shortSide: v),
                    ),
                    caption: '$ow × $oh',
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
                if (c.kind == ExportKind.video)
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
                const SizedBox(height: 14),
                Material(
                  color: p.card,
                  borderRadius: const BorderRadius.all(MzRadius.xl),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        key: const Key('advanced'),
                        title: Text(
                          l.advanced,
                          style: MzType.title(size: 14, color: p.text),
                        ),
                        subtitle: c.kind == ExportKind.video
                            ? Text(
                                '${containerLabels[c.container]} · ${codecLabels[c.codec]}'
                                '${c.encoder == null ? '' : ' · ${l.encoderSoftware}'}',
                                style: MzType.body(
                                  size: 12,
                                  color: p.textMuted,
                                ),
                              )
                            : null,
                        trailing: Icon(
                          advanced ? Icons.expand_less : Icons.expand_more,
                          color: p.textMuted,
                        ),
                        onTap: () => setState(() => advanced = !advanced),
                      ),
                      if (advanced)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (c.kind == ExportKind.video) ...[
                                _section(
                                  l.container,
                                  _chips(
                                    'container',
                                    containerLabels,
                                    c.container,
                                    (v) {
                                      choice = c.copyWith(container: v);
                                      _fixCodec();
                                    },
                                  ),
                                ),
                                _section(
                                  l.codec,
                                  _chips(
                                    'codec',
                                    {
                                      for (final k
                                          in containerCodecs[c.container]!)
                                        k: codecLabels[k]!,
                                    },
                                    c.codec,
                                    (v) => choice = c.copyWith(
                                      codec: v,
                                      clearEncoder: true,
                                    ),
                                    enabled: codecs.toSet(),
                                  ),
                                ),
                                _section(
                                  l.encoder,
                                  _chips(
                                    'encoder',
                                    {
                                      '': l.encoderAuto,
                                      for (final e in encodersFor(
                                        encoders,
                                        c.codec,
                                      ))
                                        e.name: e.hardware
                                            ? l.encoderHardware
                                            : l.encoderSoftware,
                                    },
                                    c.encoder ?? '',
                                    (v) => choice = v.isEmpty
                                        ? c.copyWith(clearEncoder: true)
                                        : c.copyWith(encoder: v),
                                  ),
                                ),
                                if (c.codec == 'hevc' && tenBitAvailable)
                                  _toggle(
                                    'tenBit',
                                    l.tenBit,
                                    c.tenBit,
                                    (v) => choice = c.copyWith(tenBit: v),
                                  ),
                              ],
                              if (c.kind == ExportKind.gif) ...[
                                _toggle(
                                  'gifGlobal',
                                  l.gifGlobal,
                                  c.gifGlobalPalette,
                                  (v) =>
                                      choice = c.copyWith(gifGlobalPalette: v),
                                ),
                                _toggle(
                                  'gifDither',
                                  l.gifDither,
                                  c.gifDither,
                                  (v) => choice = c.copyWith(gifDither: v),
                                ),
                              ],
                              if (c.kind == ExportKind.gif ||
                                  c.kind == ExportKind.webp)
                                _toggle(
                                  'loop',
                                  l.loopForever,
                                  c.loop,
                                  (v) => choice = c.copyWith(loop: v),
                                ),
                              if (c.hasPicture)
                                _toggle(
                                  'transparent',
                                  l.transparentBackground,
                                  c.transparent && c.canBeTransparent,
                                  c.canBeTransparent
                                      ? (v) =>
                                            choice = c.copyWith(transparent: v)
                                      : null,
                                  hint: c.canBeTransparent ? null : l.needsWebm,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: const BorderRadius.all(MzRadius.l),
                  ),
                  child: est == null
                      ? Text(
                          l.cannotExport,
                          key: const Key('exportEstimate'),
                          style: MzType.body(color: p.textMuted),
                        )
                      : Row(
                          key: const Key('exportEstimate'),
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              l.aboutSize(formatBytes(est.bytes.toInt())),
                              style: MzType.display(20, color: p.text),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l.aboutTime(formatSeconds(est.seconds)),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: MzType.body(
                                  size: 13,
                                  color: p.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                if (presets.isNotEmpty || settings != null) ...[
                  MzSectionLabel(
                    l.presets,
                    padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (name, o) in presets)
                        MzChip(
                          key: Key('preset-$name'),
                          label: name,
                          icon: Icons.history,
                          onTap: () =>
                              setState(() => choice = choiceFromOptions(o, c)),
                        ),
                      if (settings != null)
                        MzChip(
                          key: const Key('savePreset'),
                          label: l.saveCurrent,
                          icon: Icons.add,
                          dashed: true,
                          onTap: () async {
                            final name = await _askName(context, l.presetName);
                            if (name != null) {
                              await settings.addExportPreset(
                                ExportPreset(name, options),
                              );
                              if (mounted) setState(() {});
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: MzSlabButton(
              key: const Key('startExport'),
              label: l.exportKind(kindName),
              onTap: package || est != null ? _start : null,
            ),
          ),
        ),
      ],
    );
  }

  Future<String?> _askName(BuildContext context, String title) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(c.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: Text(c.l10n.save),
          ),
        ],
      ),
    );
    return name == null || name.isEmpty ? null : name;
  }

  // -------------------------------------------------------------- after

  Widget _done(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final sum = status?.summary;
    final again = [
      (ExportKind.gif, l.kindGif),
      (ExportKind.webp, l.kindWebp),
      (ExportKind.image, l.kindFrame),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: MzMotion.of(context, MzMotion.slow),
            curve: MzMotion.settle,
            builder: (_, k, child) => Transform.scale(scale: k, child: child),
            child: Container(
              width: 160,
              height: 160 / (widget.width / widget.height).clamp(0.5, 2.0),
              decoration: BoxDecoration(
                color: p.raised,
                borderRadius: const BorderRadius.all(MzRadius.xl),
                boxShadow: [
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.3),
                    blurRadius: 20,
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (preview != null)
                    RawImage(image: preview, fit: BoxFit.cover),
                  Center(
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: p.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check, size: 28, color: p.onAccent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _fileName,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: MzType.title(size: 15, color: p.text),
        ),
        const SizedBox(height: 4),
        Text(
          cachedBytes != null
              ? l.alreadyExported(formatBytes(cachedBytes!))
              : sum == null
              ? l.exported
              : '${sum.width} × ${sum.height} · ${formatBytes(sum.bytes.toInt())} · '
                    '${l.exportedIn(formatSeconds(sum.elapsedMs.toInt() / 1000))}',
          key: const Key('exportDone'),
          textAlign: TextAlign.center,
          style: MzType.body(size: 12, color: p.textMuted),
        ),
        if (sum != null && sum.mediaErrors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              sum.mediaErrors.join('\n'),
              textAlign: TextAlign.center,
              style: MzType.body(size: 12, color: p.textMuted),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: MzSlabButton(
                key: const Key('shareExport'),
                label: l.share,
                icon: Icons.share,
                onTap: () => widget.platform.share(outPath!, _mime),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: MzSize.prominent,
                child: OutlinedButton.icon(
                  key: const Key('saveExport'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.text,
                    side: BorderSide(color: p.line, width: 1.5),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(MzRadius.l),
                    ),
                  ),
                  onPressed: savedTo == null ? _save : null,
                  icon: const Icon(Icons.download, size: MzSize.iconM),
                  label: Text(
                    savedTo == null ? l.saveToDevice : l.saved,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!package) ...[
          MzSectionLabel(
            l.exportAgainAs,
            padding: const EdgeInsets.fromLTRB(0, 20, 0, 6),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (k, name) in again)
                if (k != choice.kind)
                  MzChip(
                    key: Key('again-${k.name}'),
                    label: name,
                    onTap: () => setState(() {
                      choice = choice.copyWith(
                        kind: k,
                        shortSide: k == ExportKind.gif ? 480 : choice.shortSide,
                        fps: k == ExportKind.gif ? 15 : null,
                        clearFps: k != ExportKind.gif,
                      );
                      phase = _Phase.choose;
                    }),
                  ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        TextButton(
          key: const Key('exportAgain'),
          onPressed: () => setState(() => phase = _Phase.choose),
          child: Text(l.exportAnother),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text('← ${l.backToEditor}'),
        ),
      ],
    );
  }

  Widget _failed(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final s = status;
    final percent = s == null || s.total == 0 ? 0 : (s.done * 100 ~/ s.total);
    final fixes = s?.fixes ?? const ['tryAgain'];
    String title(String f) => switch (f) {
      'softwareEncoder' => l.fixSoftware,
      'lowerTo1080p' => l.fixLower,
      'switchToH264' => l.fixH264,
      'freeSpace' => l.fixFreeSpace,
      _ => l.fixTryAgain,
    };
    String hint(String f) => switch (f) {
      'softwareEncoder' => l.fixSoftwareHint,
      'lowerTo1080p' => l.fixLowerHint,
      'switchToH264' => l.fixH264Hint,
      'freeSpace' => l.fixFreeSpaceHint,
      _ => l.fixTryAgainHint,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: MzPalette.of(context).danger,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.priority_high, size: 28, color: p.onAccent),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l.failedAt(percent),
          textAlign: TextAlign.center,
          style: MzType.title(size: 16, color: p.text),
        ),
        const SizedBox(height: 6),
        Text(
          error ?? l.exportFailed,
          key: const Key('exportError'),
          textAlign: TextAlign.center,
          style: MzType.body(size: 13, color: p.textMuted),
        ),
        const SizedBox(height: 4),
        Text(
          l.projectSafe,
          textAlign: TextAlign.center,
          style: MzType.body(size: 13, color: p.text, weight: FontWeight.w700),
        ),
        MzSectionLabel(
          l.tryThese,
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
        ),
        for (final (i, f) in fixes.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: i == 0 ? p.accent : p.card,
              borderRadius: const BorderRadius.all(MzRadius.l),
              child: InkWell(
                key: Key('fix-$f'),
                borderRadius: const BorderRadius.all(MzRadius.l),
                onTap: () => _fix(f),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title(f),
                              style: MzType.title(
                                size: 14,
                                color: i == 0 ? p.onAccent : p.text,
                              ),
                            ),
                            Text(
                              hint(f),
                              style: MzType.body(
                                size: 11,
                                color: i == 0 ? p.onAccent : p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: i == 0 ? p.onAccent : p.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        TextButton(
          key: const Key('exportRetry'),
          onPressed: () => setState(() => phase = _Phase.choose),
          child: Text(l.backToOptions),
        ),
      ],
    );
  }
}

/// Choices that reproduce engine options saved as a preset (unknown values keep `base`'s).
ExportChoice choiceFromOptions(Map<String, Object?> o, ExportChoice base) {
  final format = o['format'] as String? ?? 'mp4';
  final kind = switch (format) {
    'gif' => ExportKind.gif,
    'webp' => ExportKind.webp,
    'png' || 'jpeg' => ExportKind.image,
    'pngSequence' => ExportKind.frames,
    'aac' || 'flac' || 'wav' => ExportKind.audio,
    _ => ExportKind.video,
  };
  final w = o['width'] as int?, h = o['height'] as int?;
  final short = w == null || h == null ? 0 : (w < h ? w : h);
  return base.copyWith(
    kind: kind,
    container: kind == ExportKind.video ? format : null,
    codec: o['codec'] as String?,
    quality: (o['quality'] as num?)?.toDouble(),
    shortSide: short,
    fps: (o['fps'] as num?)?.toDouble(),
    clearFps: o['fps'] == null,
    still: kind == ExportKind.image ? format : null,
    audio: kind == ExportKind.audio ? format : null,
    encoder: o['encoder'] as String?,
    clearEncoder: o['encoder'] == null,
    tenBit: o['tenBit'] == true,
    transparent: o['transparent'] == true,
    gifGlobalPalette: o['gifGlobalPalette'] as bool?,
    gifDither: o['gifDither'] as bool?,
    loop: kind == ExportKind.gif || kind == ExportKind.webp
        ? o['repeat'] != 0
        : null,
    jpegQuality: o['jpegQuality'] as int?,
  );
}
