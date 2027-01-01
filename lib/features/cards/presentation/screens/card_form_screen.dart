import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/markdown_style.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_scaffold.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:lapse/features/cards/presentation/providers/furigana_brackets_provider.dart';
import 'package:lapse/features/cards/presentation/widgets/card_markdown.dart';
import 'package:lapse/features/cards/presentation/widgets/tags_field.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/core/utils/count_label.dart';

class _SaveIntent extends Intent {
  const _SaveIntent();
}

class _SaveAndAddAnotherIntent extends Intent {
  const _SaveAndAddAnotherIntent();
}

class CardFormScreen extends ConsumerStatefulWidget {
  final String deckId;
  final Flashcard? card;

  /// Whether a message says that the card was saved. Off while studying: the
  /// card itself shows the change there, and the message would cover the
  /// rating buttons.
  final bool confirmSave;

  const CardFormScreen({
    super.key,
    required this.deckId,
    this.card,
    this.confirmSave = true,
  });

  bool get isEditing => card != null;

  @override
  ConsumerState<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends ConsumerState<CardFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _frontController;
  late final TextEditingController _backController;
  final _tagController = TextEditingController();
  late List<String> _tags = widget.card?.tags ?? const [];
  final _frontFocus = FocusNode();
  CardRepository get _repo => ref.read(cardRepositoryProvider);
  bool _saving = false;
  int _createdCount = 0;
  bool _showPreview = false;

  @override
  void initState() {
    super.initState();
    _frontController = TextEditingController(text: widget.card?.front ?? '');
    _backController = TextEditingController(text: widget.card?.back ?? '');
  }

  @override
  void dispose() {
    _frontController.dispose();
    _backController.dispose();
    _tagController.dispose();
    _frontFocus.dispose();
    super.dispose();
  }

  FuriganaBrackets get _brackets =>
      ref.read(furiganaBracketsProvider).value ??
      FuriganaBracketsNotifier.defaultBrackets;

  /// A field's text as it's stored: trimmed, with typed readings in `[ ]`.
  String _textToSave(TextEditingController controller) =>
      _brackets.toStored(controller.text.trim());

  List<String> get _tagsToSave => TagsField.allOf(_tags, _tagController);

  /// Returns true if the user confirms saving despite a duplicate, or if
  /// no duplicate exists.
  Future<bool> _checkDuplicate() async {
    final front = _textToSave(_frontController);
    if (front.isEmpty) return true;
    final exists = await _repo.frontExistsInDeck(
      front: front,
      deckId: widget.deckId,
      excludeCardId: widget.card?.cardId,
    );
    if (!exists || !mounted) return true;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Duplicate card'),
        content: const Text(
          'A card with this front already exists in this deck. Save anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save anyway'),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  /// Why [text] can't be saved as the [side] of a card, or null if it can.
  ///
  /// The field itself keeps to the limit, except while a word is being
  /// converted on a Japanese keyboard, when cutting it off would break it.
  String? _textError(String text, String side) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '$side is required';
    if (trimmed.characters.length > Flashcard.maxTextLength) {
      return '$side is over ${Flashcard.maxTextLength} characters';
    }
    return null;
  }

  /// Validates fields, switching back to edit mode to show errors if needed.
  bool _validateFields() {
    if (_showPreview) {
      if (_textError(_frontController.text, 'Front') != null ||
          _textError(_backController.text, 'Back') != null ||
          CardTags.problemWith(_tagsToSave) != null) {
        setState(() => _showPreview = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKey.currentState?.validate();
        });
        return false;
      }
      return true;
    }
    return _formKey.currentState!.validate();
  }

  Future<void> _save() async {
    if (!_validateFields() || _saving) return;
    if (!await _checkDuplicate()) return;
    setState(() => _saving = true);

    try {
      if (widget.isEditing) {
        final saved = await _repo.updateText(
          widget.card!.cardId,
          front: _textToSave(_frontController),
          back: _textToSave(_backController),
          tags: _tagsToSave,
        );
        if (!saved) {
          if (mounted) {
            AppSnackBar.show(
              context,
              "This card was deleted, so the change wasn't saved",
            );
          }
          return;
        }
      } else {
        final card = Flashcard.newCard(
          deckId: widget.deckId,
          front: _textToSave(_frontController),
          back: _textToSave(_backController),
          tags: _tagsToSave,
        );
        await _repo.create(card);
      }
      ref.invalidate(deckDetailProvider(widget.deckId));
      ref.invalidate(deckListProvider);
      ref.invalidate(allTagsProvider);
      ref.read(syncServiceProvider.notifier).schedulePush();
      if (mounted) {
        if (widget.confirmSave) {
          final label = widget.isEditing
              ? 'Card updated'
              : _createdCount > 0
              ? '${_createdCount + 1} cards created'
              : 'Card created';
          AppSnackBar.show(
            context,
            label,
            duration: const Duration(seconds: 2),
          );
        }
        context.pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveAndAddAnother() async {
    if (!_validateFields() || _saving) return;
    if (!await _checkDuplicate()) return;
    setState(() => _saving = true);

    try {
      final card = Flashcard.newCard(
        deckId: widget.deckId,
        front: _textToSave(_frontController),
        back: _textToSave(_backController),
        tags: _tagsToSave,
      );
      await _repo.create(card);
      ref.invalidate(deckDetailProvider(widget.deckId));
      ref.invalidate(deckListProvider);
      ref.invalidate(allTagsProvider);
      ref.read(syncServiceProvider.notifier).schedulePush();

      if (mounted) {
        setState(() {
          _createdCount++;
          _showPreview = false;
          _frontController.clear();
          _backController.clear();
          // Cards added in a row usually share their tags.
          _tags = card.tags;
          _tagController.clear();
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _frontFocus.requestFocus();
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context: context,
      title: 'Delete card?',
      message: 'This card will be permanently removed.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    await _repo.delete(widget.card!.cardId);
    ref.invalidate(deckDetailProvider(widget.deckId));
    ref.invalidate(deckListProvider);
    ref.read(syncServiceProvider.notifier).schedulePush();
    if (mounted) context.pop();
  }

  void _goBack() {
    if (_createdCount > 0) {
      AppSnackBar.show(
        context,
        '${countLabel(_createdCount, 'card')} created',
        duration: const Duration(seconds: 2),
      );
    }
    context.pop();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    ref.watch(furiganaBracketsProvider);
    return PopScope(
      canPop: _createdCount == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: AppScaffold(
        title: widget.isEditing ? 'Edit Card' : 'New Card',
        titleStyle: AppTheme.headline,
        showBackButton: true,
        onBack: _goBack,
        actions: [
          IconButton(
            icon: Icon(
              _showPreview ? Icons.edit_outlined : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _showPreview = !_showPreview),
          ),
          if (widget.isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
        body: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.enter, shift: true):
                _SaveAndAddAnotherIntent(),
            SingleActivator(LogicalKeyboardKey.enter, alt: true): _SaveIntent(),
          },
          child: Actions(
            actions: {
              _SaveIntent: CallbackAction<_SaveIntent>(
                onInvoke: (intent) {
                  _save();
                  return null;
                },
              ),
              _SaveAndAddAnotherIntent:
                  CallbackAction<_SaveAndAddAnotherIntent>(
                    onInvoke: (intent) {
                      if (widget.isEditing) {
                        _save();
                      } else {
                        _saveAndAddAnother();
                      }
                      return null;
                    },
                  ),
            },
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Expanded(
                    child: _showPreview
                        ? _buildPreviewContent()
                        : _buildEditContent(),
                  ),
                  _buildActionButtons(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Edit pane — text fields for the current card type.
  //
  // Future card types (cloze, image, etc.) can override or replace this
  // content via a card-type-specific editor widget.
  // ---------------------------------------------------------------------------

  Widget _buildEditContent() {
    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        if (_createdCount > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: Spacing.lg),
            child: Text(
              '${countLabel(_createdCount, 'card')} added',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        TextFormField(
          controller: _frontController,
          focusNode: _frontFocus,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          maxLines: 4,
          maxLength: Flashcard.maxTextLength,
          decoration: const InputDecoration(
            labelText: 'Front',
            hintText: 'Question or prompt (Markdown supported)',
            alignLabelWithHint: true,
          ),
          validator: (value) => _textError(value ?? '', 'Front'),
        ),
        const SizedBox(height: Spacing.lg),
        TextFormField(
          controller: _backController,
          onChanged: (_) => setState(() {}),
          maxLines: 4,
          maxLength: Flashcard.maxTextLength,
          decoration: const InputDecoration(
            labelText: 'Back',
            hintText: 'Answer (Markdown supported)',
            alignLabelWithHint: true,
          ),
          validator: (value) => _textError(value ?? '', 'Back'),
        ),
        const SizedBox(height: Spacing.md),
        Row(
          children: [
            Expanded(
              child: Text(
                '**bold**  *italic*  `code`  # heading  - list  > quote  '
                '${_brackets.example}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.textTertiary),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            GestureDetector(
              onTap: () => setState(() => _showPreview = true),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.visibility_outlined,
                    size: 14,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Preview',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textTertiary,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.lg),
        TagsField(
          tags: _tags,
          controller: _tagController,
          onChanged: (tags) => setState(() => _tags = tags),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Preview pane — rendered markdown for the current card type.
  //
  // Future card types will provide their own preview widgets (e.g. cloze
  // with blanked portions, image cards with thumbnails, etc.).
  // ---------------------------------------------------------------------------

  Widget _buildPreviewContent() {
    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        _buildPreviewField(
          label: 'Front',
          text: _textToSave(_frontController),
          placeholder: '_No front text_',
        ),
        const SizedBox(height: Spacing.lg),
        const Divider(),
        const SizedBox(height: Spacing.lg),
        _buildPreviewField(
          label: 'Back',
          text: _textToSave(_backController),
          placeholder: '_No back text_',
        ),
      ],
    );
  }

  Widget _buildPreviewField({
    required String label,
    required String text,
    required String placeholder,
  }) {
    final hasContent = text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: Spacing.sm),
        CardMarkdown(
          text: hasContent ? text : placeholder,
          styleSheet: appMarkdownStyleSheet(
            context,
          ).copyWith(p: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Action buttons — always pinned at the bottom of the screen.
  // ---------------------------------------------------------------------------

  Widget _buildActionButtons() {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        Spacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(color: AppColors.outlineVariant, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.isEditing) ...[
              OutlinedButton(
                onPressed: _saving
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        _saveAndAddAnother();
                      },
                child: const Text('Save & Add Another'),
              ),
              const SizedBox(height: Spacing.sm),
            ],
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
    );
  }
}
