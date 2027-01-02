import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for a deck's name, then creates or renames the deck and refreshes the
/// pages that show it.
class DeckNameDialog extends ConsumerStatefulWidget {
  /// The deck to rename, or null for a new one.
  final Deck? deck;

  /// Where a new deck goes, or null for the top level.
  final Deck? parent;

  const DeckNameDialog._({this.deck, this.parent});

  /// Returns whether a deck was created.
  static Future<bool> create(BuildContext context, {Deck? parent}) =>
      _show(context, DeckNameDialog._(parent: parent));

  /// Returns whether the deck was renamed.
  static Future<bool> rename(BuildContext context, Deck deck) =>
      _show(context, DeckNameDialog._(deck: deck));

  static Future<bool> _show(
    BuildContext context,
    DeckNameDialog dialog,
  ) async =>
      await showDialog<bool>(context: context, builder: (_) => dialog) ?? false;

  @override
  ConsumerState<DeckNameDialog> createState() => _DeckNameDialogState();
}

class _DeckNameDialogState extends ConsumerState<DeckNameDialog> {
  /// The number of characters left is shown from here on.
  static const _nearLimit = Deck.maxNameLength ~/ 5;

  late final _controller = TextEditingController(text: widget.deck?.deckName);
  final _focusNode = FocusNode();
  String? _problem;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Why a deck can't be called [name], or null if it can.
  ///
  /// Imports and exports write a sub-deck as "Parent::Child", so a name that
  /// adds colons to that would come back as other decks.
  static String? _problemWith(String name) {
    if (name.isEmpty) return 'Name is required';
    if (name.contains('::') || name.endsWith(':')) {
      return 'A name can\'t contain "::" or end with ":"';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _saving = true);

    final name = _controller.text.trim();
    String? problem;
    try {
      problem = _problemWith(name) ?? await _save(name);
    } catch (e) {
      problem = "Couldn't save: $e";
    }
    if (!mounted) return;
    if (problem == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _problem = problem;
      _saving = false;
    });
    _focusNode.requestFocus();
  }

  /// Returns what kept the deck from being saved, or null if it was.
  Future<String?> _save(String name) async {
    final repo = ref.read(deckRepositoryProvider);
    final deck = widget.deck;
    final parentId = deck == null ? widget.parent?.deckId : deck.parentId;

    if (await repo.nameExistsAtLevel(
      name: name,
      parentId: parentId,
      excludeDeckId: deck?.deckId,
    )) {
      return 'A deck with this name already exists here';
    }
    if (deck == null) {
      await repo.create(Deck.create(deckName: name, parentId: parentId));
    } else if (!await repo.rename(deck.deckId, name)) {
      return "This deck was deleted, so the change wasn't saved";
    }
    ref.invalidate(deckListProvider);
    ref.invalidate(deckDetailProvider);
    ref.read(syncServiceProvider.notifier).schedulePush();
    return null;
  }

  String get _title => switch ((widget.deck, widget.parent)) {
    (null, null) => 'New deck',
    (null, final parent?) => 'New deck in ${parent.deckName}',
    _ => 'Rename deck',
  };

  @override
  Widget build(BuildContext context) => PopScope(
    // Saving ends by closing the dialog, and needs it open until then.
    canPop: !_saving,
    child: AlertDialog(
      // For a low screen, such as a phone held sideways.
      scrollable: true,
      title: Text(_title),
      content: SizedBox(width: double.maxFinite, child: _buildField()),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  _submit();
                },
          child: Text(widget.deck == null ? 'Create' : 'Save'),
        ),
      ],
    ),
  );

  Widget _buildField() => TextField(
    controller: _controller,
    focusNode: _focusNode,
    autofocus: true,
    textInputAction: TextInputAction.done,
    // Not onSubmitted, which closes a phone's keyboard even if the name needs
    // another try.
    onEditingComplete: _submit,
    onChanged: (_) {
      if (_problem != null) setState(() => _problem = null);
    },
    maxLength: Deck.maxNameLength,
    buildCounter:
        (_, {required currentLength, required isFocused, required maxLength}) {
          final left = maxLength! - currentLength;
          return left <= _nearLimit ? Text('$left left') : null;
        },
    decoration: InputDecoration(
      labelText: 'Deck name',
      hintText: 'e.g. Spanish Vocabulary',
      errorText: _problem,
      errorMaxLines: 3,
    ),
  );
}
