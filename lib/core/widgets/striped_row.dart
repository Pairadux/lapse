import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// A table row that can be tapped. Every other one has a background, so the eye
/// can follow it across a wide window.
class StripedRow extends StatelessWidget {
  /// The row's place in the table.
  final int index;

  /// Replaces the usual background, for a row that's selected.
  final Color? color;
  final EdgeInsets padding;
  final VoidCallback onTap;
  final Widget child;

  const StripedRow({
    super.key,
    required this.index,
    required this.padding,
    required this.onTap,
    required this.child,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(Spacing.radiusSm);
    return Material(
      color: color ?? (index.isEven ? AppColors.surface : Colors.transparent),
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
