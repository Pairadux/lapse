import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/widgets/dev_tools_section.dart';
import 'package:lapse/core/widgets/drawer_route_item.dart';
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      child: ListView(
        // The header makes its own room for the status bar.
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Text('Lapse', style: theme.textTheme.titleLarge),
            ),
          ),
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
          const Divider(),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('Import'),
            onTap: () => _runOnScreen(context, (screen) async {
              final imported = await screen.push<bool>(Routes.importCards);
              if (imported == true) onDataChanged?.call();
            }),
          ),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('Export'),
            onTap: () => _runOnScreen(context, ExportFlow.exportDeck),
          ),
          const Divider(),
          const DrawerRouteItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            route: Routes.settings,
          ),
          if (kDebugMode) ...[
            const Divider(),
            DevToolsSection(onDataChanged: onDataChanged),
          ],
        ],
      ),
    );
  }
}
