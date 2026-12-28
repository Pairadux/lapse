import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:lapse/features/cards/presentation/providers/card_browser_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:material_ui/material_ui.dart';

enum CardAction { edit, delete, move, select }

/// The menu of a card in a list.
final List<PopupMenuEntry<CardAction>> cardMenuItems = [
  contextMenuItem(CardAction.edit, Icons.edit_outlined, 'Edit'),
  contextMenuItem(CardAction.delete, Icons.delete_outline, 'Delete'),
  contextMenuItem(CardAction.move, Icons.folder_open_outlined, 'Move'),
  contextMenuItem(CardAction.select, Icons.check_circle_outline, 'Select'),
];

/// Asks for a deck and moves [cards] there. Returns false if it was cancelled
/// or failed.
Future<bool> moveCards(
  BuildContext context,
  WidgetRef ref,
  List<Flashcard> cards,
) async {
  final cardRepo = ref.read(cardRepositoryProvider);
  final sync = ref.read(syncServiceProvider.notifier);
  try {
    final decks = await ref.read(deckRepositoryProvider).getAll();
    if (!context.mounted) return false;
    final deckIds = {for (final card in cards) card.deckId};
    final targetId = await DeckPickerDialog.show(
      context: context,
      decks: decks,
      excludeIds: const {},
      currentParentId: deckIds.length == 1 ? deckIds.single : null,
      showRoot: false,
      title: 'Move to',
      confirmLabel: 'Move',
    );
    if (targetId == null) return false;

    final moved = await cardRepo.moveAll([
      for (final card in cards) card.cardId,
    ], targetId);
    sync.schedulePush();
    if (!context.mounted) return true;
    refreshCardScreens(ref);
    AppSnackBar.show(context, 'Moved ${countLabel(moved, 'card')}');
    return true;
  } catch (e) {
    if (context.mounted) AppSnackBar.show(context, 'Action failed: $e');
    return false;
  }
}

/// Asks whether to delete [cards], and does. Returns false if it was cancelled
/// or failed.
Future<bool> deleteCards(
  BuildContext context,
  WidgetRef ref,
  List<Flashcard> cards,
) async {
  final cardRepo = ref.read(cardRepositoryProvider);
  final sync = ref.read(syncServiceProvider.notifier);
  final single = cards.length == 1;
  try {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: single ? 'Delete card?' : 'Delete ${cards.length} cards?',
      message: single
          ? 'This card will be deleted.'
          : 'These cards will be deleted.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed) return false;

    await cardRepo.deleteAll([for (final card in cards) card.cardId]);
    sync.schedulePush();
    if (context.mounted) refreshCardScreens(ref);
    return true;
  } catch (e) {
    if (context.mounted) AppSnackBar.show(context, 'Action failed: $e');
    return false;
  }
}

/// Reloads the lists and counts that show cards, after a change to several.
void refreshCardScreens(WidgetRef ref) {
  ref.invalidate(deckListProvider);
  ref.invalidate(deckDetailProvider);
  ref.invalidate(filteredCardsProvider);
  ref.invalidate(allTagsProvider);
}
