import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/widgets/card_list_item.dart';
import 'package:material_ui/material_ui.dart';

void main() {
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
}
