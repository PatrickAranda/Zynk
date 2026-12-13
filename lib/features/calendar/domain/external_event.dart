import 'package:material_ui/material_ui.dart';

/// Where an outside event came from.
enum ExternalSource {
  /// The phone's calendars (Google, Outlook, Samsung... accounts on Android).
  device,

  /// An `.ics` file exported from Windows Calendar / Outlook / Google.
  icsFile,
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

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'start': start.toIso8601String(),
    'end': end.toIso8601String(),
    'all_day': allDay,
    'location': location,
    'calendar_name': calendarName,
  };

  factory ExternalEvent.fromJson(Map<String, Object?> json) => ExternalEvent(
    id: json['id'] as String,
    title: json['title'] as String,
    start: DateTime.parse(json['start'] as String),
    end: DateTime.parse(json['end'] as String),
    allDay: json['all_day'] == true,
    location: json['location'] as String?,
    calendarName: json['calendar_name'] as String?,
    source: ExternalSource.icsFile,
  );
}
