import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reloads the provider that owns [ref] whenever the app comes back to the
/// front. Call it from `build` when the result changes with time alone, as
/// due counts do.
void refreshOnResume(Ref ref) {
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(listener.dispose);
}
