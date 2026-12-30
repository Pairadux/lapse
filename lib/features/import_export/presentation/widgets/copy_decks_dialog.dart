import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_paths.dart';
import 'package:lapse/features/import_export/domain/ai_deck_list.dart';
import 'package:lapse/features/import_export/presentation/providers/ai_list_length_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Asks which decks to copy as text for an AI, all of them to start with, and
/// says how much of them fits.
class CopyDecksDialog extends ConsumerStatefulWidget {
  final List<Deck> decks;
  final List<Flashcard> cards;

  const CopyDecksDialog({super.key, required this.decks, required this.cards});

  /// The text to copy, or null if it was cancelled.
  static Future<String?> show({
    required BuildContext context,
    required List<Deck> decks,
    required List<Flashcard> cards,
  }) => showDialog<String>(
    context: context,
    builder: (context) => CopyDecksDialog(decks: decks, cards: cards),
  );

  @override
  ConsumerState<CopyDecksDialog> createState() => _CopyDecksDialogState();
}

class _CopyDecksDialogState extends ConsumerState<CopyDecksDialog> {
  /// The lowest window where the options stay in view as the decks scroll.
  static const _minHeightForOptions = 480.0;

  late final _tree = deckTree(widget.decks);
  late final _allIds = {for (final deck in widget.decks) deck.deckId};
  late final _cardCounts = _countCards();
  late Set<String> _ticked = _allIds;

  Map<String, int> _countCards() {
    final counts = <String, int>{};
    for (final card in widget.cards) {
      counts.update(card.deckId, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  void _tick(Set<String> deckIds) => setState(() => _ticked = deckIds);

  /// A deck takes its sub-decks along; they can still be changed one by one.
  void _toggle(Deck deck) {
    final decks = deckWithDescendants(deck.deckId, widget.decks);
    _tick(
      _ticked.contains(deck.deckId)
          ? _ticked.difference(decks)
          : _ticked.union(decks),
    );
  }

  @override
  Widget build(BuildContext context) {
    final length =
        ref.watch(aiListLengthProvider).value ??
        AiListLengthNotifier.defaultLength;
    final list = AiDeckList(
      decks: widget.decks,
      deckIds: _ticked,
      cards: widget.cards,
      maxTokens: length.maxTokens,
    );
    final options = [
      const Divider(),
      SwitchListTile(
        value: length == AiListLength.long,
        onChanged: (long) => ref
            .read(aiListLengthProvider.notifier)
            .choose(long ? AiListLength.long : AiListLength.short),
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          'Longer list, for paid AI plans',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      Text(_summaryOf(list), style: Theme.of(context).textTheme.bodySmall),
    ];
    // A phone on its side has no room for them below the decks.
    final keepInView =
        MediaQuery.sizeOf(context).height >=
        MediaQuery.textScalerOf(context).scale(_minHeightForOptions);
    return AlertDialog(
      title: const Text('Copy my decks'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  const Text(
                    'As text, so an AI uses your decks and does not repeat '
                    'your cards.',
                  ),
                  const SizedBox(height: Spacing.sm),
                  _buildAllDecks(),
                  for (final (:deck, path: _, :depth) in _tree)
                    _buildDeck(deck, depth + 1),
                  if (!keepInView) ...options,
                ],
              ),
            ),
            if (keepInView) ...options,
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _ticked.isEmpty
              ? null
              : () => Navigator.of(context).pop(list.text),
          child: const Text('Copy'),
        ),
      ],
    );
  }

  Widget _buildAllDecks() {
    final all = _ticked.length == _allIds.length;
    return _buildRow(
      name: 'All decks',
      cardCount: widget.cards.length,
      depth: 0,
      ticked: all ? true : (_ticked.isEmpty ? false : null),
      onTap: () => _tick(all ? const {} : _allIds),
    );
  }

  Widget _buildDeck(Deck deck, int depth) => _buildRow(
    name: deck.deckName,
    cardCount: _cardCounts[deck.deckId] ?? 0,
    depth: depth,
    ticked: _ticked.contains(deck.deckId),
    onTap: () => _toggle(deck),
  );

  /// [ticked] is null for some of them.
  Widget _buildRow({
    required String name,
    required int cardCount,
    required int depth,
    required bool? ticked,
    required VoidCallback onTap,
  }) => CheckboxListTile(
    value: ticked,
    tristate: ticked == null,
    onChanged: (_) => onTap(),
    controlAffinity: ListTileControlAffinity.leading,
    dense: true,
    horizontalTitleGap: Spacing.xs,
    contentPadding: EdgeInsets.only(left: Spacing.lg * depth),
    title: Text(
      name,
      style: Theme.of(context).textTheme.bodyMedium,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    secondary: Text(
      countLabel(cardCount, 'card'),
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
    ),
  );

  String _summaryOf(AiDeckList list) {
    if (_ticked.isEmpty) return 'Tick the decks to copy.';
    final cards = countLabel(list.cardCount, 'card');
    final content = list.listedCount < list.cardCount
        ? 'Too long for everything: only the fronts of the newest '
              '${list.listedCount} of $cards. Tick fewer decks to fit more.'
        : list.hasBacks
        ? '$cards, front and back.'
        : '$cards. Too long for the backs, so only the fronts.';
    return '$content About ${list.tokens} tokens.';
  }
}
