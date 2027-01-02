import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/dev_tools_section.dart';
import 'package:lapse/core/widgets/drawer_item.dart';
import 'package:lapse/core/widgets/drawer_route_item.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/import_export/presentation/export_flow.dart';

/// The app's navigation drawer, opened from the menu button on top-level
/// screens. Debug builds add [DevToolsSection] below the app's own entries.
class AppDrawer extends StatelessWidget {
  /// Called after something in the drawer changed local data (an import, or
  /// a debug tool), so the host screen can refresh.
  final VoidCallback? onDataChanged;

  const AppDrawer({super.key, this.onDataChanged});

  /// Closes the drawer, then runs [flow] on the screen behind it, so the
  /// flow's dialogs outlive the drawer.
  void _runOnScreen(
    BuildContext context,
    Future<void> Function(BuildContext screenContext) flow,
  ) {
    final scaffold = Scaffold.of(context);
    scaffold.closeDrawer();
    flow(scaffold.context);
  }

  @override
  Widget build(BuildContext context) => Drawer(
    // Next to a notch, on a phone held sideways, the entries move inwards.
    width: Spacing.sidebarWidth + MediaQuery.paddingOf(context).left,
    child: SafeArea(
      top: false,
      bottom: false,
      // Without a padding of its own, the list leaves room for the phone's bars.
      child: ListView(
        children: [
          const _Wordmark(),
          const DrawerRouteItem(
            icon: Icons.view_list,
            label: 'All cards',
            route: Routes.cardBrowser,
          ),
          const DrawerRouteItem(
            icon: Icons.bar_chart,
            label: 'Stats',
            route: Routes.stats,
          ),
          const _FadingDivider(),
          DrawerItem(
            icon: Icons.file_upload_outlined,
            label: 'Import',
            onTap: () => _runOnScreen(context, (screen) async {
              final imported = await screen.push<bool>(Routes.importCards);
              if (imported == true) onDataChanged?.call();
            }),
          ),
          DrawerItem(
            icon: Icons.file_download_outlined,
            label: 'Export',
            onTap: () => _runOnScreen(context, ExportFlow.exportDeck),
          ),
          const _FadingDivider(),
          const DrawerRouteItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            route: Routes.settings,
          ),
          if (kDebugMode) ...[
            const _FadingDivider(),
            DevToolsSection(onDataChanged: onDataChanged),
          ],
        ],
      ),
    ),
  );
}

/// "Lapse" with its echoes, from the left edge of the icons to the same margin
/// on the right.
class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(Spacing.lg),
    // Keeps its place while the image loads.
    child: AspectRatio(
      aspectRatio: 1280 / 504,
      child: Image.asset(
        'assets/LapseLogo.png',
        semanticLabel: 'Lapse',
        filterQuality: FilterQuality.medium,
      ),
    ),
  );
}

/// A line between two groups of entries that fades out, as everything in the
/// app does. Gray, since violet to pink marks where studying starts or ends.
class _FadingDivider extends StatelessWidget {
  const _FadingDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: Spacing.lg,
      vertical: Spacing.sm,
    ),
    child: SizedBox(
      height: 1,
      child: GradientBox(
        gradient: LinearGradient(
          colors: [AppColors.outline, AppColors.outline.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}
