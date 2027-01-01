import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/domain/flashcard.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/presentation/widgets/card_markdown.dart';
import 'package:lapse/features/study/presentation/widgets/shrink_text_to_fit.dart';
import 'package:material_ui/material_ui.dart';

/// One side of a card in the editor. You write on the card itself: it shows the
/// text as typed while you're in it, and as it will look otherwise.
class CardSideField extends StatelessWidget {
  /// The height of a folded side, which is as small as can be tapped well.
  static const foldedHeight = Spacing.iconContainerSize;

  /// How much room the name takes above the text.
  static const _nameHeight = Spacing.xxl;

  /// How small text may get to show all of a long side, as on a phone's card.
  static const _smallestText = 15.0;

  /// The number of characters left is shown from here on.
  static const _nearLimit = Flashcard.maxTextLength ~/ 5;

  /// "Front" or "Back".
  final String name;

  /// What an empty side says.
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final TextStyle textStyle;

  /// How typed text is stored, which is what gets formatted.
  final String Function(String typed) toStored;

  /// Why the text can't be saved, or null while there's nothing to say.
  final String? Function(String typed) errorOf;

  /// Whether only one line is shown, to leave the room to the other side.
  final bool isFolded;

  const CardSideField({
    super.key,
    required this.name,
    required this.hint,
    required this.controller,
    required this.focusNode,
    this.autofocus = false,
    required this.textStyle,
    required this.toStored,
    required this.errorOf,
    this.isFolded = false,
  });

  /// What a side needs to show one line while it's written in.
  static double minHeight(BuildContext context, TextStyle textStyle) =>
      _nameHeight +
      MediaQuery.textScalerOf(context).scale(textStyle.fontSize!) *
          textStyle.height! +
      Spacing.md;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, focusNode]),
    builder: (context, _) {
      final error = errorOf(controller.text);
      final colors = Theme.of(context).colorScheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Spacing.radiusLg),
                // As around any other field.
                side: BorderSide(
                  color: error != null
                      ? colors.error
                      : focusNode.hasFocus
                      ? colors.primary
                      : colors.outline,
                  width: focusNode.hasFocus ? 2 : 1,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildText(),
                  if (isFolded)
                    _buildFolded(context)
                  else
                    _buildLabels(context),
                ],
              ),
            ),
          ),
          if (error != null && !isFolded)
            Padding(
              padding: const EdgeInsets.only(
                top: Spacing.xs,
                left: Spacing.lg,
                right: Spacing.lg,
              ),
              child: Text(
                error,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
        ],
      );
    },
  );

  Widget _buildField() => TextFormField(
    controller: controller,
    focusNode: focusNode,
    autofocus: autofocus,
    maxLines: null,
    expands: true,
    maxLength: Flashcard.maxTextLength,
    textAlign: TextAlign.center,
    textAlignVertical: TextAlignVertical.center,
    style: textStyle,
    // Phones would keep the keyboard open, with no other way to close it.
    onTapOutside: (_) => focusNode.unfocus(),
    decoration: InputDecoration(
      // The cursor would be in the middle of it.
      hintText: focusNode.hasFocus ? null : hint,
      hintStyle: textStyle.copyWith(color: AppColors.textTertiary),
      semanticCounterText: '',
      counterText: '',
      filled: false,
      isCollapsed: true,
      contentPadding: EdgeInsets.zero,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
  );

  /// The field, with the formatted text in its place while it isn't used. An
  /// empty one always shows, for its hint.
  Widget _buildText() {
    final showsField = focusNode.hasFocus || controller.text.trim().isEmpty;
    return Offstage(
      offstage: isFolded,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.lg,
          _nameHeight,
          Spacing.lg,
          Spacing.md,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Stays there to be tapped.
            Opacity(
              opacity: showsField ? 1 : 0,
              alwaysIncludeSemantics: true,
              child: Semantics(label: name, child: _buildField()),
            ),
            if (!showsField && !isFolded)
              IgnorePointer(child: ExcludeSemantics(child: _buildFormatted())),
          ],
        ),
      ),
    );
  }

  Widget _buildFormatted() => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      // It can't be scrolled, but this cuts off what's still too long.
      physics: const NeverScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Center(
          child: ShrinkTextToFit(
            maxHeight: constraints.maxHeight,
            maxFontSize: textStyle.fontSize!,
            minFontSize: _smallestText,
            normalFontSize: textStyle.fontSize!,
            child: CenteredCardMarkdown(
              text: toStored(controller.text),
              style: textStyle,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildLabels(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium;
    final left = Flashcard.maxTextLength - controller.text.characters.length;
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Text(name, style: style)),
            const Spacer(),
            if (left < 0)
              Text(
                '${-left} over',
                style: style?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              )
            else if (left <= _nearLimit)
              Text('$left left', style: style),
          ],
        ),
      ),
    );
  }

  /// The name and the start of the text, as in lists of cards.
  Widget _buildFolded(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final text = withoutFurigana(
      toStored(controller.text),
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
    return InkWell(
      onTap: focusNode.requestFocus,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        child: Row(
          children: [
            Text(name, style: textTheme.labelMedium),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: Text(
                text.isEmpty ? hint : text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyLarge?.copyWith(
                  color: text.isEmpty ? AppColors.textTertiary : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
