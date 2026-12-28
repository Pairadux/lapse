import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';

/// The cards an import file holds, and the entries that couldn't be read.
typedef ParsedImport = ({List<CardData> cards, List<SkippedEntry> skipped});

class DeckImportService {
  final DeckRepository _deckRepository;
  final CardRepository _cardRepository;
  final DatabaseHelper _dbHelper;

  DeckImportService(
    this._deckRepository,
    this._cardRepository, {
    DatabaseHelper? dbHelper,
  }) : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Works out what importing [parsed] under [parentDeckId] (the root when
  /// null) would do, without writing anything.
  ///
  /// When [skipDuplicates] is true, a card is left out if its front is
  /// already in its deck or comes earlier in [parsed]. Fronts are compared as
  /// [isSameCardText] does, and differ if their case does.
  Future<ImportPlan> plan(
    ParsedImport parsed, {
    String? parentDeckId,
    bool skipDuplicates = false,
  }) async {
    // Each deck path and every path above it, mapped to the existing deck's
    // ID, or to null when the import would create it.
    final existingIds = <String, String?>{};
    Future<String?> existingId(String path) async {
      if (existingIds.containsKey(path)) return existingIds[path];
      final cut = path.lastIndexOf('::');
      final String? id;
      if (cut == -1) {
        id = (await _deckRepository.findChild(
          path,
          parentId: parentDeckId,
        ))?.deckId;
      } else {
        final parentId = await existingId(path.substring(0, cut));
        id = parentId == null
            ? null
            : (await _deckRepository.findChild(
                path.substring(cut + 2),
                parentId: parentId,
              ))?.deckId;
      }
      return existingIds[path] = id;
    }

    final cards = <CardData>[];
    var duplicates = 0;
    // Fronts already in each deck, plus each one planned, so a card
    // repeated in the file counts as a duplicate too.
    final seenFronts = <String, _SeenFronts>{};
    for (final card in parsed.cards) {
      final deckId = await existingId(card.path);
      if (skipDuplicates) {
        final fronts = seenFronts[card.path] ??= deckId == null
            ? _SeenFronts(const [])
            : _SeenFronts(
                (await _cardRepository.getByDeckId(deckId)).map((c) => c.front),
              );
        if (!fronts.add(card.front)) {
          duplicates++;
          continue;
        }
      }
      cards.add(card);
    }

    final deckPaths = {for (final card in cards) card.path};
    final newDeckPaths = <String>{
      for (final path in deckPaths)
        for (final prefix in _prefixesOf(path))
          if (existingIds[prefix] == null) prefix,
    };
    return ImportPlan(
      parentDeckId: parentDeckId,
      cards: cards,
      deckCount: deckPaths.length,
      newDeckPaths: newDeckPaths.toList()..sort(),
      decksAfter: (await _deckRepository.getAll()).length + newDeckPaths.length,
      cardsAfter: await _cardRepository.countAll() + cards.length,
      duplicateCount: duplicates,
      skipped: parsed.skipped,
    );
  }

  /// `A::B::C` → `A`, `A::B`, `A::B::C`.
  static Iterable<String> _prefixesOf(String path) sync* {
    var cut = path.indexOf('::');
    while (cut != -1) {
      yield path.substring(0, cut);
      cut = path.indexOf('::', cut + 2);
    }
    yield path;
  }

  /// Writes [plan]'s cards, creating their decks, in one transaction: if any
  /// write fails, nothing is saved. Returns how many cards were created.
  Future<int> commit(ImportPlan plan) async {
    final db = await _dbHelper.database;
    return db.transaction((txn) async {
      final deckIds = <String, String>{};
      for (final card in plan.cards) {
        final deckId = deckIds[card.path] ??=
            (await _deckRepository.getOrCreateByPath(
              card.path,
              parentId: plan.parentDeckId,
              txn: txn,
            )).deckId;
        await _cardRepository.create(
          Flashcard.newCard(
            deckId: deckId,
            front: card.front,
            back: card.back,
            tags: card.tags,
          ),
          txn: txn,
        );
      }
      return plan.cards.length;
    });
  }

  /// Parses [content] as JSON if it starts with an object, or with a list
  /// holding one, and as CSV otherwise.
  ///
  /// A bracket alone doesn't mean JSON: a CSV deck name may start with one,
  /// as in `[N5] Vocab`.
  ParsedImport parse(String content) =>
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
  ParsedImport parseJson(String content) {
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
        final cardProblem = _objectProblem(
          card,
          const ['front', 'back'],
          optional: const ['tags'],
        );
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
        final tags = card['tags'] ?? const <String>[];
        if (tags is! List || tags.any((tag) => tag is! String)) {
          skipped.add(
            SkippedEntry(cardLocation, '"tags" must be a list of quoted texts'),
          );
          continue;
        }
        final data = CardData(
          path: path,
          front: front.trim(),
          back: back.trim(),
          tags: CardTags.tidy(tags.cast<String>()),
        );
        final contentProblem = _contentProblem(data);
        if (contentProblem != null) {
          skipped.add(SkippedEntry(cardLocation, contentProblem));
        } else {
          cards.add(data);
        }
      }
    }
    return (cards: cards, skipped: skipped);
  }

  /// Parses `deck path, front, back` rows, and the tags of each card if the
  /// header names a `tags` column after those.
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
  ParsedImport parseCsv(String content) {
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
    final tagsColumn = headerRow == null
        ? -1
        : rows[headerRow].indexWhere((name) => _isNamed(name, 'tags'), 3);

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
        tags: tagsColumn != -1 && tagsColumn < row.length
            ? CardTags.split(row[tagsColumn].toString())
            : const [],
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

  /// The text of an import file.
  ///
  /// Throws [ImportException] if [bytes] aren't UTF-8.
  static String decodeFile(List<int> bytes) {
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

  /// Why [value] isn't a JSON object with exactly [fields], apart from the
  /// [optional] ones, or null if it is.
  static String? _objectProblem(
    Object? value,
    List<String> fields, {
    List<String> optional = const [],
  }) {
    if (value is! Map<String, dynamic>) {
      return 'expected an object with "${fields[0]}" and "${fields[1]}"';
    }
    final unknown = _unknownFieldsIn(value, [...fields, ...optional]);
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
      if (!_isNamed(row[i], _headerNames[i])) return false;
    }
    return true;
  }

  static bool _isNamed(Object? field, String name) =>
      field.toString().trim().toLowerCase() == name;

  /// Why [card], already trimmed, can't be imported, or null if it can.
  ///
  /// Lengths count UTF-16 code units, which is never less than what the card
  /// and deck editors count, so anything imported can also be edited.
  static String? _problemWith(CardData card) =>
      _pathProblem(card.path) ?? _contentProblem(card);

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

  static String? _contentProblem(CardData card) {
    if (card.front.isEmpty) return 'front is empty';
    if (card.back.isEmpty) return 'back is empty';
    if (card.front.length > Flashcard.maxTextLength) {
      return 'front is longer than ${Flashcard.maxTextLength} characters';
    }
    if (card.back.length > Flashcard.maxTextLength) {
      return 'back is longer than ${Flashcard.maxTextLength} characters';
    }
    return CardTags.problemWith(card.tags);
  }
}

/// The fronts a deck has so far, for finding duplicates.
class _SeenFronts {
  _SeenFronts(Iterable<String> fronts) {
    fronts.forEach(add);
  }

  /// Keyed by the text without furigana, so that only fronts that could be
  /// the same are compared.
  final _byPlainText = <String, Set<String>>{};

  /// Adds [front], and returns whether it was new.
  bool add(String front) {
    final similar = _byPlainText[withoutFurigana(front)] ??= {};
    final isNew = !similar.any((other) => isSameCardText(other, front));
    similar.add(front);
    return isNew;
  }
}

class CardData {
  final String path;
  final String front;
  final String back;
  final List<String> tags;
  CardData({
    required this.path,
    required this.front,
    required this.back,
    this.tags = const [],
  });
}

/// Something in an import file that was left out, and why.
class SkippedEntry {
  /// Where it is in the file, e.g. "Row 3": rows are numbered as a
  /// spreadsheet shows them, from 1.
  final String location;
  final String reason;

  const SkippedEntry(this.location, this.reason);
}

/// Why an import couldn't start, worded to follow a prefix such as
/// "Can't import: ".
class ImportException implements Exception {
  final String message;

  const ImportException(this.message);

  @override
  String toString() => message;
}

/// What an import would do, worked out by [DeckImportService.plan] before
/// anything is written.
class ImportPlan {
  /// The deck the import goes under, or null for the top level.
  final String? parentDeckId;

  /// The cards to create, in file order.
  final List<CardData> cards;

  /// How many decks [cards] go into.
  final int deckCount;

  /// The decks the import creates, as paths under the destination, sorted.
  /// A new `A::B` also lists `A` when `A` is new.
  final List<String> newDeckPaths;

  /// How many decks and cards there would be in all, for comparing with
  /// `AccountLimits`.
  final int decksAfter;
  final int cardsAfter;

  /// Cards left out because their front was already in their deck or came
  /// earlier in the file.
  final int duplicateCount;

  /// Entries that couldn't be read.
  final List<SkippedEntry> skipped;

  const ImportPlan({
    required this.parentDeckId,
    required this.cards,
    required this.deckCount,
    required this.newDeckPaths,
    required this.decksAfter,
    required this.cardsAfter,
    required this.duplicateCount,
    required this.skipped,
  });
}
