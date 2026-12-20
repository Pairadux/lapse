import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/import_export/data/import_service.dart';

export 'package:lapse/features/import_export/data/import_service.dart';

final deckImportServiceProvider = Provider<DeckImportService>((ref) {
  return DeckImportService(
    ref.watch(deckRepositoryProvider),
    ref.watch(cardRepositoryProvider),
  );
});
