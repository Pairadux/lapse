import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/page_transitions.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_attention_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/screens/deck_list_screen.dart';
import 'package:lapse/features/decks/presentation/widgets/today_stack.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/presentation/screens/study_session_screen.dart';
import 'package:lapse/features/study/presentation/widgets/card_flight.dart';
import 'package:lapse/features/study/presentation/widgets/card_side.dart';
import 'package:lapse/features/study/presentation/widgets/session_summary.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _deck = Deck.create(deckName: 'Spanish');

/// One deck with cards that are due until they're rated.
class _FakeCardRepository extends CardRepository {
  final due = [
    for (final front in ['uno', 'dos', 'tres'])
      Flashcard.newCard(deckId: _deck.deckId, front: front, back: 'back'),
  ];

  /// When set, loading the cards waits for it.
  Completer<void>? holdCards;

  @override
  Future<List<Flashcard>> getDueCards(
    List<String> deckIds, {
    required int newCards,
    DateTime? asOf,
  }) async {
    final cards = [...due];
    await holdCards?.future;
    return cards;
  }

  @override
  Future<void> updateSchedule(Flashcard card) async =>
      due.removeWhere((other) => other.cardId == card.cardId);

  @override
  Future<Map<DateTime, int>> getDueDateCounts() async => {};
}

class _FakeDeckRepository extends DeckRepository {
  final _FakeCardRepository cards;

  _FakeDeckRepository(this.cards);

  @override
  Future<List<String>> getDescendantIds(String? deckId) async => [_deck.deckId];

  @override
  Future<List<DeckWithCounts>> getDecksWithCounts({String? parentId}) async => [
    DeckWithCounts(
      deck: _deck,
      cardCount: 3,
      dueCount: cards.due.length,
      newCount: 0,
    ),
  ];

  @override
  Future<({int cardCount, int dueCount, int newCount})> getAggregatedCounts(
    String? deckId,
  ) async => (cardCount: 3, dueCount: cards.due.length, newCount: 0);
}

class _FakeReviewRepository extends ReviewRepository {
  @override
  Future<Map<DateTime, int>> countByStudyDay() async => {};

  @override
  Future<int> countNewCardsStarted({required DateTime since}) async => 0;

  @override
  Future<void> addReview(Review review) async {}
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() {}

  @override
  Future<void> pushNow({String? holdReviewId}) async {}
}

class _FakeReminderScheduler implements DueReminderScheduler {
  @override
  Future<void> rescheduleAll() async {}
}

/// Wide, but with today in two rows, as the test font is too wide for one.
const _desktop = Size(1000, 788);

Future<_FakeCardRepository> _pumpHome(
  WidgetTester tester, {
  Size size = _desktop,
  AccessibilityFeatures accessibility = const FakeAccessibilityFeatures(),
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.accessibilityFeaturesTestValue = accessibility;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final cards = _FakeCardRepository();
  final router = GoRouter(
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const DeckListScreen()),
      GoRoute(
        path: Routes.studyAll,
        pageBuilder: (_, state) {
          final takeoff = (state.extra! as Map)['takeoff'] as CardTakeoff?;
          return CardFlightPage(
            key: state.pageKey,
            hasFlight: takeoff != null,
            child: StudySessionScreen(
              deckName: 'All decks',
              deckIds: [_deck.deckId],
              takeoff: takeoff,
            ),
          );
        },
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cardRepositoryProvider.overrideWithValue(cards),
        deckRepositoryProvider.overrideWithValue(_FakeDeckRepository(cards)),
        reviewRepositoryProvider.overrideWithValue(_FakeReviewRepository()),
        syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
        syncAttentionProvider.overrideWithValue(null),
        dueReminderSchedulerProvider.overrideWithValue(
          _FakeReminderScheduler(),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return cards;
}

/// Presses Study, and draws frames until the session is on screen. Calls
/// [onFrame] after each.
Future<void> _study(
  WidgetTester tester, {
  Future<void> Function()? onFrame,
}) async {
  await tester.tap(find.text('Study'));
  final screen = find.byType(StudySessionScreen);
  for (var i = 0; i < 5 && screen.evaluate().isEmpty; i++) {
    await tester.pump();
    await onFrame?.call();
  }
  expect(screen, findsOneWidget);
}

Future<Color> _colorAt(WidgetTester tester, Offset point) async {
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
  final pixel = await tester.runAsync(() async {
    final image = await layer.toImage(point & const Size(1, 1));
    final bytes = await image.toByteData();
    image.dispose();
    return bytes!;
  });
  return Color(0xFF000000 | pixel!.getUint32(0) >> 8);
}

Future<void> _rateAll(WidgetTester tester) async {
  while (find.byType(SessionSummary).evaluate().isEmpty) {
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await tester.pumpAndSettle();
  }
}

Future<void> _wait(WidgetTester tester, int milliseconds) =>
    tester.pump(Duration(milliseconds: milliseconds));

/// What shows [text] on a card in flight.
Finder _inFlight(String text) => find.descendant(
  of: find.byType(CardFlight),
  matching: find.text(text, findRichText: true),
);

/// The card itself, where the one in flight will land.
final _landed = find.text('uno', findRichText: true).hitTestable();

EchoStack _todayStack(WidgetTester tester) => tester.widget<EchoStack>(
  find.descendant(
    of: find.byType(TodayStack, skipOffstage: false),
    matching: find.byType(EchoStack, skipOffstage: false),
    skipOffstage: false,
  ),
);

/// How visible the widget at [finder] is, from 0 to 1.
double _opacityOf(WidgetTester tester, Finder finder) => tester
    .widgetList<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)),
    )
    .fold(1, (opacity, widget) => opacity * widget.opacity);

void main() {
  testWidgets('the top card leaves the stack, turns over and lands as the '
      'first question', (tester) async {
    await _pumpHome(tester);
    final number = find.descendant(
      of: find.byType(TodayStack),
      matching: find.text('3'),
    );
    final start = tester.getCenter(number);
    final besideNumber = start - const Offset(0, 30);
    final color = await _colorAt(tester, besideNumber);
    // It takes off where it lay, and is never gone for a frame.
    await _study(
      tester,
      onFrame: () async => expect(await _colorAt(tester, besideNumber), color),
    );
    expect(_todayStack(tester).hasTopCard, isFalse);
    expect(
      tester.getCenter(_inFlight('3')),
      within(distance: .01, from: start),
    );
    expect(_inFlight('uno'), findsNothing, reason: 'the back is down');

    await _wait(tester, 310);
    expect(_inFlight('3'), findsOneWidget);
    await _wait(tester, 30);
    expect(_inFlight('3'), findsNothing);
    expect(_inFlight('uno'), findsOneWidget);
    expect(_opacityOf(tester, _landed), 0);

    await _wait(tester, 255);
    final end = tester.getCenter(_inFlight('uno'));
    await _wait(tester, 10);
    expect(_inFlight('uno'), findsNothing);
    expect(_opacityOf(tester, _landed), 1);
    expect(tester.getCenter(_landed), within(distance: .5, from: end));

    await tester.pumpAndSettle();
    expect(find.byType(CardFlight), findsNothing);
  });

  testWidgets('the question is only laid out once on its way', (tester) async {
    await _pumpHome(tester);
    await _study(tester);
    await _wait(tester, 16);

    var builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is CardSide) builds++;
    };
    for (var i = 0; i < 60; i++) {
      await _wait(tester, 16);
    }
    debugOnRebuildDirtyWidget = null;
    expect(builds, 0);
  });

  testWidgets('is blank until the card is loaded', (tester) async {
    final cards = await _pumpHome(tester);
    cards.holdCards = Completer();
    await _study(tester);
    await _wait(tester, 400);
    expect(find.byType(CardFlight), findsOneWidget);
    expect(find.byType(CardSide), findsNothing);
    final blank = find.descendant(
      of: find.byType(CardFlight),
      matching: find.byType(Card),
    );
    expect(tester.getSize(blank).height, greaterThan(400));

    cards.holdCards!.complete();
    await tester.pump();
    await tester.pump();
    expect(_inFlight('uno'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(_landed, findsOneWidget);
  });

  testWidgets('a key pressed on the way turns the card over once it lands', (
    tester,
  ) async {
    final cards = await _pumpHome(tester);
    await _study(tester);
    await _wait(tester, 300);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await _wait(tester, 100);
    // Too early: nobody has seen the answer yet.
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await _wait(tester, 190);
    expect(_inFlight('uno'), findsOneWidget);

    await _wait(tester, 20);
    expect(_landed, findsOneWidget, reason: 'it starts to turn over now');
    await tester.pumpAndSettle();
    expect(find.text('back', findRichText: true), findsOneWidget);
    expect(cards.due, hasLength(3));
  });

  testWidgets('a card flies back to the stack after the session', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _study(tester);
    await tester.pumpAndSettle();
    await _rateAll(tester);

    // The stacks slide together first.
    double distance() =>
        (tester.getCenter(find.text('Again')) -
                tester.getCenter(find.text('Easy')))
            .distance;
    final apart = distance();
    await tester.tap(find.text('Done'));
    await tester.pump();
    // A second tap changes nothing.
    await tester.tap(find.text('Done'));
    await _wait(tester, 150);
    expect(distance(), lessThan(apart * .6));
    final meetingPoint = tester.getCenter(find.byType(AlignTransition).first);

    await _wait(tester, 60);
    await tester.pump();
    final check = find.descendant(
      of: find.byType(CardFlight),
      matching: find.byIcon(Icons.check),
    );
    await tester.pump();
    expect(check, findsOneWidget);
    expect(tester.getCenter(check).dx, closeTo(meetingPoint.dx, 1));

    await _wait(tester, 490);
    expect(find.byType(StudySessionScreen), findsNothing);
    expect(check, findsOneWidget);
    await _wait(tester, 20);
    expect(check, findsNothing);
    final landed = _todayStack(tester);
    expect(landed.hasTopCard, isTrue);

    // The cards behind slide out from under it.
    await tester.pumpAndSettle();
    expect(_todayStack(tester).step, greaterThan(landed.step));
    expect(find.byType(CardFlight), findsNothing);
  });

  testWidgets('the next session can start while the card still flies back', (
    tester,
  ) async {
    await _pumpHome(tester);
    final stack = tester.state<TodayStackState>(find.byType(TodayStack));
    stack.flyBackFrom(const Offset(500, 400));
    await tester.pump();
    await _wait(tester, 200);
    expect(find.byType(CardFlight), findsOneWidget);

    expect(stack.takeOff(), isNotNull);
    await tester.pump();
    expect(find.byType(CardFlight), findsNothing);
    expect(find.byType(EchoStack).hitTestable(), findsWidgets);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('leaving early puts the card back without a flight', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _study(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End'));
    await tester.pump();
    await tester.pump();

    expect(_todayStack(tester).hasTopCard, isTrue);
    expect(find.byType(CardFlight), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(StudySessionScreen), findsNothing);
  });

  testWidgets('nothing flies back if no card was rated', (tester) async {
    final cards = await _pumpHome(tester);
    cards.holdCards = Completer();
    await _study(tester);
    await _wait(tester, 100);
    cards.holdCards!.completeError(StateError('disk error'));
    await tester.pumpAndSettle();
    expect(find.text('No cards rated'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CardFlight), findsNothing);
    await tester.pumpAndSettle();
    expect(_todayStack(tester).hasTopCard, isTrue);
    // The error's toast has to finish.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  for (final (system, accessibility) in const [
    ('Android and Linux', FakeAccessibilityFeatures(disableAnimations: true)),
    ('iPhones', FakeAccessibilityFeatures(reduceMotion: true)),
  ]) {
    testWidgets('pages only fade with reduced motion on $system', (
      tester,
    ) async {
      await _pumpHome(tester, accessibility: accessibility);
      await _study(tester);
      expect(find.byType(CardFlight), findsNothing);
      expect(_todayStack(tester).hasTopCard, isTrue);
      await _wait(tester, 151);
      await tester.pump();
      expect(find.byType(DeckListScreen), findsNothing);

      await tester.pumpAndSettle();
      await _rateAll(tester);
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(CardFlight), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(StudySessionScreen), findsNothing);
    });
  }

  testWidgets('a stack that has scrolled out of view stays as it is', (
    tester,
  ) async {
    await _pumpHome(tester, size: const Size(390, 280));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -60));
    await tester.pumpAndSettle();
    await _study(tester);
    expect(find.byType(CardFlight), findsNothing);
    expect(_todayStack(tester).hasTopCard, isTrue);
    await tester.pumpAndSettle();
  });
}
