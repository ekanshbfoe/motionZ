import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';

import '../support/editor_helpers.dart';
import '../support/fake_backend.dart';

void main() {
  testWidgets('Back closes the panel, then deselects, then leaves', (
    tester,
  ) async {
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
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('openEditor'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EditorPage(
                  backend: backend,
                  projectId: id,
                  playback: FakePlayback(),
                  showPreview: false,
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('openEditor')));
    await tester.pumpAndSettle();
    await addFromDock(tester, 'add-rectangle', inspect: false);
    await tester.tap(find.byKey(const Key('prop-transform')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('panel')), findsOneWidget);

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await back();
    expect(find.byKey(const Key('panel')), findsNothing);
    expect(find.byKey(const Key('deselect')), findsOneWidget);
    await back();
    expect(find.byKey(const Key('deselect')), findsNothing);
    expect(find.byKey(const Key('add-media')), findsOneWidget);
    await back();
    expect(find.byType(EditorPage), findsNothing);
  });

  testWidgets('full screen shows the preview with a play bar; Back leaves it', (
    tester,
  ) async {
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
    await tester.tap(find.byKey(const Key('fullscreen')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreenView')), findsOneWidget);
    expect(find.byKey(const Key('timeline')), findsNothing);
    await tester.drag(
      find.byKey(const Key('fullscreenScrub')),
      const Offset(200, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreenScrub')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fullscreenView')), findsNothing);
    expect(find.byKey(const Key('timeline')), findsOneWidget);
  });

  testWidgets('Cancel in text mode removes a new text layer', (tester) async {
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
    await tester.tap(find.byKey(const Key('add-text')));
    await tester.pumpAndSettle();
    expect(backend.p.elements, hasLength(1));
    await tester.tap(find.byKey(const Key('textCancel')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(backend.p.elements, isEmpty);
    expect(find.byKey(const Key('textDone')), findsNothing);
  });
}
