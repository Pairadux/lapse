import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../supabase/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'sync_pull_service.dart';
import 'sync_push_service.dart';
import 'sync_rejection_provider.dart';
import 'sync_realtime_service.dart';
import 'sync_adapter.dart';
import '../../features/auth/application/auth_service.dart';
import '../../features/cards/presentation/providers/all_tags_provider.dart';
import '../../features/cards/presentation/providers/card_browser_provider.dart';
import '../../features/cards/presentation/providers/card_list_provider.dart';
import '../../features/decks/presentation/providers/deck_detail_provider.dart';
import '../../features/decks/presentation/providers/deck_list_provider.dart';
import '../../features/study/presentation/providers/review_stats_provider.dart';

/// Sync orchestrator state exposed to the UI.
class SyncState {
  final bool isSyncing;
  final DateTime? lastSyncTime;
  final String? lastError;
  final bool isPaused;
  final bool isOnline;

  /// True when the server requires a newer app version than is currently running.
  final bool requiresUpdate;

  /// Failed syncs since the last one that worked, not counting offline ones.
  final int failures;

  /// True when the account was signed out without the user asking.
  final bool wasSignedOut;

  const SyncState({
    this.isSyncing = false,
    this.lastSyncTime,
    this.lastError,
    this.isPaused = false,
    this.isOnline = true,
    this.requiresUpdate = false,
    this.failures = 0,
    this.wasSignedOut = false,
  });

  /// Whether sync failed, and its automatic retry failed too.
  bool get keepsFailing => isOnline && failures >= 2;

  SyncState copyWith({
    bool? isSyncing,
    DateTime? lastSyncTime,
    String? lastError,
    bool? isPaused,
    bool? isOnline,
    bool? requiresUpdate,
    int? failures,
    bool? wasSignedOut,
    bool clearError = false,
  }) {
    return SyncState(
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      lastError: clearError ? null : (lastError ?? this.lastError),
      isPaused: isPaused ?? this.isPaused,
      isOnline: isOnline ?? this.isOnline,
      requiresUpdate: requiresUpdate ?? this.requiresUpdate,
      failures: failures ?? this.failures,
      wasSignedOut: wasSignedOut ?? this.wasSignedOut,
    );
  }
}

final syncServiceProvider = NotifierProvider<SyncServiceNotifier, SyncState>(
  SyncServiceNotifier.new,
);

/// Orchestrates sync push/pull, debounced writes, and app lifecycle triggers.
class SyncServiceNotifier extends Notifier<SyncState> {
  /// Waits before each automatic retry; the last one repeats.
  static const _retryDelays = [
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
  ];

  final _authService = AuthService();
  late final SyncPushService _pushService;
  late final SyncPullService _pullService;
  Timer? _debounceTimer;
  Timer? _retryTimer;
  Timer? _connectivityDebounce;
  AppLifecycleListener? _lifecycleListener;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  SyncRealtimeService? _realtimeService;
  StreamSubscription<AuthState>? _authSub;

  /// Whether a sync was asked for while none could start. It runs as soon as
  /// the study session or the running sync ends.
  bool _syncRequested = false;

  @override
  SyncState build() {
    _pushService = SyncPushService();
    _pullService = SyncPullService();

    _lifecycleListener = AppLifecycleListener(
      onStateChange: _onLifecycleChange,
    );

    _connectivitySub = Connectivity().onConnectivityChanged.listen(
      _onConnectivityChange,
    );

    if (SupabaseConfig.isConfigured) {
      _realtimeService = SyncRealtimeService(
        client: SupabaseConfig.client,
        onRemoteChange: _onRemoteChange,
      );

      _authSub = SupabaseConfig.client.auth.onAuthStateChange.listen(
        _onAuthChange,
        // A failed token refresh, for example. The SDK tries again, and if the
        // session is gone it reports a sign-out.
        onError: (Object error) =>
            debugPrint('[SyncService] Auth error: $error'),
      );

      // If there's already a persisted session, subscribe immediately.
      final userId = SupabaseConfig.client.auth.currentUser?.id;
      if (userId != null) {
        _realtimeService!.subscribe(userId);
      }
    }

    ref.onDispose(() {
      _debounceTimer?.cancel();
      _retryTimer?.cancel();
      _connectivityDebounce?.cancel();
      _lifecycleListener?.dispose();
      _connectivitySub?.cancel();
      _realtimeService?.dispose();
      _authSub?.cancel();
    });

    return const SyncState();
  }

  /// Whether sync can run (Supabase configured + active session).
  bool get canSync =>
      SupabaseConfig.isConfigured &&
      SupabaseConfig.client.auth.currentSession != null;

  /// Schedules a push+pull after a 3s debounce. Called by notifiers after
  /// local writes. Resets the timer on each call so rapid edits batch up.
  void schedulePush() {
    if (state.isPaused) {
      _syncRequested = true;
      return;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 3), requestSync);
  }

  /// Syncs now, or once the study session or the running sync ends. That one
  /// may already have read the rows this request is about.
  @visibleForTesting
  void requestSync() {
    if (state.isPaused || state.isSyncing) {
      _syncRequested = true;
      return;
    }
    _doSync();
  }

  /// Uploads pending changes right away without pulling, even while paused:
  /// a pull could change cards under an open study session. [holdReviewId] is
  /// left for a later sync, since an uploaded review can't be taken back.
  Future<void> pushNow({String? holdReviewId}) async {
    await _doSync(pull: false, holdReviewId: holdReviewId);
  }

  /// Runs push then pull, after the running sync if there is one. Called by
  /// the manual sync button.
  /// Returns a combined SyncResult for UI feedback.
  Future<SyncResult> syncNow() async {
    _debounceTimer?.cancel();
    return _doSync();
  }

  /// Pauses sync (for study session isolation). Requests made meanwhile, or
  /// still waiting for their debounce, run on resume.
  void pause() {
    if (_debounceTimer?.isActive ?? false) _syncRequested = true;
    _debounceTimer?.cancel();
    state = state.copyWith(isPaused: true);
  }

  /// Resumes sync after a study session, and runs the one requested while
  /// paused, if any.
  void resume() {
    state = state.copyWith(isPaused: false);
    if (_syncRequested) schedulePush();
  }

  /// Runs [action] while no sync is running, waiting for one to end first.
  /// Syncs requested meanwhile are treated as during any other sync.
  Future<void> withoutSync(Future<void> Function() action) async {
    while (state.isSyncing) {
      await _syncEnd();
    }
    state = state.copyWith(isSyncing: true);
    try {
      await action();
    } finally {
      state = state.copyWith(isSyncing: false);
      _runRequested();
    }
  }

  /// Completes when the running sync ends.
  Future<void> _syncEnd() {
    final ended = Completer<void>();
    final stopListening = listenSelf((_, next) {
      if (!next.isSyncing && !ended.isCompleted) ended.complete();
    });
    return ended.future.whenComplete(stopListening);
  }

  void _onLifecycleChange(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      debugPrint('[SyncService] App resumed — requesting sync');
      requestSync();
    }
  }

  /// Tracks the latest connectivity result for debounced evaluation.
  bool _pendingOnline = true;

  void _onConnectivityChange(List<ConnectivityResult> results) {
    _pendingOnline = !results.contains(ConnectivityResult.none);

    // Debounce to absorb rapid bounces from connectivity_plus (common on
    // macOS and during hot restart).
    _connectivityDebounce?.cancel();
    _connectivityDebounce = Timer(const Duration(seconds: 1), () {
      if (_pendingOnline == state.isOnline) return;

      state = state.copyWith(isOnline: _pendingOnline);

      if (_pendingOnline) {
        debugPrint('[SyncService] Back online — flushing pending changes');
        requestSync();
      }
    });
  }

  void _onAuthChange(AuthState data) {
    final event = data.event;
    if (event == AuthChangeEvent.signedIn ||
        event == AuthChangeEvent.initialSession) {
      final userId = data.session?.user.id;
      if (userId != null) {
        _realtimeService?.subscribe(userId);
        // Sync on sign-in and on cold launch with a persisted session.
        requestSync();
      }
      _checkSignedOut();
    } else if (event == AuthChangeEvent.tokenRefreshed) {
      // Re-subscribe so the Realtime channel picks up the fresh JWT.
      // Without this, a cold start with an expired persisted token leaves
      // the channel broken until the next manual sign-in.
      final userId = data.session?.user.id;
      if (userId != null) {
        debugPrint('[SyncService] Token refreshed — re-subscribing Realtime');
        _realtimeService?.subscribe(userId);
      }
    } else if (event == AuthChangeEvent.signedOut) {
      _realtimeService?.unsubscribe();
      _retryTimer?.cancel();
      state = state.copyWith(failures: 0, clearError: true);
      _checkSignedOut();
    }
  }

  /// Notes whether the account was signed out without the user asking.
  Future<void> _checkSignedOut() async {
    final wasSignedOut = await _authService.wasSignedOutUnexpectedly();
    if (ref.mounted) state = state.copyWith(wasSignedOut: wasSignedOut);
  }

  void _onRemoteChange() {
    debugPrint('[SyncService] Realtime notification — requesting sync');
    requestSync();
  }

  /// Compares semantic version strings (e.g. "0.3.0" < "0.4.0").
  /// Returns true if [current] is below [minimum].
  static bool _isVersionBelow(String current, String minimum) {
    final cur = current.split('.').map(int.parse).toList();
    final min = minimum.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      final c = i < cur.length ? cur[i] : 0;
      final m = i < min.length ? min[i] : 0;
      if (c < m) return true;
      if (c > m) return false;
    }
    return false;
  }

  /// Checks the server's min_app_version against the running app version.
  /// Returns null if OK, or an error message if the app is outdated.
  @visibleForTesting
  Future<String?> checkMinVersion() async {
    try {
      final row = await SupabaseConfig.client
          .from('app_config')
          .select('value')
          .eq('key', 'min_app_version')
          .maybeSingle();
      if (row == null) return null;

      final minVersion = row['value'] as String;
      final info = await PackageInfo.fromPlatform();
      if (_isVersionBelow(info.version, minVersion)) {
        return 'App version ${info.version} is below the required $minVersion. Please update.';
      }
      return null;
    } catch (e) {
      // Don't block sync if the check itself fails (e.g. network flake).
      debugPrint('[SyncService] min_app_version check failed: $e');
      return null;
    }
  }

  /// Core sync cycle: push, then pull unless [pull] is false. Waits for the
  /// running sync first, if there is one.
  Future<SyncResult> _doSync({bool pull = true, String? holdReviewId}) async {
    while (state.isSyncing) {
      await _syncEnd();
    }
    if (!canSync) {
      return const SyncResult.success('Not signed in');
    }

    _retryTimer?.cancel();
    if (pull) _syncRequested = false;
    state = state.copyWith(isSyncing: true, clearError: true);

    try {
      final versionError = await checkMinVersion();
      if (versionError != null) {
        return _onSyncFailed(versionError, requiresUpdate: true);
      }

      final result = await transfer(pull: pull, holdReviewId: holdReviewId);
      if (!result.ok) return _onSyncFailed(result.error ?? 'unknown');

      state = state.copyWith(
        isSyncing: false,
        lastSyncTime: pull ? DateTime.now() : null,
        failures: 0,
        requiresUpdate: false,
      );
      // Refresh all data providers so UI reflects pulled changes.
      // deckDetailProvider also rebuilds via its lastSyncTime watcher, but
      // explicit invalidation prevents regressions if that watcher is removed.
      ref.invalidate(deckListProvider);
      ref.invalidate(deckDetailProvider);
      ref.invalidate(cardListProvider);
      ref.invalidate(filteredCardsProvider);
      ref.invalidate(allTagsProvider);
      ref.invalidate(reviewStatsProvider);
      ref.invalidate(syncRejectionsProvider);
      _runRequested();
      return result;
    } catch (e) {
      debugPrint('[SyncService] Sync error: $e');
      return _onSyncFailed('Sync error: $e');
    }
  }

  /// Exchanges the data with the server: push, then pull unless [pull] is
  /// false.
  @visibleForTesting
  Future<SyncResult> transfer({
    required bool pull,
    required String? holdReviewId,
  }) async {
    final pushResult = await _pushService.pushWithDetail(
      holdReviewId: holdReviewId,
    );
    final pullResult = pull
        ? await _pullService.pullWithDetail()
        : const SyncResult.success('');

    if (pushResult.ok && pullResult.ok) {
      final parts = <String>[
        if (pushResult.message.isNotEmpty) pushResult.message,
        if (pullResult.message.isNotEmpty) pullResult.message,
      ];
      return SyncResult.success(
        parts.isNotEmpty ? parts.join('. ') : 'Sync complete',
      );
    }
    final errors = <String>[
      if (!pushResult.ok) 'Push: ${pushResult.error ?? 'unknown'}',
      if (!pullResult.ok) 'Pull: ${pullResult.error ?? 'unknown'}',
    ];
    return SyncResult.failure(errors.join(' | '));
  }

  /// Ends a failed sync and plans the next try. Offline, there's nothing to
  /// plan or count: coming back online syncs.
  SyncResult _onSyncFailed(String error, {bool requiresUpdate = false}) {
    final failures = state.isOnline ? state.failures + 1 : state.failures;
    state = state.copyWith(
      isSyncing: false,
      lastError: error,
      requiresUpdate: requiresUpdate,
      failures: failures,
    );
    if (state.isOnline && !requiresUpdate) {
      final delay = _retryDelays[min(failures, _retryDelays.length) - 1];
      _retryTimer = Timer(delay, requestSync);
    }
    // A push that failed partway may still have rejected some rows.
    ref.invalidate(syncRejectionsProvider);
    return SyncResult.failure(error);
  }

  /// Runs the sync that was requested while another was running, if any.
  void _runRequested() {
    if (_syncRequested && !state.isPaused) requestSync();
  }
}
