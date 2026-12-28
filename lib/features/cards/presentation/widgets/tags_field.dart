import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';
import 'package:lapse/features/cards/presentation/providers/all_tags_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Edits a card's tags: chips for the ones it has, a field for typing more,
/// and tags from other cards to pick from.
///
/// A comma or Enter turns what's typed into a tag. Text still in [controller]
/// when the card is saved counts too, so read the result with [allOf].
class TagsField extends ConsumerWidget {
  static const _maxSuggestions = 8;

  final List<String> tags;
  final TextEditingController controller;
  final ValueChanged<List<String>> onChanged;

  const TagsField({
    super.key,
    required this.tags,
    required this.controller,
    required this.onChanged,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (tags.isNotEmpty) ...[
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.xs,
            children: [
              for (final tag in tags)
                InputChip(
                  label: Text(tag),
                  onDeleted: () => onChanged([
                    for (final other in tags)
                      if (other != tag) other,
                  ]),
                ),
            ],
          ),
          const SizedBox(height: Spacing.sm),
        ],
        TextFormField(
          controller: controller,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (_) => CardTags.problemWith(allOf(tags, controller)),
          decoration: const InputDecoration(
            labelText: 'Tags',
            hintText: 'verb, people/family',
          ),
          onChanged: (text) {
            // A word still being converted on a Japanese keyboard isn't final.
            if (controller.value.composing.isValid) return;
            if (CardTags.endsTag(text)) add(CardTags.split(text));
          },
          // Not onFieldSubmitted, which would also give up the focus.
          onEditingComplete: () => add(CardTags.split(controller.text)),
        ),
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final typed = controller.text.trim().toLowerCase();
            final suggestions = known
                .where(
                  (tag) =>
                      tag.toLowerCase().contains(typed) &&
                      !tags.any((own) => CardTags.isSame(own, tag)),
                )
                .take(_maxSuggestions);
            if (suggestions.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: Spacing.sm),
              child: Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.xs,
                children: [
                  for (final tag in suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(tag),
                      onPressed: () => add([tag]),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
