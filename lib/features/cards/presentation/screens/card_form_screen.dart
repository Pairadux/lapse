import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/page_transitions.dart' show isDesktop;
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/utils/wide_window.dart';
import 'package:lapse/core/widgets/app_scaffold.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/gradient_button.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';
import 'package:lapse/features/cards/presentation/card_format.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:lapse/features/cards/presentation/providers/furigana_brackets_provider.dart';
import 'package:lapse/features/cards/presentation/widgets/added_cards.dart';
import 'package:lapse/features/cards/presentation/widgets/card_side_field.dart';
import 'package:lapse/features/cards/presentation/widgets/card_sides.dart';
import 'package:lapse/features/cards/presentation/widgets/card_type_button.dart';
import 'package:lapse/features/cards/presentation/widgets/format_bar.dart';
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

class _CardFormScreenState extends ConsumerState<CardFormScreen>
    with SingleTickerProviderStateMixin {
  /// Material's width for content in a large window, and the one from which it
  /// puts two panes next to each other.
  static const _maxContentWidth = 1040.0;
  static const _sideBySideWidth = 840.0;

  /// On a screen lower than this, a phone's keyboard leaves no room for tags
  /// next to the side being written.
  static const _heightWithTags = 400.0;

  late final _controllers = {
    CardFace.front: TextEditingController(text: widget.card?.front),
    CardFace.back: TextEditingController(text: widget.card?.back),
  };
  late final _focusNodes = {
    for (final face in CardFace.values)
      face: FocusNode()..addListener(() => _onFocusChanged(face)),
  };
  late final AddedCards _added;
  final _tagController = TextEditingController();
  late List<String> _tags = widget.card?.tags ?? const [];
  CardRepository get _repo => ref.read(cardRepositoryProvider);
  bool _saving = false;
  int _createdCount = 0;

  /// The side that was written in last.
  CardFace _current = CardFace.front;

  /// Whether the sides say why they can't be saved, as they do from the first
  /// try on.
  bool _showsErrors = false;

  bool get _isWriting => _focusNodes.values.any((node) => node.hasFocus);

  @override
  void initState() {
    super.initState();
    _added = AddedCards(this);
  }

  @override
  void dispose() {
    _added.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _tagController.dispose();
    super.dispose();
  }

  void _onFocusChanged(CardFace face) => setState(() {
    if (_focusNodes[face]!.hasFocus) _current = face;
  });

  FuriganaBrackets get _brackets =>
      ref.read(furiganaBracketsProvider).value ??
      FuriganaBracketsNotifier.defaultBrackets;

  /// Text as it's stored: trimmed, with typed readings in `[ ]`.
  String _toStored(String typed) => _brackets.toStored(typed.trim());

  String _textToSave(CardFace face) => _toStored(_controllers[face]!.text);

  List<String> get _tagsToSave => TagsField.allOf(_tags, _tagController);

  /// Returns true if the user confirms saving despite a duplicate, or if
  /// no duplicate exists.
  Future<bool> _checkDuplicate() async {
    final front = _textToSave(CardFace.front);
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

  /// Why [text] can't be saved as the side [name] of a card, or null if it can.
  ///
  /// The field itself keeps to the limit, except while a word is being
  /// converted on a Japanese keyboard, when cutting it off would break it.
  String? _textError(String text, String name) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '$name is required';
    if (trimmed.characters.length > Flashcard.maxTextLength) {
      return '$name is over ${Flashcard.maxTextLength} characters';
    }
    return null;
  }

  /// Whether the card can be saved. If not, each side says why, and the first
  /// one with a problem is ready to be corrected. Tags always say so.
  bool _validate() {
    for (final face in CardFace.values) {
      if (_textError(_controllers[face]!.text, _nameOf(face)) == null) continue;
      setState(() => _showsErrors = true);
      _focusNodes[face]!.requestFocus();
      return false;
    }
    return CardTags.problemWith(_tagsToSave) == null;
  }

  /// Saves the card with [write] if it's valid. Returns whether it was saved.
  Future<bool> _saveWith(Future<bool> Function() write) async {
    if (_saving || !_validate()) return false;
    _saving = true;
    try {
      if (!await _checkDuplicate() || !await write()) return false;
      ref.invalidate(deckDetailProvider(widget.deckId));
      ref.invalidate(deckListProvider);
      ref.invalidate(allTagsProvider);
      ref.read(syncServiceProvider.notifier).schedulePush();
      return mounted;
    } catch (e) {
      if (mounted) AppSnackBar.show(context, 'Failed to save the card: $e');
      return false;
    } finally {
      _saving = false;
    }
  }

  Future<bool> _create() async {
    await _repo.create(
      Flashcard.newCard(
        deckId: widget.deckId,
        front: _textToSave(CardFace.front),
        back: _textToSave(CardFace.back),
        tags: _tagsToSave,
      ),
    );
    return true;
  }

  Future<bool> _update() async {
    final isSaved = await _repo.updateText(
      widget.card!.cardId,
      front: _textToSave(CardFace.front),
      back: _textToSave(CardFace.back),
      tags: _tagsToSave,
    );
    if (!isSaved && mounted) {
      AppSnackBar.show(
        context,
        "This card was deleted, so the change wasn't saved",
      );
    }
    return isSaved;
  }

  Future<void> _save() async {
    if (!await _saveWith(widget.isEditing ? _update : _create)) return;
    if (!mounted) return;
    if (widget.confirmSave) {
      final label = widget.isEditing
          ? 'Card updated'
          : _createdCount > 0
          ? '${_createdCount + 1} cards created'
          : 'Card created';
      AppSnackBar.show(context, label, duration: const Duration(seconds: 2));
    }
    context.pop();
  }

  Future<void> _saveAndAddAnother() async {
    final isSaved = await _saveWith(() async {
      await _create();
      // The card has to be painted before a picture of it can be sent off.
      await WidgetsBinding.instance.endOfFrame;
      return true;
    });
    if (!isSaved || !mounted) return;
    _added.add(context);
    setState(() {
      _createdCount++;
      _showsErrors = false;
      // Cards added in a row usually share their tags.
      _tags = _tagsToSave;
      _tagController.clear();
      for (final controller in _controllers.values) {
        controller.clear();
      }
    });
    _focusNodes[CardFace.front]!.requestFocus();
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

  /// Formats what's selected on the side that was written in last.
  void _format(CardFormat format) {
    final controller = _controllers[_current]!;
    controller.value = format.applyTo(controller.value, _brackets);
    _focusNodes[_current]!.requestFocus();
  }

  static String _nameOf(CardFace face) => switch (face) {
    CardFace.front => 'Front',
    CardFace.back => 'Back',
  };

  @override
  Widget build(BuildContext context) {
    ref.watch(furiganaBracketsProvider);
    // Read out here: inside the scaffold, it's taken off the height already.
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: _createdCount == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: AppScaffold(
        title: widget.isEditing ? 'Edit Card' : 'New Card',
        titleStyle: AppTheme.headline,
        showBackButton: true,
        showSettingsButton: false,
        onBack: _goBack,
        actions: [
          if (widget.isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete card',
              onPressed: _delete,
            ),
          // At the right end, so a phone's keyboard never covers it.
          const CardTypeButton(),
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
                onInvoke: (_) => _save(),
              ),
              _SaveAndAddAnotherIntent:
                  CallbackAction<_SaveAndAddAnotherIntent>(
                    onInvoke: (_) =>
                        widget.isEditing ? _save() : _saveAndAddAnother(),
                  ),
            },
            child: LayoutBuilder(
              builder: (context, constraints) => CustomScrollView(
                // Only scrolls where the sides can't get any lower.
                primary: false,
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEditor(
                      context,
                      isKeyboardOpen: isKeyboardOpen,
                      height: constraints.maxHeight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(
    BuildContext context, {
    required bool isKeyboardOpen,
    required double height,
  }) {
    final isSideBySide = isWindowAtLeast(context, _sideBySideWidth);
    final margin = isSideBySide ? Spacing.xl : Spacing.lg;
    final hidesExtras =
        isKeyboardOpen && _isWriting && height < _heightWithTags;
    final showsCount = _createdCount > 0 && !hidesExtras;
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _maxContentWidth + 2 * margin),
          // So that using what belongs to the card doesn't end the writing.
          child: TextFieldTapRegion(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Takes the room that's left, so the buttons are at the bottom.
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: isSideBySide ? Spacing.xxl : Spacing.md),
                      Flexible(
                        fit: isSideBySide ? FlexFit.loose : FlexFit.tight,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: margin),
                          child: AddedCardSource(
                            added: _added,
                            child: _buildSides(
                              context,
                              isSideBySide: isSideBySide,
                              folded: isSideBySide || !isKeyboardOpen
                                  ? null
                                  : CardFace.values.firstWhere(
                                      (f) => f != _current,
                                    ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: isSideBySide ? Spacing.lg : Spacing.xs),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: FormatBar(
                          onPressed: _format,
                          isSpread: !isSideBySide,
                        ),
                      ),
                      if (!hidesExtras) ...[
                        SizedBox(
                          height: isSideBySide ? Spacing.md : Spacing.xs,
                        ),
                        _buildTags(isSideBySide: isSideBySide, margin: margin),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    margin,
                    Spacing.md,
                    margin,
                    isSideBySide ? Spacing.xl : Spacing.md,
                  ),
                  child: isSideBySide
                      ? _buildWideFooter(showsCount: showsCount)
                      : _buildFooter(showsCount: showsCount),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSides(
    BuildContext context, {
    required bool isSideBySide,
    required CardFace? folded,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final textStyle =
        (isSideBySide ? textTheme.headlineMedium : textTheme.headlineSmall)!
            .copyWith(fontWeight: FontWeight.normal);
    Widget side(CardFace face, String hint) => CardSideField(
      name: _nameOf(face),
      hint: hint,
      controller: _controllers[face]!,
      focusNode: _focusNodes[face]!,
      autofocus: face == CardFace.front,
      textStyle: textStyle,
      toStored: _toStored,
      errorOf: (text) => _showsErrors ? _textError(text, _nameOf(face)) : null,
      isFolded: folded == face,
    );
    return CardSides(
      front: side(CardFace.front, 'Write the question'),
      back: side(CardFace.back, 'Write the answer'),
      isSideBySide: isSideBySide,
      folded: folded,
      minSideHeight: CardSideField.minHeight(context, textStyle),
    );
  }

  Widget _buildTags({required bool isSideBySide, required double margin}) {
    final field = TagsField(
      tags: _tags,
      controller: _tagController,
      onChanged: (tags) => setState(() => _tags = tags),
      isSingleRow: !isSideBySide,
      rowPadding: isSideBySide ? 0 : margin,
    );
    return isSideBySide
        ? Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: field,
          )
        : field;
  }

  /// The count on the left and the buttons on the right, with their shortcuts.
  Widget _buildWideFooter({required bool showsCount}) => Row(
    spacing: Spacing.md,
    children: [
      Expanded(
        child: showsCount
            ? Align(alignment: Alignment.centerLeft, child: _buildCount())
            : const SizedBox.shrink(),
      ),
      if (!widget.isEditing) _buildAddButton(showsShortcut: isDesktop),
      _buildSaveButton(showsShortcut: isDesktop),
    ],
  );

  /// The buttons over the full width, with the count above them.
  Widget _buildFooter({required bool showsCount}) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: Spacing.sm,
    children: [
      if (showsCount) _buildCount(),
      Row(
        spacing: Spacing.md,
        children: [
          if (!widget.isEditing) Expanded(child: _buildAddButton()),
          Expanded(child: _buildSaveButton()),
        ],
      ),
    ],
  );

  Widget _buildCount() => AddedCardsCount(added: _added, count: _createdCount);

  static final _buttonStyle = ButtonStyle(
    visualDensity: VisualDensity.standard,
    minimumSize: const WidgetStatePropertyAll(Size(0, Spacing.buttonHeight)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: Spacing.lg),
    ),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
      ),
    ),
  );

  Widget _buildAddButton({bool showsShortcut = false}) => OutlinedButton(
    onPressed: () {
      HapticFeedback.lightImpact();
      _saveAndAddAnother();
    },
    style: _buttonStyle,
    child: _ButtonLabel(
      'Save & Add Another',
      shortcut: showsShortcut ? 'Shift Enter' : null,
    ),
  );

  Widget _buildSaveButton({bool showsShortcut = false}) => GradientButton(
    onPressed: () {
      HapticFeedback.lightImpact();
      _save();
    },
    style: _buttonStyle,
    label: _ButtonLabel(
      widget.isEditing ? 'Save' : 'Create',
      shortcut: showsShortcut ? 'Alt Enter' : null,
    ),
  );
}

/// A button's text, smaller if it doesn't fit, and the keys that do the same.
class _ButtonLabel extends StatelessWidget {
  final String text;
  final String? shortcut;

  const _ButtonLabel(this.text, {this.shortcut});

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.sm,
      children: [
        Text(text),
        if (shortcut case final shortcut?)
          Opacity(
            opacity: .75,
            child: Text(
              shortcut,
              style: TextStyle(
                fontSize: Theme.of(context).textTheme.labelMedium!.fontSize,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
      ],
    ),
  );
}
