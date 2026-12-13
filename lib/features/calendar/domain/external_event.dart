import 'package:material_ui/material_ui.dart';

/// Where an outside event came from.
enum ExternalSource {
  /// The phone's calendars (Google, Outlook, Samsung... accounts on Android).
  device,

  /// Outlook / Windows Calendar through Microsoft Graph.
  microsoft,

  /// The phone's calendars, mirrored through the user's account to show on
  /// their other devices (e.g. Windows).
  mirror,

  /// Zynk's own events, tasks and evaluations.
  zynk,
}

/// An event that lives outside Zynk and is shown read-only in its views.
@immutable
class ExternalEvent {
  const ExternalEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.source,
    this.allDay = false,
    this.location,
    this.calendarName,
    this.color,
  });

  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String? location;
  final String? calendarName;
  final Color? color;
  final ExternalSource source;

  /// Whether the event overlaps the local calendar day of [day].
  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final effectiveEnd = end.isAfter(start)
        ? end
        : start.add(const Duration(minutes: 1));
    return start.isBefore(dayEnd) && effectiveEnd.isAfter(dayStart);
  }
}
