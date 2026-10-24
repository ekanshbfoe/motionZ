import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// Writes per-test JSON that Test Lab pulls from the device (`tools/ftl`), and mirrors it into
/// the integration_test report data.
class Report {
  static Object? _jsonable(Object? v) => switch (v) {
    BigInt b => b.toInt(),
    List<Object?> l => l.map(_jsonable).toList(),
    Map<Object?, Object?> m => {
      for (final e in m.entries) '${e.key}': _jsonable(e.value),
    },
    _ => v,
  };

  static Future<void> write(
    IntegrationTestWidgetsFlutterBinding binding,
    String name,
    Map<String, Object?> data,
  ) async {
    final payload = {
      'test': name,
      'at': DateTime.now().toUtc().toIso8601String(),
      for (final e in data.entries) e.key: _jsonable(e.value),
    };
    binding.reportData = {...?binding.reportData, name: payload};
    final base = await getExternalStorageDirectory();
    if (base == null) return;
    final dir = Directory('${base.path}/ftl');
    await dir.create(recursive: true);
    await File('${dir.path}/$name.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
  }
}
