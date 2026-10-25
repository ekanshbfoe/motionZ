import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/data/platform/incoming_files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('files reach the first listener after the tabs rebuild', () async {
    final first = MethodChannelIncomingFiles();
    final got = <String>[];
    first.files.listen(got.add);
    // A rebuild of Home makes another one.
    MethodChannelIncomingFiles();
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          'motionz/incoming',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('file', '/cache/incoming/1-a.mzp'),
          ),
          (_) {},
        );
    await Future<void>.delayed(Duration.zero);
    expect(got, ['/cache/incoming/1-a.mzp']);
  });
}
