import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/cards/presentation/card_format.dart';
import 'package:lapse/features/cards/presentation/widgets/furigana_text.dart';
import 'package:material_ui/material_ui.dart';

/// A button for each [CardFormat].
class FormatBar extends StatelessWidget {
  /// Less bright than the card, which is what matters here.
  static const _color = AppColors.textSecondary;

  final ValueChanged<CardFormat> onPressed;

  /// Whether the buttons spread over the full width.
  final bool isSpread;

  const FormatBar({super.key, required this.onPressed, this.isSpread = false});

  // Tab goes on to the tags: the same marks can be typed.
  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    descendantsAreTraversable: false,
    child: Row(
      spacing: isSpread ? 0 : Spacing.xs,
      mainAxisAlignment: isSpread
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        for (final format in CardFormat.values)
          IconButton(
            tooltip: format.label,
            color: _color,
            onPressed: () => onPressed(format),
            icon: _buildIcon(context, format),
          ),
      ],
    ),
  );

  Widget _buildIcon(BuildContext context, CardFormat format) =>
      switch (format) {
        CardFormat.bold => const Icon(Icons.format_bold),
        CardFormat.italic => const Icon(Icons.format_italic),
        CardFormat.code => const Icon(Icons.code),
        CardFormat.list => const Icon(Icons.format_list_bulleted),
        // With its reading, as high as the other icons.
        CardFormat.furigana => ExcludeSemantics(
          child: FuriganaText(
            word: '字',
            reading: 'じ',
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(
              fontSize: Spacing.iconSize * 2 / 3,
              height: 1,
              color: _color,
            ),
          ),
        ),
      };
}
