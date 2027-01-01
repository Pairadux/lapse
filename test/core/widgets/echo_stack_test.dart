import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/widgets/echo_stack.dart';

void main() {
  testWidgets('each card is fainter than the one above, and none shows through '
      'another', (tester) async {
    const white = Color(0xFFFFFFFF);
    final key = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: key,
          child: const EchoStack(
            cardWidth: 60,
            count: 3,
            step: 10,
            fill: LinearGradient(colors: [white, white]),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(EchoStack)), const Size(80, 100));

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage();
      return image.toByteData();
    });
    int alphaAt(int x, int y) => pixels!.getUint8((y * 80 + x) * 4 + 3);

    // Halfway down the stack: on the top card, then right of each card.
    const fade = EchoStack.defaultFade;
    expect(alphaAt(30, 50), 255);
    expect(alphaAt(65, 50), closeTo(255 * fade, 1));
    expect(alphaAt(75, 50), closeTo(255 * fade * fade, 1));
  });

  testWidgets('keeps its size while its top card is away', (tester) async {
    Future<Size> sizeWith({required bool topCard}) async {
      await tester.pumpWidget(
        Center(
          child: EchoStack(
            cardWidth: 60,
            count: 2,
            hasTopCard: topCard,
            step: 10,
            fill: const LinearGradient(
              colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF)],
            ),
            child: const Text('3', textDirection: TextDirection.ltr),
          ),
        ),
      );
      expect(find.text('3'), topCard ? findsOneWidget : findsNothing);
      return tester.getSize(find.byType(EchoStack));
    }

    expect(await sizeWith(topCard: false), await sizeWith(topCard: true));
  });

  testWidgets('a card that has yet to drop leaves the ones below to see', (
    tester,
  ) async {
    const white = Color(0xFFFFFFFF);
    final key = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 160),
          child: RepaintBoundary(
            key: key,
            child: const EchoStack(
              cardWidth: 60,
              count: 2,
              step: 10,
              fill: LinearGradient(colors: [white, white]),
              drops: [AlwaysStoppedAnimation(0), kAlwaysCompleteAnimation],
            ),
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = await tester.runAsync(
      () async => (await boundary.toImage()).toByteData(),
    );
    // The top card hasn't started, so the one below shows where it will lie.
    expect(
      pixels!.getUint8((50 * 70 + 30) * 4 + 3),
      closeTo(255 * EchoStack.defaultFade, 1),
    );
  });
}
