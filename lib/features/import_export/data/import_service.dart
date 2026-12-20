import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';

class DeckImportService {
  final DeckRepository _deckRepository;
  final CardRepository _cardRepository;
  final DatabaseHelper _dbHelper;

  DeckImportService(
    this._deckRepository,
    this._cardRepository, {
    DatabaseHelper? dbHelper,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Imports cards from a JSON or CSV file (see [parse]), optionally under
  /// [parentDeckId].
  ///
  /// When [parentDeckId] is null, decks are created from the root.
  /// When [skipDuplicates] is true, cards whose front text already
  /// exists in the target deck, or comes earlier in the file, are skipped.
  ///
  /// Entries the app couldn't save or sync are skipped before anything is
  /// created, and listed in the result's [ImportResult.skipped]. The
  /// rest are written in one transaction: if any write fails, nothing is
  /// saved.
  ///
  /// Throws [ImportException] if the file isn't UTF-8 text or isn't JSON
  /// that [parseJson] can read.
  Future<ImportResult> importFile(
    File file, {
    String? parentDeckId,
    bool skipDuplicates = false,
  }) async {
    final content = _decodeUtf8(await file.readAsBytes());
    final parsed = parse(content);
    final (:imported, :duplicates) = await _createCardsInDecks(
      parsed.cards,
      parentDeckId: parentDeckId,
      skipDuplicates: skipDuplicates,
    );
    return ImportResult(
      importedCount: imported,
      duplicateCount: duplicates,
      skipped: parsed.skipped,
    );
  }

  Future<({int imported, int duplicates})> _createCardsInDecks(
    List<CardData> cards, {
    String? parentDeckId,
    bool skipDuplicates = false,
  }) async {
    final Map<String, List<CardData>> cardsByDeck = {};
    for (final card in cards) {
      cardsByDeck.putIfAbsent(card.path, () => []).add(card);
    }

    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      var imported = 0;
      var duplicates = 0;
      for (final entry in cardsByDeck.entries) {
        final deck = await _deckRepository.getOrCreateByPath(
          entry.key,
          parentId: parentDeckId,
          txn: txn,
        );

        // Fronts already in the deck, plus each one imported, so a card
        // repeated in the file counts as a duplicate too.
        Set<String>? seenFronts;
        if (skipDuplicates) {
          final existing = await _cardRepository.getByDeckId(
            deck.deckId,
            txn: txn,
          );
          seenFronts = existing.map((c) => c.front).toSet();
        }

        for (final cardData in entry.value) {
          if (seenFronts != null && !seenFronts.add(cardData.front)) {
            duplicates++;
            continue;
          }
          final card = Flashcard.newCard(
            deckId: deck.deckId,
            front: cardData.front,
            back: cardData.back,
          );
          await _cardRepository.create(card, txn: txn);
          imported++;
        }
      }
      return (imported: imported, duplicates: duplicates);
    });
  }

  /// Parses [content] as JSON if it starts with an object, or with a list
  /// holding one, and as CSV otherwise.
  ///
  /// A bracket alone doesn't mean JSON: a CSV deck name may start with one,
  /// as in `[N5] Vocab`.
  ({List<CardData> cards, List<SkippedEntry> skipped}) parse(String content) =>
      _jsonStart.hasMatch(_withoutBom(content))
      ? parseJson(content)
      : parseCsv(content);

  static final _jsonStart = RegExp(r'^\s*(\{|\[\s*[{\]])');

  /// Parses `{"decks": [{"deck": path, "cards": [{"front": …, "back": …}]}]}`.
  ///
  /// Throws [ImportException] if [content] isn't valid JSON or lacks that top
  /// level. A deck or card with a missing or unknown field, a value that isn't
  /// text, or a problem [_problemWith] finds is returned in `skipped`, with
  /// decks and cards numbered from 1. Deck names and sides are trimmed, as in
  /// [parseCsv].
  ({List<CardData> cards, List<SkippedEntry> skipped}) parseJson(
    String content,
  ) {
    final text = _withoutBom(content);
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException catch (e) {
      throw ImportException("the JSON isn't valid (${_describe(e, text)})");
    }
    if (json is! Map<String, dynamic> || json['decks'] is! List) {
      throw const ImportException(
        'the JSON needs a "decks" list at the top level',
      );
    }
    final unknown = _unknownFieldsIn(json, const ['decks']);
    if (unknown != null) {
      throw ImportException('$unknown at the top level of the JSON');
    }

    final cards = <CardData>[];
    final skipped = <SkippedEntry>[];
    final decks = json['decks'] as List<dynamic>;
    for (var d = 0; d < decks.length; d++) {
      final deckLocation = 'Deck ${d + 1}';
      final deck = decks[d];
      final deckProblem = _objectProblem(deck, const ['deck', 'cards']);
      if (deckProblem != null) {
        skipped.add(SkippedEntry(deckLocation, deckProblem));
        continue;
      }
      deck as Map<String, dynamic>;
      final problem = _deckProblem(deck['deck'], deck['cards']);
      if (problem != null) {
        skipped.add(SkippedEntry(deckLocation, problem));
        continue;
      }

      final path = _trimPath(deck['deck'] as String);
      final deckCards = deck['cards'] as List<dynamic>;
      for (var c = 0; c < deckCards.length; c++) {
        final cardLocation = '$deckLocation, card ${c + 1}';
        final card = deckCards[c];
        final cardProblem = _objectProblem(card, const ['front', 'back']);
        if (cardProblem != null) {
          skipped.add(SkippedEntry(cardLocation, cardProblem));
          continue;
        }
        card as Map<String, dynamic>;
        final front = card['front'];
        final back = card['back'];
        if (front is! String || back is! String) {
          final field = front is! String ? 'front' : 'back';
          skipped.add(
            SkippedEntry(cardLocation, '"$field" must be text in quotes'),
          );
          continue;
        }
        final data = CardData(
          path: path,
          front: front.trim(),
          back: back.trim(),
        );
        final sidesProblem = _sidesProblem(data);
        if (sidesProblem != null) {
          skipped.add(SkippedEntry(cardLocation, sidesProblem));
        } else {
          cards.add(data);
        }
      }
    }
    return (cards: cards, skipped: skipped);
  }

  /// Parses `deck path, front, back` rows.
  ///
  /// Fields are separated by commas, semicolons, or tabs: whichever comes
  /// first outside quotes, since a deck path rarely contains one. The first
  /// non-blank row is skipped as a header only if it names the
  /// columns `deck`, `front`, `back` (any case). A row with more fields than
  /// that header (or three, without one) is skipped: an unquoted separator
  /// inside a field would otherwise shift text. Blank rows are ignored. Deck
  /// names and sides are trimmed, as the editors trim them. Rows that fail
  /// [_problemWith] are returned in `skipped`, numbered as a spreadsheet
  /// shows them (the first row is row 1).
  ({List<CardData> cards, List<SkippedEntry> skipped}) parseCsv(
    String content,
  ) {
    final normalized = _withoutBom(
      content,
    ).replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final separator = _separatorOf(normalized);
    final rows = CsvToListConverter(
      eol: '\n',
      fieldDelimiter: separator,
      shouldParseNumbers: false,
    ).convert(normalized);

    final firstRow = rows.indexWhere((row) => !_isBlank(row));
    final headerRow = firstRow != -1 && _isHeader(rows[firstRow])
        ? firstRow
        : null;
    final columns = headerRow == null ? 3 : rows[headerRow].length;

    final cards = <CardData>[];
    final skipped = <SkippedEntry>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final location = 'Row ${i + 1}';
      if (i == headerRow || _isBlank(row)) continue;

      if (row.length < 3) {
        skipped.add(
          SkippedEntry(
            location,
            'expected 3 columns (deck, front, back), found ${row.length}',
          ),
        );
        continue;
      }
      if (row
          .skip(columns)
          .any((field) => field.toString().trim().isNotEmpty)) {
        skipped.add(
          SkippedEntry(
            location,
            'expected $columns columns, found ${row.length}: '
            'a field containing ${_separators[separator]} needs quotes',
          ),
        );
        continue;
      }

      final card = CardData(
        path: _trimPath(row[0].toString()),
        front: row[1].toString().trim(),
        back: row[2].toString().trim(),
      );
      final problem = _problemWith(card);
      if (problem != null) {
        skipped.add(SkippedEntry(location, problem));
      } else {
        cards.add(card);
      }
    }
    return (cards: cards, skipped: skipped);
  }

  static String _decodeUtf8(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      throw const ImportException(
        "the file isn't UTF-8 text. Save it as UTF-8 and try again",
      );
    }
  }

  /// Excel's "CSV UTF-8" starts the file with one; it would hide the header.
  static const _byteOrderMark = '\uFEFF';

  static String _withoutBom(String content) =>
      content.startsWith(_byteOrderMark) ? content.substring(1) : content;

  /// [path] with each deck name trimmed, as the deck editor trims names.
  static String _trimPath(String path) =>
      path.split('::').map((name) => name.trim()).join('::');

  /// [error]'s message with where it is in [text], e.g. "unexpected
  /// character at line 2, column 16".
  static String _describe(FormatException error, String text) {
    final message = error.message.isEmpty
        ? 'syntax error'
        : error.message[0].toLowerCase() + error.message.substring(1);
    final offset = error.offset;
    if (offset == null || offset > text.length) return message;
    final before = text.substring(0, offset);
    final line = '\n'.allMatches(before).length + 1;
    final column = offset - before.lastIndexOf('\n');
    return '$message at line $line, column $column';
  }

  /// Why [value] isn't a JSON object with exactly [fields], or null if it is.
  static String? _objectProblem(Object? value, List<String> fields) {
    if (value is! Map<String, dynamic>) {
      return 'expected an object with "${fields[0]}" and "${fields[1]}"';
    }
    final unknown = _unknownFieldsIn(value, fields);
    if (unknown != null) return unknown;
    for (final field in fields) {
      if (!value.containsKey(field)) return 'missing "$field"';
    }
    return null;
  }

  /// Why a deck's `deck` and `cards` values can't be imported, or null.
  static String? _deckProblem(Object? path, Object? cards) {
    if (path is! String) return '"deck" must be text in quotes';
    if (cards is! List) return '"cards" must be a list';
    if (cards.isEmpty) return 'has no cards';
    return _pathProblem(_trimPath(path));
  }

  /// Names the keys of [object] that aren't in [fields], or null if none.
  static String? _unknownFieldsIn(
    Map<String, dynamic> object,
    List<String> fields,
  ) {
    final unknown = [
      for (final key in object.keys)
        if (!fields.contains(key)) '"$key"',
    ];
    if (unknown.isEmpty) return null;
    final noun = unknown.length == 1 ? 'field' : 'fields';
    return 'unknown $noun ${unknown.join(', ')}';
  }

  static const _headerNames = ['deck', 'front', 'back'];

  /// The separators import reads, and how a message names each.
  static const _separators = {
    ',': 'a comma',
    ';': 'a semicolon',
    '\t': 'a tab',
  };

  /// The first of [_separators] outside quotes in [content], or a comma.
  static String _separatorOf(String content) {
    var quoted = false;
    for (var i = 0; i < content.length; i++) {
      final char = content[i];
      if (char == '"') {
        quoted = !quoted;
      } else if (!quoted && _separators.containsKey(char)) {
        return char;
      }
    }
    return ',';
  }

  static bool _isBlank(List<dynamic> row) =>
      row.every((field) => field.toString().trim().isEmpty);

  static bool _isHeader(List<dynamic> row) {
    if (row.length < _headerNames.length) return false;
    for (var i = 0; i < _headerNames.length; i++) {
      if (row[i].toString().trim().toLowerCase() != _headerNames[i]) {
        return false;
      }
    }
    return true;
  }

  /// Why [card], already trimmed, can't be imported, or null if it can.
  ///
  /// Lengths count UTF-16 code units, which is never less than what the card
  /// and deck editors count, so anything imported can also be edited.
  static String? _problemWith(CardData card) =>
      _pathProblem(card.path) ?? _sidesProblem(card);

  static String? _pathProblem(String path) {
    if (path.isEmpty) return 'deck path is empty';
    final names = path.split('::');
    if (names.any((name) => name.isEmpty)) {
      return 'deck path "$path" has an empty deck name';
    }
    if (names.any((name) => name.length > Deck.maxNameLength)) {
      return 'a deck name is longer than ${Deck.maxNameLength} characters';
    }
    return null;
  }

  static String? _sidesProblem(CardData card) {
    if (card.front.isEmpty) return 'front is empty';
    if (card.back.isEmpty) return 'back is empty';
    if (card.front.length > Flashcard.maxTextLength) {
      return 'front is longer than ${Flashcard.maxTextLength} characters';
    }
    if (card.back.length > Flashcard.maxTextLength) {
      return 'back is longer than ${Flashcard.maxTextLength} characters';
    }
    return null;
  }
}

class CardData {
  final String path;
  final String front;
  final String back;
  CardData({required this.path, required this.front, required this.back});
}

/// Something in an import file that was left out, and why.
class SkippedEntry {
  /// Where it is in the file, e.g. "Row 3": rows are numbered as a
  /// spreadsheet shows them, from 1.
  final String location;
  final String reason;

  const SkippedEntry(this.location, this.reason);
}

/// Why an import couldn't start, worded to follow "Import failed: ".
class ImportException implements Exception {
  final String message;

  const ImportException(this.message);

  @override
  String toString() => message;
}

/// What an import did.
class ImportResult {
  final int importedCount;

  /// Cards left out because their front already existed in the target deck
  /// or came earlier in the file.
  final int duplicateCount;

  final List<SkippedEntry> skipped;

  const ImportResult({
    required this.importedCount,
    required this.duplicateCount,
    required this.skipped,
  });
}
