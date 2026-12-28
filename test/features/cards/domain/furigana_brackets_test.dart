import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';

void main() {
  for (final brackets in FuriganaBrackets.values) {
    test('${brackets.name}: its example is saved in [ ]', () {
      expect(brackets.toStored(brackets.example), '食[た]べる');
    });

    test('${brackets.name}: a reading already in [ ] stays as it is', () {
      expect(brackets.toStored('日本[にほん]'), '日本[にほん]');
    });
  }

  test('round brackets work at half width too', () {
    expect(FuriganaBrackets.round.toStored('食(た)べる'), '食[た]べる');
  });

  test('other uses of the brackets are left alone', () {
    for (final text in ['日本（にほん、国）', 'たべる（た）', '日本（Japan）', '日本（）', '（にほん）']) {
      expect(FuriganaBrackets.round.toStored(text), text);
    }
    expect(FuriganaBrackets.corner.toStored('彼は「はい」と'), '彼は「はい」と');
    expect(FuriganaBrackets.square.toStored('食（た）べる'), '食（た）べる');
  });
}
