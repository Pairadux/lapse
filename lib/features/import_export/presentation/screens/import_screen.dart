import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lapse/core/sync/account_limits.dart';
import 'package:lapse/core/sync/sync_service.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/app_loading_indicator.dart';
import 'package:lapse/core/widgets/app_scaffold.dart';
import 'package:lapse/core/widgets/app_snack_bar.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/cards/data/card_repository_provider.dart';
import 'package:lapse/features/decks/data/deck_repository_provider.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:lapse/features/decks/domain/deck_paths.dart';
import 'package:lapse/features/import_export/data/import_service_provider.dart';
import 'package:lapse/features/import_export/data/user_files.dart';
import 'package:lapse/features/import_export/domain/ai_import_prompt.dart';
import 'package:lapse/features/import_export/presentation/widgets/copy_decks_dialog.dart';
import 'package:lapse/core/utils/count_label.dart';

/// Imports cards from pasted text or a JSON or CSV file. Shows what the
/// import would do before anything is written, then writes it in one go.
/// Pops `true` after an import.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  static const _fileExtensions = ['json', 'csv', 'tsv', 'txt'];

  /// How long typing pauses before the preview updates.
  static const _typingDelay = Duration(milliseconds: 400);

  final _textController = TextEditingController();
  Timer? _typingTimer;

  /// A chosen file stands in for the text box until it's cleared.
  ({String name, String content})? _file;

  List<Deck> _decks = const [];
  String? _parentDeckId;
  bool _skipDuplicates = false;

  ImportPlan? _plan;
  String? _problem;

  /// True from an edit until its preview is ready, so Import never writes a
  /// plan for text that has since changed.
  bool _previewPending = false;

  /// Lets a preview that finishes after a newer one was started be dropped.
  int _previewGeneration = 0;

  bool _importing = false;

  DeckImportService get _service => ref.read(deckImportServiceProvider);
  String get _content => _file?.content ?? _textController.text;

  bool get _canImport =>
      !_importing && !_previewPending && (_plan?.cards.isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _loadDecks();
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadDecks() async {
    try {
      final decks = await ref.read(deckRepositoryProvider).getAll();
      if (mounted) setState(() => _decks = decks);
    } catch (e) {
      if (mounted) AppSnackBar.show(context, "Couldn't load decks: $e");
    }
  }

  void _onTextChanged(String _) {
    _typingTimer?.cancel();
    setState(() => _previewPending = true);
    _typingTimer = Timer(_typingDelay, _updatePreview);
  }

  /// Plans the import again for the current text or file, destination, and
  /// duplicate option.
  Future<void> _updatePreview() async {
    _typingTimer?.cancel();
    final generation = ++_previewGeneration;
    final content = _content;
    ImportPlan? plan;
    String? problem;
    if (content.trim().isNotEmpty) {
      setState(() => _previewPending = true);
      try {
        plan = await _service.plan(
          _service.parse(content),
          parentDeckId: _parentDeckId,
          skipDuplicates: _skipDuplicates,
        );
      } on ImportException catch (e) {
        problem = e.message;
      } catch (e) {
        problem = "couldn't check the cards ($e)";
      }
    }
    if (!mounted || generation != _previewGeneration) return;
    setState(() {
      _plan = plan;
      _problem = problem;
      _previewPending = false;
    });
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      AppSnackBar.show(context, 'The clipboard has no text');
      return;
    }
    _textController.text = text;
    setState(() => _file = null);
    await _updatePreview();
  }

  Future<void> _chooseFile() async {
    final ({String name, String content})? file;
    try {
      file = await ref.read(userFilesProvider).open(types: _fileExtensions);
    } on UserFileException catch (e) {
      if (mounted) AppSnackBar.show(context, '$e');
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _file = file);
    await _updatePreview();
  }

  void _clearFile() {
    setState(() => _file = null);
    _updatePreview();
  }

  Future<void> _copyInstructions() async {
    await Clipboard.setData(const ClipboardData(text: aiImportPrompt));
    if (!mounted) return;
    AppSnackBar.show(
      context,
      'AI instructions copied. Paste them into a chat, then ask for cards.',
    );
  }

  /// Copies the decks the user picks, with their cards, for an AI to build on.
  Future<void> _copyDecks() async {
    try {
      final (decks, cards) = await (
        ref.read(deckRepositoryProvider).getAll(),
        ref.read(cardRepositoryProvider).getAllCards(),
      ).wait;
      if (!mounted) return;
      if (decks.isEmpty) {
        AppSnackBar.show(context, 'There are no decks to copy yet');
        return;
      }
      final text = await CopyDecksDialog.show(
        context: context,
        decks: decks,
        cards: cards,
      );
      if (text == null) return;
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      AppSnackBar.show(
        context,
        'Decks copied. Paste them into the chat, after the AI instructions.',
      );
    } catch (e) {
      if (mounted) AppSnackBar.show(context, "Couldn't copy the decks: $e");
    }
  }

  Future<void> _chooseDestination() async {
    final selected = await DeckPickerDialog.show(
      context: context,
      decks: _decks,
      excludeIds: {},
      title: 'Import into',
      allowReselect: true,
    );
    if (selected == null || !mounted) return;
    setState(() => _parentDeckId = selected.isEmpty ? null : selected);
    await _updatePreview();
  }

  void _setSkipDuplicates(bool value) {
    setState(() => _skipDuplicates = value);
    _updatePreview();
  }

  Future<void> _import() async {
    final plan = _plan;
    if (plan == null) return;
    setState(() => _importing = true);
    try {
      final count = await _service.commit(plan);
      ref.read(syncServiceProvider.notifier).schedulePush();
      if (!mounted) return;
      AppSnackBar.show(context, 'Imported ${countLabel(count, 'card')}');
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _importing = false);
      AppSnackBar.show(context, 'Import failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Import',
      showBackButton: true,
      showSettingsButton: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(Spacing.lg),
              children: [
                _buildSource(),
                const SizedBox(height: Spacing.xl),
                _buildOptions(),
                const SizedBox(height: Spacing.lg),
                _buildPreview(),
              ],
            ),
          ),
          _buildImportButton(),
        ],
      ),
    );
  }

  Widget _buildSource() {
    final file = _file;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Cards', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste),
              label: const Text('Paste'),
            ),
            OutlinedButton.icon(
              onPressed: _chooseFile,
              icon: const Icon(Icons.file_open_outlined),
              label: const Text('Choose file'),
            ),
            TextButton.icon(
              onPressed: _copyInstructions,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('Copy AI instructions'),
            ),
            TextButton.icon(
              onPressed: _copyDecks,
              icon: const Icon(Icons.copy_all_outlined),
              label: const Text('Copy my decks'),
            ),
          ],
        ),
        const SizedBox(height: Spacing.md),
        if (file != null)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(file.name),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Clear file',
                onPressed: _clearFile,
              ),
            ),
          )
        else
          TextField(
            controller: _textController,
            onChanged: _onTextChanged,
            minLines: 6,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              hintText: 'Paste JSON or CSV here, or choose a file',
            ),
          ),
      ],
    );
  }

  Widget _buildOptions() {
    final parentId = _parentDeckId;
    final destination = parentId == null
        ? 'Top level'
        : deckPaths(_decks)[parentId] ?? 'Top level';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Import into', style: Theme.of(context).textTheme.titleSmall),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.folder_outlined),
          title: Text(destination),
          trailing: TextButton(
            onPressed: _chooseDestination,
            child: const Text('Change'),
          ),
          onTap: _chooseDestination,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _skipDuplicates,
          onChanged: _setSkipDuplicates,
          title: const Text('Skip duplicate cards'),
          subtitle: const Text(
            'Leave out cards whose front is already in the deck',
          ),
        ),
      ],
    );
  }

  Widget _buildPreview() {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: AppColors.textSecondary,
    );
    final problem = _problem;
    if (problem != null) {
      return Text(
        "Can't import: $problem",
        style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
      );
    }
    final plan = _plan;
    if (plan == null) {
      return _previewPending
          ? const AppLoadingIndicator()
          : Text(
              'Paste cards or choose a file to see what will be imported.',
              style: secondary,
            );
    }

    final skipped = plan.skipped;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.cards.isEmpty
                  ? 'Nothing to import'
                  : '${countLabel(plan.cards.length, 'card')} into '
                        '${countLabel(plan.deckCount, 'deck')}',
              style: textTheme.titleMedium,
            ),
            if (plan.newDeckPaths.isNotEmpty) ...[
              const SizedBox(height: Spacing.xs),
              Text(
                '${plan.newDeckPaths.length == 1 ? 'New deck' : 'New decks'}: '
                '${plan.newDeckPaths.join(', ')}',
                style: secondary,
              ),
            ],
            if (plan.duplicateCount > 0) ...[
              const SizedBox(height: Spacing.xs),
              Text(
                '${countLabel(plan.duplicateCount, 'duplicate')} left out',
                style: secondary,
              ),
            ],
            for (final warning in _limitWarnings(plan)) ...[
              const SizedBox(height: Spacing.md),
              Text(
                warning,
                style: textTheme.bodyMedium?.copyWith(color: AppColors.warning),
              ),
            ],
            if (skipped.isNotEmpty) ...[
              const SizedBox(height: Spacing.md),
              Text(
                "${countLabel(skipped.length, 'entry', 'entries')} can't be "
                'imported:',
                style: textTheme.bodyMedium?.copyWith(color: AppColors.warning),
              ),
              const SizedBox(height: Spacing.xs),
              for (final entry in skipped)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                  child: Text(
                    '${entry.location}: ${entry.reason}',
                    style: secondary,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  List<String> _limitWarnings(ImportPlan plan) => AccountLimits.warnings(
    decks: plan.newDeckPaths.isEmpty ? null : plan.decksAfter,
    cards: plan.cards.isEmpty ? null : plan.cardsAfter,
  );

  Widget _buildImportButton() {
    final count = _plan?.cards.length ?? 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Spacing.lg,
        Spacing.md,
        Spacing.lg,
        Spacing.lg,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        border: Border(
          top: BorderSide(color: AppColors.outlineVariant, width: 0.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: ElevatedButton(
          onPressed: _canImport ? _import : null,
          child: Text(
            count == 0 ? 'Import' : 'Import ${countLabel(count, 'card')}',
          ),
        ),
      ),
    );
  }
}
