import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/components/components.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_controller.dart';
import 'package:motionz/features/editor/effects/effects_section.dart';
import 'package:motionz/l10n/generated/app_localizations.dart';

import '../support/fake_backend.dart';

Widget _app(Widget child) => MaterialApp(
  theme: motionZTheme(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('a property row offers Ease only while it is animated', (
    tester,
  ) async {
    var eased = 0;
    Widget row(bool animated) => _app(
      MzPropertyRow(
        label: 'Opacity',
        value: 0.5,
        min: 0,
        max: 1,
        animated: animated,
        onChanged: (_) {},
        onKeyframe: () {},
        onEase: () => eased++,
        easeKey: const Key('ease-opacity'),
      ),
    );
    await tester.pumpWidget(row(false));
    expect(find.byKey(const Key('ease-opacity')), findsNothing);
    await tester.pumpWidget(row(true));
    await tester.tap(find.byKey(const Key('ease-opacity')));
    expect(eased, 1);
  });

  testWidgets('an animated effect setting opens its easing graph', (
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
    final fx = b.effects[id]!.first;
    (fx['params'] as List).cast<Map<String, Object?>>().first['animated'] =
        true;
    c.seek(1000);
    await b.effectKeyframe(id, 'fx-0', 'radius', 0, add: true);
    await b.effectKeyframe(id, 'fx-0', 'radius', 1000, add: true);
    await tester.pumpWidget(_app(EffectsSection(c: c, id: id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fxEase-fx-0-radius')));
    await tester.pumpAndSettle();
    expect(find.text('Into keyframe 2 of 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ease-family-hold')));
    await tester.pumpAndSettle();
    expect(
      b.calls,
      contains(startsWith('easing fx-0/radius 1000 {"type":"hold"')),
    );
    await tester.tap(find.byKey(const Key('ease-back')));
    await tester.pumpAndSettle();
    expect(find.text('Into keyframe 2 of 2'), findsNothing);
    await tester.pump(const Duration(seconds: 2)); // the autosave timer
  });
}
