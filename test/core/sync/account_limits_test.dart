import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/sync/account_limits.dart';

void main() {
  test('warns only about what is added and passes its limit', () {
    expect(AccountLimits.warnings(decks: 100, cards: 10000), isEmpty);
    expect(AccountLimits.warnings(decks: null, cards: null), isEmpty);
    expect(AccountLimits.warnings(decks: 101, cards: null), [
      contains('would make 101 decks, but only 100 can sync'),
    ]);
    expect(AccountLimits.warnings(decks: 101, cards: 10001), hasLength(2));
  });
}
