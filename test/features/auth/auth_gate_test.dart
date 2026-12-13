import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/app/router/routes.dart';
import 'package:zynk/features/auth/domain/auth_gate.dart';

void main() {
  String? go(AuthGate gate, String at) => authRedirect(gate, at, authGatePaths);

  test('signed out users always land on login', () {
    expect(go(AuthGate.signedOut, Routes.today), Routes.login);
    expect(go(AuthGate.signedOut, Routes.mfaVerify), Routes.login);
    expect(go(AuthGate.signedOut, Routes.login), isNull);
  });

  test('users without a factor must enroll before anything else', () {
    expect(go(AuthGate.needsMfaEnrollment, Routes.today), Routes.mfaEnroll);
    expect(go(AuthGate.needsMfaEnrollment, Routes.login), Routes.mfaEnroll);
    expect(go(AuthGate.needsMfaEnrollment, Routes.mfaEnroll), isNull);
  });

  test('users with a factor must verify this session', () {
    expect(go(AuthGate.needsMfaVerification, Routes.tasks), Routes.mfaVerify);
    expect(
      go(AuthGate.needsMfaVerification, Routes.mfaEnroll),
      Routes.mfaVerify,
    );
    expect(go(AuthGate.needsMfaVerification, Routes.mfaVerify), isNull);
  });

  test('aal2 and local mode reach the app and leave auth screens', () {
    for (final gate in [AuthGate.ready, AuthGate.localMode]) {
      expect(go(gate, Routes.tasks), isNull);
      expect(go(gate, Routes.login), Routes.today);
      expect(go(gate, Routes.mfaVerify), Routes.today);
    }
  });
}
