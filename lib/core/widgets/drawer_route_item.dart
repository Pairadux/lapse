import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// A drawer entry that closes the drawer and pushes [route]. Highlighted
/// while [route] is the current location.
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
  Widget build(BuildContext context) {
    final currentRoute = GoRouterState.of(context).uri.toString();
    final isActive = currentRoute == route;

    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      selected: isActive,
      onTap: () {
        Navigator.pop(context);
        context.push(route);
      },
    );
  }
}
