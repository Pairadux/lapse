import 'package:flutter/widgets.dart';

/// Whether the system asks for less movement. iPhones report it apart from the
/// setting that turns animations off on Android and Linux.
bool prefersReducedMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    MediaQuery.reduceMotionOf(context);
