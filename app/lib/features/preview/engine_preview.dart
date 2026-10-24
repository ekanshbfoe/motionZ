import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Shows the Rust engine's preview. Creates a native texture sized to this widget's physical
/// pixels and lets the engine render into it on its own thread (ADR-0004).
class EnginePreview extends StatefulWidget {
  const EnginePreview({super.key, required this.aspectRatio, this.onAttached});

  /// Width / height of the scene; the preview keeps it.
  final double aspectRatio;
  final ValueChanged<bool>? onAttached;

  @override
  State<EnginePreview> createState() => _EnginePreviewState();
}

class _EnginePreviewState extends State<EnginePreview> {
  static const _channel = MethodChannel('motionz/preview');
  int? _textureId;
  Size? _requested;
  Timer? _resizeDebounce;

  @override
  void dispose() {
    _resizeDebounce?.cancel();
    _channel.invokeMethod<void>('dispose');
    super.dispose();
  }

  void _ensureSize(Size logical, double dpr) {
    final physical = Size(
      (logical.width * dpr).roundToDouble(),
      (logical.height * dpr).roundToDouble(),
    );
    if (physical.isEmpty || physical == _requested) return;
    _requested = physical;
    if (_textureId == null) {
      _create(physical);
    } else {
      _resizeDebounce?.cancel();
      _resizeDebounce = Timer(const Duration(milliseconds: 120), () {
        _channel.invokeMethod<bool>('resize', {
          'width': physical.width.toInt(),
          'height': physical.height.toInt(),
        });
      });
    }
  }

  Future<void> _create(Size physical) async {
    final result = await _channel.invokeMapMethod<String, Object?>('create', {
      'width': physical.width.toInt(),
      'height': physical.height.toInt(),
    });
    if (!mounted || result == null) return;
    setState(() => _textureId = result['textureId'] as int?);
    widget.onAttached?.call(result['attached'] == true);
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _ensureSize(constraints.biggest, dpr),
          );
          final id = _textureId;
          return id == null
              ? const SizedBox.expand()
              : Texture(textureId: id, filterQuality: FilterQuality.medium);
        },
      ),
    );
  }
}
