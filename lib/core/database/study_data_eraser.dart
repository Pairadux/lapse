import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/supabase/supabase_config.dart';
import 'package:lapse/core/sync/sync_pull_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final studyDataEraserProvider = Provider<StudyDataEraser>(
  (ref) => StudyDataEraser(),
);

/// Deletes all study data, from the account and from this device.
class StudyDataEraser {
  static const _accountTimeout = Duration(seconds: 30);

  final DatabaseHelper _dbHelper;
  final SupabaseClient? _clientOverride;

  StudyDataEraser({DatabaseHelper? dbHelper, SupabaseClient? client})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance,
      _clientOverride = client;

  /// Empties the signed-in account, then this device. Run it with
  /// `SyncServiceNotifier.withoutSync`, so no sync uploads or downloads rows
  /// in between.
  ///
  /// The account goes first: with only the device cleared, the next sync would
  /// download everything again. If that fails, this throws an
  /// [AccountEraseException] and leaves the device as it is.
  Future<void> eraseAccountAndDevice() async {
    try {
      await _eraseAccount().timeout(_accountTimeout);
    } catch (e) {
      throw AccountEraseException(e);
    }
    await eraseDevice();
  }

  /// Empties every table. The next sync starts from scratch.
  Future<void> eraseDevice() async {
    await _dbHelper.clearAllData();
    await SyncPullService.resetLastPullTimestamp();
  }

  Future<void> _eraseAccount() async {
    final client = _clientOverride ?? SupabaseConfig.client;
    await client.rpc<void>('delete_all_study_data');
  }
}

/// The account couldn't be cleared, so this device was left as it is.
class AccountEraseException implements Exception {
  final Object cause;

  const AccountEraseException(this.cause);

  @override
  String toString() =>
      "your account couldn't be cleared, so nothing was deleted from this "
      'device ($cause)';
}
