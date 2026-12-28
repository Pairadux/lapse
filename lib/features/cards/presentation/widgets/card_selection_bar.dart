import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/presentation/card_actions.dart';
import 'package:lapse/features/cards/presentation/models/card_selection.dart';
import 'package:material_ui/material_ui.dart';

/// Takes the app bar's place while cards are being selected.
class CardSelectionBar extends ConsumerWidget implements PreferredSizeWidget {
  final CardSelection selection;

  /// Null while there's nothing to select from yet.
  final VoidCallback? onSelectAll;

  /// Called to stop selecting, also once the cards are moved or deleted.
  final VoidCallback onClose;

  const CardSelectionBar({
    super.key,
    required this.selection,
    required this.onSelectAll,
    required this.onClose,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> run(
      Future<bool> Function(BuildContext, WidgetRef, List<Flashcard>) action,
    ) async {
      final done = await action(context, ref, selection.cards);
      if (done && context.mounted) onClose();
    }

    return AppBar(
      backgroundColor: AppColors.surfaceBright,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: 'Stop selecting',
        onPressed: onClose,
      ),
      title: Text('${selection.length} selected'),
      actions: [
        IconButton(
          icon: const Icon(Icons.select_all),
          tooltip: 'Select all',
          onPressed: onSelectAll,
        ),
        IconButton(
          icon: const Icon(Icons.folder_open_outlined),
          tooltip: 'Move',
          onPressed: () => run(moveCards),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete',
          onPressed: () => run(deleteCards),
        ),
      ],
    );
  }
}
