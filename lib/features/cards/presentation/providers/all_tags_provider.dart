import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';

/// Every tag in use, and those they sit inside, in alphabetical order.
final allTagsProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(cardRepositoryProvider).getAllTags(),
);
