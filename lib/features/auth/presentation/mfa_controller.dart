import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../domain/auth_error_messages.dart';

/// Starts a TOTP enrollment when the setup screen opens. Invalidate it to
/// generate a new QR code.
final totpEnrollmentProvider = FutureProvider.autoDispose<TotpEnrollment>((
  ref,
) {
  return ref.read(authRepositoryProvider).enrollTotp();
});

class MfaFormState {
  const MfaFormState({this.busy = false, this.error});

  final bool busy;
  final String? error;
}

/// Verifies TOTP codes for both first setup and later sign-ins. On success
/// Supabase emits an auth event and the router moves on to the app.
class MfaController extends Notifier<MfaFormState> {
  @override
  MfaFormState build() => const MfaFormState();

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  /// Verifies [code] for [factorId], or for the user's verified factor when
  /// [factorId] is null (sign-in).
  Future<void> verify(String code, {String? factorId}) async {
    final id = factorId ?? _repo.verifiedTotpFactorId;
    if (code.trim().length != 6) {
      state = const MfaFormState(error: 'Escribe el código de 6 dígitos.');
      return;
    }
    if (id == null) {
      state = const MfaFormState(error: 'No hay un autenticador activo.');
      return;
    }
    state = const MfaFormState(busy: true);
    try {
      await _repo.verifyTotp(id, code);
      if (ref.mounted) state = const MfaFormState();
    } on Object catch (e) {
      if (ref.mounted) state = MfaFormState(error: authErrorMessage(e));
    }
  }

  Future<void> signOut() => _repo.signOut();
}

final mfaControllerProvider =
    NotifierProvider.autoDispose<MfaController, MfaFormState>(
      MfaController.new,
    );
