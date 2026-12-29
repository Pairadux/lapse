import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/striped_row.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/due_label.dart';
import 'package:lapse/features/cards/domain/due_rule.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/widgets/card_row_end.dart';
import 'package:material_ui/material_ui.dart';

/// The names of the columns, above a list of [CardTableRow]s.
class CardTableHeader extends StatelessWidget {
  /// Whether the rows below can be ticked.
  final bool selecting;

  /// Whether the rows below have a [CardTableRow.deckPath].
  final bool showDeck;

  const CardTableHeader({
    super.key,
    required this.selecting,
    this.showDeck = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    return Padding(
      padding:
          _margin(context) +
          CardTableRow._padding.copyWith(top: Spacing.sm, bottom: Spacing.xs),
      child: _Columns(
        front: Text('Front', style: style),
        back: Text('Back', style: style),
        origin: showDeck
            ? (
                deck: Text('Deck', style: style),
                tags: Text('Tags', style: style),
              )
            : null,
        due: Text('Due', style: style),
        end: selecting ? const SizedBox(width: CardTableRow._endSize) : null,
      ),
    );
  }
}

/// A card in a table: its front, its back, and when it comes up next. With a
/// [deckPath], also its deck and its tags, if the window has room for them.
class CardTableRow extends StatelessWidget {
  static const _padding = EdgeInsets.symmetric(
    horizontal: Spacing.md,
    vertical: Spacing.md,
  );
  static const _endSize = 20.0;

  final Flashcard card;

  /// The row's place in the table.
  final int index;

  /// Where the card's deck sits, for a table of cards from several decks.
  final String? deckPath;

  /// Null while no cards are being selected.
  final bool? selected;
  final VoidCallback onTap;

  const CardTableRow({
    super.key,
    required this.card,
    required this.index,
    required this.selected,
    required this.onTap,
    this.deckPath,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: _margin(context),
      child: Semantics(
        selected: selected,
        child: StripedRow(
          index: index,
          color: selected ?? false ? CardRowEnd.selectedColor : null,
          padding: _padding,
          onTap: onTap,
          child: _Columns(
            front: _text(withoutFurigana(card.front), textTheme.bodyLarge),
            back: _text(
              withoutFurigana(card.back),
              textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            origin: switch (deckPath) {
              null => null,
              final path => (
                deck: _text(path, textTheme.bodySmall),
                tags: _text(CardTags.join(card.tags), textTheme.bodySmall),
              ),
            },
            due: _buildDue(textTheme.bodySmall),
            end: switch (selected) {
              null => null,
              final selected => CardRowEnd(selected: selected, size: _endSize),
            },
          ),
        ),
      ),
    );
  }

  Widget _text(String text, TextStyle? style) =>
      Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);

  Widget _buildDue(TextStyle? style) {
    final now = DateTime.now();
    final color = card.cardState == CardState.newCard
        ? AppColors.primaryLight
        : DueRule(now).isDue(card)
        ? AppColors.error
        : null;
    return _text(
      dueLabel(card, now: now),
      color == null
          ? style
          : style?.copyWith(color: color, fontWeight: FontWeight.w600),
    );
  }
}

/// Beside the table. In a wide window it lines up with the page around it, and
/// a narrow one gives up some of it for the text.
EdgeInsets _margin(BuildContext context) => EdgeInsets.symmetric(
  horizontal: isWideWindow(context) ? Spacing.lg : Spacing.sm,
);

/// Lines up the header and the rows.
class _Columns extends StatelessWidget {
  /// The narrowest window with room for a card's deck and tags.
  static const _minWidthForOrigin = 900.0;

  /// The due column's width where space is short: what its text needs.
  static const _dueWidth = 68.0;

  final Widget front;
  final Widget back;

  /// Left out where there's no room for it.
  final ({Widget deck, Widget tags})? origin;
  final Widget due;
  final Widget? end;

  const _Columns({
    required this.front,
    required this.back,
    required this.origin,
    required this.due,
    required this.end,
  });

  @override
  Widget build(BuildContext context) {
    final origin = isWindowAtLeast(context, _minWidthForOrigin)
        ? this.origin
        : null;
    const gap = SizedBox(width: Spacing.md);
    return Row(
      children: [
        Expanded(flex: 3, child: front),
        gap,
        Expanded(flex: 4, child: back),
        gap,
        if (origin != null) ...[
          Expanded(flex: 2, child: origin.deck),
          gap,
          Expanded(flex: 2, child: origin.tags),
          gap,
        ],
        if (origin == null && isWideWindow(context))
          Expanded(child: due)
        else
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(_dueWidth),
            child: due,
          ),
        if (end case final end?) ...[const SizedBox(width: Spacing.sm), end],
      ],
    );
  }
}
