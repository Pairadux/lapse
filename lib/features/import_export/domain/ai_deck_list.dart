import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_paths.dart';

/// How long an [AiDeckList] may get, going by a rough count of tokens.
enum AiListLength {
  /// Fits any chat app. The smallest limit of the common ones is ChatGPT's free
  /// plan, with about 12 pages in one message (December 2026), and the AI
  /// instructions may be in there too.
  short(6000),

  /// For paid plans: half of what Claude's hold, leaving room for the chat.
  long(100000);

  final int maxTokens;

  const AiListLength(this.maxTokens);
}

/// The user's decks and cards as plain text, for an AI that writes new cards
/// to use the same decks and not repeat what's there.
///
/// A list that's too long is cut back in steps: first the tags and the backs
/// go, then the oldest cards. The text says what's missing, so the
/// AI doesn't take it for everything. Every deck is always named.
class AiDeckList {
  final String text;

  /// The cards in the chosen decks.
  final int cardCount;

  /// How many of them are in the text, the newest ones.
  final int listedCount;

  /// Whether the text has the backs too, or only the fronts.
  final bool hasBacks;

  /// How long the text is, by the same rough count as [AiListLength].
  int get tokens => (_sizeOf(text) / _tokenSize).ceil();

  const AiDeckList._({
    required this.text,
    required this.cardCount,
    required this.listedCount,
    required this.hasBacks,
  });

  /// Lists the decks in [deckIds] with their own cards. [decks] is every deck,
  /// for the full paths, and [cards] may hold cards of others. The text can go
  /// a few characters over [maxTokens].
  factory AiDeckList({
    required List<Deck> decks,
    required Set<String> deckIds,
    required List<Flashcard> cards,
    required int maxTokens,
  }) {
    final chosenDecks = [
      for (final entry in deckTree(decks))
        if (deckIds.contains(entry.deck.deckId))
          (id: entry.deck.deckId, path: entry.path),
    ];
    final chosenCards = [
      for (final card in cards)
        if (deckIds.contains(card.deckId)) card,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    AiDeckList build(List<Flashcard> listed, {required bool withBacks}) =>
        AiDeckList._(
          text: _write(chosenDecks, chosenCards, listed, withBacks: withBacks),
          cardCount: chosenCards.length,
          listedCount: listed.length,
          hasBacks: withBacks,
        );

    final full = build(chosenCards, withBacks: true);
    final maxSize = maxTokens * _tokenSize;
    if (_sizeOf(full.text) <= maxSize) return full;

    var room = maxSize - _sizeOf(build(const [], withBacks: false).text);
    final listed = chosenCards.takeWhile((card) {
      room -= _sizeOf(_line(card, withBack: false)) + 1;
      return room >= 0;
    }).toList();
    return build(listed, withBacks: false);
  }

  /// [listed] are those of [cards] to write out, both newest first.
  static String _write(
    List<({String id, String path})> decks,
    List<Flashcard> cards,
    List<Flashcard> listed, {
    required bool withBacks,
  }) {
    final cutShort = listed.length < cards.length;
    final counts = <String, int>{};
    for (final card in cards) {
      counts.update(card.deckId, (count) => count + 1, ifAbsent: () => 1);
    }
    final lines = <String, List<String>>{};
    for (final card in listed.reversed) {
      (lines[card.deckId] ??= []).add(_line(card, withBack: withBacks));
    }
    final tags = CardTags.tidy([
      if (withBacks)
        for (final card in cards) ...card.tags,
    ])..sort();

    return [
      'These decks and cards are already in Lapse.',
      '- Write deck paths in full, exactly as they are here. Add a new deck '
          'only if none of these fits.',
      "- Don't write cards that repeat these.",
      if (cutShort)
        '- To keep this short, it has only the fronts, and only the newest '
            '${listed.length} of ${countLabel(cards.length, 'card')}.'
      else if (!withBacks)
        '- To keep this short, it has only the fronts.',
      if (tags.isNotEmpty) ...['', 'Tags in use: ${CardTags.join(tags)}'],
      for (final (:id, :path) in decks) ...[
        '',
        if (cutShort)
          '## $path (${countLabel(counts[id] ?? 0, 'card')}, '
              '${lines[id]?.length ?? 0} listed)'
        else
          '## $path (${countLabel(counts[id] ?? 0, 'card')})',
        ...?lines[id],
      ],
    ].join('\n');
  }

  static String _line(Flashcard card, {required bool withBack}) => withBack
      ? '- ${_oneLine(card.front)} → ${_oneLine(card.back)}'
      : '- ${_oneLine(card.front)}';

  static String _oneLine(String text) =>
      text.trim().replaceAll(RegExp(r'\s*\n\s*'), ' / ');

  static const _tokenSize = 4;

  /// Roughly how long an AI finds [text], in quarters of a token: English
  /// takes about four characters to a token, Japanese about one.
  static int _sizeOf(String text) =>
      text.runes.fold(0, (size, rune) => size + (rune < 0x80 ? 1 : _tokenSize));
}
