import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/editor/editor_page.dart';
import 'package:motionz/features/editor/project_settings_sheet.dart';
import 'package:motionz/l10n/l10n.dart';

import '../support/fake_backend.dart';

void main() {
  test('presets, edit time', () {
    expect(presetOf(1080, 1920), 0);
    expect(presetOf(1920, 1080), 1);
    expect(presetOf(1350, 1080), -1);
    final l = lookupAppLocalizations(const Locale('en'));
    expect(editTimeLabel(l, 271 * 60000), '4 h 31 min');
    expect(editTimeLabel(l, 12 * 60000 + 5000), '12 min');
  });

  testWidgets('settings change live, Cancel takes back, Apply keeps one step', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final b = FakeBackend();
    final id = await b.create(
      title: 'P',
      width: 1080,
      height: 1920,
      fps: 30,
      durationMs: 10000,
      backgroundRgba: 0x000000ff,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: EditorPage(
          backend: b,
          projectId: id,
          playback: FakePlayback(),
          showPreview: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    List<String> canvas() =>
        b.calls.where((c) => c.startsWith('canvas ')).toList();
    int undos() => b.calls.where((c) => c == 'undo').length;

    await tap('projectSettings');
    expect(find.byKey(const Key('ps-apply')), findsOneWidget);
    await tap('ps-aspect-16:9');
    expect(canvas().last, 'canvas 1920×1080 30 255 fit');
    await tap('ps-fill');
    // Each change starts again from the original: undo, then apply.
    expect(undos(), 1);
    expect(canvas().last, 'canvas 1920×1080 30 255 fill');
    await tap('ps-cancel');
    expect(undos(), 2);

    await tap('projectSettings');
    await tap('ps-fps-60');
    await tap('ps-apply');
    expect(canvas().last, endsWith(' 60 255 fit'));
    expect(undos(), 2, reason: 'Apply keeps the change');
  });
}
