import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/user_profile.dart';
import '../profile_controller.dart';

/// Steps of the welcome form, in order.
enum OnboardingStep {
  about('Sobre ti', Icons.person_outline),
  week('Tu semana', Icons.calendar_view_week_outlined),
  activity('Actividad', Icons.fitness_center),
  rhythm('Tu ritmo', Icons.schedule),
  organize('Organización', Icons.checklist),
  reminders('Recordatorios', Icons.notifications_none),
  look('Apariencia', Icons.palette_outlined),
  ready('Listo', Icons.rocket_launch_outlined);

  const OnboardingStep(this.label, this.icon);

  final String label;
  final IconData icon;
}

@immutable
class OnboardingState {
  const OnboardingState({
    required this.step,
    required this.answers,
    this.forward = true,
    this.saving = false,
  });

  final OnboardingStep step;
  final UserProfile answers;

  /// Direction of the last move, for the page transition.
  final bool forward;
  final bool saving;

  bool get isFirst => step.index == 0;
  bool get isLast => step == OnboardingStep.values.last;
  double get progress => (step.index + 1) / OnboardingStep.values.length;

  /// Whether the current step has what it needs to continue.
  bool get canContinue => switch (step) {
    OnboardingStep.about => answers.fullName?.trim().isNotEmpty == true,
    OnboardingStep.week => answers.occupation != null,
    OnboardingStep.activity =>
      !answers.trains || answers.trainingDays.isNotEmpty,
    OnboardingStep.organize => answers.taskKinds.isNotEmpty,
    _ => true,
  };

  OnboardingState copyWith({
    OnboardingStep? step,
    UserProfile? answers,
    bool? forward,
    bool? saving,
  }) => OnboardingState(
    step: step ?? this.step,
    answers: answers ?? this.answers,
    forward: forward ?? this.forward,
    saving: saving ?? this.saving,
  );
}

/// Draft answers of the welcome form. Nothing is saved until [finish].
class OnboardingController extends Notifier<OnboardingState> {
  @override
  OnboardingState build() => OnboardingState(
    step: OnboardingStep.values.first,
    answers: ref.read(profileControllerProvider).profile,
  );

  void edit(UserProfile Function(UserProfile p) change) =>
      state = state.copyWith(answers: change(state.answers));

  void next() {
    if (state.isLast || !state.canContinue) return;
    state = state.copyWith(
      step: OnboardingStep.values[state.step.index + 1],
      forward: true,
    );
  }

  void back() {
    if (state.isFirst) return;
    state = state.copyWith(
      step: OnboardingStep.values[state.step.index - 1],
      forward: false,
    );
  }

  void goTo(OnboardingStep step) {
    if (step.index > state.step.index) return;
    state = state.copyWith(step: step, forward: false);
  }

  Future<void> finish() async {
    state = state.copyWith(saving: true);
    await ref
        .read(profileControllerProvider.notifier)
        .completeOnboarding(state.answers);
    state = state.copyWith(saving: false);
  }
}

final onboardingControllerProvider =
    NotifierProvider.autoDispose<OnboardingController, OnboardingState>(
      OnboardingController.new,
    );
