import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lapse/core/routing/routes.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:lapse/features/decks/presentation/providers/deck_detail_provider.dart';
import 'package:lapse/features/decks/presentation/providers/deck_list_provider.dart';
import 'package:lapse/features/decks/presentation/widgets/deck_name_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Where the tutorial ends: the ways to get some cards. Goes home once there's
/// a deck.
class GettingStarted extends ConsumerWidget {
  const GettingStarted({super.key});

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    final imported = await context.push<bool>(Routes.importCards);
    if (imported != true || !context.mounted) return;
    ref.invalidate(deckListProvider);
    ref.invalidate(deckDetailProvider);
    context.go(Routes.home);
  }

  Future<void> _makeDeck(BuildContext context) async {
    final created = await DeckNameDialog.create(context);
    if (created && context.mounted) context.go(Routes.home);
  }

  Future<void> _pickStarters(BuildContext context) async {
    final added = await context.push<bool>(Routes.starterDecks);
    if (added == true && context.mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: Spacing.lg,
        centerTitle: false,
        title: Image.asset(
          'assets/LapseLogo.png',
          height: 40,
          semanticLabel: 'Lapse',
          filterQuality: FilterQuality.medium,
        ),
        actions: [
          TextButton(
            // Back to where the tutorial was started from, if it was.
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(Routes.home),
            child: const Text('Not now'),
          ),
        ],
        actionsPadding: const EdgeInsets.only(right: Spacing.sm),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            // Material's widest dialog, which this is like.
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: Spacing.lg,
                vertical: Spacing.xxl,
              ),
              children: [
                Text(
                  'What do you want to remember?',
                  style: textTheme.headlineMedium?.merge(AppTheme.headline),
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  'You need a few cards to start with.',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: Spacing.xl),
                _Choice(
                  icon: Icons.layers_outlined,
                  title: 'Pick a starter deck',
                  subtitle: 'First words in a few languages',
                  onTap: () => _pickStarters(context),
                ),
                _Choice(
                  icon: Icons.edit_outlined,
                  title: 'Make your own',
                  subtitle: 'Write the cards yourself',
                  onTap: () => _makeDeck(context),
                ),
                _Choice(
                  icon: Icons.file_upload_outlined,
                  title: 'Import',
                  subtitle: 'From a file, or let an AI write the cards',
                  onTap: () => _import(context, ref),
                ),
                const SizedBox(height: Spacing.xl),
                Text(
                  'Your cards stay on this device. With an account, they sync '
                  'to your other ones too.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _Choice({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: Spacing.md),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.sm,
      ),
      leading: Icon(icon, color: AppColors.primaryLight),
      title: Text(title),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: AppColors.textSecondary),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.textTertiary),
      onTap: onTap,
    ),
  );
}
