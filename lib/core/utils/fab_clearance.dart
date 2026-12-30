import 'package:flutter/widgets.dart';

/// The space to leave below a list on a screen with a plus button, so its last
/// row can scroll clear of the button. The button sits above the phone's bottom
/// bar, if there is one, so the space grows with it.
double fabClearance(BuildContext context) =>
    80 + MediaQuery.paddingOf(context).bottom;
