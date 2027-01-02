import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:lapse/core/widgets/deck_picker_dialog.dart';
import 'package:lapse/features/decks/domain/deck.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, dialog) in [
    (
      'a long message',
      ConfirmDialog(title: 'Delete?', message: 'long message ' * 30),
    ),
    (
      'a list of decks',
      DeckPickerDialog(
        decks: [Deck.create(deckName: 'Spanish')],
        excludeIds: const {},
      ),
    ),
  ]) {
    testWidgets('$name does not fill a wide window', (tester) async {
      tester.view.physicalSize = const Size(2500, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(theme: AppTheme.dark, home: dialog));

      final surface = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Material),
      );
      expect(tester.getSize(surface.first).width, 560);
    });
  }
}
