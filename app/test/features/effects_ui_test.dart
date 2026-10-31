import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/effects/effects_section.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  test('blend mode labels read naturally', () {
    expect(modeLabel('softLight'), 'Soft light');
    expect(modeLabel('normal'), 'Normal');
    expect(blendModes, hasLength(29));
  });

  testWidgets(
    'add, edit, disable and remove an effect; blend and clip a layer',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final backend = FakeBackend();
      final id = await backend.create(
        title: 'P',
        width: 1080,
        height: 1920,
        fps: 30,
        durationMs: 10000,
        backgroundRgba: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: motionZTheme(),
          home: EditorPage(
            backend: backend,
            projectId: id,
            playback: FakePlayback(),
            showPreview: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await addFromDock(tester, 'add-rectangle');
      final scroll = find
          .descendant(
            of: find.byKey(const Key('inspector')),
            matching: find.byType(Scrollable),
          )
          .first;
      Future<void> reveal(Finder f) async {
        await tester.scrollUntilVisible(f, 80, scrollable: scroll);
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
      }

      // Blend mode and clipping.
      await reveal(find.byKey(const Key('blendMode')));
      await tester.tap(find.byKey(const Key('blendMode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Screen').last);
      await tester.pumpAndSettle();
      expect(backend.calls, contains('setBlend screen'));
      await reveal(find.byKey(const Key('clipToBelow')));
      await tester.tap(find.byKey(const Key('clipToBelow')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('setClip true'));

      // Add a blur through the browser.
      await reveal(find.byKey(const Key('addEffect')));
      await tester.tap(find.byKey(const Key('addEffect')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('effectLooks')), findsOneWidget);
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('effectCategories')), findsOneWidget);
      await tester.tap(find.byKey(const Key('effectCategory-blur')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('effect-color.invert')), findsNothing);
      await tester.tap(find.byKey(const Key('effect-blur.gaussian')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('effectAdd')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('addEffect blur.gaussian'));

      // Its radius slider sets the parameter; the switch disables it; the cross removes it.
      final slider = find.byKey(const Key('fxSlider-fx-0-radius'));
      await reveal(slider);
      await tester.drag(slider, const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(
        backend.calls.any((c) => c.startsWith('setEffectParam radius float')),
        isTrue,
      );
      expect(backend.calls, contains('endGesture'));
      await reveal(find.byKey(const Key('effectOn-0')));
      await tester.tap(find.byKey(const Key('effectOn-0')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('setEffectEnabled false'));
      await tester.tap(find.byKey(const Key('effectMenu-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('effectRemove-0')));
      await tester.pumpAndSettle();
      expect(backend.calls, contains('removeEffect'));
      expect(find.byKey(const Key('effect-0')), findsNothing);

      // An adjustment layer from the add menu.
      await addFromDock(tester, 'add-adjustment');
      expect(backend.calls, contains('addAdjustment'));
    },
  );
}
