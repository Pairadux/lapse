import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_drawer.dart';

import '../../support/phone_view.dart';

void main() {
  final scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> pumpOpenDrawer(
    WidgetTester tester, {
    VoidCallback? onDataChanged,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: Routes.home,
          builder: (_, _) => Scaffold(
            key: scaffoldKey,
            drawer: AppDrawer(onDataChanged: onDataChanged),
            body: const Text('home'),
          ),
        ),
        GoRoute(
          path: Routes.stats,
          builder: (_, _) => const Scaffold(body: Text('stats screen')),
        ),
        GoRoute(
          path: Routes.importCards,
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.pop(true),
              child: const Text('finish import'),
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp.router(routerConfig: router)),
    );
    scaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
  }

  testWidgets('lists the app entries', (tester) async {
    await pumpOpenDrawer(tester);

    for (final label in [
      'All cards',
      'Stats',
      'Import',
      'Export',
      'Settings',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('Stats closes the drawer and opens the stats screen', (
    tester,
  ) async {
    await pumpOpenDrawer(tester);

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    expect(find.text('stats screen'), findsOneWidget);
    expect(scaffoldKey.currentState!.isDrawerOpen, isFalse);
  });

  testWidgets('Import opens the import screen and refreshes after it', (
    tester,
  ) async {
    var refreshes = 0;
    await pumpOpenDrawer(tester, onDataChanged: () => refreshes++);

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    expect(refreshes, 0);

    await tester.tap(find.text('finish import'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(refreshes, 1);
  });

  testWidgets('the wordmark is as wide as the entries, also next to a notch', (
    tester,
  ) async {
    usePhoneView(tester, size: const Size(844, 390));
    const notch = 59.0;
    for (final left in [0.0, notch]) {
      tester.view.padding = FakeViewPadding(left: left, bottom: 21);
      await pumpOpenDrawer(tester);

      final wordmark = tester.getRect(find.bySemanticsLabel('Lapse'));
      final entry = tester.getRect(find.widgetWithText(TextButton, 'Stats'));
      final icon = tester.getRect(find.byIcon(Icons.bar_chart));
      expect(wordmark.left, icon.left);
      expect(wordmark.left, left + Spacing.lg);
      expect(wordmark.right, entry.right - Spacing.sm);
      expect(wordmark.width, Spacing.sidebarWidth - 2 * Spacing.lg);
    }
  });

  testWidgets('a long menu ends above the phone\'s bottom bar', (tester) async {
    usePhoneView(tester, size: const Size(844, 390), bottomBar: 48);
    await pumpOpenDrawer(tester);
    await tester.drag(find.byType(AppDrawer), const Offset(0, -2000));
    await tester.pumpAndSettle();

    // Debug builds, and so tests, end the menu with a slider.
    expect(
      tester.getRect(find.byType(Slider)).bottom,
      lessThanOrEqualTo(390 - 48),
    );
  });
}
