import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Scales the whole interface at the app root (ADR-0021): every screen is designed for a
/// 390 dp-wide phone and the 8-point grid, then drawn bigger or smaller by one factor, the
/// screen's own share times the user's Interface scale. Sheets, dialogs and menus live under the
/// Navigator, so they scale with it, and taps go through the same transform.
class MzScaledApp extends StatelessWidget {
  const MzScaledApp({super.key, this.userScale = 1, required this.child});

  /// The Interface scale from Settings.
  final double userScale;
  final Widget child;

  /// The width screens are designed at.
  static const designWidth = 390.0;

  /// The phone's own font size counts up to this; the Interface scale covers anything bigger.
  static const maxTextScale = 1.3;

  /// Small phones draw a little smaller and tablets a little bigger, never more than 10%.
  static double screenFactor(Size size) =>
      (size.shortestSide / designWidth).clamp(0.9, 1.1);

  @override
  Widget build(BuildContext context) =>
      // A new Interface scale eases in rather than jumping.
      TweenAnimationBuilder<double>(
        tween: Tween(end: userScale),
        duration: MediaQuery.maybeDisableAnimationsOf(context) == true
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, user, child) => _scaled(context, user, child!),
        child: child,
      );

  Widget _scaled(BuildContext context, double userScale, Widget child) {
    final mq = MediaQuery.of(context);
    final s = screenFactor(mq.size) * userScale;
    return MzScale(
      factor: s,
      child: MediaQuery(
        data: mq.copyWith(
          size: mq.size / s,
          devicePixelRatio: mq.devicePixelRatio * s,
          padding: mq.padding / s,
          viewPadding: mq.viewPadding / s,
          viewInsets: mq.viewInsets / s,
          systemGestureInsets: mq.systemGestureInsets / s,
          textScaler: mq.textScaler.clamp(maxScaleFactor: maxTextScale),
        ),
        child: _Scale(scale: s, child: child),
      ),
    );
  }
}

/// The factor [MzScaledApp] draws with, for widgets that preview another scale.
class MzScale extends InheritedWidget {
  const MzScale({super.key, required this.factor, required super.child});

  final double factor;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MzScale>()?.factor ?? 1;

  @override
  bool updateShouldNotify(MzScale old) => factor != old.factor;
}

class _Scale extends SingleChildRenderObjectWidget {
  const _Scale({required this.scale, super.child});
  final double scale;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScale(scale);

  @override
  void updateRenderObject(BuildContext context, _RenderScale r) =>
      r.scale = scale;
}

/// Lays its child out at `size / scale` and paints and hit-tests it scaled back up.
class _RenderScale extends RenderProxyBox {
  _RenderScale(this._scale);

  double _scale;
  set scale(double v) {
    if (v == _scale) return;
    _scale = v;
    markNeedsLayout();
  }

  // The root of what screenshots and goldens capture.
  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  Matrix4 get _m => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void performLayout() {
    final c = child!;
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      c.layout(constraints, parentUsesSize: true);
      size = c.size;
      return;
    }
    c.layout(BoxConstraints.tight(constraints.biggest / _scale));
    size = constraints.biggest;
  }

  bool get _active =>
      constraints.hasBoundedWidth && constraints.hasBoundedHeight;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_active) return super.paint(context, offset);
    _transform.layer = context.pushTransform(
      needsCompositing,
      offset,
      _m,
      super.paint,
      oldLayer: _transform.layer,
    );
  }

  final _transform = LayerHandle<TransformLayer>();

  @override
  void dispose() {
    _transform.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!_active) return super.hitTestChildren(result, position: position);
    return result.addWithPaintTransform(
      transform: _m,
      position: position,
      hitTest: (r, p) => child!.hitTest(r, position: p),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_active) transform.multiply(_m);
  }
}
