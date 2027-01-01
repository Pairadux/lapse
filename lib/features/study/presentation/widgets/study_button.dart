import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/gradient_button.dart';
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
  Widget build(BuildContext context) => GradientButton(
    onPressed: onPressed,
    style: pill,
    icon: const Icon(Icons.play_arrow, size: 18),
    label: const Text('Study'),
  );
}
