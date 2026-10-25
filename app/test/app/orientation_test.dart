import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motionz/app/orientation.dart';

void main() {
  test('phones stay in portrait; tablets rotate', () {
    expect(orientationsFor(const Size(360, 740)), [
      DeviceOrientation.portraitUp,
    ]);
    expect(orientationsFor(const Size(740, 360)), [
      DeviceOrientation.portraitUp,
    ]);
    expect(orientationsFor(const Size(800, 1280)), DeviceOrientation.values);
  });
}
