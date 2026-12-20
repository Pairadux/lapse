import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the desktop window icon is bundled', () async {
    final icon = await rootBundle.load(windowIconAsset);

    expect(icon.lengthInBytes, greaterThan(0));
  });
}
