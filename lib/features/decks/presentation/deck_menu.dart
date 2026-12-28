import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:material_ui/material_ui.dart';

enum DeckAction { edit, delete, move }

/// The menu of a deck in a list.
final List<PopupMenuEntry<DeckAction>> deckMenuItems = [
  contextMenuItem(DeckAction.edit, Icons.edit_outlined, 'Edit'),
  contextMenuItem(DeckAction.delete, Icons.delete_outline, 'Delete'),
  contextMenuItem(DeckAction.move, Icons.folder_open_outlined, 'Move'),
];
