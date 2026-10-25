import 'dart:async';

import 'package:flutter/services.dart';

/// Files other apps hand to motionZ ("Open with", "Share to"): `.mzp` packages, copied into
/// the cache by the platform side.
abstract class IncomingFiles {
  /// The file the app was launched with, once.
  Future<String?> initial();

  /// Files handed over while the app is running.
  Stream<String> get files;
}

class MethodChannelIncomingFiles implements IncomingFiles {
  /// One per app: the channel has a single handler, so a second instance would take it over
  /// and the first one's listeners would never hear of another file.
  factory MethodChannelIncomingFiles() => _instance;

  MethodChannelIncomingFiles._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'file') _files.add(call.arguments as String);
    });
  }

  static final _instance = MethodChannelIncomingFiles._();

  static const _channel = MethodChannel('motionz/incoming');

  /// Opens Android's document picker limited to the types a `.mzp` arrives as and returns the
  /// copied file's path; null when the user backs out (ADR-0022).
  static Future<String?> pickPackage() =>
      _channel.invokeMethod<String>('pickPackage');
  final _files = StreamController<String>.broadcast();

  @override
  Future<String?> initial() => _channel.invokeMethod<String>('initial');

  @override
  Stream<String> get files => _files.stream;
}

class NoIncomingFiles implements IncomingFiles {
  const NoIncomingFiles();

  @override
  Future<String?> initial() async => null;

  @override
  Stream<String> get files => const Stream.empty();
}
