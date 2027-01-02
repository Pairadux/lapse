import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/screens/card_form_screen.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/screens/deck_detail_screen.dart';
import 'package:lapse/features/decks/presentation/screens/deck_list_screen.dart';
import 'package:lapse/features/cards/presentation/screens/card_browser_screen.dart';
import 'package:lapse/features/import_export/presentation/screens/import_screen.dart';
import 'package:lapse/features/settings/presentation/screens/settings_screen.dart';
import 'package:lapse/features/study/presentation/screens/study_session_screen.dart';
import 'package:lapse/features/study/presentation/screens/review_stats_screen.dart';
import 'package:lapse/features/study/presentation/widgets/card_flight.dart';
import 'package:lapse/features/tutorial/presentation/screens/starter_decks_screen.dart';
import 'package:lapse/features/tutorial/presentation/screens/tutorial_screen.dart';
import '../supabase/supabase_dev_screen.dart';
import '../widgets/debug_widget_screen.dart';
import 'auth_notifier.dart';
import 'page_transitions.dart';
import 'route_observer.dart';
import 'routes.dart';

final _authNotifier = AuthNotifier();

/// The app's router, opening [initialLocation] first.
GoRouter createAppRouter({String initialLocation = Routes.home}) => GoRouter(
  initialLocation: initialLocation,
  observers: [routeObserver],
  refreshListenable: _authNotifier,
  redirect: (context, state) {
    // Offline-first: no forced auth redirects. The app is fully usable
    // without an account. The redirect only prevents signed-in users from
    // seeing auth-specific routes (if we add any in the future).
    return null;
  },
  routes: [
    GoRoute(
      path: Routes.home,
      pageBuilder: (context, state) => buildPage(state, const DeckListScreen()),
    ),
    GoRoute(
      path: Routes.studyAll,
      pageBuilder: (context, state) {
        final screen = _studyScreen(state, deckIds: const []);
        return CardFlightPage(
          key: state.pageKey,
          hasFlight: screen.takeoff != null,
          child: screen,
        );
      },
    ),
    GoRoute(
      path: Routes.stats,
      pageBuilder: (context, state) =>
          buildPage(state, const ReviewStatsScreen()),
    ),
    if (kDebugMode) ...[
      GoRoute(
        path: Routes.debug,
        pageBuilder: (context, state) =>
            buildPage(state, const DebugWidgetScreen()),
      ),
      GoRoute(
        path: Routes.devSupabase,
        pageBuilder: (context, state) =>
            buildPage(state, const SupabaseDevScreen()),
      ),
    ],
    GoRoute(
      path: Routes.settings,
      pageBuilder: (context, state) => buildPage(state, const SettingsScreen()),
    ),
    GoRoute(
      path: Routes.cardBrowser,
      pageBuilder: (context, state) =>
          buildPage(state, const CardBrowserScreen()),
    ),
    GoRoute(
      path: Routes.importCards,
      pageBuilder: (context, state) => buildPage(state, const ImportScreen()),
    ),
    GoRoute(
      path: Routes.tutorial,
      pageBuilder: (context, state) => buildPage(state, const TutorialScreen()),
    ),
    GoRoute(
      path: Routes.starterDecks,
      pageBuilder: (context, state) =>
          buildPage(state, const StarterDecksScreen()),
    ),
    GoRoute(
      path: Routes.deck,
      pageBuilder: (context, state) {
        final deckId = state.pathParameters['deckId']!;
        final extra = state.extra;
        // Extra can be a Deck (simple push) or a Map with deck + ancestors.
        final deck = extra is Deck
            ? extra
            : (extra is Map<String, dynamic> ? extra['deck'] as Deck? : null);
        final ancestors = extra is Map<String, dynamic>
            ? extra['ancestors'] as List<Deck>?
            : null;
        final cardCount = extra is Map<String, dynamic>
            ? extra['cardCount'] as int?
            : null;
        final dueCount = extra is Map<String, dynamic>
            ? extra['dueCount'] as int?
            : null;
        final newCount = extra is Map<String, dynamic>
            ? extra['newCount'] as int?
            : null;
        return buildPage(
          state,
          DeckDetailScreen(
            deckId: deckId,
            deck: deck,
            initialAncestors: ancestors,
            initialCardCount: cardCount,
            initialDueCount: dueCount,
            initialNewCount: newCount,
          ),
        );
      },
      routes: [
        GoRoute(
          path: 'card/new',
          pageBuilder: (context, state) => buildPage(
            state,
            CardFormScreen(deckId: state.pathParameters['deckId']!),
          ),
        ),
        GoRoute(
          path: 'card/:cardId',
          pageBuilder: (context, state) {
            final extra = state.extra;
            final card = extra is Flashcard ? extra : null;
            return buildPage(
              state,
              CardFormScreen(
                deckId: state.pathParameters['deckId']!,
                card: card,
                confirmSave: !state.uri.queryParameters.containsKey(
                  Routes.studyingParam,
                ),
              ),
            );
          },
        ),
        GoRoute(
          path: 'study',
          pageBuilder: (context, state) {
            final deckId = state.pathParameters['deckId']!;
            return buildPage(state, _studyScreen(state, deckIds: [deckId]));
          },
        ),
      ],
    ),
  ],
);

/// The study screen for what `startStudy` passes along, with [deckIds] as the
/// fallback.
StudySessionScreen _studyScreen(
  GoRouterState state, {
  required List<String> deckIds,
}) {
  final extra = state.extra as Map<String, dynamic>?;
  return StudySessionScreen(
    deckName: extra?['name'] as String? ?? 'Study',
    deckIds: extra?['deckIds'] as List<String>? ?? deckIds,
    newCards: extra?['newCards'] as int?,
    takeoff: extra?['takeoff'] as CardTakeoff?,
  );
}
