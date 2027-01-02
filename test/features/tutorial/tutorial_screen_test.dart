import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/presentation/rating_style.dart';
import 'package:lapse/features/study/presentation/widgets/flip_card.dart';
import 'package:lapse/features/tutorial/domain/tutorial_step.dart';
import 'package:lapse/features/tutorial/presentation/providers/tutorial_offer_provider.dart';
import 'package:lapse/features/tutorial/presentation/screens/tutorial_screen.dart';
import 'package:lapse/features/tutorial/presentation/widgets/card_burst.dart';
import 'package:lapse/features/tutorial/presentation/widgets/getting_started.dart';
import 'package:lapse/features/tutorial/presentation/widgets/tutorial_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/phone_view.dart';

class _FakeDeckRepository extends DeckRepository {
  final List<Deck> decks = [];

  @override
  Future<List<Deck>> getAll() async => decks;

  @override
  Future<bool> nameExistsAtLevel({
    required String name,
    String? parentId,
    String? excludeDeckId,
  }) async => false;

  @override
  Future<Deck> create(Deck deck, {Transaction? txn}) async {
    decks.add(deck);
    return deck;
  }
}

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  @override
  void schedulePush() {}
}

/// Opens the tutorial, first of all or on top of Settings. The pages it leads
/// to are stand-ins, and one tap on an import "imports" something.
Future<ProviderContainer> _open(
  WidgetTester tester, {
  bool isTouch = true,
  bool fromSettings = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      deckRepositoryProvider.overrideWithValue(_FakeDeckRepository()),
      syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
    ],
  );
  addTearDown(container.dispose);
  expect(await container.read(tutorialOfferProvider.future), isTrue);
  Widget page(String name) => Scaffold(body: Text(name));
  final router = GoRouter(
    initialLocation: fromSettings ? Routes.settings : Routes.tutorial,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => page('Home')),
      GoRoute(path: Routes.settings, builder: (_, _) => page('Settings')),
      GoRoute(
        path: Routes.tutorial,
        builder: (_, _) => TutorialScreen(touchLayout: isTouch),
      ),
      for (final route in [Routes.importCards, Routes.starterDecks])
        GoRoute(
          path: route,
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.pop(true),
              child: Text('Done at $route'),
            ),
          ),
        ),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    ),
  );
  if (fromSettings) router.push(Routes.tutorial);
  await tester.pumpAndSettle();
  return container;
}

Future<void> _flip(WidgetTester tester) async {
  await tester.tap(find.byType(FlipCard));
  await tester.pumpAndSettle();
}

Future<void> _swipe(WidgetTester tester, Rating rating) =>
    tester.timedDrag(find.byType(FlipCard), switch (rating.swipe) {
      AxisDirection.left => const Offset(-250, 0),
      AxisDirection.right => const Offset(250, 0),
      AxisDirection.up => const Offset(0, -250),
      AxisDirection.down => const Offset(0, 250),
    }, const Duration(milliseconds: 300));

/// Turns over and rates every card, up to the moment the last one is gone.
Future<void> _goThrough(WidgetTester tester, {bool isTouch = true}) async {
  for (final step in TutorialStep.all) {
    expect(find.text(step.question), findsOneWidget);
    await _flip(tester);
    expect(find.text(step.answer), findsOneWidget);
    final rating = step.rating ?? Rating.good;
    if (isTouch) {
      await _swipe(tester, rating);
    } else {
      await tester.tap(find.text(rating.label));
    }
    if (step != TutorialStep.all.last) await tester.pumpAndSettle();
  }
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump();
}

void main() {
  test('teaches every rating, and brings back the card rated Again', () {
    final ratings = [for (final step in TutorialStep.all) ?step.rating];
    expect(ratings, unorderedEquals(Rating.values));
    final forgotten = TutorialStep.all.singleWhere(
      (step) => step.rating == Rating.again,
    );
    expect(TutorialStep.all.last.question, forgotten.question);
  });

  for (final isTouch in [true, false]) {
    final layout = isTouch ? 'on a phone' : 'on desktop';

    testWidgets('$layout, the cards burst into the next page', (tester) async {
      if (isTouch) usePhoneView(tester);
      final container = await _open(tester, isTouch: isTouch);

      await _goThrough(tester, isTouch: isTouch);

      expect(find.byType(CardBurst), findsOneWidget);
      expect(container.read(tutorialOfferProvider).value, isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(TutorialSession), findsNothing);
      expect(find.text('What do you want to remember?'), findsOneWidget);
      // Nothing of the burst still covers the page or takes its taps.
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('$layout, skipping goes on without the burst', (tester) async {
      if (isTouch) usePhoneView(tester);
      final container = await _open(tester, isTouch: isTouch);

      await tester.tap(find.text('Skip'));
      await tester.pump();

      expect(find.byType(CardBurst), findsNothing);
      expect(container.read(tutorialOfferProvider).value, isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(GettingStarted), findsOneWidget);
      expect(find.byType(TutorialSession), findsNothing);
    });
  }

  testWidgets('skipping while the last card flies off shows no burst', (
    tester,
  ) async {
    usePhoneView(tester);
    await _open(tester);
    for (final step in TutorialStep.all) {
      await _flip(tester);
      await _swipe(tester, step.rating ?? Rating.good);
      if (step != TutorialStep.all.last) await tester.pumpAndSettle();
    }
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Skip'));

    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(CardBurst), findsNothing);
    }
    await tester.pumpAndSettle();
    expect(find.byType(GettingStarted), findsOneWidget);
  });

  testWidgets('with reduced motion, there is no burst', (tester) async {
    usePhoneView(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _open(tester);

    await _goThrough(tester);

    expect(find.byType(CardBurst), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(GettingStarted), findsOneWidget);
  });

  testWidgets('a card only leaves the way it asks for', (tester) async {
    usePhoneView(tester);
    await _open(tester);
    final first = TutorialStep.all.first;

    await _swipe(tester, first.rating!);
    await tester.pumpAndSettle();
    expect(find.text(first.question), findsOneWidget, reason: 'not turned yet');

    await _flip(tester);
    final place = tester.getCenter(find.byType(FlipCard));
    for (final rating in Rating.values.where((r) => r != first.rating)) {
      await _swipe(tester, rating);
      await tester.pumpAndSettle();
      expect(find.text(first.answer), findsOneWidget, reason: rating.label);
      expect(tester.getCenter(find.byType(FlipCard)), place);
    }

    await _swipe(tester, first.rating!);
    await tester.pumpAndSettle();
    expect(find.text(TutorialStep.all[1].question), findsOneWidget);
  });

  testWidgets('on desktop, keys turn cards over and rate them', (tester) async {
    await _open(tester, isTouch: false);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Lapse'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('Press 3, or Good'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pumpAndSettle();
    expect(find.text('Press 3, or Good'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pumpAndSettle();
    expect(find.text(TutorialStep.all[1].question), findsOneWidget);
  });

  testWidgets('system back skips the cards, then leaves', (tester) async {
    usePhoneView(tester);
    await _open(tester, fromSettings: true);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GettingStarted), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('"Not now" goes back to Settings if it came from there', (
    tester,
  ) async {
    await _open(tester, fromSettings: true);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
  });

  for (final (choice, route) in [
    ('Pick a starter deck', Routes.starterDecks),
    ('Import', Routes.importCards),
  ]) {
    testWidgets('"$choice" goes home once there are cards', (tester) async {
      await _open(tester, fromSettings: true);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done at $route'));
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
    });
  }

  testWidgets('"Make your own" goes home only if a deck was made', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make your own'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(GettingStarted), findsOneWidget);

    await tester.tap(find.text('Make your own'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Birds');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(667, 375)]) {
    testWidgets('fits a small phone with large text at $size', (tester) async {
      usePhoneView(tester, size: size);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester);

      await _goThrough(tester);
      await tester.pumpAndSettle();

      expect(find.byType(GettingStarted), findsOneWidget);
    });
  }
}
