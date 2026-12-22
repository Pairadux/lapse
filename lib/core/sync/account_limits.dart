/// How many rows the server keeps per account, not counting deleted ones.
/// Keep in step with the `enforce_row_limit` triggers in
/// `supabase/migrations/`.
abstract final class AccountLimits {
  static const decks = 100;
  static const cards = 10000;
}
