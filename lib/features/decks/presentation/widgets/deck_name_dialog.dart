import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_scaffold.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';

class DeckFormScreen extends ConsumerStatefulWidget {
  final Deck? deck;
  final String? parentId;

  const DeckFormScreen({super.key, this.deck, this.parentId});

  bool get isEditing => deck != null;

  @override
  ConsumerState<DeckFormScreen> createState() => _DeckFormScreenState();
}

class _DeckFormScreenState extends ConsumerState<DeckFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  DeckRepository get _repo => ref.read(deckRepositoryProvider);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.deck?.deckName ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Why a deck can't be called [name], or null if it can.
  ///
  /// Imports and exports write a sub-deck as "Parent::Child", so a name that
  /// adds colons to that would come back as other decks.
  static String? _nameProblem(String name) {
    if (name.isEmpty) return 'Name is required';
    if (name.contains('::') || name.endsWith(':')) {
      return 'A name can\'t contain "::" or end with ":"';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);

    try {
      final name = _nameController.text.trim();
      final parentId = widget.isEditing
          ? widget.deck!.parentId
          : widget.parentId;
      final duplicate = await _repo.nameExistsAtLevel(
        name: name,
        parentId: parentId,
        excludeDeckId: widget.deck?.deckId,
      );
      if (duplicate) {
        if (mounted) {
          setState(() => _saving = false);
          AppSnackBar.show(
            context,
            'A deck with this name already exists here',
          );
        }
        return;
      }

      if (widget.isEditing) {
        if (!await _repo.rename(widget.deck!.deckId, name)) {
          if (mounted) {
            AppSnackBar.show(
              context,
              "This deck was deleted, so the change wasn't saved",
            );
          }
          return;
        }
        ref.invalidate(deckDetailProvider(widget.deck!.deckId));
      } else {
        final deck = Deck.create(deckName: name, parentId: widget.parentId);
        await _repo.create(deck);
      }
      ref.invalidate(deckListProvider);
      ref.read(syncServiceProvider.notifier).schedulePush();
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete deck?',
      message:
          'This will permanently remove "${widget.deck!.deckName}" and all its cards.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    await _repo.delete(widget.deck!.deckId);
    ref.invalidate(deckListProvider);
    ref.read(syncServiceProvider.notifier).schedulePush();
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.isEditing ? 'Edit Deck' : 'New Deck',
      showBackButton: true,
      actions: [
        if (widget.isEditing)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _delete,
          ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                maxLength: Deck.maxNameLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                decoration: const InputDecoration(
                  labelText: 'Deck name',
                  hintText: 'e.g. Spanish Vocabulary',
                ),
                validator: (value) => _nameProblem(value?.trim() ?? ''),
              ),
              const SizedBox(height: Spacing.xl),
              ElevatedButton(
                onPressed: _saving
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        _save();
                      },
                child: Text(widget.isEditing ? 'Save' : 'Create'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
