import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Edits a card's tags: chips for the ones it has, a field for typing more,
/// and a few tags from other cards to pick from.
///
/// A comma or Enter turns what's typed into a tag. Text still in [controller]
/// when the card is saved counts too, so read the result with [allOf].
class TagsField extends ConsumerWidget {
  static const _maxSuggestions = 3;
  static const _fieldWidth = 160.0;

  final List<String> tags;
  final TextEditingController controller;
  final ValueChanged<List<String>> onChanged;

  /// Whether everything stays in one row that scrolls sideways, instead of
  /// wrapping.
  final bool isSingleRow;

  /// At both ends of the row, so that it scrolls up to the screen's edges.
  final double rowPadding;

  const TagsField({
    super.key,
    required this.tags,
    required this.controller,
    required this.onChanged,
    this.isSingleRow = false,
    this.rowPadding = 0,
  });

  /// [tags] with the ones still being typed.
  static List<String> allOf(
    List<String> tags,
    TextEditingController controller,
  ) => CardTags.tidy([...tags, ...CardTags.split(controller.text)]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = ref.watch(allTagsProvider).value ?? const <String>[];

    /// Adds [added] in the spelling other cards use, unless a tag is invalid;
    /// the field then says why, and keeps the text.
    void add(List<String> added) {
      final all = CardTags.tidy([
        ...tags,
        for (final tag in added)
          known.firstWhere(
            (other) => CardTags.isSame(other, tag),
            orElse: () => tag,
          ),
      ]);
      if (CardTags.problemWith(all) != null) return;
      controller.clear();
      onChanged(all);
    }

    final field = SizedBox(
      width: _fieldWidth,
      child: TextFormField(
        controller: controller,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: const InputDecoration(
          hintText: 'Add a tag',
          isDense: true,
          contentPadding: EdgeInsets.symmetric(
            horizontal: Spacing.md,
            vertical: Spacing.sm,
          ),
        ),
        onChanged: (text) {
          // A word still being converted on a Japanese keyboard isn't final.
          if (controller.value.composing.isValid) return;
          if (CardTags.endsTag(text)) add(CardTags.split(text));
        },
        // Not onFieldSubmitted, which would also give up the focus.
        onEditingComplete: () => add(CardTags.split(controller.text)),
      ),
    );

    return ListenableBuilder(
      listenable: controller,
      builder: (context, field) {
        final typed = controller.text.trim().toLowerCase();
        final suggestions = known
            .where(
              (tag) =>
                  tag.toLowerCase().contains(typed) &&
                  !tags.any((own) => CardTags.isSame(own, tag)),
            )
            .take(_maxSuggestions);
        final error = CardTags.problemWith(allOf(tags, controller));
        final children = [
          const Icon(Icons.sell_outlined, color: AppColors.textTertiary),
          for (final tag in tags)
            InputChip(
              label: Text(tag),
              onDeleted: () => onChanged([
                for (final other in tags)
                  if (other != tag) other,
              ]),
            ),
          // Before the suggestions, which change while it's typed in.
          field!,
          for (final tag in suggestions)
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: Text(tag),
              onPressed: () => add([tag]),
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSingleRow)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: rowPadding),
                child: Row(spacing: Spacing.sm, children: children),
              )
            else
              Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: children,
              ),
            if (error != null)
              Padding(
                padding: EdgeInsets.only(
                  top: Spacing.xs,
                  left: rowPadding,
                  right: rowPadding,
                ),
                child: Text(
                  error,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        );
      },
      child: field,
    );
  }
}
