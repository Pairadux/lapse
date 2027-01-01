import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/dashed_outline.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_icon.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  DeckWithCounts deck({int cards = 50, int due = 0, int unstarted = 0}) =>
      DeckWithCounts(
        deck: Deck.create(deckName: 'Japanese'),
        cardCount: cards,
        dueCount: due,
        newCount: unstarted,
      );

  test('goes by the started cards, whatever the daily limit leaves', () {
    expect(deck().fadedShare, 0);
    expect(deck(due: 50).fadedShare, 1);
    expect(
      deck(cards: 241, due: 10, unstarted: 201).limitNew(20).fadedShare,
      10 / 40,
    );
    expect(deck(unstarted: 50).limitNew(20).fadedShare, isNull);
    expect(deck(cards: 0).fadedShare, isNull);
  });

  Future<void> pump(WidgetTester tester, DeckWithCounts deck) =>
      tester.pumpWidget(
        MaterialApp(
          home: Center(child: DeckIcon(fadedShare: deck.fadedShare, size: 44)),
        ),
      );

  testWidgets('drifts apart as cards come due, until it fills its size', (
    tester,
  ) async {
    var lastStep = 0.0;
    for (final due in [0, 10, 50]) {
      await pump(tester, deck(due: due));
      final stack = find.byType(EchoStack);
      final step = tester.widget<EchoStack>(stack).step;
      expect(step, greaterThan(lastStep), reason: '$due due');
      lastStep = step;

      expect(tester.getSize(find.byType(DeckIcon)), const Size(44, 44));
    }
    expect(
      tester.getSize(find.byType(EchoStack)).height,
      moreOrLessEquals(44),
      reason: 'fills the icon once every card is due',
    );
  });

  testWidgets('is an outline until a card is started', (tester) async {
    for (final unstarted in [deck(unstarted: 50), deck(cards: 0)]) {
      await pump(tester, unstarted);
      expect(find.byType(DashedOutline), findsOneWidget);
      expect(find.byType(EchoStack), findsNothing);
    }
  });
}
