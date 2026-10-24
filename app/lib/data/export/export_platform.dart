import 'package:flutter/services.dart';

/// A device encoder the export screen may offer (from Android's codec list).
class EncoderInfo {
  const EncoderInfo({
    required this.mime,
    required this.name,
    required this.hardware,
    this.maxWidth = 0,
    this.maxHeight = 0,
    this.maxFps1080 = 0,
    this.tenBit = false,
  });

  final String mime;
  final String name;
  final bool hardware;
  final int maxWidth;
  final int maxHeight;
  final double maxFps1080;
  final bool tenBit;

  factory EncoderInfo.fromMap(Map<Object?, Object?> m) => EncoderInfo(
    mime: m['mime'] as String? ?? '',
    name: m['name'] as String? ?? '',
    hardware: m['hardware'] as bool? ?? false,
    maxWidth: m['maxWidth'] as int? ?? 0,
    maxHeight: m['maxHeight'] as int? ?? 0,
    maxFps1080: (m['maxFps1080'] as num? ?? 0).toDouble(),
    tenBit: m['tenBit'] as bool? ?? false,
  );
}

/// Platform services around an export: encoders, the foreground service and its notification,
/// saving to the shared gallery, and the share sheet.
abstract class ExportPlatform {
  Future<List<EncoderInfo>> encoders();
  Future<void> startService(String title);
  Future<void> progress(int done, int total, String text);
  Future<void> stopService({String? text});

  /// Returns where the file went, or null when the user backed out.
  Future<String?> save(String path, String mime, String name);
  Future<void> share(String path, String mime);

  /// Called when the notification's Cancel is tapped.
  set onCancel(VoidCallback? f);
}

class MethodChannelExportPlatform implements ExportPlatform {
  MethodChannelExportPlatform() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'cancel') _onCancel?.call();
    });
  }

  static const _channel = MethodChannel('motionz/export');
  VoidCallback? _onCancel;

  @override
  set onCancel(VoidCallback? f) => _onCancel = f;

  @override
  Future<List<EncoderInfo>> encoders() async {
    final list = await _channel.invokeListMethod<Object?>('encoders') ?? [];
    return [
      for (final m in list) EncoderInfo.fromMap(m! as Map<Object?, Object?>),
    ];
  }

  @override
  Future<void> startService(String title) =>
      _channel.invokeMethod('startService', {'title': title});

  @override
  Future<void> progress(int done, int total, String text) => _channel
      .invokeMethod('progress', {'done': done, 'total': total, 'text': text});

  @override
  Future<void> stopService({String? text}) =>
      _channel.invokeMethod('stopService', {'text': text});

  @override
  Future<String?> save(String path, String mime, String name) => _channel
      .invokeMethod<String>('save', {'path': path, 'mime': mime, 'name': name});

  @override
  Future<void> share(String path, String mime) =>
      _channel.invokeMethod('share', {'path': path, 'mime': mime});
}
