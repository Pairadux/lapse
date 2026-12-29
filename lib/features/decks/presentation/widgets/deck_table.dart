import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/day_label.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/core/widgets/striped_row.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/widgets/due_badge.dart';
import 'package:material_ui/material_ui.dart';

const _margin = EdgeInsets.symmetric(horizontal: Spacing.lg);

/// The names of the columns, above a list of [DeckTableRow]s.
class DeckTableHeader extends StatelessWidget {
  const DeckTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    return Padding(
      padding:
          _margin +
          const EdgeInsets.fromLTRB(
            Spacing.md,
            Spacing.lg,
            Spacing.md,
            Spacing.xs,
          ),
      child: _Columns(
        name: Text('Deck', style: style),
        started: Text('Cards started', style: style),
        toStudy: Text('To study', style: style),
        nextReview: Text('Next review', style: style),
        end: const SizedBox(width: Spacing.iconSize),
      ),
    );
  }
}

/// A deck in the home screen's table, for windows too wide for a `DeckCard`:
/// how far it has come, what there is to study, and when it comes up next.
class DeckTableRow extends StatelessWidget {
  final DeckWithCounts deck;
  final int index;
  final VoidCallback onTap;

  const DeckTableRow({
    super.key,
    required this.deck,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: _margin,
      child: StripedRow(
        index: index,
        padding: const EdgeInsets.all(Spacing.md),
        onTap: onTap,
        child: _Columns(
          name: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(Spacing.radiusMd),
                ),
                child: const Icon(
                  Icons.style,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: Spacing.lg),
              Expanded(
                child: Text(
                  deck.deck.deckName,
                  style: textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          started: _buildStarted(textTheme.bodySmall),
          toStudy: deck.dueCount + deck.newCount == 0
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.centerLeft,
                  child: DueBadge(
                    dueCount: deck.dueCount,
                    newCount: deck.newCount,
                  ),
                ),
          nextReview: Text(_nextReview, style: textTheme.bodySmall),
          end: const Icon(Icons.chevron_right, color: AppColors.textTertiary),
        ),
      ),
    );
  }

  Widget _buildStarted(TextStyle? style) {
    if (deck.cardCount == 0) return Text('No cards', style: style);
    return Row(
      children: [
        Expanded(
          child: LinearProgressIndicator(
            value: deck.startedCount / deck.cardCount,
            minHeight: 6,
            borderRadius: BorderRadius.circular(Spacing.radiusXs),
            color: AppColors.primary,
            backgroundColor: AppColors.surfaceBright,
          ),
        ),
        const SizedBox(width: Spacing.md),
        SizedBox(
          width: 88,
          child: Text(
            '${deck.startedCount} of ${deck.cardCount}',
            style: style,
          ),
        ),
      ],
    );
  }

  String get _nextReview => switch (deck.nextDue) {
    final due? => dayLabel(
      StudyDay.of(due),
      today: StudyDay.of(DateTime.now()),
    ),
    null => '–',
  };
}

/// Lines up the header and the rows.
class _Columns extends StatelessWidget {
  final Widget name;
  final Widget started;
  final Widget toStudy;
  final Widget nextReview;
  final Widget end;

  const _Columns({
    required this.name,
    required this.started,
    required this.toStudy,
    required this.nextReview,
    required this.end,
  });

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale;
    // The last two are as wide as their text needs at least, and grow with the
    // window.
    final spare = MediaQuery.sizeOf(context).width / 20;
    return Row(
      children: [
        Expanded(flex: 5, child: name),
        const SizedBox(width: Spacing.lg),
        Expanded(flex: 5, child: started),
        const SizedBox(width: Spacing.lg),
        SizedBox(width: scale(130) + spare, child: toStudy),
        SizedBox(width: scale(70) + spare, child: nextReview),
        end,
      ],
    );
  }
}
