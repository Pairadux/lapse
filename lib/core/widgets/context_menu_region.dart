import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/spacing.dart';

/// An entry for [ContextMenuRegion], with an icon in front of its label.
PopupMenuItem<T> contextMenuItem<T>(T action, IconData icon, String label) =>
    PopupMenuItem<T>(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: Spacing.md),
          Text(label),
        ],
      ),
    );

/// Wraps a child widget with long-press and right-click context menu support.
///
/// Shows a popup menu with [menuItems], anchored at the gesture position.
class ContextMenuRegion<T> extends StatelessWidget {
  final Widget child;
  final List<PopupMenuEntry<T>> menuItems;

  /// Null turns the menu off.
  final ValueChanged<T>? onAction;

  const ContextMenuRegion({
    super.key,
    required this.menuItems,
    required this.onAction,
    required this.child,
  });

  Future<void> _show(BuildContext context, Offset globalPosition) async {
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    final action = await showMenu<T>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlayBox.size,
      ),
      items: menuItems,
    );
    if (action != null) onAction?.call(action);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onAction != null;
    return GestureDetector(
      onSecondaryTapDown: enabled
          ? (details) => _show(context, details.globalPosition)
          : null,
      onLongPressStart: enabled
          ? (details) {
              HapticFeedback.heavyImpact();
              _show(context, details.globalPosition);
            }
          : null,
      child: child,
    );
  }
}
