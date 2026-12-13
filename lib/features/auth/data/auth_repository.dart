import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/services/loopback_oauth_server.dart';
import '../../../core/services/platform_info.dart';
import '../../../core/services/supabase_service.dart';
import '../domain/auth_gate.dart';

/// Result of an email sign-up.
enum SignUpResult {
  /// The account was created and a session started.
  signedIn,

  /// A confirmation code was emailed; call [AuthRepository.verifySignUpCode].
  needsEmailConfirmation,
}

/// Wraps Supabase Auth: email + password, Google OAuth and mandatory TOTP MFA.
class AuthRepository {
  AuthRepository(
    this._client, {
    required LoopbackOAuthServer loopbackServer,
    required bool useLoopbackOAuth,
  }) : _loopback = loopbackServer,
       _useLoopback = useLoopbackOAuth;

  final SupabaseClient? _client;
  final LoopbackOAuthServer _loopback;
  final bool _useLoopback;

  bool get isEnabled => _client != null;

  /// The signed-in user, if any.
  User? get currentUser => _client?.auth.currentUser;

  Session? get currentSession => _client?.auth.currentSession;

  Stream<AuthState> get authStateChanges =>
      _client?.auth.onAuthStateChange ?? const Stream.empty();

  GoTrueClient get _auth {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase is not configured (see config/dev.json).');
    }
    return client.auth;
  }

  /// Current position in the sign-in flow.
  AuthGate get gate {
    final client = _client;
    if (client == null) return AuthGate.localMode;
    if (client.auth.currentSession == null) return AuthGate.signedOut;
    final aal = client.auth.mfa.getAuthenticatorAssuranceLevel();
    if (aal.currentLevel == AuthenticatorAssuranceLevels.aal2) {
      return AuthGate.ready;
    }
    if (aal.nextLevel == AuthenticatorAssuranceLevels.aal2) {
      return AuthGate.needsMfaVerification;
    }
    return AuthGate.needsMfaEnrollment;
  }

  // --- Email + password -----------------------------------------------------

  Future<void> signInWithEmail(String email, String password) =>
      _auth.signInWithPassword(email: email.trim(), password: password);

  Future<SignUpResult> signUpWithEmail(String email, String password) async {
    final res = await _auth.signUp(email: email.trim(), password: password);
    return res.session == null
        ? SignUpResult.needsEmailConfirmation
        : SignUpResult.signedIn;
  }

  /// Confirms the sign-up with the 6-digit code from the email.
  Future<void> verifySignUpCode(String email, String code) => _auth.verifyOTP(
    email: email.trim(),
    token: code.trim(),
    type: OtpType.signup,
  );

  Future<void> resendSignUpCode(String email) =>
      _auth.resend(email: email.trim(), type: OtpType.signup);

  // --- Google ---------------------------------------------------------------

  /// On Android the browser returns through `zynk://login-callback`, which
  /// supabase_flutter handles. On Windows the app listens on a loopback port
  /// and exchanges the returned code itself.
  ///
  /// Besides `openid email profile`, Zynk asks Google for the birthday so the
  /// profile can be prefilled (see `GoogleProfileImporter`).
  Future<void> signInWithGoogle() async {
    final auth = _auth;
    if (!_useLoopback) {
      await auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: Env.authRedirectUrl,
        scopes: googleExtraScopes,
      );
      return;
    }
    final pendingCode = await _loopback.listen();
    await auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: _loopback.redirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
      scopes: googleExtraScopes,
    );
    final code = await pendingCode;
    await auth.exchangeCodeForSession(code);
  }

  // --- MFA (TOTP) -----------------------------------------------------------

  /// Starts a new TOTP enrollment, removing unfinished ones first so the
  /// user can retry without hitting duplicate-factor errors.
  Future<TotpEnrollment> enrollTotp() async {
    final auth = _auth;
    final unverified =
        auth.currentUser?.factors
            ?.where(
              (f) =>
                  f.factorType == FactorType.totp &&
                  f.status == FactorStatus.unverified,
            )
            .toList() ??
        const <Factor>[];
    for (final factor in unverified) {
      await auth.mfa.unenroll(factor.id);
    }
    final res = await auth.mfa.enroll(
      factorType: FactorType.totp,
      issuer: 'Zynk',
    );
    final totp = res.totp!;
    return TotpEnrollment(
      factorId: res.id,
      otpauthUri: totp.uri,
      secret: totp.secret,
    );
  }

  /// Verifies a code for [factorId] (the enrolled factor on first setup, or
  /// the user's verified factor on later sign-ins) and upgrades to `aal2`.
  Future<void> verifyTotp(String factorId, String code) =>
      _auth.mfa.challengeAndVerify(factorId: factorId, code: code.trim());

  /// The verified TOTP factor used to sign in, if any.
  String? get verifiedTotpFactorId {
    final factors = _client?.auth.currentUser?.factors ?? const <Factor>[];
    for (final f in factors) {
      if (f.factorType == FactorType.totp &&
          f.status == FactorStatus.verified) {
        return f.id;
      }
    }
    return null;
  }

  Future<void> signOut() async => _client?.auth.signOut();
}

/// Extra Google scopes requested at sign-in (space separated).
const googleExtraScopes = 'https://www.googleapis.com/auth/user.birthday.read';

/// Data the user needs to add Zynk to an authenticator app.
class TotpEnrollment {
  const TotpEnrollment({
    required this.factorId,
    required this.otpauthUri,
    required this.secret,
  });

  final String factorId;

  /// `otpauth://` URI encoded in the QR code.
  final String otpauthUri;

  /// Base32 secret for manual entry.
  final String secret;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(supabaseClientProvider),
    loopbackServer: ref.watch(loopbackOAuthServerProvider),
    useLoopbackOAuth: ref.watch(useLoopbackOAuthProvider),
  );
});
