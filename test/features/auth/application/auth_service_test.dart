import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/features/auth/application/auth_service.dart';
import 'package:lapse/features/auth/application/user_id_migration_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockClient extends Mock implements SupabaseClient {}

class _MockAuth extends Mock implements GoTrueClient {}

class _MockMigration extends Mock implements UserIdMigrationService {}

void main() {
  const user = User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-12-07T10:00:00Z',
  );
  final session = Session(accessToken: 'token', tokenType: '', user: user);

  late _MockAuth auth;
  late AuthService service;
  Session? current;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    current = null;
    auth = _MockAuth();
    when(() => auth.currentSession).thenAnswer((_) => current);
    when(() => auth.currentUser).thenAnswer((_) => current?.user);
    when(
      () => auth.signInWithPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => AuthResponse(session: current = session));
    when(
      () => auth.signOut(scope: SignOutScope.local),
    ).thenAnswer((_) async => current = null);

    final client = _MockClient();
    when(() => client.auth).thenReturn(auth);
    final migration = _MockMigration();
    when(() => migration.migrateLocalData(any())).thenAnswer((_) async {});
    service = AuthService(client: client, migration: migration);
  });

  test('without an account, nothing was signed out', () async {
    expect(await service.wasSignedOutUnexpectedly(), isFalse);
  });

  test('tells a lost session from signing out', () async {
    await service.signInWithEmail('a@b.c', 'pw');
    expect(await service.wasSignedOutUnexpectedly(), isFalse);

    current = null; // the server ended the session
    expect(await service.wasSignedOutUnexpectedly(), isTrue);

    await service.signInWithEmail('a@b.c', 'pw');
    await service.signOut();
    expect(await service.wasSignedOutUnexpectedly(), isFalse);

    // Signing in again makes the next lost session count.
    await service.signInWithEmail('a@b.c', 'pw');
    current = null;
    expect(await service.wasSignedOutUnexpectedly(), isTrue);
  });
}
