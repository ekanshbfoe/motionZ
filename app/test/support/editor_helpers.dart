import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Adds a layer from the Add dock the way a user does: deselect first if a layer is selected,
/// open the shape sheet for shapes, then tap the tile. With `inspect`, opens the new layer's
/// first inspector page.
Future<void> addFromDock(
  WidgetTester tester,
  String key, {
  bool inspect = true,
}) async {
  await backToDock(tester);
  final deselect = find.byKey(const Key('deselect'));
  if (deselect.evaluate().isNotEmpty) {
    await tester.tap(deselect);
    await tester.pumpAndSettle();
  }
  if (key == 'add-shapes') key = 'add-shape';
  final viaShapes = const {
    'add-rectangle',
    'add-rounded',
    'add-ellipse',
  }.contains(key);
  Future<void> tapTile(String k) async {
    final f = find.byKey(Key(k));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  const viaMore = {'add-elements', 'add-camera', 'add-null', 'add-adjustment'};
  if (viaMore.contains(key)) {
    await tapTile('add-more');
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  } else if (viaShapes) {
    await tapTile('add-shape');
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  } else {
    await tapTile(key);
  }
  // A new text layer opens text mode: finish it like a user taps Done.
  final textDone = find.byKey(const Key('textDone'));
  if (textDone.evaluate().isNotEmpty) {
    await tester.tap(textDone);
    await tester.pumpAndSettle();
  }
  const modes = {
    'add-pen',
    'add-drawing',
    'add-shape',
    'add-elements',
    'add-media',
    'add-audio',
  };
  if (inspect && !modes.contains(key)) await openPage(tester);
}

/// Opens an inspector page from the Edit dock. Without `page`, opens the first one dragged up
/// to show every section.
Future<void> openPage(WidgetTester tester, [String? page]) async {
  await backToDock(tester);
  final f = page == null
      ? find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('prop-'),
        )
      : find.byKey(Key('prop-$page'));
  if (f.evaluate().isEmpty) return;
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
  if (page == null) {
    await tester.tap(find.byKey(const Key('pageExpand')));
    await tester.pumpAndSettle();
  }
  // Transform opens on its gesture tabs; the sliders are one tab along.
  final sliders = find.byKey(const Key('trTab-sliders'));
  if (sliders.evaluate().isNotEmpty) {
    await tester.tap(sliders);
    await tester.pumpAndSettle();
  }
}

/// Closes an open inspector page, back to the dock's tiles.
Future<void> backToDock(WidgetTester tester) async {
  final back = find.byKey(const Key('pageBack'));
  if (back.evaluate().isNotEmpty) {
    await tester.tap(back);
    await tester.pumpAndSettle();
  }
}

/// Taps a quick action of the Edit dock (split, duplicate, delete, group…).
Future<void> quickAction(WidgetTester tester, String key) async {
  await backToDock(tester);
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}
