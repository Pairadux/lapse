import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';

/// Finds cards with the typed text on either side, ignoring case and furigana.
class CardSearch {
  final String _query;

  CardSearch(String query) : _query = _searchable(query);

  bool matches(Flashcard card) =>
      _searchable(card.front).contains(_query) ||
      _searchable(card.back).contains(_query);

  static String _searchable(String text) => withoutFurigana(text).toLowerCase();
}
