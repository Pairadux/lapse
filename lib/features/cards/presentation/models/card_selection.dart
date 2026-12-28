import 'package:lapse/features/cards/domain/flashcard.dart';

/// The cards ticked in a list, to move or delete together.
///
/// Goes by card id, so a card stays ticked when the list reloads with a newer
/// copy of it, or no longer shows it.
class CardSelection {
  final Map<String, Flashcard> _cards;

  const CardSelection([this._cards = const {}]);

  /// Whether cards are being selected. Unticking the last one ends it.
  bool get isActive => _cards.isNotEmpty;

  int get length => _cards.length;

  List<Flashcard> get cards => [..._cards.values];

  bool contains(Flashcard card) => _cards.containsKey(card.cardId);

  /// Whether [card] is ticked, or null while no cards are being selected.
  bool? stateOf(Flashcard card) => isActive ? contains(card) : null;

  CardSelection toggle(Flashcard card) => contains(card)
      ? CardSelection({..._cards}..remove(card.cardId))
      : addAll([card]);

  CardSelection addAll(Iterable<Flashcard> cards) =>
      CardSelection({..._cards, for (final card in cards) card.cardId: card});
}
