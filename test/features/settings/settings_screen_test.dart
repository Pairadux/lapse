import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/database/study_data_eraser.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_rejection_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/screens/deck_list_screen.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:lapse/features/settings/presentation/screens/settings_screen.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  _FakeSyncServiceNotifier({this.canSync = false});

  @override
  final bool canSync;

  @override
  SyncState build() => const SyncState();
}

class _FakeDeckRepository extends DeckRepository {
  List<DeckWithCounts> decks = [
    DeckWithCounts(
      deck: Deck.create(deckName: 'Spanish'),
      cardCount: 1,
      dueCount: 0,
      newCount: 0,
    ),
  ];

  @override
  Future<List<DeckWithCounts>> getDecksWithCounts({String? parentId}) async =>
      decks;
}

class _FakeReviewRepository extends ReviewRepository {
  @override
  Future<int> countNewCardsStarted({required DateTime since}) async => 0;

  @override
  Future<Map<DateTime, int>> countByStudyDay() async => {};
}

class _FakeCardRepository extends CardRepository {
  @override
  Future<Map<DateTime, int>> getDueDateCounts() async => {};
}

class _FakeEraser implements StudyDataEraser {
  _FakeEraser(this.decks);

  final _FakeDeckRepository decks;
  bool fails = false;
  bool? clearedAccount;

  /// Holds the delete until completed.
  Completer<void>? gate;

  @override
  Future<void> eraseAccountAndDevice() => _erase(account: true);

  @override
  Future<void> eraseDevice() => _erase(account: false);

  Future<void> _erase({required bool account}) async {
    await gate?.future;
    if (fails) throw StateError('disk full');
    clearedAccount = account;
    decks.decks = [];
  }
}

class _FakeReminderScheduler implements DueReminderScheduler {
  int calls = 0;

  @override
  Future<void> rescheduleAll() async => calls++;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Lapse',
      packageName: 'co.lapseapp.lapse',
      version: '0.0.0',
      buildNumber: '0',
      buildSignature: '',
    );
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
          syncRejectionsProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('hiding furigana is off until turned on, and remembered', (
    tester,
  ) async {
    await pumpSettings(tester);
    final toggle = find.descendant(
      of: find
          .ancestor(
            of: find.text('Hide furigana until you flip'),
            matching: find.byType(Row),
          )
          .first,
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(toggle).value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('cards.hide_furigana'), isTrue);
  });

  testWidgets('opens the tutorial', (tester) async {
    tester.view.physicalSize = const Size(600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
          syncRejectionsProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: Routes.settings,
            routes: [
              GoRoute(
                path: Routes.settings,
                builder: (_, _) => const SettingsScreen(),
              ),
              GoRoute(
                path: Routes.tutorial,
                builder: (_, _) => const Scaffold(body: Text('The tutorial')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('How Lapse works'));
    await tester.pumpAndSettle();

    expect(find.text('The tutorial'), findsOneWidget);
  });

  testWidgets('shows only sections with working controls', (tester) async {
    await pumpSettings(tester);

    for (final section in [
      'Account',
      'Sync',
      'Cards',
      'Notifications',
      'Data',
    ]) {
      expect(find.text(section), findsWidgets, reason: section);
    }
    for (final action in ['Back up', 'Restore', 'Delete']) {
      expect(find.widgetWithText(OutlinedButton, action), findsOneWidget);
    }
    for (final removed in [
      'FSRS parameters',
      'Theme',
      'Tooltips',
      'Reduced motion',
      'Continue with Google',
      'Continue with Apple',
      'Delete account',
      'Due today',
      '1 day before',
      '1 week before',
    ]) {
      expect(find.text(removed), findsNothing, reason: removed);
    }
  });

  testWidgets('offers reminder controls where reminders are supported', (
    tester,
  ) async {
    await pumpSettings(tester);

    expect(find.text('Reminder time'), findsOneWidget);
    expect(find.text('Not available on this platform'), findsNothing);
  });

  testWidgets(
    'says reminders are unavailable on Linux',
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
    (tester) async {
      await pumpSettings(tester);

      expect(find.text('Due card reminders'), findsOneWidget);
      expect(find.text('Not available on this platform'), findsOneWidget);
      expect(find.text('Reminder time'), findsNothing);
    },
  );

  testWidgets('remembers the brackets chosen for furigana', (tester) async {
    await pumpSettings(tester);
    expect(find.text('Type 食（た）べる to show た above 食'), findsOneWidget);

    await tester.tap(find.text('（ ）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('「 」').last);
    await tester.pumpAndSettle();
    expect(find.text('Type 食「た」べる to show た above 食'), findsOneWidget);

    // A new scope reads the setting from storage again.
    await tester.pumpWidget(const SizedBox());
    await pumpSettings(tester);
    expect(find.text('Type 食「た」べる to show た above 食'), findsOneWidget);
  });

  testWidgets('remembers how many new cards to start per day', (tester) async {
    await pumpSettings(tester);
    expect(find.text('20'), findsOneWidget);

    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('50').last);
    await tester.pumpAndSettle();
    expect(find.text('50'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpSettings(tester);
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('shows a daily limit that is not one of the choices', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'study.new_cards_per_day': 12});

    await pumpSettings(tester);

    expect(find.text('12'), findsOneWidget);
  });

  group('delete all study data', () {
    late _FakeEraser eraser;
    late _FakeReminderScheduler reminders;

    /// Opens Settings on top of the deck list and asks to delete everything.
    Future<void> openDialog(
      WidgetTester tester, {
      bool signedIn = false,
    }) async {
      tester.view.physicalSize = const Size(600, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final decks = _FakeDeckRepository();
      eraser = _FakeEraser(decks);
      reminders = _FakeReminderScheduler();
      final router = GoRouter(
        routes: [
          GoRoute(path: Routes.home, builder: (_, _) => const DeckListScreen()),
          GoRoute(
            path: Routes.settings,
            builder: (_, _) => const SettingsScreen(),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            syncServiceProvider.overrideWith(
              () => _FakeSyncServiceNotifier(canSync: signedIn),
            ),
            syncRejectionsProvider.overrideWith((ref) async => []),
            deckRepositoryProvider.overrideWithValue(decks),
            cardRepositoryProvider.overrideWithValue(_FakeCardRepository()),
            reviewRepositoryProvider.overrideWith(
              (ref) => _FakeReviewRepository(),
            ),
            studyDataEraserProvider.overrideWithValue(eraser),
            dueReminderSchedulerProvider.overrideWithValue(reminders),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Spanish'), findsOneWidget);

      router.push(Routes.settings);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pump();
    }

    /// Lets the delete end and its toast close.
    Future<void> finish(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
    }

    testWidgets('empties the deck list at once', (tester) async {
      await openDialog(tester);
      await confirm(tester);
      await finish(tester);

      expect(find.byType(DeckListScreen), findsOneWidget);
      expect(find.text('Spanish'), findsNothing);
      expect(reminders.calls, 1);
    });

    testWidgets('stays in Settings when it fails', (tester) async {
      await openDialog(tester);
      eraser.fails = true;
      await confirm(tester);
      // The toast is added after a frame, then slides in.
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.textContaining('disk full'), findsOneWidget);
      await finish(tester);

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.text('Deleting…'), findsNothing);
      expect(reminders.calls, 0);
    });

    testWidgets('clears the account too when signed in', (tester) async {
      await openDialog(tester, signedIn: true);
      expect(
        find.textContaining('from your account and this device. Your other'),
        findsOneWidget,
      );
      await confirm(tester);
      await finish(tester);

      expect(eraser.clearedAccount, isTrue);
    });

    testWidgets('says the account is kept when signed out', (tester) async {
      await openDialog(tester);
      expect(find.textContaining("You're not signed in"), findsOneWidget);
      await confirm(tester);
      await finish(tester);

      expect(eraser.clearedAccount, isFalse);
    });

    testWidgets('blocks the app until it is done', (tester) async {
      await openDialog(tester);
      final gate = eraser.gate = Completer<void>();
      await confirm(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Deleting…'), findsOneWidget);
      final surface = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Material),
      );
      expect(tester.getSize(surface.first).height, lessThan(150));

      await tester.binding.handlePopRoute();
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Deleting…'), findsOneWidget);

      gate.complete();
      await finish(tester);
      expect(find.byType(DeckListScreen), findsOneWidget);
    });
  });
}
