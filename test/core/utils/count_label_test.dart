import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/utils/count_label.dart';

void main() {
  test('is singular only for one', () {
    expect(countLabel(0, 'card'), '0 cards');
    expect(countLabel(1, 'card'), '1 card');
    expect(countLabel(2, 'card'), '2 cards');
  });

  test('takes an irregular plural', () {
    expect(countLabel(1, 'entry', 'entries'), '1 entry');
    expect(countLabel(3, 'entry', 'entries'), '3 entries');
  });
}
