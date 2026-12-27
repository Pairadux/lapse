import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_attention_provider.dart';
import 'package:lapse/core/sync/sync_rejection_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  _FakeSyncServiceNotifier(this._state, this.canSync);

  final SyncState _state;

  @override
  final bool canSync;

  @override
  SyncState build() => _state;
}

void main() {
  Future<String?> attention(
    SyncState state, {
    bool signedIn = true,
    int refused = 0,
  }) async {
    final container = ProviderContainer(
      overrides: [
        syncServiceProvider.overrideWith(
          () => _FakeSyncServiceNotifier(state, signedIn),
        ),
        syncRejectionsProvider.overrideWith(
          (ref) async => List.filled(
            refused,
            const SyncRejection(kind: 'Card', label: '', reason: ''),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(syncAttentionProvider, (_, _) {});
    await pumpEventQueue();
    return container.read(syncAttentionProvider);
  }

  test('stays quiet when nothing needs doing', () async {
    expect(await attention(const SyncState()), isNull);
    expect(await attention(const SyncState(failures: 1)), isNull);
    expect(
      await attention(const SyncState(failures: 5, isOnline: false)),
      isNull,
      reason: 'offline',
    );
    expect(
      await attention(
        const SyncState(failures: 5),
        signedIn: false,
        refused: 2,
      ),
      isNull,
      reason: 'no account, or signed out on purpose',
    );
  });

  test('says what is wrong', () async {
    expect(
      await attention(const SyncState(wasSignedOut: true), signedIn: false),
      contains('signed out'),
    );
    expect(
      await attention(const SyncState(requiresUpdate: true)),
      contains('too old'),
    );
    expect(await attention(const SyncState(failures: 2)), 'Sync keeps failing');
    expect(
      await attention(const SyncState(), refused: 1),
      "1 item couldn't sync",
    );
  });
}
