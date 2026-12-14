import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/domain/routine.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';

/// Edits the class schedule and evaluations, which live in the profile
/// (`user_profiles.class_schedule` / `evaluations`).
class StudiesActions {
  StudiesActions(this._ref);

  final Ref _ref;

  Future<void> _update(UserProfile Function(UserProfile p) change) =>
      _ref.read(profileControllerProvider.notifier).update(change);

  /// Adds or replaces (same id) an evaluation.
  Future<void> saveEvaluation(SchoolEvaluation e) => _update(
    (p) => p.copyWith(
      evaluations: [
        for (final x in p.evaluations)
          if (x.id != e.id) x,
        e,
      ]..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
    ),
  );

  Future<void> deleteEvaluation(SchoolEvaluation e) => _update(
    (p) => p.copyWith(
      evaluations: [
        for (final x in p.evaluations)
          if (x.id != e.id) x,
      ],
    ),
  );

  Future<void> setEvaluationDone(SchoolEvaluation e, bool done) =>
      saveEvaluation(e.copyWith(done: done));

  /// Replaces [old] (null to add) with [next] (one slot per chosen day).
  Future<void> saveClasses(WeeklySlot? old, List<WeeklySlot> next) => _update(
    (p) => p.copyWith(
      classSchedule: [...p.classSchedule.where((c) => c != old), ...next]
        ..sort(WeeklySlot.compare),
    ),
  );

  Future<void> deleteClass(WeeklySlot slot) => _update(
    (p) => p.copyWith(
      classSchedule: [
        for (final c in p.classSchedule)
          if (!identical(c, slot)) c,
      ],
    ),
  );

  /// Turns on the studies part of the profile.
  Future<void> enableStudies() => _update(
    (p) => p.copyWith(
      occupation:
          p.occupation == Occupation.worker ||
              p.occupation == Occupation.studentWorker
          ? Occupation.studentWorker
          : Occupation.student,
    ),
  );
}

final studiesActionsProvider = Provider<StudiesActions>(StudiesActions.new);
