import 'package:flutter/widgets.dart';

/// Whether the window is at least [width] wide, for text of the normal size.
/// Larger text needs a wider window for the same layout.
bool isWindowAtLeast(BuildContext context, double width) =>
    MediaQuery.sizeOf(context).width >=
    MediaQuery.textScalerOf(context).scale(width);

/// Whether there's room for more than a phone held upright shows.
bool isWideWindow(BuildContext context) => isWindowAtLeast(context, 600);
