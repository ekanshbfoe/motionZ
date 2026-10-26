import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/components/components.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/design/tokens.dart';

Widget _host(Widget child) => MaterialApp(
  theme: motionZTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('segmented pills pick one option and show counts', (
    tester,
  ) async {
    var picked = 'b';
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, set) => MzSegmented<String>(
            segments: const [
              MzSegment('a', 'Projects', count: 12),
              MzSegment('b', 'Groups', count: 3),
            ],
            selected: picked,
            onChanged: (v) => set(() => picked = v),
          ),
        ),
      ),
    );
    expect(find.text('12'), findsOneWidget);
    await tester.tap(find.text('Projects'));
    await tester.pumpAndSettle();
    expect(picked, 'a');
    // Every option keeps a 48 dp tap height.
    expect(
      tester.getSize(find.byType(MzSegmented<String>)).height,
      greaterThanOrEqualTo(mzMinTouch),
    );
  });

  testWidgets('chips, tiles and the slab respond to taps', (tester) async {
    final taps = <String>[];
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MzChip(
              label: 'Reels',
              icon: Icons.folder,
              onTap: () => taps.add('chip'),
            ),
            MzChip(
              label: 'New group',
              dashed: true,
              onTap: () => taps.add('new'),
            ),
            MzTile(
              label: 'Effects',
              icon: Icons.auto_awesome,
              badge: '3',
              width: 100,
              onTap: () => taps.add('tile'),
            ),
            SizedBox(
              width: 340,
              child: MzSlabButton(
                label: 'New project',
                caption: '9:16 · 1080p · 30 fps',
                icon: Icons.add,
                trailingDisc: true,
                height: 136,
                onTap: () => taps.add('slab'),
                onLongPress: () => taps.add('menu'),
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.text('3'), findsOneWidget);
    expect(
      find.text('NEW PROJECT'),
      findsOneWidget,
      reason: 'display type is upper case',
    );
    await tester.tap(find.text('Reels'));
    await tester.tap(find.text('New group'));
    await tester.tap(find.text('Effects'));
    await tester.tap(find.text('NEW PROJECT'));
    await tester.longPress(find.text('NEW PROJECT'));
    expect(taps, ['chip', 'new', 'tile', 'slab', 'menu']);
    expect(
      tester.getSize(find.byType(MzChip).first).height,
      greaterThanOrEqualTo(mzMinTouch),
    );
  });

  testWidgets('the picker sheet: title, search, tabs, body, footer, close', (
    tester,
  ) async {
    var tab = 0;
    String? query;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showMzSheet<void>(
              context: context,
              builder: (context, scroll) => StatefulBuilder(
                builder: (context, set) => MzSheet(
                  title: 'Effects',
                  search: MzSearchField(
                    hint: 'Search effects',
                    onChanged: (v) => query = v,
                  ),
                  tabs: MzCategoryTabs(
                    labels: const ['All', 'Blur', 'Colour'],
                    selected: tab,
                    onSelected: (i) => set(() => tab = i),
                  ),
                  body: ListView(
                    controller: scroll,
                    children: const [ListTile(title: Text('Gaussian blur'))],
                  ),
                  footer: const MzSlabButton(label: 'Add'),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('EFFECTS'), findsOneWidget);
    expect(find.text('Gaussian blur'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'glow');
    await tester.tap(find.byKey(const Key('tab-Blur')));
    await tester.pump();
    expect((query, tab), ('glow', 1));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('EFFECTS'), findsNothing);
  });

  testWidgets('property rows: slider, keyframe, expression and keypad', (
    tester,
  ) async {
    var v = 1.0;
    var keyframes = 0;
    final previews = <double>[];
    double? typed;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MzPropertyRow(
                label: 'Scale',
                value: v,
                min: 0,
                max: 4,
                keyed: true,
                onChanged: (x) => set(() => v = x),
                onKeyframe: () => keyframes++,
                onExpression: () {},
                onValueTap: () async {
                  typed = await showMzKeypad(
                    context,
                    label: 'Scale',
                    initial: v,
                    decimals: 2,
                    max: 4,
                    reset: 1,
                    onPreview: previews.add,
                  );
                },
                valueKey: const Key('scale-value'),
              ),
              MzPropertyRow(
                label: 'Rotation',
                value: -6,
                min: -180,
                max: 180,
                unit: '°',
                expression: 'wiggle(2, 8)',
                onChanged: (_) {},
                onExpression: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('1.00'), findsOneWidget);
    expect(find.text('ƒ wiggle(2, 8)'), findsOneWidget);
    expect(find.text('-6°'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove keyframe'));
    expect(keyframes, 1);

    await tester.tap(find.byKey(const Key('scale-value')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('step-×2')));
    await tester.pump();
    expect(find.text('2.00'), findsWidgets);
    await tester.tap(find.byKey(const Key('keypad-⌫')));
    await tester.tap(find.byKey(const Key('keypad-5')));
    await tester.pump();
    expect(previews.last, 2.05);
    await tester.tap(find.byKey(const Key('keypad-9')));
    await tester.tap(find.byKey(const Key('step-×2')));
    await tester.pump();
    expect(find.byKey(const Key('keypad-value')), findsOneWidget);
    expect(
      find.text('4.00'),
      findsOneWidget,
      reason: '4.118 clamps to the maximum',
    );
    await tester.ensureVisible(find.byKey(const Key('keypad-✓')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('keypad-✓')));
    await tester.pumpAndSettle();
    expect(typed, 4);
  });

  testWidgets('toggles, rows, swatches and icon buttons', (tester) async {
    var on = false;
    int? swatch;
    var custom = 0;
    var pressed = 0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, set) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MzSectionLabel('Resolution', caption: '1080 × 1920'),
              MzGroup(
                children: [
                  MzRow(
                    title: 'Keep editor dark',
                    icon: Icons.dark_mode,
                    toggle: on,
                    onToggle: (v) => set(() => on = v),
                  ),
                  MzRow(title: 'Language', value: 'System', onTap: () {}),
                ],
              ),
              MzSwatchRow(
                swatches: const [
                  MzSwatch(Colors.black, label: 'Black'),
                  MzSwatch(null, label: 'Transparent'),
                ],
                selected: swatch,
                onPick: (i) => set(() => swatch = i),
                onCustom: () => custom++,
              ),
              MzIconButton(
                icon: Icons.search,
                tooltip: 'Search',
                onPressed: () => pressed++,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('RESOLUTION'), findsOneWidget);
    await tester.tap(find.text('Keep editor dark'));
    await tester.pump();
    expect(on, isTrue);
    await tester.tap(find.bySemanticsLabel('Transparent'));
    await tester.tap(find.bySemanticsLabel('Custom colour'));
    await tester.tap(find.byTooltip('Search'));
    expect((swatch, custom, pressed), (1, 1, 1));
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('MzAnimatedSize resizes without animating when motion is off', (
    tester,
  ) async {
    Widget box(double h) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(
          body: LayoutBuilder(
            builder: (_, _) => Column(
              children: [
                MzAnimatedSize(
                  duration: MzMotion.medium,
                  child: SizedBox(key: const Key('box'), height: h),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(box(10));
    await tester.pumpWidget(box(50));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(const Key('box'))).height, 50);
  });
}
