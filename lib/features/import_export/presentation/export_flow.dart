import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/import_export/data/export_service.dart';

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

      if (Platform.isAndroid || Platform.isIOS) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$safeName.csv');
        await file.writeAsString(csv);
        await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
        exported = true;
      } else {
        final location = await getSaveLocation(
          suggestedName: '$safeName.csv',
          acceptedTypeGroups: [
            const XTypeGroup(label: 'CSV', extensions: ['csv']),
          ],
        );
        if (location != null) {
          final file = File(location.path);
          await file.writeAsString(csv);
          exported = true;
        }
      }
    } catch (e) {
      if (context.mounted) AppSnackBar.show(context, 'Export failed: $e');
      return;
    }
    if (exported && context.mounted) {
      AppSnackBar.show(context, 'Export complete');
    }
  }
}
