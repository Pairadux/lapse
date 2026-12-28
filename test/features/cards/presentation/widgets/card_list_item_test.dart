import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/widgets/card_list_item.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows the tags of a card that has some', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: CardListItem(
            card: Flashcard.newCard(
              deckId: 'd1',
              front: 'front',
              back: 'back',
              tags: ['verb', 'n5'],
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('verb, n5'), findsOneWidget);
  });

  testWidgets('shows a card without its furigana', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: CardListItem(
            card: Flashcard.newCard(
              deckId: 'd1',
              front: '食[た]べる',
              back: '御飯[ごはん]を食[た]べる',
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('食べる'), findsOneWidget);
    expect(find.text('御飯を食べる'), findsOneWidget);
  });

  testWidgets('marks a review due later today, but not one for tomorrow', (
    tester,
  ) async {
    final tomorrow = StudyDay.endOf(DateTime.now());

    for (final (dueDate, badges) in [
      (tomorrow.subtract(const Duration(seconds: 1)), findsOneWidget),
      (tomorrow, findsNothing),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: CardListItem(
              card: Flashcard.newCard(
                deckId: 'd1',
                front: 'front',
                back: 'back',
              ).copyWith(cardState: CardState.review, dueDate: dueDate),
              onTap: () {},
            ),
          ),
        ),
      );

      expect(find.text('Due'), badges);
    }
  });

  testWidgets('marks a card that was never studied as new, not due', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: CardListItem(
            card: Flashcard.newCard(deckId: 'd1', front: 'front', back: 'back'),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('New'), findsOneWidget);
    expect(find.text('Due'), findsNothing);
  });
}
