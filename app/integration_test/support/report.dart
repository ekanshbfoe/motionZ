import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

/// Writes per-test JSON that Test Lab pulls from the device (`tools/ftl`), and mirrors it into
/// the integration_test report data.
class Report {
  static Future<void> write(IntegrationTestWidgetsFlutterBinding binding, String name, Map<String, Object?> data) async {
    final payload = {'test': name, 'at': DateTime.now().toUtc().toIso8601String(), ...data};
    binding.reportData = {...?binding.reportData, name: payload};
    final base = await getExternalStorageDirectory();
    if (base == null) return;
    final dir = Directory('${base.path}/ftl');
    await dir.create(recursive: true);
    await File('${dir.path}/$name.json').writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
  }
}
