import 'package:material_ui/material_ui.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/widgets/card_row_end.dart';

class CardListItem extends StatelessWidget {
  final Flashcard card;
  final VoidCallback onTap;

  /// Null while no cards are being selected.
  final bool? selected;

  const CardListItem({
    super.key,
    required this.card,
    required this.onTap,
    this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final (String, Color)? badge = card.cardState == CardState.newCard
        ? ('New', AppColors.primary)
        : DueRule(DateTime.now()).isDue(card)
        ? ('Due', AppColors.error)
        : null;

    return ListTile(
      onTap: onTap,
      selected: selected ?? false,
      selectedTileColor: CardRowEnd.selectedColor,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.md,
        vertical: Spacing.sm,
      ),
      title: Text(
        withoutFurigana(card.front),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            withoutFurigana(card.back),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (card.tags.isNotEmpty)
            Text(
              CardTags.join(card.tags),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge case (final label, final color)) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(Spacing.radiusXs),
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textOnPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: Spacing.sm),
          ],
          CardRowEnd(selected: selected),
        ],
      ),
    );
  }
}
