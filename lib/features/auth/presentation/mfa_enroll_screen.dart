import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/widgets/toast.dart';

import '../data/auth_repository.dart';
import '../domain/auth_error_messages.dart';
import 'mfa_controller.dart';
import 'widgets/auth_layout.dart';
import 'widgets/otp_code_field.dart';

/// Mandatory first-time MFA setup: scan the QR with an authenticator app and
/// enter the first code.
class MfaEnrollScreen extends ConsumerWidget {
  const MfaEnrollScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enrollment = ref.watch(totpEnrollmentProvider);
    final controller = ref.read(mfaControllerProvider.notifier);

    return AuthLayout(
      title: 'Activa la verificación en dos pasos',
      subtitle:
          'Zynk protege tus datos con un código de tu app de '
          'autenticación (Google Authenticator, Microsoft Authenticator, '
          '1Password…).',
      actions: [
        TextButton(
          onPressed: controller.signOut,
          child: const Text('Cerrar sesión'),
        ),
      ],
      children: [
        enrollment.when(
          data: (data) => _EnrollForm(enrollment: data),
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthMessage(error: authErrorMessage(e)),
              FilledButton(
                onPressed: () => ref.invalidate(totpEnrollmentProvider),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EnrollForm extends ConsumerStatefulWidget {
  const _EnrollForm({required this.enrollment});

  final TotpEnrollment enrollment;

  @override
  ConsumerState<_EnrollForm> createState() => _EnrollFormState();
}

class _EnrollFormState extends ConsumerState<_EnrollForm> {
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
    final textTheme = Theme.of(context).textTheme;
    void verify() =>
        controller.verify(_code.text, factorId: widget.enrollment.factorId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('1. Escanea este código con tu app', style: textTheme.titleSmall),
        const SizedBox(height: 12),
        Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: QrImageView(
                data: widget.enrollment.otpauthUri,
                size: 200,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _SecretTile(secret: widget.enrollment.secret),
        const SizedBox(height: 20),
        Text('2. Escribe el código que muestra', style: textTheme.titleSmall),
        const SizedBox(height: 12),
        OtpCodeField(
          controller: _code,
          autofocus: false,
          onSubmitted: (_) => verify(),
        ),
        const SizedBox(height: 16),
        AuthMessage(error: state.error),
        FilledButton(
          onPressed: state.busy ? null : verify,
          child: const Text('Activar'),
        ),
      ],
    );
  }
}

/// Shows the secret for manual entry when the QR can't be scanned (e.g. the
/// authenticator lives on the same PC).
class _SecretTile extends ConsumerWidget {
  const _SecretTile({required this.secret});

  final String secret;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('¿No puedes escanear? Usa esta clave'),
      subtitle: SelectableText(secret),
      trailing: IconButton(
        tooltip: 'Copiar clave',
        icon: const Icon(Icons.copy),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: secret));
          if (!context.mounted) return;
          ref.toast.success('Clave copiada');
        },
      ),
    );
  }
}
