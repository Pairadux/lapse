import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/gradient_box.dart';

void main() {
  const gradient = LinearGradient(
    colors: [Color(0xFF8B5CF6), Color(0xFFF472B6)],
  );

  Future<RenderObject> pumpBox(WidgetTester tester, Size size) async {
    await tester.pumpWidget(
      Center(
        child: SizedBox.fromSize(
          size: size,
          child: const GradientBox(gradient: gradient),
        ),
      ),
    );
    return tester.renderObject(find.byType(CustomPaint));
  }

  testWidgets('paints large gradients small, then scales them to fill', (
    tester,
  ) async {
    final box = await pumpBox(tester, const Size(768, 384));

    expect(
      box,
      paints
        ..save()
        ..scale(x: 6)
        ..rect(rect: const Rect.fromLTWH(0, 0, 128, 64))
        ..restore(),
    );
  });

  testWidgets('paints small gradients at their own size', (tester) async {
    final box = await pumpBox(tester, const Size(100, 40));

    expect(
      box,
      paints
        ..scale(x: 1)
        ..rect(rect: const Rect.fromLTWH(0, 0, 100, 40)),
    );
  });
}
