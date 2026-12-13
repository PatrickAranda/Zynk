import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/auth_repository.dart';
import '../domain/auth_error_messages.dart';

enum LoginMode { signIn, signUp }

/// Minimum password length, matching the Supabase project setting.
const minPasswordLength = 10;

class LoginState {
  const LoginState({
    this.mode = LoginMode.signIn,
    this.pendingConfirmationEmail,
    this.busy = false,
    this.error,
    this.info,
  });

  final LoginMode mode;

  /// Set when the user must enter the code emailed after sign-up.
  final String? pendingConfirmationEmail;
  final bool busy;
  final String? error;
  final String? info;

  bool get awaitingCode => pendingConfirmationEmail != null;

  LoginState copyWith({
    LoginMode? mode,
    String? pendingConfirmationEmail,
    bool clearPending = false,
    bool? busy,
    String? error,
    String? info,
  }) {
    return LoginState(
      mode: mode ?? this.mode,
      pendingConfirmationEmail: clearPending
          ? null
          : pendingConfirmationEmail ?? this.pendingConfirmationEmail,
      busy: busy ?? this.busy,
      error: error,
      info: info,
    );
  }
}

/// Validates the email/password form. Returns an error message or `null`.
String? validateCredentials(
  String email,
  String password, {
  required LoginMode mode,
  String? confirmation,
}) {
  final trimmed = email.trim();
  if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
    return 'Escribe un correo válido.';
  }
  if (password.isEmpty) return 'Escribe tu contraseña.';
  if (mode == LoginMode.signUp) {
    if (password.length < minPasswordLength) {
      return 'La contraseña debe tener al menos $minPasswordLength caracteres.';
    }
    if (confirmation != null && confirmation != password) {
      return 'Las contraseñas no coinciden.';
    }
  }
  return null;
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  void setMode(LoginMode mode) => state = LoginState(mode: mode);

  void backToForm() => state = state.copyWith(clearPending: true);

  Future<void> submitCredentials(
    String email,
    String password, {
    String? confirmation,
  }) async {
    final invalid = validateCredentials(
      email,
      password,
      mode: state.mode,
      confirmation: confirmation,
    );
    if (invalid != null) {
      state = state.copyWith(error: invalid);
      return;
    }
    await _guard(() async {
      if (state.mode == LoginMode.signIn) {
        try {
          await _repo.signInWithEmail(email, password);
        } on Object catch (e) {
          if (_isUnconfirmed(e)) {
            await _repo.resendSignUpCode(email);
            state = state.copyWith(
              pendingConfirmationEmail: email.trim(),
              info: 'Te enviamos un nuevo código a ${email.trim()}.',
            );
            return;
          }
          rethrow;
        }
        return;
      }
      final result = await _repo.signUpWithEmail(email, password);
      if (result == SignUpResult.needsEmailConfirmation) {
        state = state.copyWith(
          pendingConfirmationEmail: email.trim(),
          info: 'Te enviamos un código de 6 dígitos a ${email.trim()}.',
        );
      }
    });
  }

  Future<void> confirmCode(String code) async {
    final email = state.pendingConfirmationEmail;
    if (email == null) return;
    if (code.trim().length < 6) {
      state = state.copyWith(error: 'Escribe el código de 6 dígitos.');
      return;
    }
    await _guard(() => _repo.verifySignUpCode(email, code));
  }

  Future<void> resendCode() async {
    final email = state.pendingConfirmationEmail;
    if (email == null) return;
    await _guard(() async {
      await _repo.resendSignUpCode(email);
      state = state.copyWith(info: 'Código reenviado a $email.');
    });
  }

  Future<void> signInWithGoogle() => _guard(_repo.signInWithGoogle);

  Future<void> _guard(Future<void> Function() action) async {
    state = state.copyWith(busy: true);
    try {
      await action();
      if (ref.mounted) state = state.copyWith(busy: false, info: state.info);
    } on Object catch (e) {
      if (ref.mounted) {
        state = state.copyWith(busy: false, error: authErrorMessage(e));
      }
    }
  }

  static bool _isUnconfirmed(Object e) =>
      e is AuthException && e.code == 'email_not_confirmed';
}

final loginControllerProvider =
    NotifierProvider.autoDispose<LoginController, LoginState>(
      LoginController.new,
    );
