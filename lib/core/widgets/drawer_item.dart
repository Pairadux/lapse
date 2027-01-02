import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// An entry of the app drawer, lit up like those of the Settings sidebar. Its
/// icon stands right below the button that opens the drawer.
class DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const DrawerItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
    child: TextButton(
      onPressed: onTap,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: Spacing.sm),
        ),
        minimumSize: const WidgetStatePropertyAll(
          Size.fromHeight(Spacing.buttonHeight),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
          ),
        ),
        overlayColor: WidgetStatePropertyAll(
          AppColors.primary.withValues(alpha: .12),
        ),
        iconSize: const WidgetStatePropertyAll(Spacing.iconSize),
        iconColor: const WidgetStateProperty.fromMap({
          WidgetState.hovered: AppColors.primaryLight,
          WidgetState.focused: AppColors.primaryLight,
          WidgetState.any: AppColors.textSecondary,
        }),
        foregroundColor: const WidgetStatePropertyAll(AppColors.textPrimary),
        textStyle: WidgetStatePropertyAll(
          Theme.of(context).textTheme.titleMedium,
        ),
      ),
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: Spacing.lg),
          Expanded(child: Text(label)),
        ],
      ),
    ),
  );
}
