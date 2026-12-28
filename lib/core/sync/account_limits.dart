/// How many rows the server keeps per account, not counting deleted ones.
/// Keep in step with the `enforce_row_limit` triggers in
/// `supabase/migrations/`.
abstract final class AccountLimits {
  static const decks = 100;
  static const cards = 10000;

  /// Warnings for adding rows until there are [decks] and [cards] in all, where
  /// that's more than an account can sync. Null means none are added. It's
  /// still allowed: the app works without an account, where there's no limit.
  static List<String> warnings({required int? decks, required int? cards}) => [
    if (decks != null && decks > AccountLimits.decks)
      _warning('decks', decks, AccountLimits.decks),
    if (cards != null && cards > AccountLimits.cards)
      _warning('cards', cards, AccountLimits.cards),
  ];

  static String _warning(String things, int count, int limit) =>
      'This would make $count $things, but only $limit can sync. The rest '
      'would stay on this device.';
}
