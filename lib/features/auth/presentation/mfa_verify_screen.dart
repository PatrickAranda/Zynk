import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/toast.dart';

import 'mfa_controller.dart';
import 'widgets/auth_layout.dart';
import 'widgets/otp_code_field.dart';

/// Second step of every sign-in: the current code from the authenticator app.
class MfaVerifyScreen extends ConsumerStatefulWidget {
  const MfaVerifyScreen({super.key});

  @override
  ConsumerState<MfaVerifyScreen> createState() => _MfaVerifyScreenState();
}

class _MfaVerifyScreenState extends ConsumerState<MfaVerifyScreen> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mfaControllerProvider);
    final controller = ref.read(mfaControllerProvider.notifier);
    ref.listen(mfaControllerProvider.select((s) => s.error), (prev, next) {
      if (next != null && next != prev) ref.toast.error(next);
    });
    void verify() => controller.verify(_code.text);

    return AuthLayout(
      title: 'Verificación en dos pasos',
      subtitle: 'Abre tu app de autenticación y escribe el código de Zynk.',
      actions: [
        TextButton(
          onPressed: controller.signOut,
          child: const Text('Cerrar sesión'),
        ),
      ],
      children: [
        OtpCodeField(controller: _code, onSubmitted: (_) => verify()),
        const SizedBox(height: 16),
        AuthMessage(error: state.error),
        FilledButton(
          onPressed: state.busy ? null : verify,
          child: const Text('Verificar'),
        ),
      ],
    );
  }
}
