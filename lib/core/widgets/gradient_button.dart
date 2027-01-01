import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:material_ui/material_ui.dart';

/// A button filled with the study gradient.
class GradientButton extends StatelessWidget {
  /// Null disables the button, which also takes its gradient away.
  final VoidCallback? onPressed;

  /// Its shape and size. Its colors stay the same.
  final ButtonStyle? style;
  final Widget? icon;
  final Widget label;

  const GradientButton({
    super.key,
    required this.onPressed,
    this.style,
    this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    clipBehavior: Clip.antiAlias,
    style: FilledButton.styleFrom(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.textOnPrimary,
      backgroundBuilder: (_, states, child) =>
          states.contains(WidgetState.disabled)
          ? child!
          : GradientBox(
              gradient: AppGradients.study,
              // The gradient covers what the button itself would show here.
              child: ColoredBox(
                color: Colors.white.withValues(alpha: _highlight(states)),
                child: child,
              ),
            ),
    ).merge(style),
    icon: icon,
    label: DefaultTextStyle.merge(
      style: const TextStyle(fontWeight: FontWeight.w600),
      child: label,
    ),
  );

  /// As on Material's own filled buttons.
  static double _highlight(Set<WidgetState> states) {
    if (states.contains(WidgetState.pressed)) return .1;
    if (states.contains(WidgetState.hovered)) return .08;
    return states.contains(WidgetState.focused) ? .1 : 0;
  }
}
