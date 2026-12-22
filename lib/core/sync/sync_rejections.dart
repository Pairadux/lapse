import 'package:lapse/core/database/database_constants.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/domain/sync_status.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A local row the server refused, as listed in Settings.
class SyncRejection {
  /// What the row is: 'Deck', 'Card', 'Review', or 'Study session'.
  final String kind;
  final String label;
  final String reason;

  const SyncRejection({
    required this.kind,
    required this.label,
    required this.reason,
  });
}

/// Whether [error] means the server refused the data itself (a constraint,
/// a row limit, or a row-level security check) rather than a network or auth
/// failure, which should just be retried on the next sync.
///
/// Only RLS violations count among SQLSTATE 42501 errors: "permission denied"
/// for a whole table means the request wasn't authenticated, not a bad row.
bool isRowRejection(Object error) {
  if (error is! PostgrestException) return false;
  final code = error.code ?? '';
  return code.startsWith('22') ||
      code.startsWith('23') ||
      (code == '42501' && error.message.contains('row-level security'));
}

/// Server CHECK constraints (see the create_schema migration) and what to
/// tell the user about each.
const _constraintReasons = {
  'chk_front_not_empty': 'The front is empty',
  'chk_back_not_empty': 'The back is empty',
  'chk_front_length': 'The front is longer than 2,000 characters',
  'chk_back_length': 'The back is longer than 2,000 characters',
  'chk_deck_name_not_empty': 'The deck name is empty',
  'chk_deck_name_length': 'The deck name is longer than 100 characters',
};

/// A short, user-facing explanation of a rejection from [isRowRejection].
String describeRejection(PostgrestException error) {
  final message = error.message;
  for (final entry in _constraintReasons.entries) {
    if (message.contains(entry.key)) return entry.value;
  }
  if (message.startsWith('Row limit exceeded')) {
    return message.replaceFirst('Row limit exceeded', 'Account limit reached');
  }
  if (error.code == '23503') return "Its deck or card isn't on the server";
  if (error.code == '42501') {
    return 'The server refused it: its deck may not have synced, '
        'or it belongs to another account';
  }
  return message;
}

/// A synced table whose rows can be rejected, and how to label them.
class _RejectableTable {
  final String table;
  final String pkColumn;
  final String kind;

  /// SQL for the row's label; `t` is the row's table.
  final String labelSql;

  const _RejectableTable(this.table, this.pkColumn, this.kind, this.labelSql);
}

const _rejectableTables = [
  _RejectableTable(
    DatabaseConstants.tableDecks,
    DatabaseConstants.colDeckId,
    'Deck',
    't.${DatabaseConstants.colDeckName}',
  ),
  _RejectableTable(
    DatabaseConstants.tableCards,
    DatabaseConstants.colCardId,
    'Card',
    't.${DatabaseConstants.colFront}',
  ),
  _RejectableTable(
    DatabaseConstants.tableReviews,
    DatabaseConstants.colReviewId,
    'Review',
    '(SELECT c.${DatabaseConstants.colFront} '
        'FROM ${DatabaseConstants.tableCards} c '
        'WHERE c.${DatabaseConstants.colCardId} = '
        't.${DatabaseConstants.colCardId})',
  ),
  _RejectableTable(
    DatabaseConstants.tableReviewSessionSummary,
    DatabaseConstants.colSessionId,
    'Study session',
    't.${DatabaseConstants.colDate}',
  ),
];

/// Tracks rows the server refused, so they stop blocking sync and can be
/// listed in Settings. A row leaves this state when it's edited or retried
/// (which makes it pending again) and the server then accepts it.
class SyncRejectionStore {
  final DatabaseHelper _dbHelper;

  SyncRejectionStore({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Marks a row rejected and records [reason]. When [updatedAt] is given, a
  /// row edited since it was read stays pending (the same guard as
  /// `markSynced`), so the edit gets its own attempt.
  Future<void> markRejected({
    required String table,
    required String pkColumn,
    required String rowId,
    required String reason,
    String? updatedAt,
  }) async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      final changed = await txn.update(
        table,
        {DatabaseConstants.colSyncStatus: SyncStatus.rejected.name},
        where: updatedAt == null
            ? '$pkColumn = ?'
            : '$pkColumn = ? AND ${DatabaseConstants.colUpdatedAt} = ?',
        whereArgs: [rowId, ?updatedAt],
      );
      if (changed == 0) return;
      await txn.insert(DatabaseConstants.tableSyncRejections, {
        DatabaseConstants.colTableName: table,
        DatabaseConstants.colRowId: rowId,
        DatabaseConstants.colReason: reason,
        DatabaseConstants.colRejectedAt: DateTime.now()
            .toUtc()
            .toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Makes every rejected row pending, so the next push sends them all again,
  /// decks before the cards that need them.
  Future<void> retryAll() async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      for (final t in _rejectableTables) {
        await txn.update(
          t.table,
          {DatabaseConstants.colSyncStatus: SyncStatus.pending.name},
          where: '${DatabaseConstants.colSyncStatus} = ?',
          whereArgs: [SyncStatus.rejected.name],
        );
      }
    });
  }

  /// Deletes reasons for rows that are no longer rejected (edited, then
  /// accepted, or purged).
  Future<void> removeResolved() async {
    final db = await _dbHelper.database;
    await db.transaction((txn) async {
      for (final t in _rejectableTables) {
        await txn.rawDelete(
          'DELETE FROM ${DatabaseConstants.tableSyncRejections} '
          'WHERE ${DatabaseConstants.colTableName} = ? '
          'AND ${DatabaseConstants.colRowId} NOT IN ('
          'SELECT ${t.pkColumn} FROM ${t.table} '
          'WHERE ${DatabaseConstants.colSyncStatus} = ?)',
          [t.table, SyncStatus.rejected.name],
        );
      }
    });
  }

  /// Every currently rejected row with its reason, newest first.
  Future<List<SyncRejection>> list() async {
    final db = await _dbHelper.database;
    final selects = [
      for (final t in _rejectableTables)
        "SELECT '${t.kind}' AS kind, ${t.labelSql} AS label, "
            'r.${DatabaseConstants.colReason} AS reason, '
            'r.${DatabaseConstants.colRejectedAt} AS rejected_at '
            'FROM ${DatabaseConstants.tableSyncRejections} r '
            'JOIN ${t.table} t ON t.${t.pkColumn} = '
            'r.${DatabaseConstants.colRowId} '
            "WHERE r.${DatabaseConstants.colTableName} = '${t.table}' "
            "AND t.${DatabaseConstants.colSyncStatus} = "
            "'${SyncStatus.rejected.name}'",
    ];
    final rows = await db.rawQuery(
      '${selects.join(' UNION ALL ')} ORDER BY rejected_at DESC',
    );
    return [
      for (final row in rows)
        SyncRejection(
          kind: row['kind'] as String,
          label: row['label'] as String? ?? '',
          reason: row['reason'] as String,
        ),
    ];
  }
}
