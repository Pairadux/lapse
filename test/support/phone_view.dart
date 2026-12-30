import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

/// Shows the app as on a phone of [size] whose system bar covers the lowest
/// [bottomBar] pixels: Android's buttons (48) or the iPhone's home bar (34).
void usePhoneView(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double bottomBar = 48,
}) {
  final padding = FakeViewPadding(top: 24, bottom: bottomBar);
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
}
