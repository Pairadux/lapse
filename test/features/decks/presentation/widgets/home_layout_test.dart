import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_with_counts.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_table.dart';
import 'package:lapse/features/decks/presentation/widgets/due_badge.dart';
import 'package:lapse/features/decks/presentation/widgets/today_strip.dart';
import 'package:lapse/features/study/domain/due_forecast.dart';
import 'package:lapse/features/study/domain/study_activity.dart';
import 'package:lapse/features/study/domain/today.dart';
import 'package:lapse/features/study/presentation/widgets/due_forecast_chart.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // At its real width: the test font is twice as wide.
  setUpAll(
    () => (FontLoader(
      'Archivo',
    )..addFont(rootBundle.load('assets/fonts/Archivo-ExtraBold.ttf'))).load(),
  );

  final day = StudyDay.of(DateTime.now());
  DateTime inDays(int days) =>
      DateTime(day.year, day.month, day.day + days, 12);

  Today today({int cards = 5000, int due = 0, int fresh = 0, int extra = 20}) =>
      Today(
        cardCount: cards,
        dueCount: due,
        newCount: fresh,
        newWaiting: 4000,
        extraNewCards: extra,
        activity: StudyActivity(
          {for (var i = 0; i < 60; i++) StudyDay.of(inDays(-i)): 200},
          today: day,
          historyLimit: 10000,
        ),
        forecast: DueForecast({StudyDay.of(inDays(1)): 5}, today: day),
      );

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required double width,
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = Size(width, 900)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  TodayStrip strip(Today today, {void Function(String)? onTap}) => TodayStrip(
    today: today,
    onStudy: () => onTap?.call('study'),
    onStudyExtra: () => onTap?.call('extra'),
  );

  group('the strip', () {
    // Other text is in the test font, twice as wide, so this leaves out the widths
    // right above a change of layout.
    for (final width in [360.0, 390.0, 640.0, 884.0, 1780.0]) {
      for (final textScale in [1.0, 1.5]) {
        testWidgets('fits $width px at text size $textScale', (tester) async {
          for (final today in [today(), today(due: 1234)]) {
            await pump(
              tester,
              strip(today),
              width: width,
              textScale: textScale,
            );
            expect(tester.takeException(), isNull);
            expect(find.text('60+ days'), findsOneWidget);
          }
        });
      }
    }

    testWidgets('stacks up today\'s cards, and closes up once done', (
      tester,
    ) async {
      for (final width in [390.0, 1780.0]) {
        for (final (today, onTop, cardsBehind) in [
          (today(due: 13, fresh: 20), '33', 4),
          (today(due: 3), '3', 2),
          (today(fresh: 1), '1', 0),
          (today(cards: 0), '0', 0),
        ]) {
          await pump(tester, strip(today), width: width);
          final stack = find.byType(EchoStack);
          expect(
            find.descendant(of: stack, matching: find.text(onTop)),
            findsOneWidget,
          );
          expect(
            tester.widget<EchoStack>(stack).cards,
            hasLength(1 + cardsBehind),
          );
        }
        final openWidth = tester.getSize(find.byType(EchoStack)).width;

        await pump(tester, strip(today()), width: width);
        final stack = find.byType(EchoStack);
        expect(
          find.descendant(of: stack, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
        expect(tester.widget<EchoStack>(stack).cards, hasLength(1 + 3));
        expect(tester.getSize(stack).width, openWidth + 3 * 4);
      }
    });

    testWidgets('reaches from edge to edge on phones, with a wide button', (
      tester,
    ) async {
      await pump(tester, strip(today(due: 3)), width: 390);
      final background = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == AppColors.surface,
      );
      expect(tester.getRect(background).left, 0);
      expect(tester.getRect(background).width, 390);
      expect(tester.getRect(background).top, 0);
      expect(
        tester.getSize(find.byType(FilledButton)).width,
        390 - 2 * Spacing.lg,
      );
    });

    testWidgets('leaves the forecast out on phones', (tester) async {
      await pump(tester, strip(today()), width: 390);
      expect(find.byType(DueForecastBars), findsNothing);

      await pump(tester, strip(today()), width: 1780);
      expect(find.byType(DueForecastBars), findsOneWidget);
    });

    testWidgets('shows three weeks, even with cards due only tomorrow', (
      tester,
    ) async {
      await pump(tester, strip(today()), width: 1780);
      final chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.barGroups, hasLength(21));
    });

    testWidgets('offers new cards only once done, if any are left', (
      tester,
    ) async {
      for (final width in [390.0, 884.0, 1780.0]) {
        final taps = <String>[];
        await pump(tester, strip(today(), onTap: taps.add), width: width);
        await tester.tap(find.text('Study 20 more new cards'));

        await pump(tester, strip(today(due: 3), onTap: taps.add), width: width);
        expect(find.textContaining('more new'), findsNothing);
        await tester.tap(find.text('Study'));
        expect(taps, ['extra', 'study']);

        await pump(tester, strip(today(extra: 0)), width: width);
        expect(find.textContaining('Study'), findsNothing);
      }
    });
  });

  group('the deck table', () {
    DeckWithCounts deck(
      String name, {
      int cards = 50,
      int due = 0,
      int fresh = 0,
      int? next,
    }) => DeckWithCounts(
      deck: Deck.create(deckName: name),
      cardCount: cards,
      dueCount: due,
      newCount: fresh,
      nextDue: next == null ? null : inDays(next),
    );

    testWidgets('lines up, and says how each deck stands', (tester) async {
      for (final width in [600.0, 884.0, 1780.0]) {
        await pump(
          tester,
          Column(
            children: [
              const DeckTableHeader(),
              for (final (index, deck) in [
                deck('Japanese', due: 3, fresh: 30, next: -2),
                deck('A' * 50, next: 1),
                deck('Empty', cards: 0),
              ].indexed)
                DeckTableRow(deck: deck, index: index, onTap: () {}),
            ],
          ),
          width: width,
        );

        expect(tester.takeException(), isNull);
        double left(Finder finder) => tester.getTopLeft(finder).dx;
        expect(find.text('20 of 50'), findsOneWidget);
        expect(find.text('No cards'), findsOneWidget);
        expect(find.text('–'), findsOneWidget);
        expect(left(find.text('No cards')), left(find.text('Cards started')));
        expect(left(find.byType(DueBadge)), left(find.text('To study')));
        for (final next in ['Today', 'Tomorrow', '–']) {
          expect(left(find.text(next)), left(find.text('Next review')));
        }
      }
    });
  });
}
