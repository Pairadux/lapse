import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [child] with the largest text that keeps it within [maxHeight].
///
/// Sizes go from [maxFontSize] down to [minFontSize], a pixel at a time. If even
/// the smallest is too tall, the child is left taller than
/// [maxHeight], for a scroll view to handle.
///
/// A size above [normalFontSize] enlarges all of the text in proportion. One
/// below it is a cap, not a scale: text that is already smaller, such as code,
/// stays as it is. The device's own text size setting applies on top.
///
/// Smaller text wraps differently, so the only way to know what fits is to lay
/// it out. This does so while it is laid out itself, so no frame ever shows a
/// size that was only tried.
class ShrinkTextToFit extends AbstractLayoutBuilder<double> {
  final double maxHeight;
  final double maxFontSize;
  final double minFontSize;

  /// The font size [child] gives its main text.
  final double normalFontSize;

  final Widget child;

  const ShrinkTextToFit({
    super.key,
    required this.maxHeight,
    required this.maxFontSize,
    required this.minFontSize,
    required this.normalFontSize,
    required this.child,
  });

  @override
  Widget Function(BuildContext context, double fontSize) get builder =>
      (context, fontSize) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: _FittedTextScaler(
              mediaQuery.textScaler,
              size: fontSize,
              normalSize: normalFontSize,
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
    if (!_fitsAt(_maxFontSize)) {
      // Halves the range each time, since every size costs a full layout.
      var tooLarge = 0;
      var smallest = (_maxFontSize - _minFontSize).ceil();
      while (smallest - tooLarge > 1) {
        final middle = (tooLarge + smallest) ~/ 2;
        if (_fitsAt(_maxFontSize - middle)) {
          smallest = middle;
        } else {
          tooLarge = middle;
        }
      }
      final chosen = math.max(_maxFontSize - smallest, _minFontSize);
      if (chosen != _fontSize) _fitsAt(chosen);
    }
    size = child!.size;
  }

  /// Lays the child out at [fontSize], and returns whether it's short enough.
  bool _fitsAt(double fontSize) {
    _fontSize = fontSize;
    runLayoutCallback();
    child!.layout(constraints, parentUsesSize: true);
    return child!.size.height <= _maxHeight;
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

/// Draws text of [normalSize] at [size], then applies [base], the device's text
/// size setting. See [ShrinkTextToFit] for what happens to other text.
@immutable
class _FittedTextScaler extends TextScaler {
  final TextScaler base;
  final double size;
  final double normalSize;

  const _FittedTextScaler(
    this.base, {
    required this.size,
    required this.normalSize,
  });

  @override
  double scale(double fontSize) => base.scale(
    size > normalSize ? fontSize * size / normalSize : math.min(fontSize, size),
  );

  /// Must differ between sizes: [MediaQueryData] compares this instead of the
  /// scaler, so text wouldn't be rebuilt for the next size otherwise.
  @override
  double get textScaleFactor => scale(normalSize) / normalSize;

  @override
  bool operator ==(Object other) =>
      other is _FittedTextScaler &&
      other.base == base &&
      other.size == size &&
      other.normalSize == normalSize;

  @override
  int get hashCode => Object.hash(base, size, normalSize);
}
