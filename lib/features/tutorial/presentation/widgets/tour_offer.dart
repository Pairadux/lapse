import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_gradients.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/core/widgets/echo_stack.dart';
import 'package:lapse/features/tutorial/presentation/providers/tutorial_offer_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Offers the tutorial on desktop, where it never opens by itself.
class TourOffer extends ConsumerWidget {
  /// The stack next to the text, as large as a deck's icon.
  static const _cardCount = 3;
  static const _stepShare = 1 / 6;
  static final _cardWidth = EchoStack.widthToFit(
    Spacing.xxxl,
    count: _cardCount,
    stepShare: _stepShare,
  );

  const TourOffer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: AppColors.surfaceElevated,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                EchoStack(
                  cardWidth: _cardWidth,
                  count: _cardCount,
                  step: _cardWidth * _stepShare,
                  fill: AppGradients.brand,
                ),
                const SizedBox(width: Spacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New to Lapse?', style: textTheme.titleMedium),
                      Text(
                        'See how it works, in five cards.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.lg),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Spacing.sm,
              runSpacing: Spacing.sm,
              children: [
                TextButton(
                  onPressed: ref.read(tutorialOfferProvider.notifier).close,
                  child: const Text('No thanks'),
                ),
                FilledButton(
                  onPressed: () => context.push(Routes.tutorial),
                  child: const Text('Take the tour'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
