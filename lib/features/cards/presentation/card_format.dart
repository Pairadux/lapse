import 'dart:math';

import 'package:flutter/services.dart';
import 'package:lapse/features/cards/domain/furigana.dart';
import 'package:lapse/features/cards/domain/furigana_brackets.dart';

/// What the editor's buttons do to a card's text.
enum CardFormat {
  bold('Bold'),
  italic('Italic'),
  code('Code'),
  list('List'),
  furigana('Furigana');

  final String label;

  const CardFormat(this.label);

  /// [value] with its selected text formatted, or the marks around the cursor
  /// if nothing is selected. Ends the conversion of a word on a Japanese
  /// keyboard.
  TextEditingValue applyTo(TextEditingValue value, FuriganaBrackets brackets) {
    final selection = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    return switch (this) {
      bold => _wrap(value.text, selection, '**', '**'),
      italic => _wrap(value.text, selection, '*', '*'),
      code => _wrap(value.text, selection, '`', '`'),
      list => _startItems(value.text, selection),
      furigana => _addReading(value.text, selection, brackets),
    };
  }

  /// Leaves the same text selected, so that it can be formatted again. Spaces
  /// at its ends stay outside, as Markdown doesn't allow them inside.
  static TextEditingValue _wrap(
    String text,
    TextSelection selection,
    String opening,
    String closing,
  ) {
    final selected = selection.textInside(text);
    final inner = selected.trim();
    final start =
        selection.start +
        (inner.isEmpty ? selected.length : selected.indexOf(inner));
    final end = start + inner.length;
    return TextEditingValue(
      text: text.replaceRange(start, end, '$opening$inner$closing'),
      selection: TextSelection(
        baseOffset: start + opening.length,
        extentOffset: end + opening.length,
      ),
    );
  }

  /// Makes each selected line an item of a list.
  static TextEditingValue _startItems(String text, TextSelection selection) {
    const mark = '- ';
    final start = text.lastIndexOf('\n', max(0, selection.start - 1)) + 1;
    final lineStart = selection.start == 0 ? 0 : start;
    final lines = text.substring(lineStart, selection.end).split('\n');
    final items = [for (final line in lines) '$mark$line'].join('\n');
    return TextEditingValue(
      text: text.replaceRange(lineStart, selection.end, items),
      selection: TextSelection.collapsed(offset: lineStart + items.length),
    );
  }

  /// A reading comes after its kanji: selected kana becomes one, and anything
  /// else gets brackets to type one in.
  static TextEditingValue _addReading(
    String text,
    TextSelection selection,
    FuriganaBrackets brackets,
  ) {
    final (opening, closing) = brackets.typed;
    if (isReading(selection.textInside(text))) {
      return _wrap(text, selection, opening, closing);
    }
    return _wrap(
      text,
      TextSelection.collapsed(offset: selection.end),
      opening,
      closing,
    );
  }
}
