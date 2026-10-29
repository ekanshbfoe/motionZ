import 'package:flutter/material.dart';

import '../../data/projects/editor_backend.dart';
import '../../design/components/components.dart';
import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'editor_controller.dart';

/// What the Add dock's tiles do; the editor page supplies the flows that need it.
class AddActions {
  const AddActions({
    required this.media,
    required this.audio,
    required this.shape,
    required this.draw,
    required this.pen,
    required this.elements,
    required this.text,
  });

  final VoidCallback media;
  final VoidCallback audio;
  final VoidCallback shape;
  final VoidCallback draw;
  final VoidCallback pen;
  final VoidCallback elements;
  final VoidCallback text;
}

/// Whether the engine lets a layer of this kind carry effects.
bool canHaveEffects(String kind) =>
    kind != 'audio' && kind != 'camera' && kind != 'null';

/// The inspector pages a layer offers, in tile order.
List<(String, IconData, String)> pagesFor(BuildContext context, ElementInfo e) {
  final l = context.l10n;
  final k = e.kind;
  return [
    if (k != 'audio') ('transform', Icons.open_with, l.propTransform),
    if (k == 'shape' || k == 'text')
      ('fill', Icons.format_color_fill, l.propFill),
    if (k == 'shape' || k == 'text' || k == 'media' || k == 'drawing')
      ('outline', Icons.border_style, l.propOutline),
    if (k == 'text') ('text', Icons.text_fields, l.propText),
    if (k == 'media') ('speed', Icons.speed, l.propSpeed),
    if (k == 'audio') ('speed', Icons.volume_up, l.propVolume),
    if (k == 'camera') ('camera', Icons.videocam_outlined, l.propCamera),
    if (k != 'audio' && k != 'camera') ('blend', Icons.layers, l.propBlend),
    if (k != 'audio') ('motion', Icons.animation, l.propMotion),
    if (canHaveEffects(k)) ('effects', Icons.auto_awesome, l.propEffects),
  ];
}

/// An inspector page in the dock: ← back, its name, Auto-key, then its controls.
class InspectorPanel extends StatelessWidget {
  const InspectorPanel({
    super.key,
    required this.c,
    required this.title,
    required this.onBack,
    required this.child,
    this.full = false,
    this.onFull,
  });

  final EditorController c;
  final String title;
  final VoidCallback onBack;
  final Widget child;

  /// Showing every section (dragged up) rather than this page's.
  final bool full;
  final ValueChanged<bool>? onFull;

  @override
  Widget build(BuildContext context) {
    final p = MzPalette.of(context);
    return Column(
      children: [
        // Drag the handle up for every section, down for this page's again.
        GestureDetector(
          key: const Key('pageHandle'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: onFull == null
              ? null
              : (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -200) onFull!(true);
                  if (v > 200) onFull!(false);
                },
          // A thin bar with a taller grab area.
          child: SizedBox(
            height: 24,
            width: double.infinity,
            child: Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.line,
                  borderRadius: const BorderRadius.all(MzRadius.pill),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
          child: Row(
            children: [
              IconButton(
                key: const Key('pageBack'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: onBack,
                icon: Icon(Icons.arrow_back, size: MzSize.iconM, color: p.text),
              ),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.display(14, color: p.text),
                ),
              ),
              if (onFull != null)
                IconButton(
                  key: const Key('pageExpand'),
                  tooltip: full
                      ? context.l10n.showThisPage
                      : context.l10n.showEverySection,
                  onPressed: () => onFull!(!full),
                  icon: Icon(
                    full ? Icons.unfold_less : Icons.unfold_more,
                    size: MzSize.iconM,
                    color: p.textMuted,
                  ),
                ),
              MzChip(
                key: const Key('autoKey'),
                label: context.l10n.autoKey,
                icon: c.autoKey
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                selected: c.autoKey,
                onTap: () => c.setAutoKey(!c.autoKey),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
