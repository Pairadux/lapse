import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/notifications/application/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('supports reminders only on Android, iOS, and macOS', () {
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      expect(
        NotificationService.isSupported,
        {
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }.contains(platform),
        reason: platform.name,
      );
    }
  });

  test('does nothing on Linux instead of throwing', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    final service = NotificationService();

    await service.initialize();
    await service.cancelDueReminders([20261219]);
    await service.scheduleDueReminder(
      id: 20261220,
      title: 'Cards ready to review',
      body: 'You have cards to review today.',
      whenLocal: DateTime.now().add(const Duration(days: 1)),
    );
    expect(await service.requestPermissions(), isFalse);
  });
}
