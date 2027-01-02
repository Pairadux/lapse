import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/speed_dial_fab.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (what, target) in [
    ('the words', find.text('New Card')),
    ('the button', find.byIcon(Icons.style_outlined)),
  ]) {
    testWidgets('tapping $what runs the action once and closes the menu', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            floatingActionButton: SpeedDialFab(
              actions: [
                SpeedDialAction(
                  icon: Icons.style_outlined,
                  label: 'New Card',
                  onPressed: () => taps++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      await tester.tap(target);
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(find.text('New Card'), findsNothing);
    });
  }
}
