import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../events/data/events_controller.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../tasks/data/tasks_controller.dart';
import '../domain/external_event.dart';

/// Zynk's own events, dated tasks and evaluations in [range], shaped like
/// calendar events so the month view shows them next to outside calendars.
final zynkCalendarItemsProvider =
    Provider.family<List<ExternalEvent>, DateTimeRange>((ref, range) {
      final events = ref.watch(eventsProvider);
      final tasks = ref.watch(tasksProvider);
      final evaluations = ref.watch(
        profileControllerProvider.select((s) => s.profile.evaluations),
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
        for (final ev in evaluations)
          if (inRange(ev.startsAt, ev.startsAt.add(const Duration(hours: 1))))
            ExternalEvent(
              id: 'zynk:evaluation:${ev.id}',
              title: ev.displayTitle,
              start: ev.time == null ? ev.date : ev.startsAt,
              end: ev.time == null
                  ? ev.date.add(const Duration(days: 1))
                  : ev.startsAt.add(const Duration(hours: 1)),
              allDay: ev.time == null,
              calendarName: 'Evaluaciones',
              color: ModuleSeeds.events,
              source: ExternalSource.zynk,
            ),
      ];
    });

(DateTime, DateTime) _taskSpan(DateTime due, bool hasTime) => hasTime
    ? (due, due.add(const Duration(minutes: 30)))
    : (
        DateTime(due.year, due.month, due.day),
        DateTime(due.year, due.month, due.day + 1),
      );
