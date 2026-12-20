import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/import_export/domain/ai_import_prompt.dart';

void main() {
  test('the format doc shows the prompt the app copies', () {
    final doc = File('docs/import-format.md').readAsStringSync();
    final block = RegExp(
      r'````text\n(.*?)\n````',
      dotAll: true,
    ).firstMatch(doc);

    expect(block, isNotNull, reason: 'the doc has no ````text prompt block');
    expect(block!.group(1), aiImportPrompt);
  });
}
