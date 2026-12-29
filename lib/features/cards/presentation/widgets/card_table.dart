import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/striped_row.dart';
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

  const CardTableHeader({super.key, required this.selecting});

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
        due: Text('Due', style: style),
        end: selecting ? const SizedBox(width: CardTableRow._endSize) : null,
      ),
    );
  }
}

/// A card in a deck's table: its front, its back, and when it comes up next.
class CardTableRow extends StatelessWidget {
  static const _padding = EdgeInsets.symmetric(
    horizontal: Spacing.md,
    vertical: Spacing.md,
  );
  static const _endSize = 20.0;

  final Flashcard card;

  /// The row's place in the table.
  final int index;

  /// Null while no cards are being selected.
  final bool? selected;
  final VoidCallback onTap;

  const CardTableRow({
    super.key,
    required this.card,
    required this.index,
    required this.selected,
    required this.onTap,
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
            due: _buildDue(textTheme.bodySmall),
            end: selected == null
                ? null
                : CardRowEnd(selected: selected, size: _endSize),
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
  /// The due column's width in a narrow window: what its text needs.
  static const _narrowDueWidth = 68.0;

  final Widget front;
  final Widget back;
  final Widget due;
  final Widget? end;

  const _Columns({
    required this.front,
    required this.back,
    required this.due,
    required this.end,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(flex: 3, child: front),
        const SizedBox(width: Spacing.md),
        Expanded(flex: 4, child: back),
        const SizedBox(width: Spacing.md),
        if (isWideWindow(context))
          Expanded(child: due)
        else
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(_narrowDueWidth),
            child: due,
          ),
        if (end case final end?) ...[const SizedBox(width: Spacing.sm), end],
      ],
    );
  }
}
