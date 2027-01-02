import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/import_export/data/import_service_provider.dart';

/// The decks the app comes with, by name, for someone who has no cards yet.
final starterDecksProvider =
    FutureProvider.autoDispose<Map<String, List<CardData>>>((ref) async {
      final json = await rootBundle.loadString('assets/starter_decks.json');
      final parsed = ref.read(deckImportServiceProvider).parse(json);
      final decks = <String, List<CardData>>{};
      for (final card in parsed.cards) {
        (decks[card.path] ??= []).add(card);
      }
      return decks;
    });
