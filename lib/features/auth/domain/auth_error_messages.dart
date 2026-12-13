import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/loopback_oauth_server.dart';

/// Turns auth errors into short Spanish messages for the UI.
String authErrorMessage(Object error) {
  if (error is LoopbackOAuthException) return error.message;
  if (error is! AuthException) {
    return 'Algo salió mal. Revisa tu conexión e inténtalo de nuevo.';
  }
  switch (error.code) {
    case 'invalid_credentials':
      return 'Correo o contraseña incorrectos.';
    case 'email_not_confirmed':
      return 'Confirma tu correo con el código que te enviamos.';
    case 'user_already_exists':
    case 'email_exists':
      return 'Ya existe una cuenta con ese correo.';
    case 'weak_password':
      return 'La contraseña es demasiado débil: usa al menos 10 caracteres '
          'con mayúsculas, minúsculas y números.';
    case 'otp_expired':
      return 'El código no es válido o expiró. Pide uno nuevo.';
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return 'Demasiados intentos. Espera un momento y vuelve a probar.';
    case 'mfa_verification_failed':
    case 'mfa_challenge_expired':
      return 'Código incorrecto. Revisa tu app de autenticación.';
    case 'provider_disabled':
    case 'validation_failed':
      return 'Este método de acceso no está activado en Supabase.';
  }
  return error.message;
}
