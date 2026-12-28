import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/utils/study_day.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/study/presentation/screens/review_stats_screen.dart';
import 'package:material_ui/material_ui.dart';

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

void main() {
  Future<void> pumpStats(WidgetTester tester, Map<int, int> dueInDays) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cardRepositoryProvider.overrideWith(
            (ref) => _FakeCardRepository(dueInDays),
          ),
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

  testWidgets('without cards there is no chart', (tester) async {
    await pumpStats(tester, {});

    expect(find.byType(BarChart), findsNothing);
    expect(find.textContaining('No reviews yet'), findsOneWidget);
  });
}
