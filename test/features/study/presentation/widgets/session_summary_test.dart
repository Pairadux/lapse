import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/widgets/dashed_outline.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/study/domain/rating.dart';
import 'package:lapse/features/study/domain/review.dart';
import 'package:lapse/features/study/domain/session_recap.dart';
import 'package:lapse/features/study/presentation/widgets/session_summary.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // At its real width: the test font is twice as wide.
  setUpAll(
    () => (FontLoader(
      'Archivo',
    )..addFont(rootBundle.load('assets/fonts/Archivo-ExtraBold.ttf'))).load(),
  );

  /// A session with these numbers of Again, Hard, Good and Easy.
  SessionRecap recap(List<int> counts) => SessionRecap([
    for (final (index, count) in counts.indexed)
      for (var i = 0; i < count; i++)
        Review(
          cardId: '${i % 25}',
          reviewedAt: DateTime(2026, 12, 30, 12),
          rating: Rating.values[index],
          scheduledDays: 1,
          elapsedDays: 0,
          state: CardState.review,
        ),
  ], today: DateTime(2026, 12, 30));

  Future<void> pump(
    WidgetTester tester,
    SessionRecap recap, {
    Size size = const Size(1320, 788),
    double textScale = 1,
    bool reduceMotion = false,
    VoidCallback? onDone,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: reduceMotion,
      );
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.dark,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SessionSummary(recap: recap, onDone: onDone ?? () {}),
          ),
        ),
      ),
    );
  }

  /// How many cards each rating's stack has, or 0 for an empty slot.
  List<int> stacks(WidgetTester tester) => [
    for (final label in ['Again', 'Hard', 'Good', 'Easy'])
      tester
              .widgetList<EchoStack>(
                find.ancestor(
                  of: find.text(label),
                  matching: find.byType(EchoStack),
                ),
              )
              .firstOrNull
              ?.count ??
          0,
  ];

  testWidgets('shows how often each rating was given', (tester) async {
    for (final (counts, cards) in [
      ([16, 10, 26, 12], [4, 3, 5, 3]),
      // Never more than there were ratings.
      ([1, 0, 4, 0], [1, 0, 4, 0]),
      // No higher than any other, however often.
      ([4000, 10, 26, 12], [5, 2, 2, 2]),
      ([1, 1, 1, 1], [1, 1, 1, 1]),
    ]) {
      await pump(tester, recap(counts));
      await tester.pumpAndSettle();

      expect(stacks(tester), cards, reason: '$counts');
      expect(
        find.byType(DashedOutline),
        findsNWidgets(counts.where((count) => count == 0).length),
      );
    }
    expect(find.text('1'), findsNWidgets(4));

    await pump(tester, recap([4000, 10, 26, 12]));
    expect(find.text('4,000'), findsOneWidget);
  });

  testWidgets('sits two by two on phones', (tester) async {
    double left(String label) => tester.getCenter(find.text(label)).dx;

    await pump(tester, recap([16, 10, 26, 12]), size: const Size(390, 823));
    await tester.pumpAndSettle();
    expect(left('Again'), left('Good'));
    expect(left('Hard'), left('Easy'));

    await pump(tester, recap([16, 10, 26, 12]));
    await tester.pumpAndSettle();
    expect(left('Good'), greaterThan(left('Hard')));
  });

  for (final size in const [Size(320, 480), Size(390, 823), Size(600, 500)]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('fits $size at text size $textScale', (tester) async {
        await pump(
          tester,
          recap([4000, 0, 400, 1]),
          size: size,
          textScale: textScale,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Done works while the stacks still drop in', (tester) async {
    var done = 0;
    await pump(tester, recap([1, 0, 4, 0]), onDone: () => done++);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Done'));
    expect(done, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('the stacks drop in, or only fade in with reduced motion', (
    tester,
  ) async {
    double top() => tester.getTopLeft(find.text('Again')).dy;

    await pump(tester, recap([1, 0, 4, 0]));
    final start = top();
    await tester.pumpAndSettle();
    expect(top(), greaterThan(start));

    await pump(tester, recap([1, 0, 4, 0]), reduceMotion: true);
    final fading = top();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(top(), fading);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
