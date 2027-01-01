import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:material_ui/material_ui.dart';

/// Starts studying, so it's filled with the study gradient.
class StudyButton extends StatelessWidget {
  /// The shape, for buttons that take this one's place. The same size on every
  /// platform, though desktop buttons are lower elsewhere.
  static final pill = ButtonStyle(
    visualDensity: VisualDensity.standard,
    shape: const WidgetStatePropertyAll(StadiumBorder()),
    minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: Spacing.xl, vertical: Spacing.sm),
    ),
  );

  /// Null disables the button.
  final VoidCallback? onPressed;

  const StudyButton({super.key, required this.onPressed});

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
    ).merge(pill),
    icon: const Icon(Icons.play_arrow, size: 18),
    label: const Text('Study', style: TextStyle(fontWeight: FontWeight.w600)),
  );

  /// As on Material's own filled buttons.
  static double _highlight(Set<WidgetState> states) {
    if (states.contains(WidgetState.pressed)) return .1;
    if (states.contains(WidgetState.hovered)) return .08;
    return states.contains(WidgetState.focused) ? .1 : 0;
  }
}
