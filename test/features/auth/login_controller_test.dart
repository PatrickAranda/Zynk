import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:zynk/features/auth/domain/auth_error_messages.dart';
import 'package:zynk/features/auth/presentation/login_controller.dart';

void main() {
  group('validateCredentials', () {
    test('rejects a bad email', () {
      expect(
        validateCredentials('nope', 'secret', mode: LoginMode.signIn),
        isNotNull,
      );
    });

    test('sign-in only needs a password', () {
      expect(
        validateCredentials('a@b.co', 'x', mode: LoginMode.signIn),
        isNull,
      );
    });

    test('sign-up enforces length and matching confirmation', () {
      expect(
        validateCredentials('a@b.co', 'short', mode: LoginMode.signUp),
        contains('10'),
      );
      expect(
        validateCredentials(
          'a@b.co',
          'LongEnough123',
          mode: LoginMode.signUp,
          confirmation: 'Different123',
        ),
        'Las contraseñas no coinciden.',
      );
      expect(
        validateCredentials(
          'a@b.co',
          'LongEnough123',
          mode: LoginMode.signUp,
          confirmation: 'LongEnough123',
        ),
        isNull,
      );
    });
  });

  test('auth errors map to Spanish messages', () {
    expect(
      authErrorMessage(const AuthException('x', code: 'invalid_credentials')),
      'Correo o contraseña incorrectos.',
    );
    expect(authErrorMessage(const AuthException('raw message')), 'raw message');
    expect(authErrorMessage(Exception('net')), contains('conexión'));
  });
}
