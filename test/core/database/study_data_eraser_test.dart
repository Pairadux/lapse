import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/database/study_data_eraser.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

/// A server call that ends the way [_result] does.
class _FakeCall extends Fake implements PostgrestFilterBuilder<void> {
  _FakeCall(this._result);

  final Future<void> _result;

  @override
  Future<U> then<U>(FutureOr<U> Function(void) onValue, {Function? onError}) =>
      _result.then(onValue, onError: onError);
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const dbName = 'test_study_data_eraser.db';
  const cursorKey = 'last_pull_timestamp';
  late DatabaseHelper helper;
  late _MockSupabaseClient client;
  late StudyDataEraser eraser;

  setUp(() async {
    SharedPreferences.setMockInitialValues({cursorKey: '2026-12-07T10:00:00Z'});
    helper = DatabaseHelper.forTesting(dbName: dbName);
    await DeckRepository(
      dbHelper: helper,
    ).create(Deck.create(deckName: 'Spanish'));
    client = _MockSupabaseClient();
    eraser = StudyDataEraser(dbHelper: helper, client: client);
  });

  tearDown(() async {
    await helper.close();
    await deleteDatabase(join(await getDatabasesPath(), dbName));
  });

  Future<int> deckCount() async {
    final db = await helper.database;
    return (await db.query(DatabaseConstants.tableDecks)).length;
  }

  Future<String?> cursor() async =>
      (await SharedPreferences.getInstance()).getString(cursorKey);

  void serverAnswers(Future<void> Function() answer) => when(
    () => client.rpc<void>('delete_all_study_data'),
  ).thenAnswer((_) => _FakeCall(answer()));

  test('clears the account before the device', () async {
    late int decksDuringCall;
    serverAnswers(() async => decksDuringCall = await deckCount());

    await eraser.eraseAccountAndDevice();

    expect(decksDuringCall, 1);
    expect(await deckCount(), 0);
    expect(await cursor(), isNull);
  });

  test('deletes nothing here when the account cannot be cleared', () async {
    serverAnswers(() async => throw StateError('offline'));

    await expectLater(
      eraser.eraseAccountAndDevice(),
      throwsA(isA<AccountEraseException>()),
    );

    expect(await deckCount(), 1);
    expect(await cursor(), isNotNull);
  });

  testWidgets('gives up when the server does not answer', (tester) async {
    serverAnswers(() => Completer<void>().future);

    Object? error;
    unawaited(eraser.eraseAccountAndDevice().catchError((e) => error = e));
    await tester.pump(const Duration(seconds: 29));
    expect(error, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(error, isA<AccountEraseException>());
  });

  test('clearing only the device never calls the server', () async {
    await eraser.eraseDevice();

    expect(await deckCount(), 0);
    verifyZeroInteractions(client);
  });
}
