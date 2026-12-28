import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/routing/auth_notifier.dart';
import 'package:lapse/features/auth/application/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthService extends AuthService {
  final events = StreamController<AuthState>(sync: true);

  @override
  Stream<AuthState> get onAuthStateChange => events.stream;
}

void main() {
  test('a failed token refresh is handled, and later events arrive', () {
    final auth = _FakeAuthService();
    final notifier = AuthNotifier(authService: auth);
    addTearDown(notifier.dispose);
    var notified = 0;
    notifier.addListener(() => notified++);

    // Unhandled, this would fail the test.
    auth.events.addError(const AuthException('refresh failed'));
    auth.events.add(const AuthState(AuthChangeEvent.signedOut, null));

    expect(notified, 1);
  });
}
