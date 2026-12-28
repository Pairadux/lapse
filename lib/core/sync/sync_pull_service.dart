import 'package:flutter/foundation.dart';
import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:lapse/core/supabase/supabase_config.dart';
import 'package:lapse/core/sync/sync_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pulls remote changes from Supabase into local SQLite.
///
/// Uses `last_pull_timestamp` to fetch only rows changed since the last
/// successful pull, compared against the server-stamped `server_updated_at`
/// (client-set timestamps can predate another device's cursor). Queries are
/// paginated to avoid PostgREST's `max_rows` limit (default 1000). Conflict
/// resolution is last-write-wins on `updated_at` when a local row has pending
/// changes; otherwise remote wins.
class SyncPullService {
  static const _lastPullKey = 'last_pull_timestamp';

  /// Page size for paginated Supabase queries. Matches PostgREST's default
  /// `max_rows` (1000) so pagination works without server config changes.
  static const _pageSize = 1000;

  /// How far before the cursor each pull re-checks. Postgres stamps rows at
  /// transaction start, so a write that commits after a pull read the table
  /// can land just before that pull's cursor. Re-pulling rows is harmless.
  static const _cursorOverlap = Duration(minutes: 5);

  final DatabaseHelper _dbHelper;
  final SupabaseClient? _clientOverride;

  SyncPullService({DatabaseHelper? dbHelper, SupabaseClient? client})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _clientOverride = client;

  /// Pulls all remote changes since the last successful pull.
  ///
  /// Returns `true` if all tables pulled successfully, `false` if any failed.
  /// The pull timestamp is only updated when all tables succeed.
  Future<bool> pull() async => (await pullWithDetail()).ok;

  /// Like [pull], but returns a [SyncResult] with error detail on failure.
  Future<SyncResult> pullWithDetail() async {
    final client = _clientOverride;
    if (client == null) {
      if (!SupabaseConfig.isConfigured) {
        debugPrint('[SyncPull] Supabase not configured — skipping pull');
        return const SyncResult.failure('Supabase not configured');
      }
      if (SupabaseConfig.client.auth.currentSession == null) {
        debugPrint('[SyncPull] No active session — skipping pull');
        return const SyncResult.failure('Not signed in');
      }
      return _pullAll(SupabaseConfig.client);
    }
    return _pullAll(client);
  }

  /// Executes the sequential pull across all tables using [client].
  Future<SyncResult> _pullAll(SupabaseClient client) async {
    final prefs = await SharedPreferences.getInstance();
    var lastPull = prefs.getString(_lastPullKey);

    // If we have a stored timestamp but the local DB is empty, the DB was
    // likely cleared without resetting the timestamp (e.g. reinstall, release
    // build without dev tools). Force a full pull so we don't miss data that
    // was pushed before the stale timestamp.
    if (lastPull != null) {
      final db = await _dbHelper.database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM ${DatabaseConstants.tableDecks}',
      );
      final deckCount = result.first['c'] as int;
      if (deckCount == 0) {
        debugPrint(
          '[SyncPull] Local DB is empty but last_pull_timestamp exists — forcing full sync',
        );
        lastPull = null;
      }
    }

    debugPrint(
      '[SyncPull] Starting pull (lastPull: ${lastPull ?? 'NEVER — full sync'})',
    );
    final since = lastPull == null
        ? null
        : DateTime.parse(
            lastPull,
          ).subtract(_cursorOverlap).toUtc().toIso8601String();

    final stats = <String, int>{};
    final serverTimestamps = <String>[];

    // Sequential pull in FK-dependency order.
    try {
      var result = await _pullTable(
        client: client,
        table: DatabaseConstants.tableDecks,
        pkColumn: DatabaseConstants.colDeckId,
        timestampColumn: DatabaseConstants.colUpdatedAt,
        since: since,
      );
      stats['decks'] = result.count;
      if (result.maxTimestamp != null) {
        serverTimestamps.add(result.maxTimestamp!);
      }

      result = await _pullTable(
        client: client,
        table: DatabaseConstants.tableCards,
        pkColumn: DatabaseConstants.colCardId,
        timestampColumn: DatabaseConstants.colUpdatedAt,
        since: since,
        parent: (
          table: DatabaseConstants.tableDecks,
          column: DatabaseConstants.colDeckId,
        ),
      );
      stats['cards'] = result.count;
      if (result.maxTimestamp != null) {
        serverTimestamps.add(result.maxTimestamp!);
      }

      final reviewResult = await _pullReviews(client: client, since: since);
      stats['reviews'] = reviewResult.count;
      if (reviewResult.maxTimestamp != null) {
        serverTimestamps.add(reviewResult.maxTimestamp!);
      }

      result = await _pullTable(
        client: client,
        table: DatabaseConstants.tableReviewSessionSummary,
        pkColumn: DatabaseConstants.colSessionId,
        timestampColumn: DatabaseConstants.colUpdatedAt,
        since: since,
      );
      stats['summaries'] = result.count;
      if (result.maxTimestamp != null) {
        serverTimestamps.add(result.maxTimestamp!);
      }

      // Derive pullTimestamp from the server's clock domain — the latest
      // timestamp across all pulled rows. This eliminates clock skew between
      // client and server. If nothing was pulled, don't advance the cursor;
      // next pull re-queries the same window (idempotent, no-op).
      if (serverTimestamps.isNotEmpty) {
        serverTimestamps.sort();
        await prefs.setString(_lastPullKey, serverTimestamps.last);
      }

      final totalPulled = stats.values.fold(0, (a, b) => a + b);
      final parts = stats.entries
          .where((e) => e.value > 0)
          .map((e) => '${e.value} ${e.key}')
          .toList();
      final message = totalPulled == 0
          ? 'Nothing new to pull'
          : 'Pulled ${parts.join(', ')}';
      debugPrint('[SyncPull] $message');
      return SyncResult.success(message);
    } catch (e, st) {
      debugPrint('[SyncPull] Pull failed: $e\n$st');
      return SyncResult.failure(e.toString());
    }
  }

  /// Fetches a single page of rows changed on the server after [since].
  ///
  /// Results are ordered by [pkColumn] for deterministic pagination —
  /// without ordering, Postgres may return rows in any order between
  /// requests, causing missed or duplicated rows.
  Future<List<Map<String, dynamic>>> _fetchPage(
    SupabaseClient client,
    String table,
    String pkColumn,
    String? since,
    int offset,
  ) async {
    var query = client.from(table).select();
    if (since != null) {
      query = query.gt(DatabaseConstants.colServerUpdatedAt, since);
    }
    return query.order(pkColumn).range(offset, offset + _pageSize - 1);
  }

  /// Pulls and merges rows for a standard table (decks, cards, summaries).
  /// Returns the number of *new* rows merged (inserts + conflict wins).
  /// Rows that already exist locally as `synced` are silently refreshed
  /// but not counted — they're typically echoes of data we just pushed
  /// (the server re-stamps `server_updated_at` on every write).
  ///
  /// Conflict resolution per row, comparing [timestampColumn] (`updated_at`):
  /// - No local row → insert (counted)
  /// - Local `synced` → overwrite silently (server is authoritative)
  /// - Local `pending` + remote newer → overwrite (counted)
  /// - Local `pending` + local newer → skip (local wins, pushes next cycle)
  ///
  /// Rows whose [parent] isn't on this device are left out ([_withParent]).
  ///
  /// Each page is compared and written in one transaction, so a local edit
  /// waits for the page instead of being overwritten by it.
  ///
  /// The returned `maxTimestamp` is the newest `server_updated_at` seen.
  Future<({int count, String? maxTimestamp})> _pullTable({
    required SupabaseClient client,
    required String table,
    required String pkColumn,
    required String timestampColumn,
    required String? since,
    _ParentKey? parent,
  }) async {
    final db = await _dbHelper.database;
    final columns = await _localColumns(db, table);
    var newRows = 0;
    var refreshed = 0;
    var conflictWins = 0;
    var skipped = 0;
    var offset = 0;
    String? maxTimestamp;

    debugPrint('[SyncPull] Fetching $table...');

    while (true) {
      final remoteRows = await _fetchPage(
        client,
        table,
        pkColumn,
        since,
        offset,
      );
      debugPrint(
        '[SyncPull]   $table page at offset $offset: ${remoteRows.length} rows from Supabase',
      );
      if (remoteRows.isEmpty) break;

      maxTimestamp = _latestServerTimestamp(maxTimestamp, remoteRows);

      await db.transaction((txn) async {
        final rows = parent == null
            ? remoteRows
            : await _withParent(txn, remoteRows, parent);

        // Batch-fetch local state for this page's PKs to avoid N+1 queries.
        final localIndex = await _buildLocalIndex(
          txn,
          table,
          pkColumn,
          timestampColumn,
          rows.map((r) => r[pkColumn] as String).toList(),
        );

        for (final remoteRow in rows) {
          final localRow = _toLocalRow(remoteRow, columns);
          final pk = localRow[pkColumn] as String;
          final localInfo = localIndex[pk];

          if (localInfo == null) {
            await txn.insert(table, localRow);
            newRows++;
            continue;
          }

          if (localInfo.syncStatus == SyncStatus.synced.name) {
            // Already synced — silent refresh (likely echo of our own push).
            // Use UPDATE instead of INSERT OR REPLACE to avoid triggering
            // ON DELETE CASCADE on foreign keys (e.g. cards → decks).
            await txn.update(
              table,
              localRow,
              where: '$pkColumn = ?',
              whereArgs: [pk],
            );
            refreshed++;
            continue;
          }

          // Local row has pending changes — compare timestamps.
          final remoteTimestamp = DateTime.parse(
            remoteRow[timestampColumn] as String,
          );

          if (remoteTimestamp.isAfter(localInfo.updatedAt)) {
            // Remote wins — use UPDATE to avoid CASCADE deletes.
            await txn.update(
              table,
              localRow,
              where: '$pkColumn = ?',
              whereArgs: [pk],
            );
            conflictWins++;
          } else {
            skipped++;
          }
        }
      });

      // If we got fewer rows than a full page, there are no more pages.
      if (remoteRows.length < _pageSize) break;
      offset += _pageSize;
    }

    final total = newRows + refreshed + conflictWins + skipped;
    if (total > 0) {
      debugPrint(
        '[SyncPull]   $table: $newRows new, $refreshed refreshed, '
        '$conflictWins conflict wins, $skipped skipped (local wins)',
      );
    }

    // Only count genuinely new data for the user-facing message.
    return (count: newRows + conflictWins, maxTimestamp: maxTimestamp);
  }

  /// Pulls reviews — insert-only since reviews are immutable. Reviews whose
  /// card isn't on this device are left out ([_withParent]).
  /// Returns the number of rows inserted and the newest `server_updated_at`.
  Future<({int count, String? maxTimestamp})> _pullReviews({
    required SupabaseClient client,
    required String? since,
  }) async {
    final db = await _dbHelper.database;
    final columns = await _localColumns(db, DatabaseConstants.tableReviews);
    var totalInserted = 0;
    var offset = 0;
    String? maxTimestamp;

    debugPrint('[SyncPull] Fetching reviews...');

    while (true) {
      final remoteRows = await _fetchPage(
        client,
        DatabaseConstants.tableReviews,
        DatabaseConstants.colReviewId,
        since,
        offset,
      );
      debugPrint(
        '[SyncPull]   reviews page at offset $offset: ${remoteRows.length} rows from Supabase',
      );
      if (remoteRows.isEmpty) break;

      maxTimestamp = _latestServerTimestamp(maxTimestamp, remoteRows);

      final results = await db.transaction((txn) async {
        final rows = await _withParent(txn, remoteRows, (
          table: DatabaseConstants.tableCards,
          column: DatabaseConstants.colCardId,
        ));
        final batch = txn.batch();
        for (final remoteRow in rows) {
          batch.insert(
            DatabaseConstants.tableReviews,
            _toLocalRow(remoteRow, columns),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        return batch.commit();
      });
      totalInserted += results.where((r) => r is int && r > 0).length;

      if (remoteRows.length < _pageSize) break;
      offset += _pageSize;
    }

    if (totalInserted > 0) {
      debugPrint('[SyncPull]   reviews: $totalInserted inserted');
    }

    return (count: totalInserted, maxTimestamp: maxTimestamp);
  }

  /// The columns [table] has on this device.
  static Future<Set<String>> _localColumns(Database db, String table) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    return {for (final column in info) column['name'] as String};
  }

  /// Converts [remoteRow] for SQLite, leaving out what isn't in [columns]: a
  /// newer app version can add server columns this one doesn't know, and
  /// writing them would fail the whole pull.
  static Map<String, dynamic> _toLocalRow(
    Map<String, dynamic> remoteRow,
    Set<String> columns,
  ) =>
      SyncAdapter.fromSupabaseRow(remoteRow)
        ..removeWhere((column, _) => !columns.contains(column));

  /// Returns the later of [current] and the newest `server_updated_at` in
  /// [rows], for advancing the pull cursor.
  static String? _latestServerTimestamp(
    String? current,
    List<Map<String, dynamic>> rows,
  ) {
    var latest = current;
    for (final row in rows) {
      final ts = row[DatabaseConstants.colServerUpdatedAt] as String?;
      if (ts != null && (latest == null || ts.compareTo(latest) > 0)) {
        latest = ts;
      }
    }
    return latest;
  }

  /// Returns the [rows] whose [parent] row exists on this device.
  ///
  /// Writing any other row breaks its foreign key, which would fail this pull
  /// and every one after it. Usually the parent was deleted here and purged,
  /// so its rows aren't wanted. If it was only created while this pull ran,
  /// the next pull brings both, since it re-checks [_cursorOverlap].
  Future<List<Map<String, dynamic>>> _withParent(
    DatabaseExecutor db,
    List<Map<String, dynamic>> rows,
    _ParentKey parent,
  ) async {
    final found = await _selectByIds(
      db,
      parent.table,
      parent.column,
      {for (final row in rows) row[parent.column] as String}.toList(),
      [parent.column],
    );
    final parentIds = {for (final row in found) row[parent.column]};
    final kept = rows
        .where((row) => parentIds.contains(row[parent.column]))
        .toList();
    if (kept.length < rows.length) {
      debugPrint(
        '[SyncPull]   skipped ${rows.length - kept.length} rows with no '
        'local row in ${parent.table}',
      );
    }
    return kept;
  }

  /// Selects [columns] of the rows in [table] whose [idColumn] is in [ids].
  Future<List<Map<String, Object?>>> _selectByIds(
    DatabaseExecutor db,
    String table,
    String idColumn,
    List<String> ids,
    List<String> columns,
  ) async {
    // SQLite has a limit of 999 variables per query. Chunk if needed.
    final rows = <Map<String, Object?>>[];
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
      final placeholders = List.filled(chunk.length, '?').join(', ');
      rows.addAll(
        await db.query(
          table,
          columns: columns,
          where: '$idColumn IN ($placeholders)',
          whereArgs: chunk,
        ),
      );
    }
    return rows;
  }

  /// Builds a lookup map of {pk → local row info} for conflict resolution.
  /// Only fetches the columns needed (PK, sync_status, timestamp) — not
  /// full rows.
  Future<Map<String, _LocalRowInfo>> _buildLocalIndex(
    DatabaseExecutor db,
    String table,
    String pkColumn,
    String timestampColumn,
    List<String> pks,
  ) async {
    final rows = await _selectByIds(db, table, pkColumn, pks, [
      pkColumn,
      DatabaseConstants.colSyncStatus,
      timestampColumn,
    ]);
    return {
      for (final row in rows)
        row[pkColumn] as String: _LocalRowInfo(
          syncStatus: row[DatabaseConstants.colSyncStatus] as String,
          updatedAt: DateTime.parse(row[timestampColumn] as String),
        ),
    };
  }

  /// Clears the stored pull timestamp, forcing the next pull to fetch
  /// everything. Called when local data is cleared.
  static Future<void> resetLastPullTimestamp() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastPullKey);
    debugPrint('[SyncPull] Cleared last_pull_timestamp');
  }
}

/// The table a row's foreign key points to. The key column has the same name
/// in both tables.
typedef _ParentKey = ({String table, String column});

/// Minimal info from a local row needed for conflict resolution.
class _LocalRowInfo {
  final String syncStatus;
  final DateTime updatedAt;

  const _LocalRowInfo({required this.syncStatus, required this.updatedAt});
}
