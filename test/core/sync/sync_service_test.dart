import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_service.dart';

/// Skips the real setup, which needs plugins and Supabase.
class _TestSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();

  set syncing(bool value) => state = state.copyWith(isSyncing: value);
}

void main() {
  group('withoutSync', () {
    late ProviderContainer container;
    late _TestSyncServiceNotifier sync;

    setUp(() {
      container = ProviderContainer(
        overrides: [
          syncServiceProvider.overrideWith(_TestSyncServiceNotifier.new),
        ],
      );
      addTearDown(container.dispose);
      sync =
          container.read(syncServiceProvider.notifier)
              as _TestSyncServiceNotifier;
    });

    bool isSyncing() => container.read(syncServiceProvider).isSyncing;

    test('keeps syncs from starting until the action ends', () async {
      final action = Completer<void>();
      final run = sync.withoutSync(() => action.future);
      expect(isSyncing(), isTrue);

      action.complete();
      await run;
      expect(isSyncing(), isFalse);
    });

    test('waits for a running sync to end', () async {
      sync.syncing = true;
      var started = false;
      final run = sync.withoutSync(() async => started = true);
      await pumpEventQueue();
      expect(started, isFalse);

      sync.syncing = false;
      await run;
      expect(started, isTrue);
    });

    test('lets syncs run again after a failure', () async {
      await expectLater(
        sync.withoutSync(() async => throw StateError('no')),
        throwsStateError,
      );
      expect(isSyncing(), isFalse);
    });
  });
}
