import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../events/data/events_controller.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../tasks/data/tasks_controller.dart';
import '../domain/external_event.dart';

/// Zynk's own events, dated tasks, classes and evaluations in [range], shaped
/// like calendar events so the month view shows them next to outside
/// calendars.
final zynkCalendarItemsProvider =
    Provider.family<List<ExternalEvent>, DateTimeRange>((ref, range) {
      final events = ref.watch(eventsProvider);
      final tasks = ref.watch(tasksProvider);
      final profile = ref.watch(
        profileControllerProvider.select((s) => s.profile),
      );
      bool inRange(DateTime start, DateTime end) =>
          start.isBefore(range.end) && end.isAfter(range.start);

      return [
        for (final e in events)
          if (inRange(e.start, e.effectiveEnd))
            ExternalEvent(
              id: 'zynk:event:${e.id}',
              title: e.title,
              start: e.start,
              end: e.effectiveEnd,
              allDay: e.allDay,
              location: e.location,
              calendarName: 'Eventos de Zynk',
              color: e.look.colorValue ?? ModuleSeeds.events,
              source: ExternalSource.zynk,
            ),
        for (final t in tasks)
          if (!t.isRecurring && t.due != null)
            if (_taskSpan(t.due!, t.hasDueTime) case (final s, final end)
                when inRange(s, end))
              ExternalEvent(
                id: 'zynk:task:${t.id}',
                title: '${t.completedAt != null ? '✓' : '○'} ${t.title}',
                start: s,
                end: end,
                allDay: !t.hasDueTime,
                calendarName: 'Tareas',
                color: t.look.colorValue ?? ModuleSeeds.tasks,
                source: ExternalSource.zynk,
              ),
        ...schoolCalendarItems(profile, range),
      ];
    });

/// The weekly classes (when the user studies) and evaluations of [profile]
/// that fall in [range], as calendar items.
///
/// With [respectTempMode], classes are left out while "Día de descanso" or
/// "Viaje" is active, like the day's checklist does. The calendar shows the
/// base routine, so it leaves this off.
List<ExternalEvent> schoolCalendarItems(
  UserProfile profile,
  DateTimeRange range, {
  bool respectTempMode = false,
}) {
  bool inRange(DateTime start, DateTime end) =>
      start.isBefore(range.end) && end.isAfter(range.start);
  final mode = profile.activeTempMode;
  final skipClasses =
      !profile.studies ||
      profile.classSchedule.isEmpty ||
      (respectTempMode &&
          (mode == TempMode.restDay || mode == TempMode.travel));

  final items = <ExternalEvent>[];
  if (!skipClasses) {
    var day = DateTime(range.start.year, range.start.month, range.start.day);
    while (day.isBefore(range.end)) {
      for (final c in profile.classesOn(day)) {
        final start = DateTime(
          day.year,
          day.month,
          day.day,
          c.start.hour,
          c.start.minute,
        );
        var end = DateTime(
          day.year,
          day.month,
          day.day,
          c.end.hour,
          c.end.minute,
        );
        if (!end.isAfter(start)) end = start.add(const Duration(hours: 1));
        if (!inRange(start, end)) continue;
        final subject = c.label?.trim();
        items.add(
          ExternalEvent(
            id:
                'zynk:class:${day.year}-${day.month}-${day.day}:'
                '${c.startMinutes}',
            title: subject == null || subject.isEmpty
                ? 'Clase'
                : 'Clase de $subject',
            start: start,
            end: end,
            location: c.whereLabel,
            calendarName: 'Clases',
            color: ModuleSeeds.tasks,
            source: ExternalSource.zynk,
          ),
        );
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
  }

  for (final ev in profile.evaluations) {
    final allDay = ev.time == null;
    final start = allDay ? ev.date : ev.startsAt;
    final end = allDay
        ? DateTime(ev.date.year, ev.date.month, ev.date.day + 1)
        : ev.startsAt.add(const Duration(hours: 1));
    if (!inRange(start, end)) continue;
    items.add(
      ExternalEvent(
        id: 'zynk:evaluation:${ev.id}',
        title: ev.displayTitle,
        start: start,
        end: end,
        allDay: allDay,
        calendarName: 'Evaluaciones',
        color: ModuleSeeds.events,
        source: ExternalSource.zynk,
      ),
    );
  }
  return items;
}

(DateTime, DateTime) _taskSpan(DateTime due, bool hasTime) => hasTime
    ? (due, due.add(const Duration(minutes: 30)))
    : (
        DateTime(due.year, due.month, due.day),
        DateTime(due.year, due.month, due.day + 1),
      );
