import 'package:flutter/painting.dart';

/// The logo's violet to pink, which marks where studying starts or ends.
///
/// Paint these through `GradientBox`. White text is readable on both, unlike on
/// `AppColors.secondary` itself.
abstract class AppGradients {
  /// What cards lie on while studying: `AppColors.primary` to
  /// `AppColors.secondary`, darkened by a quarter of the app's background.
  static const study = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFF6C49BE), Color(0xFFBB598D)],
  );

  /// The top card of a stack, brighter than the cards behind it.
  static const topCard = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFF7C4FE0), Color(0xFFD9619F)],
  );
}
