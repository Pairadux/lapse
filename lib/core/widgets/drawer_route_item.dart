import 'package:go_router/go_router.dart';
import 'package:lapse/core/widgets/drawer_item.dart';
import 'package:material_ui/material_ui.dart';

/// A drawer entry that closes the drawer and pushes [route].
class DrawerRouteItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String route;

  const DrawerRouteItem({
    super.key,
    required this.icon,
    required this.label,
    required this.route,
  });

  @override
  Widget build(BuildContext context) => DrawerItem(
    icon: icon,
    label: label,
    onTap: () {
      Navigator.pop(context);
      context.push(route);
    },
  );
}
