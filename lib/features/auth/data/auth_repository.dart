import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/services/supabase_service.dart';

/// Wraps Supabase Auth. Google and Microsoft (Azure / Entra ID) sign-in go
/// through Supabase OAuth so every device shares the same user id.
class AuthRepository {
  const AuthRepository(this._client);

  final SupabaseClient? _client;

  bool get isEnabled => _client != null;

  Session? get currentSession => _client?.auth.currentSession;

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  Future<void> signInWithGoogle() => _signIn(OAuthProvider.google);

  /// Microsoft accounts use Supabase's `azure` provider.
  Future<void> signInWithMicrosoft() =>
      _signIn(OAuthProvider.azure, scopes: 'email offline_access');

  Future<void> signOut() async => _client?.auth.signOut();

  Future<void> _signIn(OAuthProvider provider, {String? scopes}) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured (see config/dev.json).');
    }
    await client.auth.signInWithOAuth(
      provider,
      redirectTo: Env.authRedirectUrl,
      scopes: scopes,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});
