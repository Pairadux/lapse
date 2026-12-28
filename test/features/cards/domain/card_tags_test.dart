import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/card_tags.dart';

void main() {
  test('tidy drops extra spaces, blanks and repeats', () {
    expect(CardTags.tidy([' verb ', '', 'Verb', 'group  1', '  ', '動詞']), [
      'verb',
      'group 1',
      '動詞',
    ]);
  });

  test('split reads what join writes, and Japanese commas', () {
    const tags = ['verb', 'group 1', 'n5'];
    expect(CardTags.split(CardTags.join(tags)), tags);
    expect(CardTags.split('動詞、N5，食べ物'), ['動詞', 'N5', '食べ物']);
    expect(CardTags.split(''), isEmpty);
  });

  test('tidy cleans up the levels of a nested tag', () {
    expect(
      CardTags.tidy([
        ' japanese / people ',
        '/japanese//Food/',
        '日本語／動詞',
        'Japanese/People',
        '/',
      ]),
      ['japanese/people', 'japanese/Food', '日本語/動詞'],
    );
  });

  test('isWithin follows whole levels, in any case', () {
    expect(CardTags.isWithin('japanese/people/family', 'Japanese'), isTrue);
    expect(CardTags.isWithin('japanese/people', 'japanese/people'), isTrue);
    expect(CardTags.isWithin('japanese', 'japanese/people'), isFalse);
    expect(CardTags.isWithin('japanese food', 'japanese'), isFalse);
  });

  test('tree adds the tags others sit inside, each before its own', () {
    expect(
      CardTags.tree(['verb', 'japanese food', 'Japanese/people/family', 'a/b']),
      [
        'a',
        'a/b',
        'Japanese',
        'Japanese/people',
        'Japanese/people/family',
        'japanese food',
        'verb',
      ],
    );
  });

  test('problemWith names what is wrong', () {
    final longest = 'a' * CardTags.maxLength;
    expect(CardTags.problemWith([]), isNull);
    expect(CardTags.problemWith([longest]), isNull);
    expect(CardTags.problemWith(['${longest}a']), contains('longer than 60'));
    expect(CardTags.problemWith(['a, b']), contains('contains a comma'));
    expect(
      CardTags.problemWith([for (var i = 0; i < 10; i++) 'tag $i']),
      isNull,
    );
    expect(
      CardTags.problemWith([for (var i = 0; i < 11; i++) 'tag $i']),
      'has more than 10 tags',
    );
  });

  test('decode reads what encode writes', () {
    const tags = ['say "hi"', r'a\b', '動詞'];
    expect(CardTags.decode(CardTags.encode(tags)), tags);
    expect(CardTags.decode('[]'), isEmpty);
  });
}
