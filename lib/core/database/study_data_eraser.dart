import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/database/database_helper.dart';
import 'package:lapse/core/sync/sync_pull_service.dart';

final studyDataEraserProvider = Provider<StudyDataEraser>(
  (ref) => StudyDataEraser(),
);

/// Deletes all study data from this device.
class StudyDataEraser {
  final DatabaseHelper _dbHelper;

  StudyDataEraser({DatabaseHelper? dbHelper})
    : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Empties every table. The next sync starts from scratch.
  Future<void> eraseDevice() async {
    await _dbHelper.clearAllData();
    await SyncPullService.resetLastPullTimestamp();
  }
}
