import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Archivo is bundled, and its license is on the license page', () async {
    final font = await rootBundle.load('assets/fonts/Archivo-ExtraBold.ttf');
    expect(font.lengthInBytes, greaterThan(0));

    addFontLicense();
    final license = await LicenseRegistry.licenses.firstWhere(
      (license) => license.packages.contains('Archivo'),
    );
    expect(
      license.paragraphs.map((paragraph) => paragraph.text).join(' '),
      contains('SIL OPEN FONT LICENSE'),
    );
  });
}
