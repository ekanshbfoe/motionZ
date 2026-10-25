import 'package:flutter/material.dart';

import '../../data/settings/app_settings.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';

/// Settings' Interface scale: a continuous slider from 80% to 130%. While it is dragged, a
/// preview draws a sample of the app at the new size (rescaling the whole app under the finger
/// would move the slider away from it); letting go applies it everywhere.
class InterfaceScaleControl extends StatefulWidget {
  const InterfaceScaleControl({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<InterfaceScaleControl> createState() => _InterfaceScaleControlState();
}

class _InterfaceScaleControlState extends State<InterfaceScaleControl> {
  /// The value under the finger, or null when not dragging.
  double? _drag;

  /// 100% is sticky: a value close to it lands on it.
  static double _snap(double v) => (v - 1).abs() < 0.025 ? 1 : v;

  static String _percent(double v) => '${(v * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    final s = widget.settings;
    final v = _drag ?? s.interfaceScale;
    return Container(
      key: const Key('interfaceScaleCard'),
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: const BorderRadius.all(MzRadius.l),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.format_size, size: MzSize.iconM, color: p.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l.interfaceScale,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.body(color: p.text, weight: FontWeight.w600),
                ),
              ),
              Text(
                _percent(v),
                key: const Key('interfaceScaleValue'),
                style: MzType.mono(size: 13, color: p.accentText),
              ),
              if (_drag == null && s.interfaceScale != 1)
                TextButton(
                  key: const Key('interfaceScaleReset'),
                  onPressed: () => s.setInterfaceScale(1),
                  child: Text(l.interfaceScaleReset),
                )
              else
                const SizedBox(width: 8),
            ],
          ),
          Row(
            children: [
              Text('A', style: MzType.body(size: 11, color: p.textMuted)),
              Expanded(
                child: Slider(
                  key: const Key('interfaceScale'),
                  min: AppSettings.minInterfaceScale,
                  max: AppSettings.maxInterfaceScale,
                  value: v,
                  label: _percent(v),
                  semanticFormatterCallback: _percent,
                  onChanged: (x) => setState(() => _drag = _snap(x)),
                  onChangeEnd: (x) {
                    setState(() => _drag = null);
                    s.setInterfaceScale(_snap(x));
                  },
                ),
              ),
              Text('A', style: MzType.body(size: 17, color: p.textMuted)),
              const SizedBox(width: 8),
            ],
          ),
          AnimatedSize(
            duration: MzMotion.of(context, MzMotion.fast),
            alignment: Alignment.topCenter,
            child: _drag == null
                ? Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 4),
                    child: Text(
                      l.interfaceScaleHint,
                      style: MzType.body(size: 12, color: p.textMuted),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(right: 8, bottom: 4),
                    child: _ScalePreview(ratio: _drag! / s.interfaceScale),
                  ),
          ),
        ],
      ),
    );
  }
}

/// A sample of the app (chips, a settings row, the main button) drawn `ratio` times the size it
/// is drawn at now, clipped to a fixed window.
class _ScalePreview extends StatelessWidget {
  const _ScalePreview({required this.ratio});

  final double ratio;

  static const height = 132.0;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    final l = context.l10n;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: ClipRRect(
          key: const Key('interfaceScalePreview'),
          borderRadius: const BorderRadius.all(MzRadius.m),
          child: Container(
            height: height,
            color: p.background,
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth / ratio;
                return OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: w,
                  maxWidth: w,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Transform.scale(
                    scale: ratio,
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              MzChip(label: l.navProjects, selected: true),
                              const SizedBox(width: 8),
                              Flexible(child: MzChip(label: l.groups)),
                            ],
                          ),
                          Container(
                            height: mzMinTouch,
                            padding: const EdgeInsets.only(left: 12),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: const BorderRadius.all(MzRadius.m),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l.keepEditorDark,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: MzType.body(color: p.text),
                                  ),
                                ),
                                MzToggle(value: true, onChanged: (_) {}),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          MzSlabButton(
                            label: l.newProject,
                            icon: Icons.add,
                            onTap: () {},
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
