import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../features/events/domain/planned_event.dart';
import '../../features/profile/domain/user_profile.dart';
import '../../features/supplements/domain/supplement.dart';
import '../../features/tasks/domain/task.dart';
import '../agenda/daily_agenda.dart';
import '../utils/date_format.dart';
import '../utils/ids.dart';

/// What a reminder is about; decides its channel and buttons.
enum ReminderKind {
  task,
  event,
  supplement,
  training,
  classSlot,
  evaluation,
  summary,
}

/// A notification to schedule at [at].
@immutable
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    required this.body,
    this.payload = const {},
    this.lines = const [],
    this.alarm = false,
  });

  final int id;
  final ReminderKind kind;
  final DateTime at;
  final String title;
  final String body;

  /// Data handed back when a button is pressed (`t`, `id`, `at`).
  final Map<String, String> payload;

  /// Checklist lines (daily summary).
  final List<String> lines;

  /// Rings like an alarm (the item asked for it) instead of notifying.
  final bool alarm;

  /// Shows "Hecho".
  bool get canComplete =>
      kind == ReminderKind.task || kind == ReminderKind.supplement;

  /// Shows "Posponer".
  bool get canSnooze =>
      kind == ReminderKind.task ||
      kind == ReminderKind.supplement ||
      kind == ReminderKind.event;

  String get encodedPayload => jsonEncode(payload);

  @override
  String toString() => 'PlannedReminder($kind, $at, $title)';
}

/// Turns the user's tasks, events, supplements and routine into the
/// notifications for the next [horizon], nearest first and capped at
/// [maxCount] (Android keeps a limited number of alarms per app).
///
/// Pure function so it can be tested; the scheduler calls it every time
/// something changes and replaces the previous schedule.
List<PlannedReminder> planReminders({
  required DateTime now,
  required UserProfile profile,
  required List<Task> tasks,
  required List<PlannedEvent> events,
  required List<Supplement> supplements,
  required bool Function(String supplementId, DateTime doseAt) isDoseLogged,
  Duration horizon = const Duration(days: 7),
  int maxCount = 150,
}) {
  if (!profile.remindersEnabled) return const [];
  final end = now.add(horizon);
  final firm = profile.notificationTone == NotificationTone.firm;
  final gentle = profile.notificationTone == NotificationTone.gentle;
  final mode = profile.activeTempMode;
  final out = <PlannedReminder>[];

  bool inWindow(DateTime t) => t.isAfter(now) && t.isBefore(end);
  void add(PlannedReminder r) {
    if (inWindow(r.at)) out.add(r);
  }

  DateTime at(DateTime day, TimeOfDay t) =>
      DateTime(day.year, day.month, day.day, t.hour, t.minute);
  final firstDay = DateTime(now.year, now.month, now.day);
  final days = [
    for (var i = 0; i <= horizon.inDays; i++)
      DateTime(firstDay.year, firstDay.month, firstDay.day + i),
  ];
  // Untimed things are announced an hour after waking up.
  TimeOfDay morning() {
    final m = profile.wakeTime.hour * 60 + profile.wakeTime.minute + 60;
    return TimeOfDay(hour: (m ~/ 60) % 24, minute: m % 60);
  }

  // --- Tasks -------------------------------------------------------------------
  for (final t in tasks) {
    if (!t.remind) continue;
    if (mode == TempMode.focus && t.priority.index < TaskPriority.high.index) {
      continue;
    }
    for (final day in days) {
      if (!t.isDueOn(day) || t.isDoneOn(day)) continue;
      final d = t.due;
      final when = t.hasDueTime && d != null
          ? DateTime(day.year, day.month, day.day, d.hour, d.minute)
          : at(day, morning());
      final key = 'task:${t.id}:${when.toIso8601String()}';
      final payload = {
        't': 'task',
        'id': t.id,
        'at': when.toUtc().toIso8601String(),
      };
      add(
        PlannedReminder(
          id: stableId(key),
          kind: ReminderKind.task,
          at: when,
          title: t.title,
          body: t.hasDueTime
              ? 'Tarea para las ${EsDate.clock(when)}'
              : 'Tarea para hoy${t.priority.index >= TaskPriority.high.index ? ' · prioridad ${t.priority.label.toLowerCase()}' : ''}',
          payload: payload,
          alarm: t.alarm,
        ),
      );
      if (firm) {
        add(
          PlannedReminder(
            id: stableId('$key:again'),
            kind: ReminderKind.task,
            at: when.add(const Duration(minutes: 15)),
            title: 'Aún pendiente: ${t.title}',
            body: 'Márcala cuando la termines.',
            payload: payload,
          ),
        );
      }
    }
  }

  // --- Events ------------------------------------------------------------------
  for (final e in events) {
    var offsets = [...e.reminders]..sort();
    if (gentle && offsets.length > 1) offsets = [offsets.first];
    for (final minutes in offsets) {
      final when = e.reminderBase.subtract(Duration(minutes: minutes));
      final startLabel = e.allDay
          ? EsDate.relativeDay(e.start, when)
          : '${EsDate.relativeDay(e.start, when)} a las ${EsDate.clock(e.start)}';
      add(
        PlannedReminder(
          id: stableId('event:${e.id}:$minutes'),
          kind: ReminderKind.event,
          at: when,
          title: e.title,
          body: [
            minutes == 0 ? 'Empieza ahora' : startLabel,
            if (e.location != null && e.location!.trim().isNotEmpty)
              e.location!,
            if (e.checklist.any((c) => !c.done))
              '${e.checklist.where((c) => !c.done).length} pendientes en la checklist',
          ].join(' · '),
          payload: {
            't': 'event',
            'id': e.id,
            'at': when.toUtc().toIso8601String(),
          },
          alarm: e.alarm,
        ),
      );
    }
  }

  // --- Supplements / medication ------------------------------------------------
  for (final s in supplements) {
    for (final day in days) {
      for (final dose in s.dosesOn(day, profile)) {
        if (isDoseLogged(s.id, dose)) continue;
        final key = 'dose:${s.id}:${dose.toIso8601String()}';
        final payload = {
          't': 'dose',
          'id': s.id,
          'at': dose.toUtc().toIso8601String(),
        };
        final verb = s.kind == SupplementKind.medication
            ? 'Hora de tu medicamento'
            : 'Hora de tu suplemento';
        add(
          PlannedReminder(
            id: stableId(key),
            kind: ReminderKind.supplement,
            at: dose,
            title: '$verb: ${s.name}',
            body: [
              s.doseLabel,
              if (s.moment != null) s.moment!.label,
              if (s.lowStock) 'quedan pocas dosis',
            ].join(' · '),
            payload: payload,
            alarm: s.alarm,
          ),
        );
        if (firm || s.kind == SupplementKind.medication && !gentle) {
          add(
            PlannedReminder(
              id: stableId('$key:again'),
              kind: ReminderKind.supplement,
              at: dose.add(const Duration(minutes: 20)),
              title: '¿Ya tomaste ${s.name}?',
              body: 'Regístralo para llevar tu adherencia al día.',
              payload: payload,
            ),
          );
        }
      }
    }
  }

  // --- Training ----------------------------------------------------------------
  if (mode != TempMode.restDay) {
    for (final day in days) {
      final message = profile.trainingMessage(day);
      if (message == null) continue;
      final trainAt = profile.trainingTime;
      final when = trainAt == null
          ? at(day, profile.wakeTime).add(const Duration(minutes: 30))
          : at(day, trainAt).subtract(const Duration(hours: 1));
      add(
        PlannedReminder(
          id: stableId('training:${day.toIso8601String()}'),
          kind: ReminderKind.training,
          at: when,
          title: message,
          body: trainAt == null
              ? '¡A darle con todo hoy!'
              : 'A las ${EsDate.time(trainAt)}. ¡Vamos!',
          payload: {'t': 'training'},
        ),
      );
    }
  }

  // --- Classes and evaluations -------------------------------------------------
  if (profile.studies) {
    if (mode != TempMode.restDay && mode != TempMode.travel) {
      for (final day in days) {
        for (final c in profile.classesOn(day)) {
          final start = at(day, c.start);
          add(
            PlannedReminder(
              id: stableId('class:${start.toIso8601String()}'),
              kind: ReminderKind.classSlot,
              at: start.subtract(const Duration(minutes: 15)),
              title: c.label == null || c.label!.trim().isEmpty
                  ? 'Clase en 15 minutos'
                  : 'Clase de ${c.label} en 15 minutos',
              body: [c.range, ?c.whereLabel].join(' · '),
              payload: {'t': 'class'},
            ),
          );
        }
      }
    }
    for (final e in profile.evaluations) {
      if (e.done) continue;
      final dayBefore = DateTime(e.date.year, e.date.month, e.date.day - 1, 20);
      add(
        PlannedReminder(
          id: stableId('evaluation:${e.id}:eve'),
          kind: ReminderKind.evaluation,
          at: dayBefore,
          title: 'Mañana: ${e.displayTitle}',
          body: e.time == null
              ? 'Repasa hoy y descansa bien.'
              : 'A las ${EsDate.time(e.time!)}. Repasa hoy y descansa bien.',
          payload: {'t': 'evaluation', 'id': e.id},
        ),
      );
      final sameDay = e.time == null
          ? at(e.date, profile.wakeTime).add(const Duration(minutes: 15))
          : e.startsAt.subtract(const Duration(hours: 2));
      add(
        PlannedReminder(
          id: stableId('evaluation:${e.id}:day'),
          kind: ReminderKind.evaluation,
          at: sameDay,
          title: 'Hoy: ${e.displayTitle}',
          body: e.time == null
              ? '¡Mucho éxito!'
              : 'A las ${EsDate.time(e.time!)}. ¡Mucho éxito!',
          payload: {'t': 'evaluation', 'id': e.id},
        ),
      );
    }
  }

  // --- Morning checklist -------------------------------------------------------
  for (final day in days) {
    final agenda = buildDailyAgenda(
      day: day,
      now: now,
      profile: profile,
      tasks: tasks,
      events: events,
      supplements: supplements,
      isDoseTaken: isDoseLogged,
    ).where((e) => !e.done).toList();
    if (agenda.isEmpty) continue;
    add(
      PlannedReminder(
        id: stableId('summary:${day.toIso8601String()}'),
        kind: ReminderKind.summary,
        at: at(day, profile.wakeTime),
        title: profile.firstName == null
            ? 'Tu checklist de hoy'
            : 'Buenos días, ${profile.firstName}',
        body: summaryBody(agenda),
        lines: [for (final e in agenda.take(7)) checklistLine(e)],
        payload: {'t': 'summary'},
      ),
    );
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  // Same id twice (e.g. two edits) keeps the first.
  final seen = <int>{};
  final unique = [
    for (final r in out)
      if (seen.add(r.id)) r,
  ];
  return unique.length > maxCount ? unique.sublist(0, maxCount) : unique;
}

/// "3 tareas · 2 dosis · 1 evento"
String summaryBody(List<AgendaEntry> pending) {
  int count(AgendaKind k) => pending.where((e) => e.kind == k).length;
  String plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';
  final parts = [
    if (count(AgendaKind.task) > 0)
      plural(count(AgendaKind.task), 'tarea', 'tareas'),
    if (count(AgendaKind.supplement) > 0)
      plural(count(AgendaKind.supplement), 'dosis', 'dosis'),
    if (count(AgendaKind.event) > 0)
      plural(count(AgendaKind.event), 'evento', 'eventos'),
    if (count(AgendaKind.classSlot) > 0)
      plural(count(AgendaKind.classSlot), 'clase', 'clases'),
    if (count(AgendaKind.evaluation) > 0)
      plural(count(AgendaKind.evaluation), 'evaluación', 'evaluaciones'),
    if (count(AgendaKind.training) > 0) 'entreno',
  ];
  return parts.isEmpty ? 'Nada pendiente' : parts.join(' · ');
}

/// "☐ 08:00 Creatina" / "☑ Pagar luz"
String checklistLine(AgendaEntry e) =>
    '${e.done ? '☑' : '☐'} ${e.time == null ? '' : '${e.timeLabel} '}${e.title}';
