import 'package:material_ui/material_ui.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/import_export/data/export_service.dart';
import 'package:lapse/features/import_export/data/user_files.dart';

/// The export flow: deck picker, file I/O, and the outcome shown to the user.
/// Import has its own screen, `ImportScreen`.
///
/// It shows dialogs on [BuildContext] across several awaits, so pass a
/// context that outlives it (a screen's, not a drawer's or a menu's).
abstract class ExportFlow {
  /// Exports a deck the user picks, with its sub-decks, as CSV: shared on
  /// mobile, saved to a chosen file on desktop.
  static Future<void> exportDeck(BuildContext context) async {
    final cardRepo = CardRepository();
    final deckRepo = DeckRepository();
    final allDecks = await deckRepo.getAll();

    if (!context.mounted) return;
    final selectedId = await DeckPickerDialog.show(
      context: context,
      decks: allDecks,
      excludeIds: {},
      showRoot: false,
      title: 'Export deck',
      confirmLabel: 'Export',
      allowReselect: true,
    );
    if (selectedId == null) return;
    final selectedDeck = allDecks.firstWhere((d) => d.deckId == selectedId);
    var exported = false;
    try {
      final exporter = DeckExportService();
      final csv = await exporter.exportDeckWithRepositories(
        selectedDeck,
        cardRepo,
        deckRepo,
      );

      final safeName = selectedDeck.deckName.replaceAll(
        RegExp(r'[<>:"/\\|?*]'),
        '_',
      );

      exported = await const UserFiles().save(
        csv,
        name: safeName,
        type: 'csv',
        mimeType: 'text/csv',
      );
    } catch (e) {
      if (context.mounted) AppSnackBar.show(context, 'Export failed: $e');
      return;
    }
    if (exported && context.mounted) {
      AppSnackBar.show(context, 'Export complete');
    }
  }
}
