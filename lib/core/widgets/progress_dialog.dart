import 'package:material_ui/material_ui.dart';
import '../theme/spacing.dart';

/// Runs [action] behind a dialog that says [message] and blocks the app until
/// it ends, so it can't be started twice or left halfway.
Future<T> runWithProgress<T>(
  BuildContext context,
  String message,
  Future<T> Function() action,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: Spacing.xl,
              height: Spacing.xl,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: Spacing.lg),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
  try {
    return await action();
  } finally {
    navigator.pop();
  }
}
