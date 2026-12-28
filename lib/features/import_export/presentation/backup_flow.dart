import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/account_limits.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/utils/count_label.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/progress_dialog.dart';
import 'package:lapse/features/cards/presentation/card_actions.dart';
import 'package:lapse/features/import_export/data/backup_service.dart';
import 'package:lapse/features/import_export/data/user_files.dart';
import 'package:lapse/features/import_export/domain/backup.dart';
import 'package:lapse/features/notifications/presentation/providers/notification_providers.dart';
import 'package:material_ui/material_ui.dart';

const _fileType = 'json';

/// How long the sync before a restore may take.
const _syncTimeout = Duration(minutes: 1);

/// Saves everything on this device to a file the user chooses.
Future<void> backUp(BuildContext context, WidgetRef ref) async {
  final service = ref.read(backupServiceProvider);
  final files = ref.read(userFilesProvider);
  try {
    final backup = await service.create();
    final today = backup.createdAt.toLocal().toIso8601String().split('T').first;
    final saved = await files.save(
      backup.encode(),
      name: 'lapse-backup-$today',
      type: _fileType,
      mimeType: 'application/json',
    );
    if (!saved || !context.mounted) return;
    AppSnackBar.show(context, 'Backed up ${_contents(backup)}');
  } catch (e) {
    if (context.mounted) AppSnackBar.show(context, 'Backup failed: $e');
  }
}

/// Restores a backup file the user chooses, after showing what that changes.
Future<void> restoreBackup(BuildContext context, WidgetRef ref) async {
  final service = ref.read(backupServiceProvider);
  final sync = ref.read(syncServiceProvider.notifier);
  try {
    final file = await ref.read(userFilesProvider).open(types: [_fileType]);
    if (file == null || !context.mounted) return;
    final backup = Backup.decode(file.content);
    final plan = await runWithProgress(
      context,
      'Checking the backup…',
      () async {
        await _syncFirst(sync);
        return service.plan(backup);
      },
    );
    if (!context.mounted) return;
    if (plan.isEmpty) {
      AppSnackBar.show(context, 'Everything in this backup is already here');
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Restore this backup?',
      message: _describe(
        backup,
        plan,
        date: MaterialLocalizations.of(
          context,
        ).formatShortDate(backup.createdAt.toLocal()),
        signedIn: sync.canSync,
      ),
      confirmLabel: 'Restore',
    );
    if (!confirmed || !context.mounted) return;

    await runWithProgress(
      context,
      'Restoring…',
      () => sync.withoutSync(() => service.restore(backup)),
    );
    sync.schedulePush();
    if (!context.mounted) return;
    refreshCardScreens(ref);
    unawaited(ref.read(dueReminderSchedulerProvider).rescheduleAll());
    AppSnackBar.show(context, 'Backup restored');
  } on UserFileException catch (e) {
    if (context.mounted) AppSnackBar.show(context, '$e');
  } on BackupException catch (e) {
    if (context.mounted) {
      AppSnackBar.show(context, "Can't restore this file: $e");
    }
  } catch (e) {
    if (context.mounted) AppSnackBar.show(context, 'Nothing was restored: $e');
  }
}

/// Brings this device up to date with the account, if it's signed in. A card
/// from the backup that the account has too must not look like a missing one,
/// or restoring it would undo the studying since.
Future<void> _syncFirst(SyncServiceNotifier sync) async {
  final String? error;
  try {
    error = (await sync.syncNow().timeout(_syncTimeout)).error;
  } on TimeoutException {
    throw const _SyncFirstException('no answer');
  }
  if (error != null) throw _SyncFirstException(error);
}

class _SyncFirstException implements Exception {
  final String reason;

  const _SyncFirstException(this.reason);

  @override
  String toString() =>
      "your account has to sync first, and that didn't work ($reason)";
}

String _contents(Backup backup) =>
    '${countLabel(backup.decks.length, 'deck')} and '
    '${countLabel(backup.cards.length, 'card')}';

/// What restoring [backup] changes, for the question before it.
String _describe(
  Backup backup,
  RestorePlan plan, {
  required String date,
  required bool signedIn,
}) {
  final added = [
    if (plan.decks.added.isNotEmpty)
      countLabel(plan.decks.added.length, 'deck'),
    if (plan.cards.added.isNotEmpty)
      countLabel(plan.cards.added.length, 'card'),
    if (plan.reviews.isNotEmpty) countLabel(plan.reviews.length, 'past review'),
  ];
  final updated = [
    if (plan.decks.updated.isNotEmpty)
      countLabel(plan.decks.updated.length, 'deck'),
    if (plan.cards.updated.isNotEmpty)
      countLabel(plan.cards.updated.length, 'card'),
  ];
  return [
    'This backup is from $date and has ${_contents(backup)}.',
    [
      if (added.isNotEmpty) 'Adds what is missing here: ${added.join(', ')}.',
      if (updated.isNotEmpty)
        'Replaces ${updated.join(' and ')} with a newer version.',
      'Everything else stays as it is.',
    ].join(' '),
    if (signedIn) 'The changes also sync to your account and other devices.',
    ...AccountLimits.warnings(
      decks: plan.decks.added.isEmpty ? null : plan.decksAfter,
      cards: plan.cards.added.isEmpty ? null : plan.cardsAfter,
    ),
  ].join('\n\n');
}
