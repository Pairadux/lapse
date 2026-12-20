import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/sync/sync_pull_service.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/drawer_route_item.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/decks/domain/deck.dart';

/// Debug-only tools, shown at the bottom of the app drawer in debug builds.
class DevToolsSection extends StatelessWidget {
  final VoidCallback? onDataChanged;

  const DevToolsSection({super.key, this.onDataChanged});

  Future<void> _clearDatabase(BuildContext context) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Clear database?',
      message: 'This will permanently delete all decks, cards, and reviews.',
      confirmLabel: 'Clear',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;

    await DatabaseHelper.instance.clearAllData();
    await SyncPullService.resetLastPullTimestamp();
    if (context.mounted) {
      Navigator.pop(context);
      onDataChanged?.call();
      AppSnackBar.show(context, 'Database cleared');
    }
  }

  Future<void> _loadMockData(BuildContext context) async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Load mock data?',
      message: 'This will add sample decks and cards. Existing data is kept.',
      confirmLabel: 'Load',
    );
    if (!confirmed || !context.mounted) return;

    await _insertMockData();
    if (context.mounted) {
      Navigator.pop(context);
      onDataChanged?.call();
      AppSnackBar.show(context, 'Mock data loaded');
    }
  }

  Future<void> _insertMockData() async {
    final db = await DatabaseHelper.instance.database;
    final deckRepo = DeckRepository();
    final cardRepo = CardRepository();

    // Root decks
    final spanish = Deck.create(deckName: 'Spanish');
    final programming = Deck.create(deckName: 'Programming');

    // Sub-decks
    final vocab = Deck.create(deckName: 'Vocabulary', parentId: spanish.deckId);
    final grammar = Deck.create(deckName: 'Grammar', parentId: spanish.deckId);
    final dart = Deck.create(deckName: 'Dart', parentId: programming.deckId);

    final seedDecks = [spanish, programming, vocab, grammar, dart];

    // Cards
    final mockCards = <(String, String, String)>[
      (vocab.deckId, 'Hola', 'Hello'),
      (vocab.deckId, 'Adiós', 'Goodbye'),
      (vocab.deckId, 'Gracias', 'Thank you'),
      (vocab.deckId, 'Por favor', 'Please'),
      (vocab.deckId, 'Buenos días', 'Good morning'),
      (grammar.deckId, 'Ser vs Estar', 'Ser = permanent, Estar = temporary'),
      (
        grammar.deckId,
        'Preterite vs Imperfect',
        'Preterite = completed, Imperfect = ongoing/habitual',
      ),
      (
        dart.deckId,
        'final vs const',
        'final = runtime constant, const = compile-time constant',
      ),
      (
        dart.deckId,
        'Null safety operator',
        'Use ? for nullable, ! for assertion, ?? for fallback',
      ),
      (
        dart.deckId,
        'async/await',
        'async marks a function as returning a Future, await pauses until it completes',
      ),
      (programming.deckId, 'Big O of binary search', 'O(log n)'),
      (programming.deckId, 'SOLID - S', 'Single Responsibility Principle'),
    ];

    final seedFlashcards = [
      for (final (deckId, front, back) in mockCards)
        Flashcard.newCard(deckId: deckId, front: front, back: back),
    ];

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final deck in seedDecks) {
        batch.insert(DatabaseConstants.tableDecks, deck.toMap());
      }
      for (final card in seedFlashcards) {
        batch.insert(DatabaseConstants.tableCards, card.toMap());
      }
      await batch.commit(noResult: true);
    });

    await _insertEdgeCaseData(deckRepo, cardRepo);
  }

  /// Programmatically generated edge case data for UI stress testing.
  Future<void> _insertEdgeCaseData(
    DeckRepository deckRepo,
    CardRepository cardRepo,
  ) async {
    // -- Deep nesting: 8 levels deep to stress breadcrumb scrolling --
    const nestingDepth = 8;
    String? parentId;
    String deepLeafDeckId = '';
    for (var i = 1; i <= nestingDepth; i++) {
      final deck = Deck.create(
        deckName: 'Nesting Level $i',
        parentId: parentId,
      );
      await deckRepo.create(deck);
      parentId = deck.deckId;
      deepLeafDeckId = deck.deckId;
    }
    // Add a card in the deepest deck so it's studyable
    await cardRepo.create(
      Flashcard.newCard(
        deckId: deepLeafDeckId,
        front: 'Deep card front',
        back: 'Deep card back',
      ),
    );

    // -- Max-length content: names and card text at the enforced limits --
    final maxNameDeck = Deck.create(deckName: 'A' * Deck.maxNameLength);
    await deckRepo.create(maxNameDeck);

    await cardRepo.create(
      Flashcard.newCard(
        deckId: maxNameDeck.deckId,
        front: 'F' * Flashcard.maxTextLength,
        back: 'B' * Flashcard.maxTextLength,
      ),
    );

    // -- Large card count: 200 cards to stress list rendering --
    const bulkCardCount = 200;
    final bulkDeck = Deck.create(deckName: 'Bulk Cards ($bulkCardCount)');
    await deckRepo.create(bulkDeck);

    for (var i = 1; i <= bulkCardCount; i++) {
      await cardRepo.create(
        Flashcard.newCard(
          deckId: bulkDeck.deckId,
          front: 'Card $i front',
          back: 'Card $i back',
        ),
      );
    }

    // -- Minimal content: single character to test layout with short text --
    final minimalDeck = Deck.create(deckName: 'X');
    await deckRepo.create(minimalDeck);

    await cardRepo.create(
      Flashcard.newCard(deckId: minimalDeck.deckId, front: 'A', back: 'B'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Spacing.lg,
            Spacing.sm,
            Spacing.lg,
            Spacing.xs,
          ),
          child: Text(
            'Developer',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        const DrawerRouteItem(
          icon: Icons.bug_report,
          label: 'Widget Preview',
          route: Routes.debug,
        ),
        const DrawerRouteItem(
          icon: Icons.cloud_outlined,
          label: 'Supabase Dev',
          route: Routes.devSupabase,
        ),
        ListTile(
          leading: const Icon(Icons.dataset_outlined),
          title: const Text('Load Mock Data'),
          onTap: () => _loadMockData(context),
        ),
        ListTile(
          leading: const Icon(Icons.delete_forever),
          title: const Text('Clear Database'),
          onTap: () => _clearDatabase(context),
        ),
        ListTile(
          leading: const Icon(Icons.notifications_outlined),
          title: const Text('Trigger Snackbar'),
          onTap: () {
            Scaffold.of(context).closeDrawer();
            AppSnackBar.show(context, 'Test snackbar message');
          },
        ),
        const _AnimationSpeedSlider(),
      ],
    );
  }
}

class _AnimationSpeedSlider extends StatefulWidget {
  const _AnimationSpeedSlider();

  @override
  State<_AnimationSpeedSlider> createState() => _AnimationSpeedSliderState();
}

class _AnimationSpeedSliderState extends State<_AnimationSpeedSlider> {
  double _dilation = timeDilation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.slow_motion_video, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Animation Slowdown',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              Text(
                _dilation == 1.0
                    ? 'Off'
                    : '${_dilation.toStringAsFixed(1)}x slower',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          Slider(
            value: _dilation,
            min: 1.0,
            max: 20.0,
            divisions: 38,
            onChanged: (value) {
              setState(() => _dilation = value);
              timeDilation = value;
            },
          ),
        ],
      ),
    );
  }
}
