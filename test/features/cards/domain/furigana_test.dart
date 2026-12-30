import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/furigana.dart';

void main() {
  group('withoutFurigana', () {
    const cases = {
      'one kanji': ('食[た]べる', '食べる'),
      'a compound': ('日本[にほん]', '日本'),
      'a katakana reading': ('頁[ページ]', '頁'),
      'a repeated kanji': ('時々[ときどき]', '時々'),
      'a number with a counter': ('1人[ひとり]と２日[ふつか]', '1人と２日'),
      'a kanji outside the basic range': ('𠮟[しか]る', '𠮟る'),
      'several words': ('私[わたし]は水[みず]を飲[の]む', '私は水を飲む'),
      'a space that marks where the word starts': ('毎日 日本語[にほんご]を', '毎日日本語を'),
      'that space after another reading': ('東京[とうきょう] 駅[えき]', '東京駅'),
      'a space after an English word': ('to eat 食[た]べる', 'to eat 食べる'),
    };
    cases.forEach((name, texts) {
      test(name, () => expect(withoutFurigana(texts.$1), texts.$2));
    });

    for (final text in [
      '[n] a list',
      '食べる [verb]',
      '日本[Japan]',
      'たべる[た]',
      '日本[]',
      '[日本](https://example.com)',
      '食（た）べる',
      '毎日 日本語',
    ]) {
      test('leaves "$text" alone', () => expect(withoutFurigana(text), text));
    }
  });

  test('linesWithFurigana leaves out lines without any', () {
    expect(
      linesWithFurigana('What does **の** do here?\n\n友達[ともだち]**の**本[ほん]です。'),
      '友達[ともだち]**の**本[ほん]です。',
    );
    expect(linesWithFurigana('水[みず]\nand\n火[ひ]'), '水[みず]\n火[ひ]');
    expect(linesWithFurigana('水\n[a link](https://example.com)'), isNull);
  });

  group('isSameCardText', () {
    test('ignores furigana that only one side has', () {
      expect(isSameCardText('食[た]べる', '食べる'), isTrue);
      expect(isSameCardText('食べる', '食[た]べる'), isTrue);
      expect(isSameCardText('食[た]べる', '食[た]べる'), isTrue);
    });

    test('tells words apart by their readings', () {
      expect(isSameCardText('辛[から]い', '辛[つら]い'), isFalse);
      expect(isSameCardText('食べる', '飲べる'), isFalse);
    });
  });
}
