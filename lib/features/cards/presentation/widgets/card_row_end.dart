import 'package:lapse/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The icon at the end of a card's row while cards are being selected: whether
/// this one is ticked.
class CardRowEnd extends StatelessWidget {
  /// Behind the row of a ticked card.
  static final selectedColor = AppColors.primary.withValues(alpha: 0.12);

  final bool selected;
  final double size;

  const CardRowEnd({super.key, required this.selected, required this.size});

  @override
  Widget build(BuildContext context) => Icon(
    selected ? Icons.check_circle : Icons.circle_outlined,
    size: size,
    color: selected ? AppColors.primary : AppColors.textTertiary,
  );
}
