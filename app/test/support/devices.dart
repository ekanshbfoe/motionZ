import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Screens the layout is checked on, in logical pixels.
enum MzDevice {
  /// The stress size: nothing may overflow even here (with a 130% font).
  tiny(Size(320, 640)),

  /// A small Android phone (360 dp wide, short).
  small(Size(360, 740)),

  /// A typical 20:9 phone.
  standard(Size(393, 873)),
  large(Size(412, 915)),
  tablet(Size(800, 1280));

  const MzDevice(this.size);
  final Size size;
}

/// Makes the test view `device`, with the phone's font size at `text`.
void deviceView(WidgetTester tester, MzDevice device, {double text = 1}) {
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = device.size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
