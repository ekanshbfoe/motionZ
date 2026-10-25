import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../tokens.dart';
import 'pills.dart';
import 'sheet.dart';

/// The one colour picker (P15), for fills, outlines, shadows, text, backgrounds and effect
/// colours. `onPreview` sees every change (to show it live); returns the chosen colour or null.
/// `onEyedropper` (when given) picks a colour from the canvas. The sheet is titled "Colour"
/// unless `title` says what the colour is for.
Future<Color?> showMzColorPicker(
  BuildContext context, {
  required Color initial,
  String? title,
  List<Color> projectColors = const [],
  List<Color> saved = const [],
  ValueChanged<Color>? onSave,
  ValueChanged<Color>? onPreview,
  Future<Color?> Function()? onEyedropper,
}) => showMzSheet<Color>(
  context: context,
  initial: 0.82,
  min: 0.5,
  max: 0.95,
  builder: (context, scroll) => MzColorPicker(
    title: title ?? context.l10n.colour,
    initial: initial,
    projectColors: projectColors,
    saved: saved,
    onSave: onSave,
    onPreview: onPreview,
    onEyedropper: onEyedropper,
    scroll: scroll,
  ),
);

class MzColorPicker extends StatefulWidget {
  const MzColorPicker({
    super.key,
    required this.title,
    required this.initial,
    this.projectColors = const [],
    this.saved = const [],
    this.onSave,
    this.onPreview,
    this.onEyedropper,
    this.scroll,
  });

  final String title;
  final Color initial;
  final List<Color> projectColors;
  final List<Color> saved;
  final ValueChanged<Color>? onSave;
  final ValueChanged<Color>? onPreview;
  final Future<Color?> Function()? onEyedropper;
  final ScrollController? scroll;

  @override
  State<MzColorPicker> createState() => _MzColorPickerState();
}

enum _Mode { hex, rgb, hsb }

/// `#RRGGBB` for a colour (alpha is shown separately).
String hexOf(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Parses `#RGB`, `#RRGGBB` or `#RRGGBBAA` (the `#` optional).
Color? parseHex(String s) {
  var h = s.trim().replaceFirst('#', '');
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  if (h.length == 6) h = '${h}FF';
  if (h.length != 8 || int.tryParse(h, radix: 16) == null) return null;
  final v = int.parse(h, radix: 16);
  return Color(((v & 0xFF) << 24) | (v >> 8));
}

class _MzColorPickerState extends State<MzColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _saved = [...widget.saved];
  var _mode = _Mode.hex;
  late final _hex = TextEditingController(text: hexOf(widget.initial));

  Color get _color => _hsv.toColor();

  void _set(HSVColor hsv, {bool syncText = true}) {
    setState(() => _hsv = hsv);
    if (syncText) _hex.text = hexOf(_color);
    widget.onPreview?.call(_color);
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final c = _color;
    Widget swatches(String label, List<Color> colors, {bool canAdd = false}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                label.toUpperCase(),
                style: MzType.label(color: p.textMuted),
              ),
            ),
            SizedBox(
              height: mzMinTouch,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final s in colors)
                    _SwatchTap(
                      color: s,
                      onTap: () => _set(HSVColor.fromColor(s)),
                    ),
                  if (canAdd)
                    _SwatchTap(
                      key: const Key('save-colour'),
                      onTap: () {
                        setState(() => _saved.add(c));
                        widget.onSave?.call(c);
                      },
                    ),
                ],
              ),
            ),
          ],
        );
    return MzSheet(
      title: widget.title,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: FilledButton(
            key: const Key('colour-done'),
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
            ),
            onPressed: () => Navigator.of(context).pop(c),
            child: Text(
              l.done,
              style: MzType.body(color: p.onAccent, weight: FontWeight.w900),
            ),
          ),
        ),
      ],
      body: ListView(
        controller: widget.scroll,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SvSquare(hsv: _hsv, onChanged: _set),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _Bar(
              key: const Key('hue'),
              value: _hsv.hue / 360,
              colors: const [
                Color(0xFFFF0000),
                Color(0xFFFFFF00),
                Color(0xFF00FF00),
                Color(0xFF00FFFF),
                Color(0xFF0000FF),
                Color(0xFFFF00FF),
                Color(0xFFFF0000),
              ],
              thumb: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
              onChanged: (t) => _set(_hsv.withHue(t * 360)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _Bar(
              key: const Key('alpha'),
              value: _hsv.alpha,
              colors: [c.withValues(alpha: 0), c.withValues(alpha: 1)],
              checker: true,
              thumb: c,
              onChanged: (t) => _set(_hsv.withAlpha(t)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 46,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: const BorderRadius.all(Radius.circular(14)),
                    border: Border.all(color: p.line),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _values(p)),
                const SizedBox(width: 8),
                Text(
                  '${(_hsv.alpha * 100).round()}%',
                  style: MzType.body(
                    size: 14,
                    color: p.text,
                    weight: FontWeight.w800,
                  ),
                ),
                if (widget.onEyedropper != null)
                  IconButton(
                    tooltip: l.pickFromCanvas,
                    icon: Icon(Icons.colorize, color: p.accent),
                    onPressed: () async {
                      final picked = await widget.onEyedropper!();
                      if (picked != null) _set(HSVColor.fromColor(picked));
                    },
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: SizedBox(
              width: 220,
              child: MzSegmented<_Mode>(
                height: 40,
                dense: true,
                segments: const [
                  MzSegment(_Mode.hex, 'HEX'),
                  MzSegment(_Mode.rgb, 'RGB'),
                  MzSegment(_Mode.hsb, 'HSB'),
                ],
                selected: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
            ),
          ),
          if (widget.projectColors.isNotEmpty)
            swatches(l.coloursInProject, widget.projectColors),
          swatches(l.coloursSaved, _saved, canAdd: true),
        ],
      ),
    );
  }

  Widget _values(MzPalette p) {
    final c = _color;
    InputDecoration deco() => InputDecoration(
      isDense: true,
      filled: true,
      fillColor: p.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide.none,
      ),
    );
    switch (_mode) {
      case _Mode.hex:
        return TextField(
          key: const Key('hex'),
          controller: _hex,
          style: MzType.mono(size: 15, color: p.text),
          decoration: deco(),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')),
            LengthLimitingTextInputFormatter(9),
          ],
          onChanged: (t) {
            final v = parseHex(t);
            if (v != null) {
              _set(
                HSVColor.fromColor(v).withAlpha(_hsv.alpha),
                syncText: false,
              );
            }
          },
        );
      case _Mode.rgb:
        int ch(double v) => (v * 255).round();
        return Text(
          '${ch(c.r)}  ${ch(c.g)}  ${ch(c.b)}',
          style: MzType.mono(size: 15, color: p.text),
        );
      case _Mode.hsb:
        return Text(
          '${_hsv.hue.round()}°  ${(_hsv.saturation * 100).round()}%  '
          '${(_hsv.value * 100).round()}%',
          style: MzType.mono(size: 15, color: p.text),
        );
    }
  }
}

class _SwatchTap extends StatelessWidget {
  const _SwatchTap({super.key, this.color, required this.onTap});

  /// Null draws the "+" that saves the current colour.
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Semantics(
      button: true,
      label: color == null ? context.l10n.saveColour : hexOf(color!),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: mzMinTouch,
          height: mzMinTouch,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.all(Radius.circular(10)),
                border: color == null
                    ? Border.all(color: p.line, width: 1.5)
                    : null,
              ),
              child: color == null
                  ? Icon(Icons.add, size: 18, color: p.textMuted)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Saturation (x) and brightness (y) for the current hue.
class _SvSquare extends StatelessWidget {
  const _SvSquare({required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = Size(box.maxWidth, 190);
      void at(Offset o) => onChanged(
        hsv
            .withSaturation((o.dx / size.width).clamp(0.0, 1.0))
            .withValue(1 - (o.dy / size.height).clamp(0.0, 1.0)),
      );
      return GestureDetector(
        key: const Key('sv'),
        onPanDown: (d) => at(d.localPosition),
        onPanUpdate: (d) => at(d.localPosition),
        child: CustomPaint(size: size, painter: _SvPainter(hsv)),
      );
    },
  );
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, MzRadius.l);
    canvas.save();
    canvas.clipRRect(r);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFFFFF),
            HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(rect),
    );
    canvas.restore();
    final c = Offset(
      hsv.saturation * size.width,
      (1 - hsv.value) * size.height,
    );
    canvas.drawCircle(
      c,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

/// A horizontal gradient bar with a round thumb (hue, opacity).
class _Bar extends StatelessWidget {
  const _Bar({
    super.key,
    required this.value,
    required this.colors,
    required this.thumb,
    required this.onChanged,
    this.checker = false,
  });

  final double value;
  final List<Color> colors;
  final Color thumb;
  final ValueChanged<double> onChanged;
  final bool checker;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      void at(Offset o) => onChanged((o.dx / w).clamp(0.0, 1.0));
      return GestureDetector(
        onPanDown: (d) => at(d.localPosition),
        onPanUpdate: (d) => at(d.localPosition),
        child: SizedBox(
          height: 32,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 22,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(11)),
                  color: checker ? MzPalette.of(context).raised : null,
                  gradient: LinearGradient(colors: colors),
                ),
              ),
              Positioned(
                left: (value * w - 14).clamp(-2, w - 26),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: thumb,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFFFFFF),
                      width: 3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
