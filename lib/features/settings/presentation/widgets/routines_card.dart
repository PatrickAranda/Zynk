import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/attachments/item_style.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/toast.dart';
import '../../../profile/domain/routine.dart';
import '../../../profile/domain/user_profile.dart';
import '../../../profile/presentation/profile_controller.dart';
import '../../../tasks/data/tasks_controller.dart';
import '../../../tasks/domain/task.dart';

/// Settings → "Rutinas diarias": everything that repeats (classes, gym,
/// work hours and recurring tasks) with a switch to pause it and pick it up
/// later. Paused items stay saved; they just leave the checklist, the
/// calendar and the reminders.
class RoutinesCard extends ConsumerWidget {
  const RoutinesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final recurring = [
      for (final t in ref.watch(tasksProvider))
        if (t.isRecurring) t,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    final routines = [
      if (profile.studies && profile.classSchedule.isNotEmpty)
        (RoutineKind.classes, _classesSummary(profile)),
      if (profile.trains && profile.trainingDays.isNotEmpty)
        (RoutineKind.training, _trainingSummary(profile)),
      if (profile.works && profile.workHours.isNotEmpty)
        (RoutineKind.work, _workSummary(profile)),
    ];

    if (routines.isEmpty && recurring.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.event_repeat),
          title: Text('Aún no tienes rutinas'),
          subtitle: Text(
            'Tus clases, el gimnasio, el trabajo y las tareas que se repiten aparecerán aquí para pausarlas cuando quieras.',
          ),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          for (final (kind, summary) in routines)
            SwitchListTile(
              secondary: Icon(kind.icon),
              title: Text(kind.label),
              subtitle: Text(
                profile.isPaused(kind) ? 'En pausa · $summary' : summary,
              ),
              value: !profile.isPaused(kind),
              onChanged: (on) => _setRoutine(ref, kind, on),
            ),
          if (routines.isNotEmpty && recurring.isNotEmpty)
            const Divider(height: 1),
          for (final t in recurring)
            SwitchListTile(
              secondary: ItemBadge(
                look: t.look,
                fallbackIcon: Icons.repeat,
                fallbackColor: Theme.of(context).colorScheme.primary,
                size: 32,
                done: t.paused,
              ),
              title: Text(t.title),
              subtitle: Text(
                [
                  if (t.paused) 'En pausa',
                  t.recurrence!.label,
                  if (t.hasDueTime && t.due != null) EsDate.clock(t.due!),
                ].join(' · '),
              ),
              value: !t.paused,
              onChanged: (on) => _setTask(ref, t, on),
            ),
        ],
      ),
    );
  }

  Future<void> _setRoutine(WidgetRef ref, RoutineKind kind, bool on) async {
    await ref
        .read(profileControllerProvider.notifier)
        .update(
          (p) => p.copyWith(
            pausedRoutines: on
                ? ({...p.pausedRoutines}..remove(kind))
                : {...p.pausedRoutines, kind},
          ),
        );
    ref.toast.info(on ? '${kind.label}: retomado' : '${kind.label}: en pausa');
  }

  Future<void> _setTask(WidgetRef ref, Task t, bool on) async {
    await ref.read(tasksProvider.notifier).put(t.copyWith(paused: !on));
    ref.toast.info(on ? '“${t.title}” retomada' : '“${t.title}” en pausa');
  }

  static String _days(Iterable<int> days) => ({
    ...days,
  }.toList()..sort()).map((d) => EsDate.weekdayShort[d - 1]).join(' ');

  static String _classesSummary(UserProfile p) =>
      '${p.classSchedule.length} clases · ${_days(p.classSchedule.map((c) => c.weekday))}';

  static String _trainingSummary(UserProfile p) => [
    _days(p.trainingDays),
    if (p.trainingTime != null) EsDate.time(p.trainingTime!),
    if (p.gym != null) p.gym!.name,
  ].join(' · ');

  static String _workSummary(UserProfile p) =>
      _days(p.workHours.map((w) => w.weekday));
}
