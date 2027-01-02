import 'package:lapse/core/widgets/context_menu_region.dart';
import 'package:material_ui/material_ui.dart';

enum DeckAction { rename, delete, move }

/// The menu of a deck in a list.
final List<PopupMenuEntry<DeckAction>> deckMenuItems = [
  contextMenuItem(DeckAction.rename, Icons.edit_outlined, 'Rename'),
  contextMenuItem(DeckAction.delete, Icons.delete_outline, 'Delete'),
  contextMenuItem(DeckAction.move, Icons.folder_open_outlined, 'Move'),
];
