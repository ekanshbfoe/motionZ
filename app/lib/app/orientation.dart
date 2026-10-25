import 'package:flutter/services.dart';

/// Phones (shortest side under 600 dp) stay in portrait: the editor, its dock and the intro
/// are laid out for it. Tablets keep every orientation.
List<DeviceOrientation> orientationsFor(Size logicalSize) =>
    logicalSize.shortestSide < 600
    ? const [DeviceOrientation.portraitUp]
    : DeviceOrientation.values;
