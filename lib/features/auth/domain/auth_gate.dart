/// Where the user stands in the sign-in flow. MFA (TOTP) is mandatory for
/// every account, so a signed-in session only reaches the app at `aal2`.
enum AuthGate {
  /// No Supabase config: the app runs without accounts.
  localMode,

  /// No session.
  signedOut,

  /// Signed in, but no verified TOTP factor yet.
  needsMfaEnrollment,

  /// Signed in with a verified factor, waiting for this session's code.
  needsMfaVerification,

  /// Signed in at `aal2`.
  ready,
}

/// Paths the gate can send the user to.
class AuthGatePaths {
  const AuthGatePaths({
    required this.login,
    required this.mfaEnroll,
    required this.mfaVerify,
    required this.home,
  });

  final String login;
  final String mfaEnroll;
  final String mfaVerify;
  final String home;

  bool isAuthPath(String location) =>
      location == login || location == mfaEnroll || location == mfaVerify;
}

/// Returns the path to redirect to, or `null` to stay on [location].
String? authRedirect(AuthGate gate, String location, AuthGatePaths paths) {
  String? goTo(String target) => location == target ? null : target;

  switch (gate) {
    case AuthGate.localMode:
    case AuthGate.ready:
      return paths.isAuthPath(location) ? paths.home : null;
    case AuthGate.signedOut:
      return goTo(paths.login);
    case AuthGate.needsMfaEnrollment:
      return goTo(paths.mfaEnroll);
    case AuthGate.needsMfaVerification:
      return goTo(paths.mfaVerify);
  }
}
