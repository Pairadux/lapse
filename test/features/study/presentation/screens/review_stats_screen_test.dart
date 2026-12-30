import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/study/data/review_repository_provider.dart';
import 'package:lapse/features/study/presentation/screens/review_stats_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../support/phone_view.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this._dueInDays);

  /// How many cards are due, by days from today.
  final Map<int, int> _dueInDays;

  @override
  Future<Map<DateTime, int>> getDueDateCounts() async {
    final today = StudyDay.of(DateTime.now());
    return {
      for (final MapEntry(key: days, value: count) in _dueInDays.entries)
        DateTime(today.year, today.month, today.day + days): count,
    };
  }
}

class _FakeReviewRepository extends ReviewRepository {
  _FakeReviewRepository(this.daysAgo);

  /// How many reviews were done, by days before today.
  Map<int, int> daysAgo;

  @override
  Future<Map<DateTime, int>> countByStudyDay() async {
    final today = StudyDay.of(DateTime.now());
    return {
      for (final MapEntry(key: days, value: count) in daysAgo.entries)
        DateTime(today.year, today.month, today.day - days): count,
    };
  }
}

void main() {
  late _FakeReviewRepository reviews;

  Future<void> pumpStats(
    WidgetTester tester,
    Map<int, int> dueInDays, {
    Map<int, int> reviewedDaysAgo = const {},
  }) async {
    reviews = _FakeReviewRepository(reviewedDaysAgo);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cardRepositoryProvider.overrideWith(
            (ref) => _FakeCardRepository(dueInDays),
          ),
          reviewRepositoryProvider.overrideWith((ref) => reviews),
        ],
        child: const MaterialApp(home: ReviewStatsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  int bars(WidgetTester tester) =>
      tester.widget<BarChart>(find.byType(BarChart)).data.barGroups.length;

  testWidgets('a long interval does not stretch the chart', (tester) async {
    await pumpStats(tester, {0: 1, 3: 2, 400: 1});

    expect(bars(tester), 31, reason: 'today and the next 30 days');
    expect(find.text('1 card due after day 30'), findsOneWidget);
  });

  testWidgets('says nothing about later cards when there are none', (
    tester,
  ) async {
    await pumpStats(tester, {0: 1, 3: 2});

    expect(bars(tester), 8);
    expect(find.textContaining('due after'), findsNothing);
  });

  for (final (most, scale) in [
    (1, [0, 1, 2]),
    (5, [0, 1, 2, 3, 4, 5, 6]),
    (6, [0, 2, 4, 6, 8]),
    (23, [0, 5, 10, 15, 20, 25]),
    (30, [0, 10, 20, 30, 40]),
    (480, [0, 100, 200, 300, 400, 500]),
  ]) {
    testWidgets('the scale fits up to $most cards a day', (tester) async {
      await pumpStats(tester, {0: 1, 3: most});

      final labels = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(BarChart),
              matching: find.byType(Text),
            ),
          )
          .map((text) => int.tryParse(text.data!))
          .nonNulls;
      expect(labels, unorderedEquals(scale));
      final data = tester.widget<BarChart>(find.byType(BarChart)).data;
      expect(data.gridData.horizontalInterval, scale[1], reason: 'lines');
    });
  }

  testWidgets('shows reviews done today and the streak', (tester) async {
    await pumpStats(tester, {0: 1}, reviewedDaysAgo: {0: 12, 1: 30, 2: 5});

    expect(find.text('12'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('marks a streak that the history is too short for', (
    tester,
  ) async {
    await pumpStats(tester, {0: 1}, reviewedDaysAgo: {0: 5000, 1: 5000});

    expect(find.text('2+ days'), findsOneWidget);
  });

  testWidgets('shows what was studied when no cards are left', (tester) async {
    await pumpStats(tester, {}, reviewedDaysAgo: {0: 1});

    expect(find.text('1 day'), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
  });

  testWidgets('counts again on coming back to the app', (tester) async {
    await pumpStats(tester, {0: 1}, reviewedDaysAgo: {1: 4});
    expect(find.text('1 day'), findsOneWidget);

    reviews.daysAgo = {0: 7, 1: 4};
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text('7'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
  });

  testWidgets('without cards there is no chart', (tester) async {
    await pumpStats(tester, {});

    expect(find.byType(BarChart), findsNothing);
    expect(find.textContaining('No reviews yet'), findsOneWidget);
  });

  testWidgets('ends above the phone\'s bottom bar', (tester) async {
    usePhoneView(tester, bottomBar: 48);
    await pumpStats(tester, {0: 1, 400: 1});

    expect(
      tester.getRect(find.text('1 card due after day 30')).bottom,
      lessThanOrEqualTo(844 - 48),
    );
  });
}
