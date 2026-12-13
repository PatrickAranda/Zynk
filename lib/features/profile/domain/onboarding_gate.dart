import '../../auth/domain/auth_gate.dart';

/// Sends users who can use the app but haven't finished the welcome form to
/// [onboardingPath]. Returns null to stay on [location].
///
/// Runs after `authRedirect`, so sign-in and MFA always come first.
String? onboardingRedirect({
  required AuthGate gate,
  required bool needsOnboarding,
  required String location,
  required String onboardingPath,
}) {
  final canUseApp = gate == AuthGate.ready || gate == AuthGate.localMode;
  if (!canUseApp || !needsOnboarding) return null;
  return location == onboardingPath ? null : onboardingPath;
}
