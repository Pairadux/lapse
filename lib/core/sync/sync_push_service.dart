import 'package:flutter/foundation.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/supabase/supabase_config.dart';
import 'package:lapse/core/sync/sync_adapter.dart';
import 'package:lapse/core/sync/sync_rejections.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/decks/data/deck_repository.dart';
import 'package:lapse/features/study/data/review_repository.dart';
import 'package:lapse/features/study/data/review_session_summary_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pushes locally-changed rows to Supabase.
///
/// Tables are pushed sequentially (decks → cards → reviews → summaries)
/// to satisfy foreign-key constraints. Each table's rows are paginated
/// (1000 per request) so large offline-accumulated changes don't produce
/// oversized payloads.
///
/// A network or auth failure stops the push: already-synced pages keep
/// their status and the rest retry next cycle. A page the server refuses
/// for a data reason is retried row by row instead, so one bad row can't
/// block the others; the refused rows are marked rejected (see
/// [SyncRejectionStore]) and later tables still push.
class SyncPushService {
  /// Page size for chunked upserts. Keeps payloads reasonable and allows
  /// partial progress if the connection drops mid-sync.
  static const _pageSize = 1000;

  final DeckRepository _deckRepo;
  final CardRepository _cardRepo;
  final ReviewRepository _reviewRepo;
  final ReviewSessionSummaryRepository _summaryRepo;
  final SyncRejectionStore _rejectionStore;
  final SupabaseClient? _clientOverride;

  SyncPushService({
    DeckRepository? deckRepo,
    CardRepository? cardRepo,
    ReviewRepository? reviewRepo,
    ReviewSessionSummaryRepository? summaryRepo,
    SyncRejectionStore? rejectionStore,
    SupabaseClient? client,
  }) : _deckRepo = deckRepo ?? DeckRepository(),
       _cardRepo = cardRepo ?? CardRepository(),
       _reviewRepo = reviewRepo ?? ReviewRepository(),
       _summaryRepo = summaryRepo ?? ReviewSessionSummaryRepository(),
       _rejectionStore = rejectionStore ?? SyncRejectionStore(),
       _clientOverride = client;

  /// Pushes all pending local changes to Supabase.
  ///
  /// Returns `true` unless a table failed for a network or auth reason.
  /// Rows the server rejects don't count as a failure.
  Future<bool> push() async => (await pushWithDetail()).ok;

  /// Like [push], but returns a [SyncResult] with error detail on failure.
  /// The review [holdReviewId], if given, stays pending for a later push.
  Future<SyncResult> pushWithDetail({String? holdReviewId}) async {
    final client = _clientOverride;
    if (client == null) {
      if (!SupabaseConfig.isConfigured) {
        debugPrint('[SyncPush] Supabase not configured — skipping push');
        return const SyncResult.failure('Supabase not configured');
      }
      if (SupabaseConfig.client.auth.currentSession == null) {
        debugPrint('[SyncPush] No active session — skipping push');
        return const SyncResult.failure('Not signed in');
      }
      return _pushAll(SupabaseConfig.client, holdReviewId);
    }
    return _pushAll(client, holdReviewId);
  }

  /// Executes the sequential push across all tables using [client].
  Future<SyncResult> _pushAll(
    SupabaseClient client,
    String? holdReviewId,
  ) async {
    debugPrint('[SyncPush] Starting push...');

    // Sequential push in FK-dependency order. If a table fails for a network
    // or auth reason, stop — subsequent tables would fail too.

    // Safety net: stamp user_id on any rows that slipped through without one.
    final authUid = client.auth.currentUser?.id;

    final tables = <_TablePushConfig>[
      _TablePushConfig(
        label: 'decks',
        table: DatabaseConstants.tableDecks,
        pkColumn: DatabaseConstants.colDeckId,
        hasUpdatedAt: true,
        getUnsynced: () async =>
            (await _deckRepo.getUnsynced()).map((d) => d.toMap()).toList(),
        upsert: (rows) => client
            .from(DatabaseConstants.tableDecks)
            .upsert(rows, onConflict: DatabaseConstants.colDeckId),
        markSynced: (rows) => _deckRepo.markSynced({
          for (final r in rows)
            r[DatabaseConstants.colDeckId] as String:
                r[DatabaseConstants.colUpdatedAt] as String,
        }),
      ),
      _TablePushConfig(
        label: 'cards',
        table: DatabaseConstants.tableCards,
        pkColumn: DatabaseConstants.colCardId,
        hasUpdatedAt: true,
        getUnsynced: () async =>
            (await _cardRepo.getUnsynced()).map((c) => c.toMap()).toList(),
        upsert: (rows) => client
            .from(DatabaseConstants.tableCards)
            .upsert(rows, onConflict: DatabaseConstants.colCardId),
        markSynced: (rows) => _cardRepo.markSynced({
          for (final r in rows)
            r[DatabaseConstants.colCardId] as String:
                r[DatabaseConstants.colUpdatedAt] as String,
        }),
      ),
      _TablePushConfig(
        label: 'reviews',
        table: DatabaseConstants.tableReviews,
        pkColumn: DatabaseConstants.colReviewId,
        hasUpdatedAt: false,
        getUnsynced: () async => (await _reviewRepo.getUnsynced())
            .where((r) => r.reviewId != holdReviewId)
            .map((r) => r.toMap())
            .toList(),
        upsert: (rows) => client
            .from(DatabaseConstants.tableReviews)
            .upsert(
              rows,
              onConflict: DatabaseConstants.colReviewId,
              ignoreDuplicates: true,
            ),
        markSynced: (rows) => _reviewRepo.markSynced(
          rows.map((r) => r[DatabaseConstants.colReviewId] as String).toList(),
        ),
      ),
      _TablePushConfig(
        label: 'session_summaries',
        table: DatabaseConstants.tableReviewSessionSummary,
        pkColumn: DatabaseConstants.colSessionId,
        hasUpdatedAt: true,
        getUnsynced: () async =>
            (await _summaryRepo.getUnsynced()).map((s) => s.toMap()).toList(),
        upsert: (rows) => client
            .from(DatabaseConstants.tableReviewSessionSummary)
            .upsert(rows, onConflict: DatabaseConstants.colSessionId),
        markSynced: (rows) => _summaryRepo.markSynced({
          for (final r in rows)
            r[DatabaseConstants.colSessionId] as String:
                r[DatabaseConstants.colUpdatedAt] as String,
        }),
      ),
    ];

    final stats = <String, int>{};
    var rejected = 0;

    for (final table in tables) {
      final result = await _pushTable(table, authUid);
      if (result.error != null) {
        return SyncResult.failure('${table.label}: ${result.error}');
      }
      stats[table.label] = result.count;
      rejected += result.rejected;
    }
    await _rejectionStore.removeResolved();

    final totalPushed = stats.values.fold(0, (a, b) => a + b);
    final parts = stats.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.value} ${e.key}')
        .toList();
    var message = totalPushed == 0
        ? 'Nothing to push'
        : 'Pushed ${parts.join(', ')}';
    if (rejected > 0) {
      message += ". $rejected couldn't sync (see Settings)";
    }
    debugPrint('[SyncPush] $message');
    return SyncResult.success(message);
  }

  /// Pushes a single table's pending rows in pages of [_pageSize].
  ///
  /// [getUnsynced] returns SQLite-format maps; they are converted via
  /// [SyncAdapter.toSupabaseRow] before upserting. Each page is upserted
  /// and marked synced independently. If the server refuses a page for a
  /// data reason ([isRowRejection]), its rows are retried one at a time and
  /// the refused ones marked rejected. Any other error ends the table with
  /// an error; prior pages keep their synced status.
  Future<_PushTableResult> _pushTable(
    _TablePushConfig config,
    String? authUid,
  ) async {
    try {
      final localMaps = await config.getUnsynced();
      if (localMaps.isEmpty) {
        debugPrint('[SyncPush] ${config.label}: 0 pending');
        return const _PushTableResult(count: 0);
      }

      debugPrint('[SyncPush] ${config.label}: ${localMaps.length} pending');

      var pushed = 0;
      var rejected = 0;
      for (var i = 0; i < localMaps.length; i += _pageSize) {
        final end = (i + _pageSize).clamp(0, localMaps.length);
        final chunk = localMaps.sublist(i, end);
        try {
          await _upsert(config, chunk, authUid);
          pushed += chunk.length;
        } catch (e) {
          if (!isRowRejection(e)) rethrow;
          debugPrint(
            '[SyncPush] ${config.label}: page refused ($e) — retrying rows '
            'one by one',
          );
          for (final row in chunk) {
            try {
              await _upsert(config, [row], authUid);
              pushed++;
            } catch (e) {
              if (!isRowRejection(e)) rethrow;
              await _rejectionStore.markRejected(
                table: config.table,
                pkColumn: config.pkColumn,
                rowId: row[config.pkColumn] as String,
                reason: describeRejection(e as PostgrestException),
                updatedAt: config.hasUpdatedAt
                    ? row[DatabaseConstants.colUpdatedAt] as String
                    : null,
              );
              rejected++;
            }
          }
        }
      }

      debugPrint(
        '[SyncPush] ${config.label}: $pushed pushed, $rejected rejected',
      );
      return _PushTableResult(count: pushed, rejected: rejected);
    } catch (e, st) {
      debugPrint('[SyncPush] ${config.label} FAILED: $e\n$st');
      return _PushTableResult(count: 0, error: e.toString());
    }
  }

  /// Upserts [rows] (SQLite format) and marks them synced locally.
  Future<void> _upsert(
    _TablePushConfig config,
    List<Map<String, dynamic>> rows,
    String? authUid,
  ) async {
    final supabaseRows = rows.map(SyncAdapter.toSupabaseRow).toList();
    // Safety net: stamp empty user_id with auth uid before sending
    if (authUid != null) {
      for (final row in supabaseRows) {
        final uid = row[DatabaseConstants.colUserId];
        if (uid == null || uid == '') {
          row[DatabaseConstants.colUserId] = authUid;
        }
      }
    }
    await config.upsert(supabaseRows);
    await config.markSynced(rows);
  }
}

class _TablePushConfig {
  final String label;
  final String table;
  final String pkColumn;

  /// Whether rows carry `updated_at`, used to guard status changes against
  /// edits made mid-push. Reviews are immutable and have none.
  final bool hasUpdatedAt;
  final Future<List<Map<String, dynamic>>> Function() getUnsynced;
  final Future<void> Function(List<Map<String, dynamic>>) upsert;
  final Future<void> Function(List<Map<String, dynamic>>) markSynced;

  const _TablePushConfig({
    required this.label,
    required this.table,
    required this.pkColumn,
    required this.hasUpdatedAt,
    required this.getUnsynced,
    required this.upsert,
    required this.markSynced,
  });
}

class _PushTableResult {
  final int count;
  final int rejected;
  final String? error;

  const _PushTableResult({required this.count, this.rejected = 0, this.error});
}
