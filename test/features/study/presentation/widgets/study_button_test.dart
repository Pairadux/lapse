import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:lapse/core/widgets/gradient_box.dart';
import 'package:lapse/features/study/presentation/widgets/study_button.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('has the gradient only while it can be pressed', (tester) async {
    var presses = 0;
    Future<void> pump(VoidCallback? onPressed) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Center(child: StudyButton(onPressed: onPressed)),
        ),
      ),
    );

    await pump(() => presses++);
    expect(find.byType(GradientBox), findsOneWidget);
    await tester.tap(find.text('Study'));
    expect(presses, 1);

    await pump(null);
    await tester.pumpAndSettle();
    expect(find.byType(GradientBox), findsNothing);
  });
}
