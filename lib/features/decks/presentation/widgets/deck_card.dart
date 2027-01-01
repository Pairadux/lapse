import 'package:material_ui/material_ui.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/features/decks/presentation/widgets/due_badge.dart';

class DeckCard extends StatelessWidget {
  final DeckWithCounts deck;
  final VoidCallback onTap;

  const DeckCard({super.key, required this.deck, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: Spacing.cardMarginH,
        vertical: Spacing.cardMarginV,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.cardPadding),
          child: Row(
            children: [
              _buildIcon(),
              const SizedBox(width: Spacing.lg),
              Expanded(child: _buildContent(context)),
              if (deck.dueCount > 0 || deck.newCount > 0)
                DueBadge(dueCount: deck.dueCount, newCount: deck.newCount),
              const SizedBox(width: Spacing.sm),
              const Icon(Icons.chevron_right, color: AppColors.textTertiary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIcon() {
    return Container(
      width: Spacing.iconContainerSize,
      height: Spacing.iconContainerSize,
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
      ),
      child: const Icon(
        Icons.style,
        color: AppColors.textSecondary,
        size: Spacing.iconSize,
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          deck.deck.deckName,
          style: Theme.of(context).textTheme.titleMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          countLabel(deck.cardCount, 'card'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
