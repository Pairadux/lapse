import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/import_export/data/export_service.dart';
import 'package:lapse/features/import_export/data/import_service.dart';

/// The CSV import and export flows: pickers, options, file I/O, and the
/// outcome shown to the user.
///
/// Each flow shows dialogs on [BuildContext] across several awaits, so pass
/// a context that outlives it (a screen's, not a drawer's or a menu's).
abstract class ImportExportFlows {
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

  /// Imports a CSV file under a deck the user picks, then reports what was
  /// imported and which rows were skipped. Calls [onImported] after an
  /// import that ran, whether or not it skipped rows.
  static Future<void> importCsv(
    BuildContext context, {
    VoidCallback? onImported,
  }) async {
    final deckRepo = DeckRepository();
    final allDecks = await deckRepo.getAll();

    if (!context.mounted) return;
    final parentId = await DeckPickerDialog.show(
      context: context,
      decks: allDecks,
      excludeIds: {},
      showRoot: true,
      title: 'Import destination',
      allowReselect: true,
    );
    if (parentId == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (result == null || result.files.isEmpty) return;

    if (!context.mounted) return;
    final skipDuplicates = await _showImportOptionsDialog(context);
    if (skipDuplicates == null) return;

    final file = File(result.files.single.path!);
    final importer = DeckImportService(deckRepo, CardRepository());

    try {
      final result = await importer.importDeckFromCSV(
        file,
        parentDeckId: parentId.isEmpty ? null : parentId,
        skipDuplicates: skipDuplicates,
      );
      onImported?.call();
      if (context.mounted) {
        if (result.skippedRows.isEmpty) {
          AppSnackBar.show(context, _importSummary(result));
        } else {
          _showSkippedRowsDialog(context, result);
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.show(context, 'Import failed: $e');
      }
    }
  }

  static String _importSummary(ImportResult result) {
    final cards = result.importedCount == 1 ? 'card' : 'cards';
    final summary = 'Imported ${result.importedCount} $cards';
    if (result.duplicateCount == 0) return summary;
    return '$summary, skipped ${result.duplicateCount} duplicate'
        '${result.duplicateCount == 1 ? '' : 's'}';
  }

  /// Lists the rows an import skipped, with the reason for each.
  static void _showSkippedRowsDialog(
    BuildContext context,
    ImportResult result,
  ) {
    final skipped = result.skippedRows;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import finished'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_importSummary(result)}. '
                'Skipped ${skipped.length} row${skipped.length == 1 ? '' : 's'}:',
              ),
              const SizedBox(height: Spacing.sm),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: skipped.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                    child: Text(
                      'Row ${skipped[index].rowNumber}: '
                      '${skipped[index].reason}',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Shows import options dialog. Returns `true` to skip duplicates,
  /// `false` to import all, or `null` if cancelled.
  static Future<bool?> _showImportOptionsDialog(BuildContext context) {
    var skipDuplicates = false;
    return showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Import options'),
          content: CheckboxListTile(
            value: skipDuplicates,
            onChanged: (v) => setState(() => skipDuplicates = v ?? false),
            title: const Text('Skip duplicate cards'),
            subtitle: const Text('Cards with matching front text are skipped'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(skipDuplicates),
              child: const Text('Import'),
            ),
          ],
        ),
      ),
    );
  }
}
