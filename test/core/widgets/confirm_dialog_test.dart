import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/confirm_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a long message wraps instead of filling a wide window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: ConfirmDialog(title: 'Delete?', message: 'long message ' * 30),
      ),
    );

    final surface = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Material),
    );
    expect(tester.getSize(surface.first).width, 560);
  });
}
