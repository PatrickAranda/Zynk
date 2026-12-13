import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/toast.dart';

import 'login_controller.dart';
import 'widgets/auth_layout.dart';
import 'widgets/otp_code_field.dart';

/// Sign in or create an account with email + password or Google. After a
/// sign-up the same screen asks for the code emailed by Supabase.
class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(loginControllerProvider);
    ref.listen(loginControllerProvider.select((s) => s.error), (prev, next) {
      if (next != null && next != prev) ref.toast.error(next);
    });
    return state.awaitingCode
        ? _ConfirmEmailView(state: state)
        : _CredentialsView(state: state);
  }
}

class _CredentialsView extends ConsumerStatefulWidget {
  const _CredentialsView({required this.state});

  final LoginState state;

  @override
  ConsumerState<_CredentialsView> createState() => _CredentialsViewState();
}

class _CredentialsViewState extends ConsumerState<_CredentialsView> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final signUp = widget.state.mode == LoginMode.signUp;
    ref
        .read(loginControllerProvider.notifier)
        .submitCredentials(
          _email.text,
          _password.text,
          confirmation: signUp ? _confirmation.text : null,
        );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final controller = ref.read(loginControllerProvider.notifier);
    final signUp = state.mode == LoginMode.signUp;

    return AuthLayout(
      title: 'Zynk',
      subtitle: 'Sincroniza tu día con tu vida real.',
      children: [
        SegmentedButton<LoginMode>(
          segments: const [
            ButtonSegment(
              value: LoginMode.signIn,
              label: Text('Iniciar sesión'),
            ),
            ButtonSegment(value: LoginMode.signUp, label: Text('Crear cuenta')),
          ],
          selected: {state.mode},
          onSelectionChanged: state.busy
              ? null
              : (selection) => controller.setMode(selection.first),
        ),
        const SizedBox(height: 20),
        AutofillGroup(
          child: Column(
            children: [
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: [
                  signUp ? AutofillHints.newPassword : AutofillHints.password,
                ],
                textInputAction: signUp
                    ? TextInputAction.next
                    : TextInputAction.done,
                onSubmitted: signUp ? null : (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  helperText: signUp
                      ? 'Mínimo $minPasswordLength caracteres, con mayúsculas, '
                            'minúsculas y números.'
                      : null,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              if (signUp) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmation,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Repite la contraseña',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        AuthMessage(error: state.error, info: state.info),
        FilledButton(
          onPressed: state.busy ? null : _submit,
          child: Text(signUp ? 'Crear cuenta' : 'Iniciar sesión'),
        ),
        const SizedBox(height: 16),
        const _OrDivider(),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: state.busy ? null : controller.signInWithGoogle,
          icon: const Icon(Icons.g_mobiledata),
          label: const Text('Continuar con Google'),
        ),
      ],
    );
  }
}

class _ConfirmEmailView extends ConsumerStatefulWidget {
  const _ConfirmEmailView({required this.state});

  final LoginState state;

  @override
  ConsumerState<_ConfirmEmailView> createState() => _ConfirmEmailViewState();
}

class _ConfirmEmailViewState extends ConsumerState<_ConfirmEmailView> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final controller = ref.read(loginControllerProvider.notifier);
    void confirm() => controller.confirmCode(_code.text);

    return AuthLayout(
      title: 'Confirma tu correo',
      subtitle:
          'Escribe el código que enviamos a '
          '${state.pendingConfirmationEmail}.',
      children: [
        OtpCodeField(controller: _code, onSubmitted: (_) => confirm()),
        const SizedBox(height: 16),
        AuthMessage(error: state.error, info: state.info),
        FilledButton(
          onPressed: state.busy ? null : confirm,
          child: const Text('Confirmar'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: state.busy ? null : controller.resendCode,
          child: const Text('Reenviar código'),
        ),
        TextButton(
          onPressed: state.busy ? null : controller.backToForm,
          child: const Text('Usar otro correo'),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('o'),
        ),
        Expanded(child: Divider()),
      ],
    );
  }
}
