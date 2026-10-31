import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/settings_scope.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../create/build_sheet.dart';
import '../home/home_tab.dart' show FrameShape;
import '../projects/formats.dart';
import 'editor_controller.dart';
import 'timeline/timeline_layout.dart' show formatTimecode;

/// The preset the canvas matches, or -1 for a custom size.
int presetOf(int w, int h) => framePresets.indexWhere(
  (f) => canvasSize(f.$2, f.$3, math.min(w, h)) == (w, h),
);

/// "4 h 31 min", "12 min", "0 min".
String editTimeLabel(AppLocalizations l, int ms) {
  final m = ms ~/ 60000;
  return m >= 60 ? l.psHours(m ~/ 60, m % 60) : l.psMinutes(m);
}

/// Project settings in the editor (Editor v3): frame, resolution, frame rate, background, how
/// layers follow a new frame, and preview quality. Each change shows live on the preview;
/// Apply keeps it as one undo step, ✕ takes it back.
Future<void> showProjectSettings(
  BuildContext context,
  EditorController c, {
  int editedMs = 0,
}) => showMzSheet<void>(
  context: context,
  initial: 0.6,
  min: 0.4,
  max: 0.9,
  builder: (context, scroll) =>
      ProjectSettingsSheet(c: c, scroll: scroll, editedMs: editedMs),
);

class ProjectSettingsSheet extends StatefulWidget {
  const ProjectSettingsSheet({
    super.key,
    required this.c,
    this.scroll,
    this.editedMs = 0,
  });
  final EditorController c;
  final ScrollController? scroll;
  final int editedMs;

  @override
  State<ProjectSettingsSheet> createState() => _ProjectSettingsSheetState();
}

class _ProjectSettingsSheetState extends State<ProjectSettingsSheet> {
  late int _w, _h, _bg;
  late double _fps;
  String _reframe = 'fit';
  bool _lock = true;

  /// A live change is on the document (one undo step), to keep or take back.
  bool _live = false;
  bool _closing = false;

  EditorController get c => widget.c;

  @override
  void initState() {
    super.initState();
    final v = c.view!;
    _w = v.width;
    _h = v.height;
    _fps = v.fps;
    _bg = v.backgroundRgba;
  }

  @override
  void dispose() {
    // Dismissed by a drag or Back: like ✕.
    // (Unless the editor itself is closing underneath.)
    if (_live && !_closing && !c.closed) c.undo();
    super.dispose();
  }

  int _even(num v) => math.max(2, (v.round() ~/ 2) * 2);

  /// Applies the settings live, always from the original document, so one Fit after another
  /// never compounds.
  Future<void> _preview() async {
    if (_live) await c.undo();
    await c.setCanvas(
      width: _w,
      height: _h,
      fps: _fps,
      backgroundRgba: _bg,
      reframe: _reframe,
    );
    _live = true;
    if (mounted) setState(() {});
  }

  void _set(VoidCallback f) {
    setState(f);
    _preview();
  }

  Future<void> _close({required bool keep}) async {
    _closing = true;
    if (_live && !keep) await c.undo();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _typeSide(bool width) async {
    final l = context.l10n;
    final v = await showMzKeypad(
      context,
      label: width ? l.width : l.height,
      initial: (width ? _w : _h).toDouble(),
      decimals: 0,
      min: 2,
      max: maxSide.toDouble(),
      step: 2,
    );
    if (v == null) return;
    _set(() {
      final n = _even(v);
      if (_lock) {
        final k = n / (width ? _w : _h);
        width ? _h = _even(_h * k) : _w = _even(_w * k);
      }
      width ? _w = n : _h = n;
      _w = math.min(_w, maxSide);
      _h = math.min(_h, maxSide);
    });
  }

  Future<void> _pickColour() async {
    final col = await showMzColorPicker(
      context,
      initial: rgbaColor(_bg),
      title: context.l10n.background,
    );
    if (col != null) _set(() => _bg = colorRgba(col));
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final settings = SettingsScope.maybeOf(context);
    final preset = presetOf(_w, _h);
    final short = math.min(_w, _h);
    final view = c.view!;
    return Material(
      color: p.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 0),
            child: Row(
              children: [
                IconButton(
                  key: const Key('ps-cancel'),
                  tooltip: l.cancel,
                  onPressed: () => _close(keep: false),
                  icon: Icon(Icons.close, color: p.text),
                ),
                Expanded(
                  child: Text(
                    l.psTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 16,
                      weight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ),
                FilledButton(
                  key: const Key('ps-apply'),
                  onPressed: () => _close(keep: true),
                  child: Text(l.psApply),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                MzSectionLabel(l.frame),
                SizedBox(
                  height: 80,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (var i = 0; i < framePresets.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: MzTile(
                            key: Key(
                              'ps-aspect-${framePresets[i].$2}:${framePresets[i].$3}',
                            ),
                            label: frameWord(l, framePresets[i].$1),
                            sublabel:
                                '${framePresets[i].$2}:${framePresets[i].$3}',
                            picture: FrameShape(
                              width: framePresets[i].$2,
                              height: framePresets[i].$3,
                              on: preset == i,
                              box: 28,
                            ),
                            selected: preset == i,
                            width: 72,
                            height: 80,
                            onTap: () => _set(() {
                              final (w, h) = canvasSize(
                                framePresets[i].$2,
                                framePresets[i].$3,
                                short,
                              );
                              _w = w;
                              _h = h;
                            }),
                          ),
                        ),
                      MzTile(
                        key: const Key('ps-aspect-custom'),
                        label: l.frameCustom,
                        sublabel: aspectLabel(_w, _h),
                        icon: Icons.edit,
                        selected: preset < 0,
                        width: 72,
                        height: 80,
                        onTap: () => _typeSide(true),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: MzChip(
                          key: const Key('ps-width'),
                          label: '${l.widthShort} $_w',
                          onTap: () => _typeSide(true),
                        ),
                      ),
                      IconButton(
                        key: const Key('ps-lock'),
                        tooltip: l.lockRatio,
                        onPressed: () => setState(() => _lock = !_lock),
                        icon: Icon(
                          _lock ? Icons.link : Icons.link_off,
                          color: _lock ? p.accent : p.textMuted,
                        ),
                      ),
                      Expanded(
                        child: MzChip(
                          key: const Key('ps-height'),
                          label: '${l.heightShort} $_h',
                          onTap: () => _typeSide(false),
                        ),
                      ),
                      IconButton(
                        key: const Key('ps-swap'),
                        tooltip: l.psSwap,
                        onPressed: () => _set(() {
                          final w = _w;
                          _w = _h;
                          _h = w;
                        }),
                        icon: Icon(Icons.swap_horiz, color: p.text),
                      ),
                    ],
                  ),
                ),
                MzSectionLabel(l.resolution, caption: l.pixels(_w, _h)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<int>(
                    segments: [
                      for (final (n, v) in shortSides)
                        MzSegment(v, n, key: Key('ps-res-$n')),
                    ],
                    selected: shortSides.any((s) => s.$2 == short)
                        ? short
                        : null,
                    // The frame keeps its shape and takes the new short side.
                    onChanged: (v) => _set(() {
                      final k = v / short;
                      _w = math.min(_even(_w * k), maxSide);
                      _h = math.min(_even(_h * k), maxSide);
                    }),
                  ),
                ),
                MzSectionLabel(l.frameRate, caption: l.unitFps),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<double>(
                    segments: [
                      for (final f in frameRates)
                        MzSegment(
                          f,
                          fpsLabel(f),
                          key: Key('ps-fps-${f.round()}'),
                        ),
                    ],
                    selected: frameRates.contains(_fps) ? _fps : null,
                    onChanged: (f) => _set(() => _fps = f),
                  ),
                ),
                MzSectionLabel(l.background, caption: backgroundName(l, _bg)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: MzSwatchRow(
                    swatches: [
                      for (final b in backgrounds)
                        MzSwatch(
                          b == 0x00000000 ? null : rgbaColor(b),
                          label: backgroundName(l, b),
                        ),
                    ],
                    selected: backgrounds.contains(_bg)
                        ? backgrounds.indexOf(_bg)
                        : null,
                    onPick: (i) => _set(() => _bg = backgrounds[i]),
                    onCustom: _pickColour,
                  ),
                ),
                MzSectionLabel(l.psReframe),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<String>(
                    segments: [
                      MzSegment('fit', l.trFit, key: const Key('ps-fit')),
                      MzSegment('fill', l.trFill, key: const Key('ps-fill')),
                      MzSegment('keep', l.psKeep, key: const Key('ps-keep')),
                    ],
                    selected: _reframe,
                    onChanged: (r) => _set(() => _reframe = r),
                  ),
                ),
                if (settings != null) ...[
                  MzSectionLabel(l.previewQuality),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: MzSegmented<String>(
                      segments: [
                        for (final (k, name) in [
                          ('auto', l.previewAuto),
                          ('smooth', l.previewSmooth),
                          ('balanced', l.previewBalanced),
                          ('sharp', l.previewSharp),
                        ])
                          MzSegment(k, name, key: Key('ps-preview-$k')),
                      ],
                      selected: settings.preview,
                      onChanged: settings.setPreview,
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Text(
                    l.psSummary(
                      formatTimecode(view.durationMs, view.fps, frames: false),
                      view.elements.length,
                      editTimeLabel(l, widget.editedMs),
                    ),
                    key: const Key('ps-summary'),
                    textAlign: TextAlign.center,
                    style: MzType.body(size: 12, color: p.textMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
