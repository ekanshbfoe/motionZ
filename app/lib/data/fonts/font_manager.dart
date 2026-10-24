import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../projects/editor_backend.dart';

/// Fetches bytes over HTTP (swappable in tests).
abstract interface class FontFetcher {
  Future<String> text(Uri url);
  Future<Uint8List> bytes(Uri url);
}

class HttpFontFetcher implements FontFetcher {
  const HttpFontFetcher();

  static const _timeout = Duration(seconds: 30);

  Future<HttpClientResponse> _get(HttpClient c, Uri url) async {
    final req = await c.getUrl(url).timeout(_timeout);
    // No browser user agent: Google's CSS API then links plain TrueType files.
    req.headers.set(HttpHeaders.userAgentHeader, 'motionZ');
    final res = await req.close().timeout(_timeout);
    if (res.statusCode != 200) {
      throw HttpException('HTTP ${res.statusCode}', uri: url);
    }
    return res;
  }

  @override
  Future<String> text(Uri url) async {
    final c = HttpClient();
    try {
      final res = await _get(c, url);
      return await res.transform(const SystemEncoding().decoder).join();
    } finally {
      c.close();
    }
  }

  @override
  Future<Uint8List> bytes(Uri url) async {
    final c = HttpClient();
    try {
      final res = await _get(c, url);
      final b = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(_timeout)) {
        b.add(chunk);
      }
      return b.takeBytes();
    } finally {
      c.close();
    }
  }
}

/// Downloads Google Fonts on demand (open-source families only) and registers them with the
/// engine; files live in `dir` and are registered again at every start.
class FontManager {
  FontManager({
    required this.dir,
    required this.backend,
    this.fetcher = const HttpFontFetcher(),
  });

  final Directory dir;
  final EditorBackend backend;
  final FontFetcher fetcher;
  final _inflight = <String, Future<String>>{};

  static String fileName(String family, int weight, bool italic) {
    final safe = family.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    return '${safe}_$weight${italic ? 'i' : ''}.ttf';
  }

  File _file(String family, int weight, bool italic) =>
      File('${dir.path}/${fileName(family, weight, italic)}');

  bool isDownloaded(String family, int weight, {bool italic = false}) =>
      _file(family, weight, italic).existsSync();

  /// Registers every downloaded file with the engine (call once at start).
  Future<void> registerDownloaded() async {
    if (!dir.existsSync()) return;
    for (final f in dir.listSync().whereType<File>()) {
      if (!f.path.endsWith('.ttf')) continue;
      try {
        await backend.registerFontFile(f.path, 'google');
      } catch (_) {
        // A damaged file: drop it so the next request downloads it again.
        f.deleteSync();
      }
    }
  }

  /// The CSS API URL for one static instance.
  static Uri cssUrl(String family, int weight, bool italic) => Uri.parse(
    'https://fonts.googleapis.com/css2?family=${Uri.encodeQueryComponent(family)}'
    ':ital,wght@${italic ? 1 : 0},$weight',
  );

  /// Downloads (once) and registers a family at a weight; returns the file path.
  Future<String> download(String family, int weight, {bool italic = false}) {
    final key = fileName(family, weight, italic);
    // The callback must not return the removed future: whenComplete would wait on it, and it
    // is the very future being completed.
    return _inflight[key] ??= _download(family, weight, italic).whenComplete(
      () {
        _inflight.remove(key);
      },
    );
  }

  Future<String> _download(String family, int weight, bool italic) async {
    final file = _file(family, weight, italic);
    if (!file.existsSync()) {
      final css = await fetcher.text(cssUrl(family, weight, italic));
      final m = RegExp(r'url\((https://[^)]+)\)').firstMatch(css);
      if (m == null) throw FormatException('no font file for $family $weight');
      final data = await fetcher.bytes(Uri.parse(m.group(1)!));
      await dir.create(recursive: true);
      final part = File('${file.path}.part');
      await part.writeAsBytes(data, flush: true);
      await part.rename(file.path);
    }
    await backend.registerFontFile(file.path, 'google');
    return file.path;
  }

  /// Downloads the Google fonts the open project uses but this device lacks.
  Future<int> ensureProjectFonts() async {
    var n = 0;
    for (final need in backend.fontsNeeded()) {
      try {
        await download(need.family, need.weight, italic: need.italic);
        n++;
      } catch (_) {
        // Offline or unknown family: text falls back to Inter until a later attempt.
      }
    }
    return n;
  }
}
