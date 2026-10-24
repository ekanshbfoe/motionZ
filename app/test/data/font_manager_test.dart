import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/fonts/font_manager.dart';
import 'package:motionz/data/projects/editor_backend.dart';

import '../support/fake_backend.dart';

// No test binding here: downloads write real files.
class FakeFetcher implements FontFetcher {
  final requests = <Uri>[];

  @override
  Future<String> text(Uri url) async {
    requests.add(url);
    return "@font-face {\n  font-family: 'Lobster';\n"
        "  src: url(https://fonts.gstatic.com/s/lobster/v30/abc.ttf) format('truetype');\n}\n";
  }

  @override
  Future<Uint8List> bytes(Uri url) async {
    requests.add(url);
    return Uint8List.fromList([0, 1, 0, 0, 42]);
  }
}

void main() {
  test('downloads once, registers, and re-registers at start', () async {
    final dir = await Directory.systemTemp.createTemp('mz-fonts');
    addTearDown(() => dir.delete(recursive: true));
    final backend = FakeBackend();
    final fetcher = FakeFetcher();
    final m = FontManager(dir: dir, backend: backend, fetcher: fetcher);

    expect(
      FontManager.cssUrl('Open Sans', 700, true).toString(),
      'https://fonts.googleapis.com/css2?family=Open+Sans:ital,wght@1,700',
    );
    final path = await m.download('Lobster', 400);
    expect(File(path).readAsBytesSync(), [0, 1, 0, 0, 42]);
    expect(fetcher.requests.last.host, 'fonts.gstatic.com');
    expect(m.isDownloaded('Lobster', 400), isTrue);
    expect(backend.calls, contains('registerFontFile google'));

    // Concurrent and repeated requests fetch once.
    fetcher.requests.clear();
    await Future.wait([m.download('Lobster', 400), m.download('Lobster', 400)]);
    expect(fetcher.requests, isEmpty);

    backend.calls.clear();
    await FontManager(dir: dir, backend: backend).registerDownloaded();
    expect(backend.calls, ['registerFontFile google']);
  });

  test('fetches the fonts an opened project needs', () async {
    final dir = await Directory.systemTemp.createTemp('mz-fonts');
    addTearDown(() => dir.delete(recursive: true));
    final backend = FakeBackend()
      ..needs = [
        const FontNeed(family: 'Lobster', weight: 400, italic: false),
        const FontNeed(family: 'Pacifico', weight: 400, italic: false),
      ];
    final m = FontManager(dir: dir, backend: backend, fetcher: FakeFetcher());
    expect(await m.ensureProjectFonts(), 2);
    expect(m.isDownloaded('Pacifico', 400), isTrue);
  });
}
