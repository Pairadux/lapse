import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:material_ui/material_ui.dart';

/// The kinds of cards there will be.
enum _CardType {
  basic(Icons.style, 'Basic', 'A front and a back'),
  cloze(Icons.short_text, 'Cloze', 'A sentence with blanks to fill in'),
  bothWays(Icons.swap_horiz, 'Both ways', 'Asked from either side'),
  image(Icons.image, 'Image', 'A picture on the card');

  final IconData icon;
  final String label;
  final String description;

  const _CardType(this.icon, this.label, this.description);
}

/// Shows which kinds of cards are coming. A placeholder: only basic ones exist,
/// so nothing else can be picked, and nothing is stored.
class CardTypeButton extends StatelessWidget {
  static const _current = _CardType.basic;

  const CardTypeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PopupMenuButton<_CardType>(
      tooltip: 'Card type: ${_current.label}',
      position: PopupMenuPosition.under,
      // Fits the longest description on one line.
      constraints: const BoxConstraints.tightFor(width: 320),
      borderRadius: BorderRadius.circular(Spacing.radiusMd),
      itemBuilder: (context) => [
        for (final type in _CardType.values)
          PopupMenuItem(
            value: type,
            enabled: type == _current,
            child: ListTile(
              enabled: type == _current,
              contentPadding: EdgeInsets.zero,
              leading: Icon(type.icon),
              title: Text(type.label),
              subtitle: Text(type.description),
              trailing: type == _current
                  ? const Icon(Icons.check, color: AppColors.primaryLight)
                  : Text('Later', style: textTheme.labelMedium),
            ),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: Spacing.md, right: Spacing.xs),
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_current.icon, color: AppColors.primaryLight),
            if (isWideWindow(context)) ...[
              const SizedBox(width: Spacing.sm),
              Text(_current.label, style: textTheme.labelLarge),
            ],
            const Icon(Icons.arrow_drop_down, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
