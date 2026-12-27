import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_rejection_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/utils/count_label.dart';

/// Why sync needs the user's attention, or null while it doesn't: no account,
/// signed out on purpose, offline, or working.
final syncAttentionProvider = Provider.autoDispose<String?>((ref) {
  final sync = ref.watch(syncServiceProvider);
  if (sync.wasSignedOut) return "You've been signed out, so nothing syncs";
  if (!ref.read(syncServiceProvider.notifier).canSync) return null;

  if (sync.requiresUpdate) return 'This version of Lapse is too old to sync';
  if (sync.keepsFailing) return 'Sync keeps failing';

  final refused = ref.watch(syncRejectionsProvider).value?.length ?? 0;
  return refused > 0 ? "${countLabel(refused, 'item')} couldn't sync" : null;
});
