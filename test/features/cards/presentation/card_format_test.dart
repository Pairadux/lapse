import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';
import 'package:lapse/features/cards/presentation/card_format.dart';

void main() {
  /// Applies [format] to [text], in which `|` marks the cursor or both ends of
  /// the selection, and returns the result the same way.
  String apply(
    CardFormat format,
    String text, {
    FuriganaBrackets brackets = FuriganaBrackets.round,
  }) {
    final [before, ...rest] = text.split('|');
    final selected = rest.length == 2 ? rest.first : '';
    final result = format.applyTo(
      TextEditingValue(
        text: text.replaceAll('|', ''),
        selection: TextSelection(
          baseOffset: before.length,
          extentOffset: before.length + selected.length,
        ),
      ),
      brackets,
    );
    final selection = result.selection;
    return [
      selection.textBefore(result.text),
      if (!selection.isCollapsed) selection.textInside(result.text),
      selection.textAfter(result.text),
    ].join('|');
  }

  test('wraps the selected text and keeps it selected', () {
    expect(apply(CardFormat.bold, 'to |eat| it'), 'to **|eat|** it');
    expect(apply(CardFormat.italic, 'to **|eat|** it'), 'to ***|eat|*** it');
    expect(apply(CardFormat.code, '|食べる|'), '`|食べる|`');
  });

  test('leaves spaces at the ends outside', () {
    expect(apply(CardFormat.bold, 'to| eat |it'), 'to **|eat|** it');
    expect(apply(CardFormat.bold, 'to|  |eat'), 'to  **|**eat');
  });

  test('puts the cursor between the marks without a selection', () {
    expect(apply(CardFormat.bold, 'to |'), 'to **|**');
    expect(apply(CardFormat.code, '|'), '`|`');
  });

  test('formats at the end of text that was never clicked', () {
    final result = CardFormat.bold.applyTo(
      const TextEditingValue(text: 'eat'),
      FuriganaBrackets.round,
    );
    expect(result.text, 'eat****');
    expect(result.selection, const TextSelection.collapsed(offset: 5));
  });

  test('turns every selected line into an item', () {
    expect(apply(CardFormat.list, 'one|'), '- one|');
    expect(apply(CardFormat.list, '|one'), '- |one');
    expect(apply(CardFormat.list, 'one\ntwo|'), 'one\n- two|');
    expect(apply(CardFormat.list, 'one\n|two'), 'one\n- |two');
    expect(apply(CardFormat.list, 'o|ne\ntw|o'), '- one\n- tw|o');
    expect(apply(CardFormat.list, '\n|'), '\n- |');
    expect(apply(CardFormat.list, '|\none'), '- |\none');
  });

  test('a reading goes after its kanji, in the chosen brackets', () {
    expect(apply(CardFormat.furigana, '|食|べる'), '食（|）べる');
    expect(apply(CardFormat.furigana, '食|べる'), '食（|）べる');
    expect(apply(CardFormat.furigana, '食|た|べる'), '食（|た|）べる');
    for (final brackets in FuriganaBrackets.values) {
      final typed = apply(CardFormat.furigana, '食|べる', brackets: brackets);
      expect(
        brackets.toStored(typed.replaceFirst('|', 'た')),
        '食[た]べる',
        reason: brackets.name,
      );
    }
  });

  test('ends the conversion of a word', () {
    final result = CardFormat.bold.applyTo(
      const TextEditingValue(
        text: 'たべる',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
      FuriganaBrackets.round,
    );
    expect(result.composing, TextRange.empty);
  });
}
