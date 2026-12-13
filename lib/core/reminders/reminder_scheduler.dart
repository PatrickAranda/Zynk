import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/events/data/events_controller.dart';
import '../../features/profile/presentation/profile_controller.dart';
import '../../features/supplements/data/supplements_controller.dart';
import '../../features/settings/presentation/appearance_controller.dart';
import '../../features/tasks/data/tasks_controller.dart';
import '../agenda/agenda_providers.dart';
import '../services/local_store.dart';
import 'notification_service.dart';
import 'reminder_planner.dart';
import 'reminder_sound.dart';

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(ref.watch(sharedPreferencesProvider)),
);

/// Bumped by a timer at midnight and when the app comes back to the
/// foreground, so "today" and the schedule stay current.
final reminderClockProvider = NotifierProvider<_ReminderClock, DateTime>(
  _ReminderClock.new,
);

class _ReminderClock extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    final timer = Timer(midnight.difference(now), tick);
    ref.onDispose(timer.cancel);
    return now;
  }

  void tick() => state = DateTime.now();
}

/// Keeps the OS notification schedule in step with the user's data: every
/// change to tasks, events, supplements, doses or the profile reschedules
/// (debounced), and the Android "today" checklist notification is
/// refreshed. Changes synced from another device count too, so a task
/// completed on Windows silences its reminder on the phone.
final reminderSchedulerProvider = Provider<void>((ref) {
  final service = ref.watch(notificationServiceProvider);
  if (!NotificationService.supported) return;
  final now = ref.watch(reminderClockProvider);
  final profile = ref.watch(profileControllerProvider.select((s) => s.profile));
  final tasks = ref.watch(tasksProvider);
  final events = ref.watch(eventsProvider);
  final supplements = ref.watch(supplementsProvider);
  final logs = ref.watch(supplementLogsProvider);
  final today = DateTime(now.year, now.month, now.day);
  final agenda = ref.watch(agendaForDayProvider(today));
  // Notifications take the app's palette colour; sound changes reschedule
  // everything on the new channel.
  final sound = ref.watch(reminderSoundProvider);
  final accent = ref
      .watch(appearanceProvider.select((a) => a.palette.seed))
      .toARGB32();
  if (sound.accent != accent) {
    Future.microtask(
      () => ref
          .read(reminderSoundProvider.notifier)
          .set(sound.copyWith(accent: accent)),
    );
  }

  final logged = {
    for (final l in logs)
      '${l.supplementId}|${l.scheduledAt.toUtc().toIso8601String()}',
  };

  var cancelled = false;
  final timer = Timer(const Duration(milliseconds: 1500), () async {
    // Data can arrive before notifications finish starting up; wait for
    // them instead of skipping this round.
    await service.whenReady;
    if (cancelled) return;
    final plan = planReminders(
      now: DateTime.now(),
      profile: profile,
      tasks: tasks,
      events: events,
      supplements: supplements,
      isDoseLogged: (id, at) =>
          logged.contains('$id|${at.toUtc().toIso8601String()}'),
    );
    try {
      await service.replaceSchedule(plan);
      if (profile.remindersEnabled && profile.checklistNotification) {
        final pending = agenda.where((e) => !e.done).toList();
        await service.showChecklist(
          title: pending.isEmpty
              ? 'Día completo'
              : 'Hoy te quedan ${pending.length}',
          summary: pending.isEmpty
              ? '¡Todo listo por hoy!'
              : summaryBody(pending),
          lines: [for (final e in agenda.take(8)) checklistLine(e)],
        );
      } else {
        await service.hideChecklist();
      }
      await service.pruneChannels();
    } catch (e) {
      debugPrint('Reminder scheduling failed: $e');
    }
  });
  ref.onDispose(() {
    cancelled = true;
    timer.cancel();
  });
});
