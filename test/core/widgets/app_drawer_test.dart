import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/widgets/app_drawer.dart';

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
}
