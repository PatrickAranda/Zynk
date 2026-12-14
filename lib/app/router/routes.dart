import '../../features/auth/domain/auth_gate.dart';

/// Route paths used across the app.
abstract final class Routes {
  static const login = '/login';
  static const mfaEnroll = '/mfa/enroll';
  static const mfaVerify = '/mfa/verify';
  static const today = '/today';
  static const tasks = '/tasks';
  static const calendar = '/calendar';
  static const studies = '/studies';
  static const supplements = '/supplements';
  static const events = '/events';
  static const profile = '/profile';
  static const settings = '/settings';
  static const onboarding = '/welcome';
}

/// Auth-flow paths used by the router's redirect.
const authGatePaths = AuthGatePaths(
  login: Routes.login,
  mfaEnroll: Routes.mfaEnroll,
  mfaVerify: Routes.mfaVerify,
  home: Routes.today,
);
