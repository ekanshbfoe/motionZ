import 'package:flutter/material.dart';

import '../../design/tokens.dart';
import '../../l10n/l10n.dart';
import '../projects/project_actions.dart' show askName;
import 'editor_controller.dart';

/// The Layer tool's sheet (Editor v3): the layer's place in the stack, whether it shows, and
/// its name. It stays open while the order changes, so a layer can be stepped several times.
Future<void> showLayerSheet(
  BuildContext context,
  EditorController c,
  String id,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (s) => SafeArea(
    child: ListenableBuilder(
      listenable: c,
      builder: (s, _) {
        final l = s.l10n;
        final p = MzPalette.of(s);
        final index = c.elements.indexWhere((e) => e.id == id);
        if (index < 0) return const SizedBox.shrink();
        final e = c.elements[index];
        final top = index == c.elements.length - 1;
        final bottom = index == 0;
        Widget row(String key, IconData icon, String title, VoidCallback? on) =>
            ListTile(
              key: Key('layer-$key'),
              enabled: on != null,
              leading: Icon(icon),
              title: Text(
                title,
                style: MzType.body(size: 15, weight: FontWeight.w600),
              ),
              onTap: on,
            );
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: MzType.title(color: p.text),
                ),
              ),
              row(
                'forward',
                Icons.flip_to_front,
                l.bringForward,
                top ? null : () => c.stepLayer(id, 1),
              ),
              row(
                'backward',
                Icons.flip_to_back,
                l.sendBackward,
                bottom ? null : () => c.stepLayer(id, -1),
              ),
              row(
                'front',
                Icons.vertical_align_top,
                l.bringToFront,
                top ? null : () => c.layerToFront(id),
              ),
              row(
                'back',
                Icons.vertical_align_bottom,
                l.sendToBack,
                bottom ? null : () => c.layerToBack(id),
              ),
              SwitchListTile(
                key: const Key('layer-show'),
                secondary: const Icon(Icons.visibility_outlined),
                title: Text(
                  l.layerVisible,
                  style: MzType.body(size: 15, weight: FontWeight.w600),
                ),
                value: !e.hidden,
                onChanged: (v) => c.setHidden(id, !v),
              ),
              row(
                'rename',
                Icons.drive_file_rename_outline,
                l.rename,
                () async {
                  final name = await askName(
                    s,
                    title: l.renameLayer,
                    initial: e.name,
                  );
                  if (name != null) await c.renameLayer(id, name);
                },
              ),
            ],
          ),
        );
      },
    ),
  ),
);
