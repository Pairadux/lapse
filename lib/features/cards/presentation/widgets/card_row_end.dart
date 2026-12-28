import 'package:lapse/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// The icon at the end of a card's row: an arrow, or whether the card is ticked
/// while cards are being selected.
class CardRowEnd extends StatelessWidget {
  /// Behind the row of a ticked card.
  static final selectedColor = AppColors.primary.withValues(alpha: 0.12);

  /// Null while no cards are being selected.
  final bool? selected;
  final double? size;

  const CardRowEnd({super.key, required this.selected, this.size});

  @override
  Widget build(BuildContext context) => Icon(
    switch (selected) {
      null => Icons.chevron_right,
      true => Icons.check_circle,
      false => Icons.circle_outlined,
    },
    size: size,
    color: selected ?? false ? AppColors.primary : AppColors.textTertiary,
  );
}
