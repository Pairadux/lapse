import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [child] with the largest text that keeps it within [maxHeight].
///
/// Tries [maxFontSize] first, then one pixel less at a time down to
/// [minFontSize]. If even that is too tall, the child is left taller than
/// [maxHeight], for a scroll view to handle. Each size is a cap, not a scale:
/// text that is already smaller, such as code, stays as it is. The device's own
/// text size setting applies on top.
///
/// Smaller text wraps differently, so the only way to know what fits is to lay
/// it out. This does so while it is laid out itself, so no frame ever shows a
/// size that was only tried.
class ShrinkTextToFit extends AbstractLayoutBuilder<double> {
  final double maxHeight;
  final double maxFontSize;
  final double minFontSize;
  final Widget child;

  const ShrinkTextToFit({
    super.key,
    required this.maxHeight,
    required this.maxFontSize,
    required this.minFontSize,
    required this.child,
  });

  @override
  Widget Function(BuildContext context, double fontSize) get builder =>
      (context, fontSize) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: _CappedTextScaler(
              mediaQuery.textScaler,
              cap: fontSize,
              normalFontSize: maxFontSize,
            ),
          ),
          child: child,
        );
      };

  @override
  RenderAbstractLayoutBuilderMixin<double, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderShrinkTextToFit(maxHeight, maxFontSize, minFontSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderShrinkTextToFit).update(
        maxHeight,
        maxFontSize,
        minFontSize,
      );
}

class _RenderShrinkTextToFit extends RenderProxyBox
    with
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<double, RenderBox> {
  _RenderShrinkTextToFit(this._maxHeight, this._maxFontSize, this._minFontSize)
    : _fontSize = _maxFontSize;

  double _maxHeight;
  double _maxFontSize;
  double _minFontSize;

  /// The size being tried, or the chosen one once laid out.
  double _fontSize;

  void update(double maxHeight, double maxFontSize, double minFontSize) {
    if (maxHeight == _maxHeight &&
        maxFontSize == _maxFontSize &&
        minFontSize == _minFontSize) {
      return;
    }
    _maxHeight = maxHeight;
    _maxFontSize = maxFontSize;
    _minFontSize = minFontSize;
    markNeedsLayout();
  }

  @override
  double get layoutInfo => _fontSize;

  @override
  void performLayout() {
    _fontSize = _maxFontSize;
    _layOutChild();
    while (child!.size.height > _maxHeight && _fontSize > _minFontSize) {
      _fontSize = math.max(_fontSize - 1, _minFontSize);
      _layOutChild();
    }
    size = child!.size;
  }

  void _layOutChild() {
    runLayoutCallback();
    child!.layout(constraints, parentUsesSize: true);
  }

  // The child is only built during layout, so nothing can be known before it.
  @override
  Size computeDryLayout(BoxConstraints constraints) {
    assert(
      debugCannotComputeDryLayout(
        reason: 'ShrinkTextToFit builds its child during layout.',
      ),
    );
    return Size.zero;
  }
}

/// Applies [base], the device's text size setting, to text of at most [cap].
@immutable
class _CappedTextScaler extends TextScaler {
  final TextScaler base;
  final double cap;
  final double normalFontSize;

  const _CappedTextScaler(
    this.base, {
    required this.cap,
    required this.normalFontSize,
  });

  @override
  double scale(double fontSize) => base.scale(math.min(fontSize, cap));

  /// Must differ between caps: [MediaQueryData] compares this instead of the
  /// scaler, so text wouldn't be rebuilt for the next size otherwise.
  @override
  double get textScaleFactor => scale(normalFontSize) / normalFontSize;

  @override
  bool operator ==(Object other) =>
      other is _CappedTextScaler &&
      other.base == base &&
      other.cap == cap &&
      other.normalFontSize == normalFontSize;

  @override
  int get hashCode => Object.hash(base, cap, normalFontSize);
}
