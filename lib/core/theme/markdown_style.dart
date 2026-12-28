// flutter_markdown_plus still builds on the legacy Material library, so its
// style sheet needs the legacy theme. Drop this import (and the helper's
// indirection) once flutter_markdown_plus moves to material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as legacy show Theme;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:lapse/core/theme/app_colors.dart';
import 'package:lapse/core/theme/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// The base [MarkdownStyleSheet] for card text, built from the app theme.
///
/// Reads the legacy theme that `MaterialUiCompatibilityBridge` (in
/// `main.dart`) derives from the app's [ThemeData], so [context] must sit
/// below the bridge. The bridge doesn't carry `cardTheme` over, and inline
/// code takes its background from it, so that one is restored here. Quotes get
/// a box of their own, since the package draws a light blue one on any theme.
MarkdownStyleSheet appMarkdownStyleSheet(BuildContext context) {
  final sheet = MarkdownStyleSheet.fromTheme(legacy.Theme.of(context));
  return sheet.copyWith(
    code: sheet.code?.copyWith(
      backgroundColor: Theme.of(context).cardTheme.color,
    ),
    blockquoteDecoration: BoxDecoration(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(Spacing.radiusXs),
    ),
  );
}
