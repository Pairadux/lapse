import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_card.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpDeckCard(WidgetTester tester, int cardCount) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeckCard(
              deck: DeckWithCounts(
                deck: Deck.create(deckName: 'Spanish'),
                cardCount: cardCount,
                dueCount: 0,
                newCount: 0,
              ),
              onTap: () {},
            ),
          ),
        ),
      );

  testWidgets('counts one card in the singular', (tester) async {
    await pumpDeckCard(tester, 1);
    expect(find.text('1 card'), findsOneWidget);

    await pumpDeckCard(tester, 2);
    expect(find.text('2 cards'), findsOneWidget);
  });
}
