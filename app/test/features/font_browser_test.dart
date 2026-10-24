import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/fonts/font_catalog.dart';
import 'package:motionz/data/fonts/font_manager.dart';
import 'package:motionz/design/theme.dart';
import 'package:motionz/features/fonts/font_browser_page.dart';

import '../support/fake_backend.dart';

class _Fetcher implements FontFetcher {
  @override
  Future<String> text(Uri url) async =>
      'src: url(https://fonts.gstatic.com/s/x/v1/f.ttf) format(\'truetype\');';

  @override
  Future<Uint8List> bytes(Uri url) async => Uint8List.fromList([0, 1, 0, 0]);
}

const _catalog = [
  CatalogFont(
    family: 'Lobster',
    category: 'Display',
    weights: [400],
    italic: false,
    popularity: 1,
  ),
  CatalogFont(
    family: 'Roboto Mono',
    category: 'Monospace',
    weights: [300, 400, 700],
    italic: true,
    popularity: 2,
  ),
];

void main() {
  testWidgets('lists device fonts, filters, and downloads a Google font', (
    tester,
  ) async {
    final dir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('mz-fb'),
    );
    addTearDown(() => dir!.deleteSync(recursive: true));
    final backend = FakeBackend();
    final manager = FontManager(
      dir: dir!,
      backend: backend,
      fetcher: _Fetcher(),
    );
    Map<String, Object?>? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: motionZTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FontBrowserPage(
                    manager: manager,
                    backend: backend,
                    catalog: FontCatalog(_catalog),
                    current: 'Inter',
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('font-Inter')), findsOneWidget);
    expect(find.byKey(const Key('font-Lobster')), findsOneWidget);

    // A category hides device fonts and other categories.
    await tester.tap(find.byKey(const Key('category-Monospace')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('font-Lobster')), findsNothing);
    expect(find.byKey(const Key('font-Roboto Mono')), findsOneWidget);
    await tester.tap(find.byKey(const Key('category-all')));
    await tester.enterText(find.byKey(const Key('fontSearch')), 'lob');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('font-Roboto Mono')), findsNothing);

    // Tapping downloads (real file I/O) and returns the font.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('font-Lobster')));
      for (var i = 0; i < 50 && picked == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(picked, {
      'family': 'Lobster',
      'weight': 400,
      'italic': false,
      'source': 'google',
    });
    expect(manager.isDownloaded('Lobster', 400), isTrue);
    expect(backend.calls, contains('registerFontFile google'));
  });
}
