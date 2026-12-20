import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/sync_rejection_provider.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/settings/presentation/screens/settings_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSyncServiceNotifier extends SyncServiceNotifier {
  @override
  SyncState build() => const SyncState();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'Lapse',
      packageName: 'co.lapseapp.lapse',
      version: '0.0.0',
      buildNumber: '0',
      buildSignature: '',
    );
  });

  Future<void> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          syncServiceProvider.overrideWith(_FakeSyncServiceNotifier.new),
          syncRejectionsProvider.overrideWith((ref) async => []),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows only sections with working controls', (tester) async {
    await pumpSettings(tester);

    for (final section in ['Account', 'Sync', 'Notifications', 'Data']) {
      expect(find.text(section), findsWidgets, reason: section);
    }
    for (final removed in [
      'New cards per day',
      'FSRS parameters',
      'Theme',
      'Tooltips',
      'Reduced motion',
      'Continue with Google',
      'Continue with Apple',
      'Delete account',
      'Due today',
      '1 day before',
      '1 week before',
    ]) {
      expect(find.text(removed), findsNothing, reason: removed);
    }
  });

  testWidgets('offers reminder controls where reminders are supported', (
    tester,
  ) async {
    await pumpSettings(tester);

    expect(find.text('Reminder time'), findsOneWidget);
    expect(find.text('Not available on this platform'), findsNothing);
  });

  testWidgets(
    'says reminders are unavailable on Linux',
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
    (tester) async {
      await pumpSettings(tester);

      expect(find.text('Due card reminders'), findsOneWidget);
      expect(find.text('Not available on this platform'), findsOneWidget);
      expect(find.text('Reminder time'), findsNothing);
    },
  );
}
