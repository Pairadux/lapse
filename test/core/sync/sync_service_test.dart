import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_adapter.dart';
import 'package:lapse/core/sync/sync_service.dart';

/// Skips the real setup, which needs plugins and Supabase, and records each
/// exchange with the server instead of making it.
class _TestSyncServiceNotifier extends SyncServiceNotifier {
  /// 'sync' for each full sync, 'push' for each upload, with the held review.
  final runs = <String>[];
  bool fails = false;
  String? versionError;

  /// Holds exchanges until completed.
  Completer<void>? gate;

  @override
  SyncState build() => const SyncState();

  @override
  bool get canSync => true;

  @override
  Future<String?> checkMinVersion() async => versionError;

  @override
  Future<SyncResult> transfer({
    required bool pull,
    required String? holdReviewId,
  }) async {
    runs.add(pull ? 'sync' : 'push without $holdReviewId');
    await gate?.future;
    return fails
        ? const SyncResult.failure('no route')
        : const SyncResult.success('done');
  }

  set syncing(bool value) => state = state.copyWith(isSyncing: value);
  set online(bool value) => state = state.copyWith(isOnline: value);
}

void main() {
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

  SyncState state() => container.read(syncServiceProvider);
  bool isSyncing() => state().isSyncing;

  group('a sync asked for while none can start', () {
    test('runs once the running one ends, however often asked', () async {
      final gate = sync.gate = Completer<void>();
      sync.requestSync();
      await pumpEventQueue();
      for (var i = 0; i < 3; i++) {
        sync.requestSync();
      }
      expect(sync.runs, ['sync']);

      gate.complete();
      await pumpEventQueue();
      expect(sync.runs, ['sync', 'sync']);
      expect(isSyncing(), isFalse);
    });

    test('runs after a delete that kept syncs from starting', () async {
      await sync.withoutSync(() async => sync.requestSync());
      await pumpEventQueue();
      expect(sync.runs, ['sync']);
    });

    testWidgets('runs after the study session', (tester) async {
      sync.pause();
      sync.requestSync();
      await tester.pump(const Duration(minutes: 1));
      expect(sync.runs, isEmpty);

      sync.resume();
      await tester.pump(const Duration(seconds: 3));
      expect(sync.runs, ['sync']);
    });

    testWidgets('runs after a session opened just after an edit', (
      tester,
    ) async {
      sync.schedulePush();
      sync.pause();
      await tester.pump(const Duration(minutes: 1));
      expect(sync.runs, isEmpty);

      sync.resume();
      await tester.pump(const Duration(seconds: 3));
      expect(sync.runs, ['sync']);
    });

    test('sends ratings after the running one, even while studying', () async {
      final gate = sync.gate = Completer<void>();
      sync.requestSync();
      await pumpEventQueue();
      sync.pause();
      final push = sync.pushNow(holdReviewId: 'last');

      gate.complete();
      await push;
      expect(sync.runs, ['sync', 'push without last']);
    });

    test('runs for Sync now too, which gets its own result', () async {
      final gate = sync.gate = Completer<void>();
      sync.requestSync();
      await pumpEventQueue();
      final result = sync.syncNow();

      gate.complete();
      expect((await result).message, 'done');
      expect(sync.runs, ['sync', 'sync']);
    });
  });

  test('resuming after the provider is gone does nothing', () {
    sync.pause();
    sync.requestSync();
    container.dispose();
    expect(sync.resume, returnsNormally);
    expect(sync.runs, isEmpty);
  });

  group('a failed sync', () {
    testWidgets('is tried again, less often each time', (tester) async {
      sync.fails = true;
      sync.requestSync();
      await tester.pump();
      expect(sync.runs, hasLength(1));
      expect(state().keepsFailing, isFalse, reason: 'one failure is a hiccup');

      var runs = 1;
      for (final minutes in [1, 5, 15, 30, 30]) {
        await tester.pump(Duration(minutes: minutes, seconds: -1));
        expect(sync.runs, hasLength(runs), reason: 'before $minutes min');
        await tester.pump(const Duration(seconds: 1));
        expect(sync.runs, hasLength(++runs), reason: 'after $minutes min');
        expect(state().keepsFailing, isTrue);
      }

      sync.fails = false;
      await tester.pump(const Duration(minutes: 30));
      expect(state().keepsFailing, isFalse);
      expect(state().lastError, isNull);
      await tester.pump(const Duration(hours: 1));
      expect(sync.runs, hasLength(runs + 1));
    });

    testWidgets('neither counts nor repeats while offline', (tester) async {
      sync.fails = true;
      sync.online = false;
      sync.requestSync();
      await tester.pump();
      await tester.pump(const Duration(hours: 1));

      expect(sync.runs, hasLength(1));
      expect(state().failures, 0);
    });

    testWidgets('is not repeated when the app is too old', (tester) async {
      sync.versionError = 'too old';
      sync.requestSync();
      await tester.pump();
      await tester.pump(const Duration(hours: 1));

      expect(sync.runs, isEmpty);
      expect(state().requiresUpdate, isTrue);
    });
  });

  group('withoutSync', () {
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
