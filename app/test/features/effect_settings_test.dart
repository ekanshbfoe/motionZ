import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/canvas/selection_overlay.dart';
import 'package:motionz/features/editor/editor_controller.dart';
import 'package:motionz/features/editor/effects/effects_section.dart';

import '../support/fake_backend.dart';

Map<String, Object?> param(
  String name,
  String kind,
  Object? v, {
  Map<String, Object?> extra = const {},
}) => {
  'name': name,
  'label': name,
  'kind': kind,
  'value': {'type': kind, 'v': v},
  ...extra,
};

/// A Gold effect as the engine describes it: a heading, a percent, a switch that shows two
/// settings, a choice whose third option shows one more, and a hidden setting.
final gold = [
  param('_label1', 'section', false, extra: {'label': 'Glow'}),
  param(
    'amount',
    'float',
    0.5,
    extra: {'min': 0, 'max': 1, 'display': 'percent'},
  ),
  param(
    'streaks',
    'bool',
    false,
    extra: {
      'targets': [
        ['length', 'angle'],
      ],
    },
  ),
  param('length', 'float', 10, extra: {'min': 0, 'max': 100}),
  param(
    'angle',
    'float',
    45,
    extra: {'min': -180, 'max': 180, 'display': 'angle'},
  ),
  param(
    'mode',
    'choice',
    'Low',
    extra: {
      'options': ['Low', 'High', 'Custom'],
      'targets': [
        <String>[],
        <String>[],
        ['custom'],
      ],
    },
  ),
  param('custom', 'float', 1, extra: {'min': 0, 'max': 2}),
  param('secret', 'float', 1, extra: {'min': 0, 'max': 2, 'hidden': true}),
  param(
    'temp',
    'float',
    6500,
    extra: {'min': 1000, 'max': 12000, 'display': 'kelvin'},
  ),
  param('more', 'float', 1, extra: {'min': 0, 'max': 2}),
];

class _GoldStack extends FakeBackend {
  @override
  List<Map<String, Object?>> effectsOf(String id, int atMs) => [
    {
      'id': 'fx-1',
      'effect': 'gm.glow',
      'name': 'Deep Glow',
      'category': 'glowUp',
      'enabled': true,
      'params': gold,
    },
  ];
}

void main() {
  test('switches and choices show only the settings they enable', () {
    final names = [for (final p in visibleParams(gold)) p['name']];
    expect(names, ['_label1', 'amount', 'streaks', 'mode', 'temp', 'more']);
    final on = [
      for (final p in gold)
        if (p['name'] == 'streaks')
          {
            ...p,
            'value': {'type': 'bool', 'v': true},
          }
        else if (p['name'] == 'mode')
          {
            ...p,
            'value': {'type': 'choice', 'v': 'Custom'},
          }
        else
          p,
    ];
    expect(
      [for (final p in visibleParams(on)) p['name']],
      [
        '_label1',
        'amount',
        'streaks',
        'length',
        'angle',
        'mode',
        'custom',
        'temp',
        'more',
      ],
    );
    expect(
      [for (final p in essentialParams(visibleParams(gold))) p['name']],
      ['amount', 'streaks', 'mode', 'temp'],
    );
  });

  test(
    'numbers read in Gold units; log sliders and orientations round-trip',
    () {
      expect(formatValue(0.35, 'percent', 0, 1), '35%');
      expect(formatValue(45, 'angle', -180, 180), '45°');
      expect(formatValue(6500, 'kelvin', 1000, 12000), '6500 K');
      expect(formatValue(2.4, 'integer', 0, 10), '2');
      final t = sliderPos(10, 1, 100, true);
      expect(t, closeTo(0.5, 1e-9));
      expect(sliderValue(t, 1, 100, true, null), closeTo(10, 1e-9));
      expect(sliderValue(0.333, 0, 10, false, 0.5), 3.5);
      final e = quatToEuler(eulerToQuat(30, 20, -40));
      expect(e[0], closeTo(30, 1e-6));
      expect(e[1], closeTo(20, 1e-6));
      expect(e[2], closeTo(-40, 1e-6));
    },
  );

  testWidgets('a card shows the essentials; All settings shows the rest', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final b = _GoldStack();
    final id = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 4000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: id,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rectangle');
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: EffectsSection(c: c, id: c.single!.id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('6500 K'), findsOneWidget);
    expect(find.byKey(const Key('fxSlider-fx-1-more')), findsNothing);
    expect(find.text('All settings · 5'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fxAll-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fxSlider-fx-1-more')), findsOneWidget);
    expect(find.text('GLOW'), findsOneWidget);
    expect(find.byKey(const Key('fxSlider-fx-1-secret')), findsNothing);
    await tester.pump(const Duration(seconds: 2)); // the autosave timer
  });

  test('effect points map between layer pixels and the scene', () {
    // A 200×100 layer at 2× scale, turned 90° clockwise, centred on (500, 400).
    final q = [600.0, 200.0, 600.0, 600.0, 400.0, 600.0, 400.0, 200.0];
    final at = effectPointToScene(q, 2, 2, const Offset(50, 10));
    expect(at.dx, closeTo(480, 1e-9));
    expect(at.dy, closeTo(500, 1e-9));
    final back = sceneToEffectPoint(q, 2, 2, at);
    expect(back.dx, closeTo(50, 1e-9));
    expect(back.dy, closeTo(10, 1e-9));
  });

  testWidgets('the card menu duplicates, solos and copies; Paste adds them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final b = FakeBackend();
    final pid = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 4000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: pid,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rectangle');
    final id = c.single!.id;
    await c.addEffect(id, 'blur.gaussian');
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (_, _) => SingleChildScrollView(
              child: EffectsSection(c: c, id: id),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> menu(String item) async {
      await tester.tap(find.byKey(const Key('effectMenu-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('$item-0')));
      await tester.pumpAndSettle();
    }

    await menu('effectDuplicate');
    expect(b.effectsOf(id, 0), hasLength(2));
    await menu('effectSolo');
    expect([for (final e in b.effectsOf(id, 0)) e['enabled']], [true, false]);
    expect(find.byKey(const Key('effectsPaste')), findsNothing);
    await menu('effectCopy');
    await tester.tap(find.byKey(const Key('effectsPaste')));
    await tester.pumpAndSettle();
    expect(b.effectsOf(id, 0), hasLength(3));
    await tester.pump(const Duration(seconds: 2)); // the autosave timer
  });

  testWidgets('a preset chip applies that preset to its effect', (
    tester,
  ) async {
    final b = FakeBackend();
    final pid = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 4000,
      backgroundRgba: 0,
    );
    final c = EditorController(
      backend: b,
      projectId: pid,
      playback: FakePlayback(),
    );
    await c.open();
    await c.addShape('rectangle');
    final id = c.single!.id;
    await c.addEffect(id, 'blur.gaussian');
    b.effects[id]!.first['presets'] = [
      {'id': 'soft', 'label': 'Soft'},
      {'id': 'strong', 'label': 'Strong'},
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: EffectsSection(c: c, id: id),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Soft'), findsOneWidget);
    await tester.tap(find.byKey(const Key('fxPreset-0-strong')));
    await tester.pumpAndSettle();
    expect(b.calls.last, 'applyEffectPreset fx-0 strong');
    await tester.pump(const Duration(seconds: 2)); // the autosave timer
  });
}
