import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../data/projects/editor_backend.dart';
import '../../data/settings/app_settings.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../home/home_tab.dart';
import '../projects/formats.dart';

/// What the Build Sheet asks the engine to create.
class BuildResult {
  const BuildResult({
    required this.title,
    required this.kind,
    required this.width,
    required this.height,
    required this.fps,
    required this.durationMs,
    required this.backgroundRgba,
    this.groupId,
    this.newGroup,
  });

  final String title;

  /// `project` or `element`.
  final String kind;
  final int width;
  final int height;
  final double fps;
  final int durationMs;
  final int backgroundRgba;

  /// An existing group to put the project in.
  final String? groupId;

  /// A group to create first and put the project in.
  final String? newGroup;

  ProjectFormat get format => ProjectFormat(
    width: width,
    height: height,
    fps: fps,
    backgroundRgba: backgroundRgba,
  );
}

/// Frame presets: the use-case word, ratio and the key the tests and integration test use.
const framePresets = <(String, int, int)>[
  ('story', 9, 16),
  ('video', 16, 9),
  ('feed', 4, 5),
  ('square', 1, 1),
  ('classic', 4, 3),
  ('cinema', 21, 9),
];

const shortSides = <(String, int)>[
  ('720p', 720),
  ('1080p', 1080),
  ('1440p', 1440),
  ('4K', 2160),
];
const frameRates = <double>[24, 25, 30, 50, 60];

/// The largest custom side (encoders on phones top out around 4K).
const maxSide = 3840;

/// Width × height for an aspect at a short side, both even.
(int, int) canvasSize(int aw, int ah, int shortSide) {
  int even(double v) => (v.round() ~/ 2) * 2;
  return aw >= ah
      ? (even(shortSide * aw / ah), shortSide)
      : (shortSide, even(shortSide * ah / aw));
}

/// The background swatches: RGBA, the transparent one last.
const backgrounds = <int>[
  0x000000ff,
  0xf4efe9ff,
  0x6b655eff,
  0xff7a1aff,
  0x00000000,
];

/// A frame preset's word ("Story", "Video", …).
String frameWord(AppLocalizations l, String id) => switch (id) {
  'story' => l.frameStory,
  'video' => l.frameVideo,
  'feed' => l.frameFeed,
  'square' => l.frameSquare,
  'classic' => l.frameClassic,
  _ => l.frameCinema,
};

/// A background swatch's name, or its hex for any other colour.
String backgroundName(AppLocalizations l, int rgba) =>
    switch (backgrounds.indexOf(rgba)) {
      0 => l.colorBlack,
      1 => l.colorWhite,
      2 => l.colorGrey,
      3 => l.colorOrange,
      4 => l.colorTransparent,
      _ => hexOf(rgbaColor(rgba)),
    };

Color rgbaColor(int rgba) => Color(((rgba & 0xff) << 24) | (rgba >> 8));

int colorRgba(Color c) =>
    ((c.r * 255).round() << 24) |
    ((c.g * 255).round() << 16) |
    ((c.b * 255).round() << 8) |
    (c.a * 255).round();

/// Today, for the default title; goldens pin it.
@visibleForTesting
DateTime Function() buildSheetNow = DateTime.now;

/// The "Build Sheet" (P15): everything a new project or element needs, each a single tap.
class BuildSheet extends StatefulWidget {
  const BuildSheet({
    super.key,
    required this.initial,
    this.kind = 'project',
    this.groups = const [],
    this.groupId,
    this.elementCount = 0,
    this.defaults = false,
    this.scroll,
  });

  final ProjectFormat initial;
  final String kind;
  final List<GroupInfo> groups;

  /// Pre-selected group (opened from inside a folder).
  final String? groupId;

  /// Existing elements, to name the next one.
  final int elementCount;

  /// Edits the default format for new projects (Settings): no name, mode or group.
  final bool defaults;
  final ScrollController? scroll;

  static Future<BuildResult?> show(
    BuildContext context, {
    required ProjectFormat initial,
    String kind = 'project',
    List<GroupInfo> groups = const [],
    String? groupId,
    int elementCount = 0,
    bool defaults = false,
  }) => showMzSheet<BuildResult>(
    context: context,
    initial: 0.9,
    min: 0.5,
    max: 0.95,
    builder: (context, scroll) => BuildSheet(
      initial: initial,
      kind: kind,
      groups: groups,
      groupId: groupId,
      elementCount: elementCount,
      defaults: defaults,
      scroll: scroll,
    ),
  );

  @override
  State<BuildSheet> createState() => _BuildSheetState();
}

class _BuildSheetState extends State<BuildSheet> {
  late String _kind = widget.kind;
  final _title = TextEditingController();
  bool _titleEdited = false;

  /// Index into [framePresets], or -1 for a custom size.
  int _frame = 0;
  int _short = 1080;
  double _fps = 30;
  int _bg = 0x000000ff;
  int _customW = 1920;
  int _customH = 1080;
  bool _lock = true;
  late final _w = TextEditingController();
  late final _h = TextEditingController();
  late String? _group = widget.groupId;
  String? _newGroup;
  bool _namingGroup = false;
  final _groupName = TextEditingController();

  @override
  void initState() {
    super.initState();
    _apply(widget.initial);
    if (_kind == 'element') _elementDefaults();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_titleEdited) _title.text = _defaultTitle();
  }

  @override
  void dispose() {
    _title.dispose();
    _w.dispose();
    _h.dispose();
    _groupName.dispose();
    super.dispose();
  }

  String _defaultTitle() => _kind == 'element'
      ? context.l10n.elementN(widget.elementCount + 1)
      : context.l10n.untitledOn(
          DateFormat.MMMd(context.l10n.localeName).format(buildSheetNow()),
        );

  /// Picks the preset (or custom size) matching a format.
  void _apply(ProjectFormat f) {
    _fps = frameRates.contains(f.fps) ? f.fps : 30;
    _bg = f.backgroundRgba;
    final i = framePresets.indexWhere(
      (p) => (f.width / f.height - p.$2 / p.$3).abs() < 0.01,
    );
    final short = f.width < f.height ? f.width : f.height;
    final known = shortSides.any((s) => s.$2 == short);
    if (i >= 0 && known) {
      _frame = i;
      _short = short;
    } else {
      _frame = -1;
      _customW = f.width;
      _customH = f.height;
    }
    _syncFields();
  }

  void _elementDefaults() {
    _frame = framePresets.indexWhere((p) => p.$1 == 'square');
    _bg = 0x00000000;
    _syncFields();
  }

  void _setKind(String k) {
    setState(() {
      _kind = k;
      if (k == 'element') {
        _elementDefaults();
      } else {
        _apply(widget.initial);
      }
      if (!_titleEdited) _title.text = _defaultTitle();
    });
  }

  void _syncFields() {
    _w.text = '$_customW';
    _h.text = '$_customH';
  }

  (int, int) get _size {
    if (_frame < 0) return (_customW, _customH);
    final (_, aw, ah) = framePresets[_frame];
    return canvasSize(aw, ah, _short);
  }

  int _even(int v) => ((v.clamp(16, maxSide)) ~/ 2) * 2;

  void _setCustom({int? w, int? h}) {
    setState(() {
      final ratio = _customW / _customH;
      if (w != null) {
        _customW = _even(w);
        if (_lock) _customH = _even((_customW / ratio).round());
      }
      if (h != null) {
        _customH = _even(h);
        if (_lock) _customW = _even((_customH * ratio).round());
      }
    });
  }

  void _openCustom() {
    final (w, h) = _size;
    setState(() {
      _customW = w;
      _customH = h;
      _frame = -1;
      _syncFields();
    });
  }

  Future<void> _pickColour() async {
    final c = await showMzColorPicker(
      context,
      initial: rgbaColor(_bg),
      title: context.l10n.background,
    );
    if (c != null) setState(() => _bg = colorRgba(c));
  }

  void _submit() {
    final (w, h) = _size;
    final title = _title.text.trim();
    Navigator.of(context).pop(
      BuildResult(
        title: title.isEmpty ? _defaultTitle() : title,
        kind: _kind,
        width: w,
        height: h,
        fps: _fps,
        durationMs: _kind == 'element' ? 5000 : 10000,
        backgroundRgba: _bg,
        groupId: _kind == 'project' && _newGroup == null ? _group : null,
        newGroup: _kind == 'project' ? _newGroup : null,
      ),
    );
  }

  String _frameWord(String id) => frameWord(context.l10n, id);

  String _bgName(int rgba) => backgroundName(context.l10n, rgba);

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final (w, h) = _size;
    final groupLabel = _newGroup != null
        ? l.newGroupNamed(_newGroup!)
        : _group == null
        ? l.noGroup
        : l.toGroup(
            widget.groups.where((g) => g.id == _group).firstOrNull?.name ?? '',
          );
    final summary = [
      l.dimensions(w, h),
      l.fps(_fps.round()),
      _bgName(_bg),
      if (widget.defaults)
        null
      else if (_kind == 'project')
        groupLabel
      else
        l.durationSeconds(5),
    ].nonNulls.join(' · ');
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: MzRadius.xxl),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(top: 8, bottom: 8),
            decoration: BoxDecoration(
              color: p.line,
              borderRadius: const BorderRadius.all(MzRadius.pill),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(
              children: [
                if (widget.defaults)
                  Expanded(
                    child: Text(
                      l.defaultFormat.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MzType.display(18, color: p.text),
                    ),
                  )
                else
                  Expanded(
                    child: MzSegmented<String>(
                      segments: [
                        MzSegment(
                          'project',
                          l.modeProject.toUpperCase(),
                          key: const Key('mode-project'),
                        ),
                        MzSegment(
                          'element',
                          l.modeElement.toUpperCase(),
                          key: const Key('mode-element'),
                        ),
                      ],
                      selected: _kind,
                      onChanged: _setKind,
                    ),
                  ),
                MzIconButton(
                  icon: Icons.close,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  size: MzSize.compact,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scroll,
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                if (!widget.defaults) MzSectionLabel(l.name),
                if (!widget.defaults)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      key: const Key('newProjectTitle'),
                      controller: _title,
                      onChanged: (_) => _titleEdited = true,
                      style: MzType.body(
                        size: 15,
                        color: p.text,
                        weight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        filled: true,
                        fillColor: p.card,
                        border: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(MzRadius.m),
                          borderSide: BorderSide.none,
                        ),
                        suffixIcon: IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .deleteButtonTooltip,
                          icon: Icon(
                            Icons.cancel,
                            color: p.textMuted,
                            size: 20,
                          ),
                          onPressed: () {
                            _title.clear();
                            _titleEdited = true;
                          },
                        ),
                      ),
                    ),
                  ),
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
                              'aspect-${framePresets[i].$2}:${framePresets[i].$3}',
                            ),
                            label: _frameWord(framePresets[i].$1),
                            sublabel:
                                '${framePresets[i].$2}:${framePresets[i].$3}',
                            picture: FrameShape(
                              width: framePresets[i].$2,
                              height: framePresets[i].$3,
                              on: _frame == i,
                              box: 28,
                            ),
                            selected: _frame == i,
                            width: 72,
                            height: 80,
                            onTap: () => setState(() => _frame = i),
                          ),
                        ),
                      MzTile(
                        key: const Key('aspect-custom'),
                        label: l.frameCustom,
                        sublabel: _frame < 0
                            ? aspectLabel(_customW, _customH)
                            : l.widthByHeight,
                        icon: Icons.edit,
                        selected: _frame < 0,
                        width: 72,
                        height: 80,
                        onTap: _openCustom,
                      ),
                    ],
                  ),
                ),
                if (_frame < 0) _customRow(p, l),
                MzSectionLabel(
                  l.resolution,
                  caption: _frame < 0 ? l.customSize(w, h) : l.pixels(w, h),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<int>(
                    segments: [
                      for (final (n, v) in shortSides)
                        MzSegment(v, n, key: Key('res-$n')),
                    ],
                    selected: _frame < 0 ? null : _short,
                    onChanged: (v) => setState(() {
                      _short = v;
                      // A custom frame keeps its shape and takes the new short side.
                      if (_frame < 0) {
                        final k = v / math.min(_customW, _customH);
                        _customW = _even((_customW * k).round());
                        _customH = _even((_customH * k).round());
                        _w.text = '$_customW';
                        _h.text = '$_customH';
                      }
                    }),
                  ),
                ),
                MzSectionLabel(l.frameRate, caption: l.unitFps),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: MzSegmented<double>(
                    segments: [
                      for (final f in frameRates)
                        MzSegment(f, fpsLabel(f), key: Key('fps-${f.round()}')),
                    ],
                    selected: _fps,
                    onChanged: (f) => setState(() => _fps = f),
                  ),
                ),
                MzSectionLabel(l.background, caption: _bgName(_bg)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: MzSwatchRow(
                    swatches: [
                      for (final b in backgrounds)
                        MzSwatch(
                          b == 0x00000000 ? null : rgbaColor(b),
                          label: _bgName(b),
                        ),
                    ],
                    selected: backgrounds.contains(_bg)
                        ? backgrounds.indexOf(_bg)
                        : null,
                    onPick: (i) => setState(() => _bg = backgrounds[i]),
                    onCustom: _pickColour,
                  ),
                ),
                if (widget.defaults)
                  const SizedBox.shrink()
                else if (_kind == 'project') ...[
                  MzSectionLabel(l.saveToGroup),
                  _groupChips(p, l),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: const BorderRadius.all(MzRadius.l),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.widgets_outlined,
                            size: MzSize.iconM,
                            color: p.accent,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l.elementWhere,
                              style: MzType.body(size: 12, color: p.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    summary,
                    key: const Key('newProjectSummary'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(
                      size: 12,
                      color: p.textMuted,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  MzSlabButton(
                    key: const Key('createProject'),
                    label: widget.defaults
                        ? l.saveDefault
                        : _kind == 'element'
                        ? l.createElementButton
                        : l.createProjectButton,
                    icon: widget.defaults ? Icons.check : Icons.add,
                    onTap: _submit,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _customRow(MzPalette p, AppLocalizations l) {
    Widget field(
      String label,
      TextEditingController c,
      Key key,
      bool first,
    ) => Expanded(
      child: TextField(
        key: key,
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        style: MzType.body(size: 15, color: p.text, weight: FontWeight.w800),
        decoration: InputDecoration(
          prefixText: '$label  ',
          suffixText: l.unitPx,
          filled: true,
          fillColor: p.raised,
          isDense: true,
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(MzRadius.m),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: const BorderRadius.all(MzRadius.m),
            borderSide: BorderSide(color: p.accent, width: 2),
          ),
        ),
        onSubmitted: (v) {
          final n = int.tryParse(v);
          if (n != null) _setCustom(w: first ? n : null, h: first ? null : n);
          _syncFields();
        },
        onTapOutside: (_) {
          final n = int.tryParse(c.text);
          if (n != null) {
            _setCustom(w: first ? n : null, h: first ? null : n);
          }
          _syncFields();
          FocusManager.instance.primaryFocus?.unfocus();
        },
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        key: const Key('customSize'),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: const BorderRadius.all(MzRadius.l),
        ),
        child: Column(
          children: [
            Row(
              children: [
                field(l.widthShort, _w, const Key('customW'), true),
                IconButton(
                  key: const Key('lockRatio'),
                  tooltip: l.lockRatio,
                  isSelected: _lock,
                  style: IconButton.styleFrom(
                    backgroundColor: _lock ? p.accent : p.raised,
                    foregroundColor: _lock ? p.onAccent : p.text,
                  ),
                  icon: Icon(_lock ? Icons.link : Icons.link_off),
                  onPressed: () => setState(() => _lock = !_lock),
                ),
                field(l.heightShort, _h, const Key('customH'), false),
                IconButton(
                  key: const Key('swapSize'),
                  tooltip: l.swapOrientation,
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: () => setState(() {
                    final t = _customW;
                    _customW = _customH;
                    _customH = t;
                    _syncFields();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _lock
                        ? l.ratioLocked(aspectLabel(_customW, _customH))
                        : l.ratioFree,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MzType.body(size: 11, color: p.textMuted),
                  ),
                ),
                Text(
                  l.evenMax(maxSide),
                  style: MzType.body(size: 11, color: p.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupChips(MzPalette p, AppLocalizations l) => SizedBox(
    height: mzMinTouch,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        MzChip(
          key: const Key('chip-nogroup'),
          label: l.noGroup,
          selected: _group == null && _newGroup == null,
          onTap: () => setState(() {
            _group = null;
            _newGroup = null;
          }),
        ),
        for (final g in widget.groups)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: MzChip(
              key: Key('chip-${g.id}'),
              label: g.name,
              icon: Icons.folder,
              selected: _group == g.id && _newGroup == null,
              onTap: () => setState(() {
                _group = g.id;
                _newGroup = null;
              }),
            ),
          ),
        if (_newGroup != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: MzChip(
              label: _newGroup!,
              icon: Icons.create_new_folder,
              selected: true,
              onTap: () {},
            ),
          ),
        const SizedBox(width: 8),
        if (_namingGroup)
          SizedBox(
            width: 220,
            child: Center(
              child: TextField(
                key: const Key('newGroupField'),
                controller: _groupName,
                autofocus: true,
                style: MzType.body(color: p.text, weight: FontWeight.w700),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: p.raised,
                  hintText: l.groupName,
                  prefixIcon: Icon(
                    Icons.create_new_folder,
                    color: p.accent,
                    size: 20,
                  ),
                  suffixIcon: IconButton(
                    key: const Key('confirmNewGroup'),
                    icon: Icon(Icons.check_circle, color: p.accent),
                    onPressed: _confirmGroup,
                  ),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(MzRadius.pill),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: const BorderRadius.all(MzRadius.pill),
                    borderSide: BorderSide(color: p.accent, width: 2),
                  ),
                ),
                onSubmitted: (_) => _confirmGroup(),
              ),
            ),
          )
        else
          MzChip(
            key: const Key('chip-newgroup'),
            label: l.newGroup,
            icon: Icons.add,
            dashed: true,
            onTap: () => setState(() => _namingGroup = true),
          ),
      ],
    ),
  );

  void _confirmGroup() {
    final name = _groupName.text.trim();
    setState(() {
      _namingGroup = false;
      if (name.isNotEmpty) _newGroup = name;
      _groupName.clear();
    });
  }
}
