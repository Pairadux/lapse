import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/widgets/app_drawer.dart';

void main() {
  final scaffoldKey = GlobalKey<ScaffoldState>();

  Future<void> pumpOpenDrawer(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: Routes.home,
          builder: (_, _) => Scaffold(
            key: scaffoldKey,
            drawer: const AppDrawer(),
            body: const Text('home'),
          ),
        ),
        GoRoute(
          path: Routes.stats,
          builder: (_, _) => const Scaffold(body: Text('stats screen')),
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
}
