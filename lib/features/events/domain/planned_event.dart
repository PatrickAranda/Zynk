import 'package:material_ui/material_ui.dart';

import '../../../core/attachments/item_style.dart';
import '../../../core/sync/synced_collection.dart';
import '../../profile/domain/user_profile.dart';

/// One item of an event's preparation checklist (`linked_checklist`).
@immutable
class ChecklistItem {
  const ChecklistItem({required this.title, this.done = false});

  final String title;
  final bool done;

  Map<String, Object?> toJson() => {'title': title, 'done': done};

  static ChecklistItem? fromJson(Object? v) => v is Map && v['title'] is String
      ? ChecklistItem(title: v['title'] as String, done: v['done'] == true)
      : null;
}

/// Reminder offsets the event form offers, in minutes before the start.
const eventReminderOptions = <int, String>{
  0: 'A la hora',
  10: '10 min antes',
  30: '30 min antes',
  60: '1 hora antes',
  180: '3 horas antes',
  1440: '1 día antes',
  2880: '2 días antes',
  10080: '1 semana antes',
};

/// A milestone, appointment or commitment created in Zynk. Mirrors the
/// `calendar_events` table.
@immutable
class PlannedEvent implements SyncRecord {
  const PlannedEvent({
    required this.id,
    required this.title,
    required this.start,
    this.end,
    this.allDay = false,
    this.location,
    this.kind,
    this.notes,
    this.reminders = const [60],
    this.checklist = const [],
    this.countdown = false,
    this.alarm = false,
    this.look = const ItemLook(),
  });

  @override
  final String id;
  final String title;

  /// Start; for all-day events, the local calendar date.
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String? location;

  /// Category (`category` column), shared with the onboarding's kinds.
  final EventKind? kind;
  final String? notes;

  /// Minutes before [start] to remind (all-day events count from 09:00).
  final List<int> reminders;
  final List<ChecklistItem> checklist;
  final bool countdown;

  /// Ring like an alarm instead of a plain notification.
  final bool alarm;
  final ItemLook look;

  /// Moment reminders count back from.
  DateTime get reminderBase =>
      allDay ? DateTime(start.year, start.month, start.day, 9) : start;

  DateTime get effectiveEnd {
    final e = end;
    if (e != null && e.isAfter(start)) return e;
    return allDay
        ? DateTime(start.year, start.month, start.day + 1)
        : start.add(const Duration(hours: 1));
  }

  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    return start.isBefore(dayEnd) && effectiveEnd.isAfter(dayStart);
  }

  PlannedEvent copyWith({
    String? title,
    DateTime? start,
    DateTime? end,
    bool clearEnd = false,
    bool? allDay,
    String? location,
    EventKind? kind,
    String? notes,
    List<int>? reminders,
    List<ChecklistItem>? checklist,
    bool? countdown,
    bool? alarm,
    ItemLook? look,
  }) => PlannedEvent(
    id: id,
    title: title ?? this.title,
    start: start ?? this.start,
    end: clearEnd ? null : end ?? this.end,
    allDay: allDay ?? this.allDay,
    location: location ?? this.location,
    kind: kind ?? this.kind,
    notes: notes ?? this.notes,
    reminders: reminders ?? this.reminders,
    checklist: checklist ?? this.checklist,
    countdown: countdown ?? this.countdown,
    alarm: alarm ?? this.alarm,
    look: look ?? this.look,
  );

  @override
  Map<String, Object?> toRow() {
    String instant(DateTime t) =>
        allDay ? writeDateOnly(t) : t.toUtc().toIso8601String();
    return {
      'id': id,
      'title': title,
      'start_date': instant(start),
      'end_date': end == null ? null : instant(end!),
      'all_day': allDay,
      'location': location,
      'category': kind?.name,
      'notes': notes,
      'reminders': reminders,
      'linked_checklist': [for (final c in checklist) c.toJson()],
      'countdown_enabled': countdown,
      'alarm': alarm,
      ...look.toRow(),
    };
  }

  factory PlannedEvent.fromRow(Map<String, Object?> row) {
    final allDay = row['all_day'] == true;
    DateTime? time(Object? v) => allDay ? readDateOnly(v) : readInstant(v);
    return PlannedEvent(
      id: row['id'] as String,
      title: row['title'] as String? ?? '',
      start: time(row['start_date']) ?? DateTime.now(),
      end: time(row['end_date']),
      allDay: allDay,
      location: row['location'] as String?,
      kind: EventKind.fromDb('${row['category']}'),
      notes: row['notes'] as String?,
      reminders: readIntList(row['reminders']),
      checklist: [
        for (final c in (row['linked_checklist'] as List?) ?? const [])
          ?ChecklistItem.fromJson(c),
      ],
      countdown: row['countdown_enabled'] == true,
      alarm: row['alarm'] == true,
      look: ItemLook.fromRow(row),
    );
  }
}
