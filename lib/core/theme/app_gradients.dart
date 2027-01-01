import 'package:flutter/painting.dart';
import 'package:lapse/core/theme/app_colors.dart';

/// The logo's violet to pink, which marks where studying starts or ends.
///
/// Paint large areas through `GradientBox`.
abstract class AppGradients {
  /// The logo's own colors. White text is too faint on the pink end.
  static const brand = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [AppColors.primary, AppColors.secondary],
  );

  /// What cards lie on while studying: `AppColors.primary` to
  /// `AppColors.secondary`, darkened by a quarter of the app's background, so
  /// white text is readable on it.
  static const study = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFF6C49BE), Color(0xFFBB598D)],
  );

  /// A card with a number on it: between [brand] and [study], so it stands out
  /// and white text is still readable on it.
  static const card = LinearGradient(
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
    colors: [Color(0xFF7C4FE0), Color(0xFFD9619F)],
  );
}
