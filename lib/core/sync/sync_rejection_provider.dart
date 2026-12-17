import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_rejections.dart';

export 'package:lapse/core/sync/sync_rejections.dart';

final syncRejectionStoreProvider = Provider<SyncRejectionStore>((ref) {
  return SyncRejectionStore();
});

/// Rows the server refused. Refreshed after every sync cycle.
final syncRejectionsProvider = FutureProvider.autoDispose<List<SyncRejection>>(
  (ref) => ref.watch(syncRejectionStoreProvider).list(),
);
