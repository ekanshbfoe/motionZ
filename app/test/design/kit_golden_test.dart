import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/components/components.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';

import '../support/golden_fonts.dart';

Widget _kit() => Builder(
  builder: (context) => Scaffold(
    body: ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        const MzSectionLabel('Resolution', caption: '1080 × 1920'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MzSegmented<int>(
            segments: const [
              MzSegment(720, '720p'),
              MzSegment(1080, '1080p'),
              MzSegment(1440, '1440p'),
              MzSegment(2160, '4K'),
            ],
            selected: 1080,
            onChanged: (_) {},
          ),
        ),
        const MzSectionLabel('Group'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              MzChip(label: 'No group', selected: true, onTap: () {}),
              const SizedBox(width: 8),
              MzChip(label: 'Client work', icon: Icons.folder, onTap: () {}),
              const SizedBox(width: 8),
              MzChip(
                label: 'New group',
                icon: Icons.add,
                dashed: true,
                onTap: () {},
              ),
            ],
          ),
        ),
        const MzSectionLabel('Add'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (i, l, on) in const [
                (Icons.perm_media, 'Media', false),
                (Icons.title, 'Text', true),
                (Icons.category, 'Shape', false),
                (Icons.auto_awesome, 'Effects', false),
              ]) ...[
                MzTile(
                  label: l,
                  icon: i,
                  selected: on,
                  badge: l == 'Effects' ? '3' : null,
                  width: 80,
                  onTap: () {},
                ),
                const SizedBox(width: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MzSlabButton(
            label: 'New project',
            caption: '9:16 · 1080p · 30 fps',
            icon: Icons.add,
            trailingDisc: true,
            height: 136,
            onTap: () {},
          ),
        ),
        const MzSectionLabel('Appearance'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: MzGroup(
            children: [
              MzRow(
                title: 'Keep editor dark',
                subtitle: 'Colours judge better on dark grey',
                icon: Icons.dark_mode,
                toggle: true,
                onToggle: (_) {},
              ),
              MzRow(
                title: 'App language',
                icon: Icons.translate,
                value: 'System',
                onTap: () {},
              ),
            ],
          ),
        ),
        const MzSectionLabel('Background'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: MzSwatchRow(
            swatches: const [
              MzSwatch(Color(0xFF000000)),
              MzSwatch(Color(0xFFF4EFE9)),
              MzSwatch(MzColors.accent),
              MzSwatch(null),
            ],
            selected: 0,
            onPick: (_) {},
            onCustom: () {},
          ),
        ),
        MzPropertyRow(
          label: 'Scale',
          value: 1,
          min: 0,
          max: 4,
          keyed: true,
          onChanged: (_) {},
          onKeyframe: () {},
          onExpression: () {},
        ),
        MzPropertyRow(
          label: 'Rotation',
          value: -6,
          min: -180,
          max: 180,
          unit: '°',
          expression: 'wiggle(2, 8)',
          onChanged: (_) {},
          onKeyframe: () {},
          onExpression: () {},
        ),
        const SizedBox(height: 12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: MzSlabButton(label: 'Export video'),
        ),
      ],
    ),
  ),
);

void main() {
  setUpAll(loadGoldenFonts);

  for (final (name, palette) in [
    ('dark', MzPalette.dark),
    ('light', MzPalette.light),
  ]) {
    testWidgets('component kit · $name', (tester) async {
      phoneView(tester);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: motionZTheme(palette),
          home: _kit(),
        ),
      );
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/kit_$name.png'),
      );
    });
  }
}
