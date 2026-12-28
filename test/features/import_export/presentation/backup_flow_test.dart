import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_adapter.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/import_export/data/backup_service.dart';
import 'package:lapse/features/import_export/data/user_files.dart';
import 'package:lapse/features/import_export/domain/backup.dart';
import 'package:lapse/features/import_export/presentation/backup_flow.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:material_ui/material_ui.dart';

final _deck = Deck.create(deckName: 'Spanish');
final _backup = Backup(
  createdAt: DateTime(2026, 12, 21, 9),
  decks: [_deck],
  cards: [
    for (final front in ['uno', 'dos'])
      Flashcard.newCard(deckId: _deck.deckId, front: front, back: 'back'),
  ],
  reviews: const [],
);

RestorePlan _plan({
  int decks = 0,
  int cards = 0,
  int newerCards = 0,
  int reviews = 0,
  int cardsAfter = 10,
}) {
  List<Map<String, Object?>> rows(int count) => List.filled(count, const {});
  return RestorePlan(
    decks: RestoredRows(added: rows(decks), updated: const []),
    cards: RestoredRows(added: rows(cards), updated: rows(newerCards)),
    reviews: rows(reviews),
    decksAfter: 3,
    cardsAfter: cardsAfter,
  );
}

class _FakeFiles implements UserFiles {
  /// What the user opens. Null cancels the dialog.
  String? opened = _backup.encode();
  bool cancelsSaving = false;
  final Map<String, String> saved = {};

  @override
  Future<({String name, String content})?> open({
    required List<String> types,
  }) async => switch (opened) {
    null => null,
    final content => (name: 'backup.json', content: content),
  };

  @override
  Future<bool> save(
    String content, {
    required String name,
    required String type,
    required String mimeType,
  }) async {
    if (cancelsSaving) return false;
    saved['$name.$type'] = content;
    return true;
  }
}

class _FakeBackupService implements BackupService {
  RestorePlan next = _plan(decks: 1, cards: 2, reviews: 30);
  bool planned = false;
  bool fails = false;
  Backup? restored;

  @override
  Future<Backup> create() async => _backup;

  @override
  Future<RestorePlan> plan(Backup backup) async {
    planned = true;
    return next;
  }

  @override
  Future<void> restore(Backup backup) async {
    if (fails) throw StateError('disk full');
    restored = backup;
  }
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  bool canSync = false;
  SyncResult result = const SyncResult.success();
  int pushes = 0;

  @override
  SyncState build() => const SyncState();

  @override
  Future<SyncResult> syncNow() async => result;

  @override
  void schedulePush() => pushes++;
}

class _FakeReminderScheduler implements DueReminderScheduler {
  int calls = 0;

  @override
  Future<void> rescheduleAll() async => calls++;
}

void main() {
  late _FakeFiles files;
  late _FakeBackupService service;
  late _FakeSyncServiceNotifier sync;
  late _FakeReminderScheduler reminders;

  Future<void> pumpHost(WidgetTester tester) async {
    files = _FakeFiles();
    service = _FakeBackupService();
    sync = _FakeSyncServiceNotifier();
    reminders = _FakeReminderScheduler();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userFilesProvider.overrideWithValue(files),
          backupServiceProvider.overrideWithValue(service),
          syncServiceProvider.overrideWith(() => sync),
          dueReminderSchedulerProvider.overrideWithValue(reminders),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => Column(
                children: [
                  TextButton(
                    onPressed: () => backUp(context, ref),
                    child: const Text('Back up'),
                  ),
                  TextButton(
                    onPressed: () => restoreBackup(context, ref),
                    child: const Text('Open backup'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Taps [button] and waits for what it shows. Toasts close by themselves, so
  /// `pumpAndSettle` would wait them out.
  Future<void> tap(WidgetTester tester, String button) async {
    await tester.tap(find.text(button));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Lets toasts close, so the next test can show one.
  Future<void> settleToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('backs up to a dated file', (tester) async {
    await pumpHost(tester);
    await tap(tester, 'Back up');

    expect(files.saved, {'lapse-backup-2026-12-21.json': _backup.encode()});
    expect(find.text('Backed up 1 deck and 2 cards'), findsOneWidget);
    await settleToasts(tester);
  });

  testWidgets('says nothing when saving is cancelled', (tester) async {
    await pumpHost(tester);
    files.cancelsSaving = true;
    await tap(tester, 'Back up');

    expect(find.textContaining('Backed up'), findsNothing);
  });

  testWidgets('says what a restore changes, then does it', (tester) async {
    await pumpHost(tester);
    await tap(tester, 'Open backup');

    expect(
      find.text(
        'This backup is from Dec 21, 2026 and has 1 deck and 2 cards.\n\n'
        'Adds what is missing here: 1 deck, 2 cards, 30 past reviews. '
        'Everything else stays as it is.',
      ),
      findsOneWidget,
    );
    expect(service.restored, isNull);

    await tap(tester, 'Restore');
    expect(service.restored!.encode(), _backup.encode());
    expect(sync.pushes, 1);
    expect(reminders.calls, 1);
    expect(find.text('Backup restored'), findsOneWidget);
    await settleToasts(tester);
  });

  testWidgets('mentions newer versions, the account and its limits', (
    tester,
  ) async {
    await pumpHost(tester);
    sync.canSync = true;
    service.next = _plan(cards: 1, newerCards: 3, cardsAfter: 10001);
    await tap(tester, 'Open backup');

    expect(
      find.textContaining('Replaces 3 cards with a newer version.'),
      findsOneWidget,
    );
    expect(find.textContaining('sync to your account'), findsOneWidget);
    expect(find.textContaining('only 10000 can sync'), findsOneWidget);

    await tap(tester, 'Cancel');
    expect(service.restored, isNull);
    expect(sync.pushes, 0);
  });

  testWidgets('needs the account to sync first', (tester) async {
    await pumpHost(tester);
    sync
      ..canSync = true
      ..result = const SyncResult.failure('offline');
    await tap(tester, 'Open backup');

    expect(
      find.text(
        'Nothing was restored: your account has to sync first, and that '
        "didn't work (offline)",
      ),
      findsOneWidget,
    );
    expect(service.planned, isFalse);
    expect(find.text('Checking the backup…'), findsNothing);
    await settleToasts(tester);
  });

  testWidgets('says why nothing happens', (tester) async {
    await pumpHost(tester);

    service.next = _plan();
    await tap(tester, 'Open backup');
    expect(
      find.text('Everything in this backup is already here'),
      findsOneWidget,
    );
    await settleToasts(tester);

    files.opened = 'deck,front,back';
    await tap(tester, 'Open backup');
    expect(find.textContaining("Can't restore this file: it"), findsOneWidget);
    await settleToasts(tester);

    files.opened = _backup.encode();
    service
      ..next = _plan(cards: 1)
      ..fails = true;
    await tap(tester, 'Open backup');
    await tap(tester, 'Restore');
    expect(find.textContaining('disk full'), findsOneWidget);
    expect(find.text('Restoring…'), findsNothing);
    expect(sync.pushes, 0);
    await settleToasts(tester);

    files.opened = null;
    await tap(tester, 'Open backup');
    expect(find.byType(AlertDialog), findsNothing);
  });
}
