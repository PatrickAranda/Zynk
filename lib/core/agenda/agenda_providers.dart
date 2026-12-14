import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/attendance/data/attendance_controller.dart';
import '../../features/events/data/events_controller.dart';
import '../../features/profile/presentation/profile_controller.dart';
import '../../features/supplements/data/supplements_controller.dart';
import '../../features/supplements/domain/supplement.dart';
import '../../features/tasks/data/tasks_controller.dart';
import '../widgets/toast.dart';
import 'daily_agenda.dart';

/// Checklist of one calendar day (pass a date with no time).
final agendaForDayProvider = Provider.family<List<AgendaEntry>, DateTime>((
  ref,
  day,
) {
  final logs = ref.watch(supplementLogsProvider);
  final taken = {
    for (final l in logs)
      if (l.status == DoseStatus.taken)
        '${l.supplementId}|${l.scheduledAt.toUtc().toIso8601String()}',
  };
  return buildDailyAgenda(
    day: day,
    now: DateTime.now(),
    profile: ref.watch(profileControllerProvider.select((s) => s.profile)),
    tasks: ref.watch(tasksProvider),
    events: ref.watch(eventsProvider),
    supplements: ref.watch(supplementsProvider),
    isDoseTaken: (id, at) =>
        taken.contains('$id|${at.toUtc().toIso8601String()}'),
    attendanceOf: ref.watch(attendanceLookupProvider),
  );
});

/// Ticks a checklist entry from the dashboard or from a notification.
class AgendaActions {
  AgendaActions(this._ref);

  final Ref _ref;

  Future<void> setDone(
    AgendaEntry entry,
    bool done, {
    bool quiet = false,
  }) async {
    switch (entry.kind) {
      case AgendaKind.task:
        final task = entry.task!;
        await _ref
            .read(tasksProvider.notifier)
            .setDone(task, done, day: entry.time ?? DateTime.now());
        if (!quiet) {
          _ref.toast.success(
            done
                ? '“${task.title}” completada'
                : 'Tarea marcada como pendiente',
          );
        }
      case AgendaKind.supplement:
        await _ref
            .read(supplementLogsProvider.notifier)
            .mark(
              entry.supplement!,
              entry.doseAt!,
              done ? DoseStatus.taken : null,
            );
        if (!quiet) {
          _ref.toast.success(
            done
                ? '${entry.supplement!.name}: dosis registrada'
                : 'Dosis desmarcada',
          );
        }
      case AgendaKind.evaluation:
        final e = entry.evaluation!;
        await _ref
            .read(profileControllerProvider.notifier)
            .update(
              (p) => p.copyWith(
                evaluations: [
                  for (final x in p.evaluations)
                    x.id == e.id ? x.copyWith(done: done) : x,
                ],
              ),
            );
        if (!quiet) {
          _ref.toast.success(
            done ? '${e.displayTitle}: lista' : 'Evaluación pendiente otra vez',
          );
        }
      default:
        break;
    }
  }

  /// Marks a class or training session as attended / missed / unmarked.
  Future<void> setAttendance(AgendaEntry entry, bool? attended) async {
    final kind = entry.attendanceKind;
    final key = entry.attendanceKey;
    if (kind == null || key == null) return;
    await _ref
        .read(attendanceProvider.notifier)
        .mark(
          kind,
          key,
          entry.day ?? entry.time ?? DateTime.now(),
          attended,
          label: entry.title,
        );
    if (attended == null) return;
    final stats = _ref.read(attendanceStatsProvider(kind));
    if (attended) {
      _ref.toast.success(
        stats.streak > 1
            ? '¡Racha de ${stats.streak} ${kind.plural}!'
            : 'Asistencia registrada',
      );
    } else {
      _ref.toast.info('Marcado como no asistido');
    }
  }
}

final agendaActionsProvider = Provider<AgendaActions>(AgendaActions.new);
