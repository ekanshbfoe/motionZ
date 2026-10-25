import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/timeline/timeline_layout.dart';

import '../support/devices.dart';
import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  testWidgets('group by multi-select, camera, text animation and parenting', (
    tester,
  ) async {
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
    Future<void> add(String key) async {
      await addFromDock(tester, key);
    }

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

    // Two shapes; a long press on the lower row adds it to the selection.
    await add('add-rectangle');
    await add('add-ellipse');
    expect(find.byKey(const Key('tool-group')), findsNothing);
    // The playhead (0 s) sits in the middle, so the clips start there.
    await backToDock(tester);
    final timeline = tester.getRect(find.byKey(const Key('timeline')));
    await tester.longPressAt(
      timeline.topLeft +
          Offset(
            timeline.width / 2 + 60,
            TimelineLayout.rulerHeight + TimelineLayout.rowHeight * 1.5,
          ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tool-group')));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('group 2'));

    // The group's settings.
    await openPage(tester);
    await reveal(find.byKey(const Key('groupPrecompose')));
    await tester.tap(find.text('Fixed size'));
    await tester.pumpAndSettle();
    expect(backend.patches.last, {'precompose': 'fixed'});
    expect(find.byKey(const Key('clipFreeze')), findsOneWidget);
    await reveal(find.byKey(const Key('clipFreeze')));
    await tester.tap(find.byKey(const Key('clipFreeze')));
    await tester.pumpAndSettle();
    expect((backend.patches.last['timing'] as Map)['hold'], 0);
    await backToDock(tester);
    expect(find.byKey(const Key('tool-ungroup')), findsOneWidget);
    await openPage(tester);

    // A camera with fog.
    await add('add-camera');
    expect(backend.calls, contains('addCamera'));
    await reveal(find.byKey(const Key('cameraFog')));
    await tester.tap(find.byKey(const Key('cameraFog')));
    await tester.pumpAndSettle();
    expect((backend.patches.last['camera'] as Map)['fog'], isNotNull);
    expect(find.byKey(const Key('cameraFogFar')), findsOneWidget);

    // Text with a typewriter animator.
    await add('add-text');
    await reveal(find.byKey(const Key('addAnimator')));
    await tester.tap(find.byKey(const Key('addAnimator')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('animatorPreset-Typewriter')));
    await tester.pumpAndSettle();
    final animators = backend.patches.last['animators'] as List;
    expect((animators.single as Map)['name'], 'Typewriter');
    expect(find.byKey(const Key('animatorAmount-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('animatorRemove-0')));
    await tester.pumpAndSettle();
    expect(backend.patches.last['animators'], isEmpty);

    // Parenting the text to the camera.
    await add('add-null');
    await add('add-text');
    await reveal(find.byKey(const Key('parentPicker')));
    await tester.tap(find.byKey(const Key('parentPicker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Null').last);
    await tester.pumpAndSettle();
    expect(backend.calls.last, startsWith('setParent id-'));
  });

  testWidgets('long layer names fit the parent picker on a small phone', (
    tester,
  ) async {
    deviceView(tester, MzDevice.small, text: 1.3);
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
    await addFromDock(tester, 'add-null', inspect: false);
    backend.p.elements.last.name = 'Holiday trip footage from the beach.mp4';
    await addFromDock(tester, 'add-text', inspect: false);
    await openPage(tester, 'motion');
    final picker = find.byKey(const Key('parentPicker'));
    await tester.ensureVisible(picker);
    await tester.pumpAndSettle();
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
