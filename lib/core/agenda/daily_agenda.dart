import 'package:material_ui/material_ui.dart';

import '../../features/attendance/domain/attendance.dart';
import '../../features/events/domain/planned_event.dart';
import '../../features/profile/domain/routine.dart';
import '../../features/profile/domain/user_profile.dart';
import '../../features/supplements/domain/supplement.dart';
import '../../features/tasks/domain/task.dart';
import '../attachments/item_style.dart';
import '../utils/date_format.dart';

/// What an agenda line comes from.
enum AgendaKind {
  task,
  event,
  supplement,
  training,
  classSlot,
  work,
  evaluation,
}

/// One line of a day's checklist: what to do, when, and whether it's done.
@immutable
class AgendaEntry {
  const AgendaEntry({
    required this.kind,
    required this.key,
    required this.title,
    this.subtitle,
    this.time,
    this.done = false,
    this.overdue = false,
    this.look = const ItemLook(),
    this.task,
    this.event,
    this.supplement,
    this.doseAt,
    this.evaluation,
    this.icon,
    this.attendance,
    this.attendanceKey,
    this.day,
  });

  final AgendaKind kind;

  /// Stable key (also used in notification payloads).
  final String key;
  final String title;
  final String? subtitle;

  /// Start time, or null for "any time today".
  final DateTime? time;
  final bool done;
  final bool overdue;
  final ItemLook look;

  final Task? task;
  final PlannedEvent? event;
  final Supplement? supplement;

  /// Scheduled dose for supplement entries.
  final DateTime? doseAt;

  final SchoolEvaluation? evaluation;

  /// Icon when the item has no custom look (e.g. the evaluation type).
  final IconData? icon;

  /// Classes and training: `true` attended, `false` missed, `null` unmarked.
  final bool? attendance;

  /// Session key for [attendance] (see `classKey` / `trainingKey`).
  final String? attendanceKey;

  /// Day this entry belongs to.
  final DateTime? day;

  /// Whether the user can tick it off from a checklist.
  bool get checkable =>
      kind == AgendaKind.task ||
      kind == AgendaKind.supplement ||
      kind == AgendaKind.evaluation;

  /// Classes and training take "asistí / no asistí" instead of a tick.
  AttendanceKind? get attendanceKind => switch (kind) {
    AgendaKind.classSlot => AttendanceKind.classSlot,
    AgendaKind.training => AttendanceKind.training,
    _ => null,
  };

  IconData get fallbackIcon => icon ?? agendaIcon(kind);

  String get timeLabel => time == null ? 'Hoy' : EsDate.clock(time!);
}

/// Builds the checklist for [day]: tasks due (plus overdue ones when [day]
/// is today), events, supplement doses, training, classes, work and
/// evaluations, in time order. Respects the active temporary mode.
List<AgendaEntry> buildDailyAgenda({
  required DateTime day,
  required DateTime now,
  required UserProfile profile,
  required List<Task> tasks,
  required List<PlannedEvent> events,
  required List<Supplement> supplements,
  required bool Function(String supplementId, DateTime doseAt) isDoseTaken,
  bool? Function(AttendanceKind kind, String key, DateTime day)? attendanceOf,
}) {
  bool? attended(AttendanceKind kind, String key) =>
      attendanceOf?.call(kind, key, day);
  final isToday =
      day.year == now.year && day.month == now.month && day.day == now.day;
  final mode = profile.activeTempMode;
  DateTime at(TimeOfDay t) =>
      DateTime(day.year, day.month, day.day, t.hour, t.minute);

  final entries = <AgendaEntry>[];

  for (final t in tasks) {
    final dueToday = t.isDueOn(day);
    final overdue = isToday && t.isOverdueOn(day);
    if (!dueToday && !overdue) continue;
    // Focus mode keeps only what matters.
    if (mode == TempMode.focus &&
        t.priority.index < TaskPriority.high.index &&
        !overdue) {
      continue;
    }
    final d = t.due;
    entries.add(
      AgendaEntry(
        kind: AgendaKind.task,
        key: 'task:${t.id}',
        title: t.title,
        subtitle: overdue
            ? 'Atrasada · ${d == null ? '' : EsDate.short(d)}'
            : t.isRecurring
            ? t.recurrence!.label
            : null,
        time: t.hasDueTime && d != null && !overdue
            ? DateTime(day.year, day.month, day.day, d.hour, d.minute)
            : null,
        done: t.isDoneOn(day),
        overdue: overdue,
        look: t.look,
        task: t,
      ),
    );
  }

  for (final e in events) {
    if (!e.occursOn(day)) continue;
    entries.add(
      AgendaEntry(
        kind: AgendaKind.event,
        key: 'event:${e.id}',
        title: e.title,
        subtitle: [
          if (e.allDay)
            'Todo el día'
          else
            '${EsDate.clock(e.start)} – ${EsDate.clock(e.effectiveEnd)}',
          if (e.location != null && e.location!.trim().isNotEmpty) e.location!,
        ].join(' · '),
        time: e.allDay ? null : e.start,
        done: !e.allDay && e.effectiveEnd.isBefore(now),
        look: e.look,
        event: e,
      ),
    );
  }

  for (final s in supplements) {
    for (final dose in s.dosesOn(day, profile)) {
      entries.add(
        AgendaEntry(
          kind: AgendaKind.supplement,
          key: 'dose:${s.id}:${dose.toUtc().toIso8601String()}',
          title: s.name,
          subtitle: [
            s.doseLabel,
            if (s.moment != null) s.moment!.label,
          ].join(' · '),
          time: dose,
          done: isDoseTaken(s.id, dose),
          look: s.look,
          supplement: s,
          doseAt: dose,
        ),
      );
    }
  }

  final trainingMessage = mode == TempMode.restDay
      ? null
      : profile.trainingMessage(day);
  if (trainingMessage != null) {
    final t = profile.trainingTime;
    final went = attended(AttendanceKind.training, trainingKey);
    entries.add(
      AgendaEntry(
        kind: AgendaKind.training,
        key: 'training:${day.weekday}',
        title: trainingMessage,
        subtitle: profile.gym?.address,
        time: t == null ? null : at(t),
        done: went != null,
        look: const ItemLook(icon: 'gym'),
        attendance: went,
        attendanceKey: trainingKey,
        day: day,
      ),
    );
  }

  if (profile.studies && mode != TempMode.restDay && mode != TempMode.travel) {
    for (final c in profile.classesOn(day)) {
      final key = classKey(c.weekday, c.startMinutes);
      final went = attended(AttendanceKind.classSlot, key);
      entries.add(
        AgendaEntry(
          kind: AgendaKind.classSlot,
          key: 'class:${c.weekday}:${c.startMinutes}',
          title: c.label == null || c.label!.trim().isEmpty
              ? 'Clase'
              : 'Clase de ${c.label}',
          subtitle: [c.range, ?c.whereLabel].join(' · '),
          time: at(c.start),
          done: went != null,
          look: const ItemLook(icon: 'school'),
          attendance: went,
          attendanceKey: key,
          day: day,
        ),
      );
    }
  }

  for (final e in profile.evaluations) {
    final sameDay =
        e.date.year == day.year &&
        e.date.month == day.month &&
        e.date.day == day.day;
    if (!sameDay) continue;
    entries.add(
      AgendaEntry(
        kind: AgendaKind.evaluation,
        key: 'evaluation:${e.id}',
        title: e.displayTitle,
        subtitle: e.notes == null || e.notes!.trim().isEmpty
            ? e.type.label
            : '${e.type.label} · ${e.notes!.trim()}',
        time: e.time == null ? null : e.startsAt,
        done: e.done,
        evaluation: e,
        icon: e.type.icon,
        day: day,
      ),
    );
  }

  if (profile.works && mode != TempMode.restDay && mode != TempMode.travel) {
    for (final w in profile.workOn(day)) {
      entries.add(
        AgendaEntry(
          kind: AgendaKind.work,
          key: 'work:${w.weekday}:${w.startMinutes}',
          title: 'Trabajo',
          subtitle: w.range,
          time: at(w.start),
          done: at(w.end).isBefore(now),
          look: const ItemLook(icon: 'work'),
        ),
      );
    }
  }

  entries.sort((a, b) {
    final ta = a.time;
    final tb = b.time;
    if (ta == null && tb == null) {
      if (a.overdue != b.overdue) return a.overdue ? -1 : 1;
      return a.title.compareTo(b.title);
    }
    if (ta == null) return -1;
    if (tb == null) return 1;
    return ta.compareTo(tb);
  });
  return entries;
}

/// Default icon for an entry without a custom one.
IconData agendaIcon(AgendaKind kind) => switch (kind) {
  AgendaKind.task => Icons.task_alt,
  AgendaKind.event => Icons.event_outlined,
  AgendaKind.supplement => Icons.medication_outlined,
  AgendaKind.training => Icons.fitness_center,
  AgendaKind.classSlot => Icons.school_outlined,
  AgendaKind.work => Icons.work_outline,
  AgendaKind.evaluation => Icons.school_outlined,
};
