import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/data/export_service.dart';
import 'package:lapse/features/import_export/data/import_service.dart';

/// Fails the [failOn]th card it creates, after creating the ones before it.
class _FailingCardRepository extends CardRepository {
  _FailingCardRepository({super.dbHelper, required this.failOn});

  final int failOn;
  int _created = 0;

  @override
  Future<Flashcard> create(Flashcard card, {Transaction? txn}) {
    if (++_created == failOn) throw StateError('disk full');
    return super.create(card, txn: txn);
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const header = 'deck,front,back\n';

  late DatabaseHelper helper;
  late DeckRepository deckRepo;
  late CardRepository cardRepo;
  late DeckImportService importer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    helper = DatabaseHelper.forTesting(dbName: 'test_import.db');
    deckRepo = DeckRepository(dbHelper: helper);
    cardRepo = CardRepository(dbHelper: helper);
    importer = DeckImportService(deckRepo, cardRepo, dbHelper: helper);
  });

  tearDown(() async {
    await helper.close();
    final dbPath = await getDatabasesPath();
    await deleteDatabase(join(dbPath, 'test_import.db'));
  });

  /// Plans and commits [content], as the import screen does.
  Future<ImportPlan> importText(
    String content, {
    bool skipDuplicates = false,
  }) async {
    final plan = await importer.plan(
      importer.parse(content),
      skipDuplicates: skipDuplicates,
    );
    await importer.commit(plan);
    return plan;
  }

  Map<String, String> skippedAt(List<SkippedEntry> entries) => {
    for (final entry in entries) entry.location: entry.reason,
  };

  group('parseCsv', () {
    test('keeps valid rows and skips none', () {
      final parsed = importer.parseCsv(
        '${header}Spanish::Verbs,hablar,to speak',
      );

      expect(parsed.skipped, isEmpty);
      expect(parsed.cards, hasLength(1));
      expect(parsed.cards.single.path, 'Spanish::Verbs');
      expect(parsed.cards.single.front, 'hablar');
      expect(parsed.cards.single.back, 'to speak');
    });

    test('skips rows with fewer than 3 columns', () {
      final parsed = importer.parseCsv('${header}Spanish,hola\nSpanish,a,b');

      expect(parsed.cards, hasLength(1));
      expect(skippedAt(parsed.skipped), {
        'Row 2': 'expected 3 columns (deck, front, back), found 2',
      });
    });

    test('skips rows with extra fields, where a separator needed quotes', () {
      final parsed = importer.parseCsv(
        '${header}Spanish,hablar, conversar,to speak\n'
        'Spanish, "hablar, conversar", to speak\n'
        'Spanish,uno,one,,',
      );

      expect(parsed.cards.single.front, 'uno');
      const reason =
          'expected 3 columns, found 4: a field containing a comma needs quotes';
      expect(skippedAt(parsed.skipped), {'Row 2': reason, 'Row 3': reason});
    });

    test('names the separator that needed quotes', () {
      final parsed = importer.parseCsv('Spanish;a;b;c');

      expect(skippedAt(parsed.skipped), {
        'Row 1':
            'expected 3 columns, found 4: '
            'a field containing a semicolon needs quotes',
      });
    });

    test('keeps extra columns the header names', () {
      final parsed = importer.parseCsv(
        'deck,front,back,notes\nSpanish,uno,one,a note',
      );

      expect(parsed.cards.single.back, 'one');
      expect(parsed.skipped, isEmpty);
    });

    test('skips rows with an empty or blank side', () {
      final parsed = importer.parseCsv(
        '${header}Spanish,,b\nSpanish,a,"   "\nSpanish,a,b',
      );

      expect(parsed.cards, hasLength(1));
      expect(skippedAt(parsed.skipped), {
        'Row 2': 'front is empty',
        'Row 3': 'back is empty',
      });
    });

    test('skips sides longer than the card limit and keeps the limit', () {
      final max = 'x' * Flashcard.maxTextLength;
      final over = 'x' * (Flashcard.maxTextLength + 1);
      final parsed = importer.parseCsv(
        '${header}Spanish,$over,b\nSpanish,a,$over\nSpanish,$max,$max',
      );

      expect(parsed.cards, hasLength(1));
      expect(skippedAt(parsed.skipped), {
        'Row 2': 'front is longer than 300 characters',
        'Row 3': 'back is longer than 300 characters',
      });
    });

    test('skips empty deck paths and empty deck names', () {
      final parsed = importer.parseCsv(
        '$header,a,b\n"  ",a,b\nSpanish::::Verbs,a,b\nSpanish::,a,b',
      );

      expect(parsed.cards, isEmpty);
      expect(skippedAt(parsed.skipped), {
        'Row 2': 'deck path is empty',
        'Row 3': 'deck path is empty',
        'Row 4': 'deck path "Spanish::::Verbs" has an empty deck name',
        'Row 5': 'deck path "Spanish::" has an empty deck name',
      });
    });

    test('skips deck names longer than the deck limit and keeps the limit', () {
      final max = 'd' * Deck.maxNameLength;
      final over = 'd' * (Deck.maxNameLength + 1);
      final parsed = importer.parseCsv(
        '${header}Spanish::$over,a,b\n$max::Verbs,a,b',
      );

      expect(parsed.cards.single.path, '$max::Verbs');
      expect(skippedAt(parsed.skipped), {
        'Row 2': 'a deck name is longer than 50 characters',
      });
    });

    test('ignores blank rows without reporting them', () {
      final parsed = importer.parseCsv('${header}Spanish,a,b\n\n,,\n');

      expect(parsed.cards, hasLength(1));
      expect(parsed.skipped, isEmpty);
    });

    test('keeps number-like fields as text', () {
      final parsed = importer.parseCsv('${header}2024,007,1.50');

      expect(parsed.cards.single.path, '2024');
      expect(parsed.cards.single.front, '007');
      expect(parsed.cards.single.back, '1.50');
    });

    test('imports the first row when it is not a header', () {
      final parsed = importer.parseCsv('Spanish,uno,one\nSpanish,,two');

      expect(parsed.cards.single.front, 'uno');
      expect(skippedAt(parsed.skipped), {'Row 2': 'front is empty'});
    });

    test('recognizes a header in any case, with spaces around names', () {
      final parsed = importer.parseCsv(' Deck , FRONT,Back\nSpanish,uno,one');

      expect(parsed.cards.single.front, 'uno');
      expect(parsed.skipped, isEmpty);
    });

    test('recognizes a header after a byte order mark', () {
      final parsed = importer.parseCsv('\uFEFF${header}Spanish,uno,one');

      expect(parsed.cards.single.path, 'Spanish');
      expect(parsed.skipped, isEmpty);
    });

    test('recognizes a header after blank lines', () {
      final parsed = importer.parseCsv('\n\n${header}Spanish,uno,one\n,a,b');

      expect(parsed.cards.single.front, 'uno');
      expect(skippedAt(parsed.skipped), {'Row 5': 'deck path is empty'});
    });

    test('reads semicolon-separated rows', () {
      final parsed = importer.parseCsv(
        'deck;front;back\nSpanish;hablar, conversar;to speak',
      );

      expect(parsed.cards.single.front, 'hablar, conversar');
      expect(parsed.cards.single.back, 'to speak');
    });

    test('reads tab-separated rows', () {
      final parsed = importer.parseCsv('Spanish\thablar, conversar\tto speak');

      expect(parsed.cards.single.front, 'hablar, conversar');
      expect(parsed.cards.single.back, 'to speak');
    });

    test('takes the first separator outside quotes', () {
      final parsed = importer.parseCsv(
        '"Spanish; Verbs",hablar,to speak; to talk',
      );

      expect(parsed.cards.single.path, 'Spanish; Verbs');
      expect(parsed.cards.single.back, 'to speak; to talk');
    });

    test('trims deck names and sides, as the editors do', () {
      final max = 'x' * Flashcard.maxTextLength;
      final parsed = importer.parseCsv(
        ' Spanish :: Verbs , hablar , to speak \nSpanish, $max ,b',
      );

      expect(parsed.skipped, isEmpty);
      expect(parsed.cards.first.path, 'Spanish::Verbs');
      expect(parsed.cards.first.front, 'hablar');
      expect(parsed.cards.first.back, 'to speak');
      expect(parsed.cards.last.front, max);
    });

    test('numbers rows as records, so quoted line breaks stay one row', () {
      final parsed = importer.parseCsv(
        '${header}Spanish,"line one\nline two",b\nSpanish,,b',
      );

      expect(parsed.cards.single.front, 'line one\nline two');
      expect(skippedAt(parsed.skipped), {'Row 3': 'front is empty'});
    });
  });

  group('parseJson', () {
    String decksJson(Object decks) => jsonEncode({'decks': decks});

    Map<String, String> card(String front, String back) => {
      'front': front,
      'back': back,
    };

    Matcher importError(String message) => throwsA(
      isA<ImportException>().having((e) => e.toString(), 'message', message),
    );

    test('reads decks and their cards, trimmed as in CSV', () {
      final parsed = importer.parseJson(
        decksJson([
          {
            'deck': ' Spanish :: Verbs ',
            'cards': [card(' hablar ', 'to speak'), card('comer', 'to eat')],
          },
          {
            'deck': 'French',
            'cards': [card('un', 'one')],
          },
        ]),
      );

      expect(parsed.skipped, isEmpty);
      expect(parsed.cards.map((c) => (c.path, c.front, c.back)), [
        ('Spanish::Verbs', 'hablar', 'to speak'),
        ('Spanish::Verbs', 'comer', 'to eat'),
        ('French', 'un', 'one'),
      ]);
    });

    test('reports invalid JSON with its line and column', () {
      expect(
        () => importer.parseJson('{"decks": [\n  {"deck": "A",, }\n]}'),
        importError(
          "the JSON isn't valid (unexpected character at line 2, column 16)",
        ),
      );
    });

    test('needs a decks list at the top level', () {
      const message = 'the JSON needs a "decks" list at the top level';
      expect(() => importer.parseJson('[]'), importError(message));
      expect(() => importer.parseJson('{"deck": "A"}'), importError(message));
      expect(() => importer.parseJson('{"decks": {}}'), importError(message));
    });

    test('rejects unknown fields at the top level', () {
      expect(
        () => importer.parseJson('{"title": "Verbs", "decks": []}'),
        importError('unknown field "title" at the top level of the JSON'),
      );
    });

    test('skips decks it cannot read, with the reason', () {
      final parsed = importer.parseJson(
        decksJson([
          'Spanish',
          {
            'deck': 'Spanish',
            'cards': [card('a', 'b')],
            'description': 'verbs',
          },
          {
            'cards': [card('a', 'b')],
          },
          {
            'deck': 7,
            'cards': [card('a', 'b')],
          },
          {
            'deck': 'Spanish::',
            'cards': [card('a', 'b')],
          },
          {'deck': 'Spanish'},
          {'deck': 'Spanish', 'cards': <Object>[]},
          {
            'deck': 'French',
            'cards': [card('un', 'one')],
          },
        ]),
      );

      expect(parsed.cards.single.front, 'un');
      expect(skippedAt(parsed.skipped), {
        'Deck 1': 'expected an object with "deck" and "cards"',
        'Deck 2': 'unknown field "description"',
        'Deck 3': 'missing "deck"',
        'Deck 4': '"deck" must be text in quotes',
        'Deck 5': 'deck path "Spanish::" has an empty deck name',
        'Deck 6': 'missing "cards"',
        'Deck 7': 'has no cards',
      });
    });

    test('skips cards it cannot read, with the reason', () {
      final parsed = importer.parseJson(
        decksJson([
          {
            'deck': 'Spanish',
            'cards': [
              'hablar',
              {'front': 'a', 'back': 'b', 'hint': 'h', 'example': 'e'},
              {'back': 'b'},
              {'front': 'a', 'back': 42},
              {'front': 'a', 'back': '  '},
              card('x' * (Flashcard.maxTextLength + 1), 'b'),
              card('uno', 'one'),
            ],
          },
        ]),
      );

      expect(parsed.cards.single.front, 'uno');
      expect(skippedAt(parsed.skipped), {
        'Deck 1, card 1': 'expected an object with "front" and "back"',
        'Deck 1, card 2': 'unknown fields "hint", "example"',
        'Deck 1, card 3': 'missing "front"',
        'Deck 1, card 4': '"back" must be text in quotes',
        'Deck 1, card 5': 'back is empty',
        'Deck 1, card 6': 'front is longer than 300 characters',
      });
    });
  });

  group('tags', () {
    ParsedImport parseCard(Object? tags) => importer.parseJson(
      jsonEncode({
        'decks': [
          {
            'deck': 'A',
            'cards': [
              {'front': 'f', 'back': 'b', 'tags': tags},
            ],
          },
        ],
      }),
    );

    test('are read from JSON, tidied', () {
      expect(parseCard([' verb', 'n5', 'Verb']).cards.single.tags, [
        'verb',
        'n5',
      ]);
      expect(parseCard(<String>[]).cards.single.tags, isEmpty);
    });

    test('that cannot be saved skip the card and say why', () {
      String reasonFor(Object tags) {
        final parsed = parseCard(tags);
        expect(parsed.cards, isEmpty);
        return parsed.skipped.single.reason;
      }

      expect(reasonFor('verb'), '"tags" must be a list of quoted texts');
      expect(reasonFor([5]), '"tags" must be a list of quoted texts');
      expect(reasonFor(['verb, n5']), 'tag "verb, n5" contains a comma');
      expect(
        reasonFor([for (var i = 0; i < 11; i++) '$i']),
        'has more than 10 tags',
      );
      expect(reasonFor(['a' * 31]), contains('longer than 30 characters'));
    });

    test('are read from a CSV column the header names', () {
      final parsed = importer.parseCsv(
        'deck,front,back,Tags\nA,f1,b,"verb, n5"\nA,f2,b,\nA,f3,b',
      );

      expect(parsed.skipped, isEmpty);
      expect(parsed.cards.map((c) => c.tags), [
        ['verb', 'n5'],
        <String>[],
        <String>[],
      ]);
    });

    test('a fourth CSV column without a header is still an error', () {
      final parsed = importer.parseCsv('A,f,b,verb');

      expect(parsed.cards, isEmpty);
      expect(parsed.skipped, hasLength(1));
    });

    test('survive an export and an import', () async {
      await importText(
        'deck,front,back,tags\n'
        'A,"食[た]べる, now","say ""eat""","verb, n5"\n'
        'A,plain,b,',
      );

      final csv = await DeckExportService().exportDeckWithRepositories(
        (await deckRepo.getAll()).single,
        cardRepo,
        deckRepo,
      );
      final copies = importer.parse(csv);

      expect(copies.skipped, isEmpty);
      final tagged = copies.cards.firstWhere((c) => c.front != 'plain');
      expect(tagged.path, 'A');
      expect(tagged.front, '食[た]べる, now');
      expect(tagged.back, 'say "eat"');
      expect(tagged.tags, ['verb', 'n5']);
      final plain = copies.cards.firstWhere((c) => c.front == 'plain');
      expect(plain.tags, isEmpty);
    });
  });

  group('parse', () {
    test('reads JSON when the text starts with an object or a list of them', () {
      const json =
          '{"decks": [{"deck": "A", "cards": [{"front": "a", "back": "b"}]}]}';

      expect(importer.parse('\uFEFF  $json').cards.single.path, 'A');
      expect(
        () => importer.parse('[\n  {"deck": "A"}]'),
        throwsA(isA<ImportException>()),
      );
    });

    test(
      'reads CSV otherwise, even when a deck name starts with a bracket',
      () {
        final parsed = importer.parse('[N5] Vocab,taberu,to eat');

        expect(parsed.cards.single.path, '[N5] Vocab');
      },
    );
  });

  group('plan', () {
    test('lists the decks it would create, and writes nothing', () async {
      await importText('Spanish,uno,one');

      final plan = await importer.plan(
        importer.parseCsv(
          'Spanish::Verbs,hablar,to speak\n'
          'French::Nouns,chat,cat\n'
          'Spanish,dos,two',
        ),
      );

      expect(plan.cards, hasLength(3));
      expect(plan.deckCount, 3);
      expect(plan.newDeckPaths, ['French', 'French::Nouns', 'Spanish::Verbs']);
      expect(plan.decksAfter, 4);
      expect(plan.cardsAfter, 4);
      expect(await deckRepo.getAll(), hasLength(1));
      expect(await cardRepo.getAllCards(), hasLength(1));
    });

    test('looks for decks under the destination', () async {
      await importText('Spanish,uno,one\nLanguages,a,b');
      final languages = (await deckRepo.getAll()).singleWhere(
        (d) => d.deckName == 'Languages',
      );

      final plan = await importer.plan(
        importer.parseCsv('Spanish,dos,two'),
        parentDeckId: languages.deckId,
      );

      expect(plan.newDeckPaths, ['Spanish']);
    });

    test('a deck whose cards are all duplicates is not counted', () async {
      await importText('Spanish,uno,one');

      final plan = await importer.plan(
        importer.parseCsv('Spanish::Verbs,uno,one\nSpanish,uno,one'),
        skipDuplicates: true,
      );

      expect(plan.cards.single.path, 'Spanish::Verbs');
      expect(plan.duplicateCount, 1);
      expect(plan.deckCount, 1);
      expect(plan.newDeckPaths, ['Spanish::Verbs']);
    });

    test('commit writes exactly the plan', () async {
      final plan = await importer.plan(
        importer.parseCsv('Spanish::Verbs,hablar,to speak\nFrench,un,one'),
      );

      expect(await importer.commit(plan), 2);
      final decks = await deckRepo.getAll();
      expect(
        decks.map((d) => d.deckName),
        unorderedEquals(['Spanish', 'Verbs', 'French']),
      );
      expect(await cardRepo.getAllCards(), hasLength(2));
    });
  });

  group('plan and commit', () {
    test('an invalid row does not stop the rows after it', () async {
      final plan = await importText(
        '${header}Spanish,uno,one\n,dos,two\nFrench,un,one',
      );

      expect(plan.cards, hasLength(2));
      expect(plan.duplicateCount, 0);
      expect(skippedAt(plan.skipped), {'Row 3': 'deck path is empty'});
      final deckNames = (await deckRepo.getAll()).map((d) => d.deckName);
      expect(deckNames, unorderedEquals(['Spanish', 'French']));
    });

    test('counts duplicates it skips', () async {
      await importText('${header}Spanish,uno,one\nSpanish,dos,two');

      final plan = await importText(
        '${header}Spanish,uno,one\nSpanish,tres,three',
        skipDuplicates: true,
      );

      expect(plan.cards, hasLength(1));
      expect(plan.duplicateCount, 1);
      final spanish = (await deckRepo.getAll()).single;
      expect(await cardRepo.getByDeckId(spanish.deckId), hasLength(3));
    });

    test('skips a card repeated within the file', () async {
      final plan = await importText(
        'Spanish,uno,one\nSpanish,uno,ONE\nFrench,uno,one',
        skipDuplicates: true,
      );

      expect(plan.cards, hasLength(2));
      expect(plan.duplicateCount, 1);
    });

    test('furigana alone does not make a card new', () async {
      await importText('N5,食べる,to eat');

      final plan = await importText(
        'N5,食[た]べる,to eat\nN5,飲[の]む,to drink\nN5,飲む,to drink',
        skipDuplicates: true,
      );

      expect(plan.cards.single.front, '飲[の]む');
      expect(plan.duplicateCount, 2);
    });

    test('different readings make different cards', () async {
      final plan = await importText(
        'N4,辛[から]い,spicy\nN4,辛[つら]い,painful',
        skipDuplicates: true,
      );

      expect(plan.cards, hasLength(2));
      expect(plan.duplicateCount, 0);
    });

    test('imports repeats when not skipping duplicates', () async {
      final plan = await importText('Spanish,uno,one\nSpanish,uno,one');

      expect(plan.cards, hasLength(2));
      expect(plan.duplicateCount, 0);
      expect(await cardRepo.getAllCards(), hasLength(2));
    });

    test('spaces around deck names reuse the existing decks', () async {
      await importText('Spanish::Verbs,uno,one');

      await importText('Spanish :: Verbs,dos,two\n Spanish ,tres,three');

      final decks = await deckRepo.getAll();
      expect(
        decks.map((d) => d.deckName),
        unorderedEquals(['Spanish', 'Verbs']),
      );
      final verbs = decks.singleWhere((d) => d.deckName == 'Verbs');
      expect(await cardRepo.getByDeckId(verbs.deckId), hasLength(2));
    });

    test('imports JSON', () async {
      final plan = await importText(
        '{"decks": [{"deck": "Spanish::Verbs", "cards": ['
        '{"front": "hablar", "back": "to speak"}, {"front": "", "back": "b"}'
        ']}]}',
      );

      expect(skippedAt(plan.skipped), {'Deck 1, card 2': 'front is empty'});
      final verbs = (await deckRepo.getAll()).singleWhere(
        (d) => d.deckName == 'Verbs',
      );
      expect(
        (await cardRepo.getByDeckId(verbs.deckId)).single.back,
        'to speak',
      );
    });

    test('a failed write saves nothing, not even the decks', () async {
      final failing = DeckImportService(
        deckRepo,
        _FailingCardRepository(dbHelper: helper, failOn: 3),
        dbHelper: helper,
      );
      final plan = await failing.plan(
        failing.parse(
          '${header}Spanish,uno,one\nSpanish,dos,two\nFrench,un,one',
        ),
      );

      await expectLater(failing.commit(plan), throwsStateError);

      expect(await deckRepo.getAll(), isEmpty);
      expect(await cardRepo.getAllCards(), isEmpty);
    });
  });

  group('decodeFile', () {
    test('reads UTF-8', () {
      expect(DeckImportService.decodeFile(utf8.encode('Español')), 'Español');
    });

    test('rejects text that is not UTF-8', () {
      expect(
        () => DeckImportService.decodeFile(latin1.encode('Español,uno,one')),
        throwsA(
          isA<ImportException>().having(
            (e) => e.toString(),
            'message',
            "the file isn't UTF-8 text. Save it as UTF-8 and try again",
          ),
        ),
      );
    });
  });
}
