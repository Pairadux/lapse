import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/widgets/card_table.dart';
import 'package:material_ui/material_ui.dart';

const _desktop = Size(1780, 900);
const _phone = Size(390, 844);

void main() {
  Flashcard card(String front, String back, {Duration? dueIn}) {
    final card = Flashcard.newCard(deckId: 'd1', front: front, back: back);
    return dueIn == null
        ? card
        : card.copyWith(
            cardState: CardState.review,
            dueDate: DateTime.now().toUtc().add(dueIn),
          );
  }

  Future<void> pumpTable(
    WidgetTester tester,
    List<Flashcard> cards, {
    Size window = _desktop,
    double textScale = 1,
    bool? selected,
    String? deckPath,
  }) async {
    tester.view
      ..physicalSize = window
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Column(
            children: [
              CardTableHeader(
                selecting: selected != null,
                showDeck: deckPath != null,
              ),
              for (final (index, card) in cards.indexed)
                CardTableRow(
                  card: card,
                  index: index,
                  deckPath: deckPath,
                  selected: selected,
                  onTap: () {},
                ),
            ],
          ),
        ),
      ),
    );
  }

  double left(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dx;

  for (final (name, window) in [('desktop', _desktop), ('a phone', _phone)]) {
    for (final selected in [null, true]) {
      testWidgets('the columns line up on $name, '
          '${selected == null ? 'normally' : 'while selecting'}', (
        tester,
      ) async {
        await pumpTable(
          tester,
          [card('one', 'uno'), card('a' * 300, 'b' * 300)],
          window: window,
          selected: selected,
        );

        expect(tester.takeException(), isNull);
        for (final (header, texts) in [
          ('Front', ['one', 'a' * 300]),
          ('Back', ['uno', 'b' * 300]),
        ]) {
          for (final text in texts) {
            expect(left(tester, text), left(tester, header));
          }
        }
        for (final due in find.text('New').evaluate()) {
          expect(
            tester.getTopLeft(find.byWidget(due.widget)).dx,
            left(tester, 'Due'),
          );
        }
      });
    }
  }

  for (final selected in [null, true]) {
    testWidgets('the deck and tags line up, '
        '${selected == null ? 'normally' : 'while selecting'}', (tester) async {
      final tagged = card(
        'one',
        'uno',
        dueIn: const Duration(days: 400),
      ).copyWith(tags: ['verb', 'n5']);
      for (final window in [_desktop, const Size(900, 900)]) {
        await pumpTable(
          tester,
          [tagged],
          window: window,
          selected: selected,
          deckPath: 'Spanish › Verbs',
        );

        expect(tester.takeException(), isNull);
        expect(left(tester, 'Spanish › Verbs'), left(tester, 'Deck'));
        expect(left(tester, 'verb, n5'), left(tester, 'Tags'));
      }
    });
  }

  testWidgets('leaves out the deck and tags where there is no room', (
    tester,
  ) async {
    final tagged = card('one', 'uno').copyWith(tags: ['verb']);
    for (final (window, textScale) in [
      (_phone, 1.0),
      (const Size(899, 900), 1.0),
      (const Size(1200, 900), 1.5),
    ]) {
      await pumpTable(
        tester,
        [tagged],
        window: window,
        textScale: textScale,
        deckPath: 'Spanish',
      );

      expect(tester.takeException(), isNull);
      expect(find.text('one'), findsOneWidget);
      for (final text in ['Deck', 'Spanish', 'Tags', 'verb']) {
        expect(find.text(text), findsNothing, reason: '$text in $window');
      }
    }
  });

  testWidgets('fits a phone with large text', (tester) async {
    await pumpTable(
      tester,
      [card('one', 'uno', dueIn: const Duration(days: 1))],
      window: _phone,
      textScale: 1.6,
      selected: false,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Tomorrow'), findsOneWidget);
  });

  testWidgets('shows readings and long text on one line', (tester) async {
    await pumpTable(tester, [card('食[た]べる', 'to eat\nto have a meal')]);

    expect(find.text('食べる'), findsOneWidget);
    expect(tester.widget<Text>(find.textContaining('to eat')).maxLines, 1);
  });

  testWidgets('a due card stands out', (tester) async {
    await pumpTable(tester, [
      card('one', 'uno', dueIn: const Duration(days: -2)),
      card('two', 'dos', dueIn: const Duration(days: 400)),
    ]);

    // The first one is the column's name.
    final due = tester.widget<Text>(find.text('Due').last);
    expect(due.style!.color, AppColors.error);
  });
}
