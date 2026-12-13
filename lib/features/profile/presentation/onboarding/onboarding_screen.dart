import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/toast.dart';

import '../../../../app/router/routes.dart';
import '../../../../core/widgets/adaptive_shell.dart';
import '../../../../core/widgets/zynk_logo.dart';
import 'onboarding_controller.dart';
import 'onboarding_steps.dart';

/// Welcome form shown after the first sign-in (and from Settings to redo
/// it). One question group per step; a side panel lists the steps on wide
/// windows.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key, this.editing = false});

  /// Opened from Settings/Profile: can be closed without finishing.
  final bool editing;

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    await ref.read(onboardingControllerProvider.notifier).finish();
    ref.toast.success(
      editing ? 'Perfil actualizado' : '¡Listo! Zynk ya se adaptó a tu rutina',
    );
    if (!context.mounted) return;
    if (editing && context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.today);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);

    void primary() => state.isLast ? _finish(context, ref) : controller.next();

    final content = _StepContent(state: state);
    final actions = _Actions(
      state: state,
      onBack: controller.back,
      onPrimary: primary,
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): primary,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
            controller.back,
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= Breakpoints.expanded;
          return Scaffold(
            appBar: wide
                ? null
                : AppBar(
                    leading: editing ? const CloseButton() : null,
                    automaticallyImplyLeading: editing,
                    title: _ProgressBar(value: state.progress),
                  ),
            body: SafeArea(
              child: wide
                  ? Row(
                      children: [
                        _SidePanel(
                          current: state.step,
                          editing: editing,
                          onTap: controller.goTo,
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Expanded(child: content),
                              actions,
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: content),
                        actions,
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _StepContent extends StatelessWidget {
  const _StepContent({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context) {
    final dir = state.forward ? 1.0 : -1.0;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final incoming = child.key == ValueKey(state.step);
        final offset = Tween(
          begin: Offset(0.08 * (incoming ? dir : -dir), 0),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: offset, child: child),
        );
      },
      child: SingleChildScrollView(
        key: ValueKey(state.step),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: OnboardingStepView(step: state.step),
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.state,
    required this.onBack,
    required this.onPrimary,
  });

  final OnboardingState state;
  final VoidCallback onBack;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(
            children: [
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: state.isFirst ? 0 : 1,
                child: TextButton.icon(
                  onPressed: state.isFirst ? null : onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Atrás'),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: state.canContinue && !state.saving
                    ? onPrimary
                    : null,
                iconAlignment: IconAlignment.end,
                icon: state.saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(state.isLast ? Icons.check : Icons.arrow_forward),
                label: Text(state.isLast ? 'Empezar' : 'Continuar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(value: v, minHeight: 8),
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({
    required this.current,
    required this.editing,
    required this.onTap,
  });

  final OnboardingStep current;
  final bool editing;
  final ValueChanged<OnboardingStep> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: 300,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primaryContainer, scheme.tertiaryContainer],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ZynkLogo(size: 40),
              const SizedBox(width: 12),
              Text(
                'Zynk',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const Spacer(),
              if (editing) const CloseButton(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sincroniza tu día con tu vida real.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 32),
          for (final step in OnboardingStep.values)
            _StepRow(
              step: step,
              state: step.index < current.index
                  ? _RowState.done
                  : step == current
                  ? _RowState.current
                  : _RowState.todo,
              onTap: () => onTap(step),
            ),
        ],
      ),
    );
  }
}

enum _RowState { done, current, todo }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.state,
    required this.onTap,
  });

  final OnboardingStep step;
  final _RowState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = state == _RowState.current;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: state == _RowState.done ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? scheme.surface.withValues(alpha: 0.7) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Icon(
                key: ValueKey(state),
                state == _RowState.done ? Icons.check_circle : step.icon,
                size: 20,
                color: state == _RowState.todo
                    ? scheme.onPrimaryContainer.withValues(alpha: 0.5)
                    : scheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              step.label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: state == _RowState.todo
                    ? scheme.onPrimaryContainer.withValues(alpha: 0.6)
                    : scheme.onPrimaryContainer,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
