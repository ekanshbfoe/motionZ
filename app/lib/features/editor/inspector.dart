import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import 'editor_controller.dart';
import 'compose/compose_sections.dart';
import 'dock.dart' show canHaveEffects;
import 'effects/effects_section.dart';
import 'inspector_widgets.dart';
import 'style/style_sections.dart';

/// Properties of the selected layer at the playhead, with keyframe toggles.
class Inspector extends StatelessWidget {
  const Inspector({
    super.key,
    required this.controller,
    this.onPickFont,
    this.onAddEffect,
    this.showHeader = true,
    this.page,
  });

  /// Only this page's controls (see `pagesFor`); every section when null.
  final String? page;
  final EditorController controller;

  /// The layer name and Auto-key row (the dock's page header shows them instead).
  final bool showHeader;

  /// Opens the effect browser for the selected layer.
  final VoidCallback? onAddEffect;

  /// Opens the font browser for the selected text layer.
  final VoidCallback? onPickFont;

  bool _on(String p) => page == null || page == p;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l = context.l10n;
        final e = controller.single;
        if (e == null) {
          return Center(
            child: Text(
              l.selectALayer,
              style: TextStyle(color: MzPalette.of(context).textMuted),
            ),
          );
        }
        final p = controller.propsOf(e.id);
        if (p == null) return const SizedBox.shrink();
        final v = controller.view!;
        final style = controller.styleOf(e.id);
        return ListView(
          key: const Key('inspector'),
          padding: const EdgeInsets.symmetric(
            horizontal: MzSpace.l,
            vertical: MzSpace.s,
          ),
          children: [
            if (showHeader)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    l.autoKey,
                    style: TextStyle(
                      color: MzPalette.of(context).textMuted,
                      fontSize: 12,
                    ),
                  ),
                  Switch(
                    key: const Key('autoKey'),
                    value: controller.autoKey,
                    onChanged: controller.setAutoKey,
                  ),
                ],
              ),
            if (e.kind == 'text' && _on('text'))
              _TextField(
                key: ValueKey('text-${e.id}'),
                initial: e.text ?? '',
                history: controller.history,
                onChanged: (t) => controller.setText(e.id, t),
              ),
            if (_on('transform')) ...[
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'position',
                label: 'X',
                value: p.x,
                min: -v.width.toDouble(),
                max: v.width * 2.0,
                props: p,
                pack: (x) => [x, p.y],
              ),
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'position',
                label: 'Y',
                value: p.y,
                min: -v.height.toDouble(),
                max: v.height * 2.0,
                props: p,
                pack: (y) => [p.x, y],
                secondAxis: true,
              ),
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'scale',
                label: l.scale,
                value: p.scaleX,
                min: 0,
                max: 4,
                props: p,
                pack: (s) => [s, s * (p.scaleX == 0 ? 1 : p.scaleY / p.scaleX)],
              ),
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'rotation',
                label: l.rotation,
                value: p.rotation,
                min: -360,
                max: 360,
                props: p,
                pack: (r) => [r],
              ),
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'opacity',
                label: l.opacity,
                value: p.opacity,
                min: 0,
                max: 1,
                props: p,
                pack: (o) => [o],
              ),
            ],
            if (p.textSize != null && _on('text'))
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'textSize',
                label: l.size,
                value: p.textSize!,
                min: 4,
                max: v.height / 2,
                props: p,
                pack: (s) => [s],
              ),
            if (p.volume != null && _on('speed'))
              PropSlider(
                c: controller,
                id: e.id,
                prop: 'volume',
                label: l.propVolume,
                value: p.volume!,
                min: 0,
                max: 2,
                props: p,
                pack: (s) => [s],
              ),
            if (style != null && e.kind != 'audio' && _on('blend'))
              LayerSection(c: controller, id: e.id, style: style),
            if (style != null)
              StyleSections(
                c: controller,
                id: e.id,
                props: p,
                style: style,
                onPickFont: onPickFont,
                page: page,
              ),
            if (style != null)
              ComposeSections(
                c: controller,
                id: e.id,
                props: p,
                style: style,
                page: page,
              ),
            if (canHaveEffects(e.kind) && _on('effects'))
              EffectsSection(c: controller, id: e.id, onAddEffect: onAddEffect),
          ],
        );
      },
    );
  }
}

class _TextField extends StatefulWidget {
  const _TextField({
    super.key,
    required this.initial,
    required this.history,
    required this.onChanged,
  });
  final String initial;

  /// The controller's undo count: the field reloads `initial` when it changes.
  final int history;
  final ValueChanged<String> onChanged;

  @override
  State<_TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<_TextField> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void didUpdateWidget(_TextField old) {
    super.didUpdateWidget(old);
    if (widget.history != old.history && widget.initial != _c.text) {
      _c.value = TextEditingValue(
        text: widget.initial,
        selection: TextSelection.collapsed(offset: widget.initial.length),
      );
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const Key('textContent'),
    controller: _c,
    maxLines: 3,
    minLines: 1,
    decoration: InputDecoration(labelText: context.l10n.propText),
    onChanged: widget.onChanged,
  );
}
