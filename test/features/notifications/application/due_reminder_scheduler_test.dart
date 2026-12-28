import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/data/card_repository.dart';
import 'package:lapse/features/notifications/application/due_reminder_scheduler.dart';
import 'package:lapse/features/notifications/application/notification_service.dart';
import 'package:lapse/features/notifications/data/notification_prefs_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCardRepository extends CardRepository {
  _FakeCardRepository(this._days);

  final List<DateTime> _days;

  @override
  Future<List<DateTime>> getDistinctDueDates() async => _days;
}

class _FakeNotificationService implements NotificationService {
  final List<DateTime> scheduled = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<void> cancelDueReminders(Iterable<int> ids) async {}

  @override
  Future<void> scheduleDueReminder({
    required int id,
    required String title,
    required String body,
    required DateTime whenLocal,
  }) async => scheduled.add(whenLocal);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<List<DateTime>> remindersAt(int hour) async {
    SharedPreferences.setMockInitialValues({
      'notifications.enabled': true,
      'notifications.hour': hour,
      'notifications.minute': 0,
    });
    final service = _FakeNotificationService();
    await DueReminderScheduler(
      cardRepository: _FakeCardRepository([DateTime(2026, 6, 16)]),
      notificationService: service,
      prefsStore: NotificationPrefsStore(),
      now: () => DateTime(2026, 6, 15, 12),
    ).rescheduleAll();
    return service.scheduled;
  }

  test('reminds on the day cards are due', () async {
    expect(await remindersAt(9), [DateTime(2026, 6, 16, 9)]);
  });

  test('a reminder before 4am waits until the cards are due', () async {
    expect(await remindersAt(1), [DateTime(2026, 6, 17, 1)]);
  });
}
