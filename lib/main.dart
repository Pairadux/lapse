import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:toastification/toastification.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:window_manager/window_manager.dart';
import 'core/database/database_helper.dart';
import 'features/notifications/presentation/providers/notification_providers.dart';
import 'core/routing/app_router.dart';
import 'core/routing/page_transitions.dart';
import 'core/routing/routes.dart';
import 'core/supabase/supabase_config.dart';
import 'core/sync/sync_service.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_snack_bar.dart';
import 'core/widgets/window_title_bar.dart';
import 'features/study/data/review_repository.dart';
import 'features/tutorial/presentation/providers/tutorial_offer_provider.dart';

/// Window icon on Linux and Windows; must be listed under `assets` in
/// `pubspec.yaml` so it ships in the bundle.
const windowIconAsset = 'assets/icons/icon-other.png';

/// Adds the license of the font the app ships with to the license page, which
/// lists only those of packages by itself.
void addFontLicense() => LicenseRegistry.addLicense(() async* {
  yield LicenseEntryWithLineBreaks([
    'Archivo',
  ], await rootBundle.loadString('assets/fonts/OFL.txt'));
});

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  addFontLicense();

  if (isDesktop) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        size: const Size(1280, 720),
        minimumSize: const Size(400, 500),
        center: true,
        titleBarStyle: Platform.isMacOS
            ? TitleBarStyle.normal
            : TitleBarStyle.hidden,
      ),
      () async {
        if (Platform.isLinux || Platform.isWindows) {
          await windowManager.setIcon(windowIconAsset);
        }
        await windowManager.show();
        await windowManager.focus();
      },
    );
  }

  await SupabaseConfig.initialize();

  // Eagerly initialize the database so migrations complete before UI loads.
  await DatabaseHelper.instance.database;
  await DatabaseHelper.instance.purgeTombstones();
  await ReviewRepository().pruneToNewest();

  // Phones open on the tutorial the first time. Desktop only offers it, on home.
  final container = ProviderContainer();
  final opensTutorial =
      !isDesktop && await container.read(tutorialOfferProvider.future);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: LapseApp(
        router: createAppRouter(
          initialLocation: opensTutorial ? Routes.tutorial : Routes.home,
        ),
      ),
    ),
  );
}

class _ConnectivityToast extends ConsumerWidget {
  final Widget child;
  const _ConnectivityToast({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(syncServiceProvider.select((s) => s.isOnline), (prev, isOnline) {
      if (prev == null) return;
      if (!isOnline) {
        AppSnackBar.show(
          context,
          'You\'re offline',
          backgroundColor: AppColors.error,
        );
      } else {
        AppSnackBar.show(
          context,
          'Back online',
          duration: const Duration(seconds: 2),
        );
      }
    });
    return child;
  }
}

class LapseApp extends ConsumerWidget {
  final GoRouter router;

  const LapseApp({super.key, required this.router});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Eagerly initialize sync service so lifecycle listener starts immediately.
    ref.watch(syncServiceProvider);
    // Schedule due reminders when the app starts.
    ref.watch(notificationBootstrapProvider);

    return ToastificationWrapper(
      config: ToastificationConfig(marginBuilder: (_, _) => EdgeInsets.zero),
      child: MaterialApp.router(
        title: 'Lapse',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        routerConfig: router,
        builder: (context, child) {
          Widget content = child ?? const SizedBox();

          if (isDesktop && !Platform.isMacOS) {
            content = Column(
              children: [
                const WindowTitleBar(),
                Expanded(child: content),
              ],
            );
          }

          // Gives packages still on the legacy Material library (markdown,
          // title bar buttons, charts) the app's theme. Remove once they all
          // build on material_ui.
          // ignore: deprecated_member_use
          return MaterialUiCompatibilityBridge(
            child: _ConnectivityToast(child: content),
          );
        },
      ),
    );
  }
}
