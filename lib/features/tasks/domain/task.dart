import 'package:material_ui/material_ui.dart';

import '../../../core/attachments/item_style.dart';
import '../../../core/sync/synced_collection.dart';

/// Importance of a task (`priority` column, 0..3).
enum TaskPriority {
  low('Baja', Icons.keyboard_arrow_down),
  normal('Normal', Icons.remove),
  high('Alta', Icons.keyboard_arrow_up),
  urgent('Urgente', Icons.priority_high);

  const TaskPriority(this.label, this.icon);

  final String label;
  final IconData icon;

  static TaskPriority fromDb(Object? v) {
    final i = v is num ? v.toInt() : 1;
    return values[i.clamp(0, values.length - 1)];
  }
}

/// How a task repeats (`recurrence_rule` jsonb).
@immutable
class TaskRecurrence {
  const TaskRecurrence.daily() : weekdays = const [];
  const TaskRecurrence.weekly(this.weekdays);

  /// Empty for daily, ISO weekdays (1..7) for weekly.
  final List<int> weekdays;

  bool get isDaily => weekdays.isEmpty;

  bool occursOn(DateTime day) => isDaily || weekdays.contains(day.weekday);

  Map<String, Object?> toJson() =>
      isDaily ? {'freq': 'daily'} : {'freq': 'weekly', 'days': weekdays};

  static TaskRecurrence? fromJson(Object? v) {
    if (v is! Map) return null;
    return switch (v['freq']) {
      'daily' => const TaskRecurrence.daily(),
      'weekly' => TaskRecurrence.weekly(readIntList(v['days'])),
      _ => null,
    };
  }

  String get label => isDaily
      ? 'Todos los días'
      : 'Cada ${weekdays.map((d) => const ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'][d - 1]).join(', ')}';

  @override
  bool operator ==(Object other) =>
      other is TaskRecurrence && _sameList(other.weekdays, weekdays);

  @override
  int get hashCode => Object.hashAll(weekdays);
}

bool _sameList(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// One checklist step inside a task (`subtasks` jsonb).
@immutable
class Subtask {
  const Subtask({required this.title, this.done = false});

  final String title;
  final bool done;

  Map<String, Object?> toJson() => {'title': title, 'done': done};

  static Subtask? fromJson(Object? v) => v is Map && v['title'] is String
      ? Subtask(title: v['title'] as String, done: v['done'] == true)
      : null;
}

/// A personal to-do. Mirrors the `tasks` table.
@immutable
class Task implements SyncRecord {
  const Task({
    required this.id,
    required this.title,
    this.notes,
    this.priority = TaskPriority.normal,
    this.due,
    this.hasDueTime = false,
    this.recurrence,
    this.estimatedMinutes,
    this.subtasks = const [],
    this.completedAt,
    this.remind = true,
    this.alarm = false,
    this.look = const ItemLook(),
    this.paused = false,
  });

  @override
  final String id;
  final String title;

  /// Free note (`description` column).
  final String? notes;
  final TaskPriority priority;

  /// Due date, with time only when [hasDueTime].
  final DateTime? due;
  final bool hasDueTime;
  final TaskRecurrence? recurrence;
  final int? estimatedMinutes;
  final List<Subtask> subtasks;

  /// For recurring tasks, the last time it was done (counts for that day).
  final DateTime? completedAt;
  final bool remind;

  /// Ring like an alarm instead of a plain notification.
  final bool alarm;
  final ItemLook look;

  /// Recurring task paused from Settings: off the list until resumed.
  final bool paused;

  bool get isRecurring => recurrence != null;

  /// Whether the task is done for [day] (recurring tasks reset each day).
  bool isDoneOn(DateTime day) {
    final c = completedAt;
    if (c == null) return false;
    if (!isRecurring) return true;
    return c.year == day.year && c.month == day.month && c.day == day.day;
  }

  /// Whether the task belongs on [day]'s list.
  bool isDueOn(DateTime day) {
    final r = recurrence;
    if (r != null) {
      if (paused) return false;
      final start = due;
      if (start != null &&
          DateTime(
            day.year,
            day.month,
            day.day,
          ).isBefore(DateTime(start.year, start.month, start.day))) {
        return false;
      }
      return r.occursOn(day);
    }
    final d = due;
    return d != null &&
        d.year == day.year &&
        d.month == day.month &&
        d.day == day.day;
  }

  /// Not done and due before [day].
  bool isOverdueOn(DateTime day) {
    final d = due;
    if (isRecurring || d == null || completedAt != null) return false;
    return DateTime(
      d.year,
      d.month,
      d.day,
    ).isBefore(DateTime(day.year, day.month, day.day));
  }

  Task copyWith({
    String? title,
    String? notes,
    TaskPriority? priority,
    DateTime? due,
    bool? hasDueTime,
    TaskRecurrence? recurrence,
    int? estimatedMinutes,
    List<Subtask>? subtasks,
    DateTime? completedAt,
    bool clearCompleted = false,
    bool clearDue = false,
    bool clearRecurrence = false,
    bool? remind,
    bool? alarm,
    ItemLook? look,
    bool? paused,
  }) => Task(
    id: id,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    priority: priority ?? this.priority,
    due: clearDue ? null : due ?? this.due,
    hasDueTime: hasDueTime ?? this.hasDueTime,
    recurrence: clearRecurrence ? null : recurrence ?? this.recurrence,
    estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
    subtasks: subtasks ?? this.subtasks,
    completedAt: clearCompleted ? null : completedAt ?? this.completedAt,
    remind: remind ?? this.remind,
    alarm: alarm ?? this.alarm,
    look: look ?? this.look,
    paused: paused ?? this.paused,
  );

  @override
  Map<String, Object?> toRow() {
    final d = due;
    final done = completedAt != null && !isRecurring;
    return {
      'id': id,
      'title': title,
      'description': notes,
      'priority': priority.index,
      'status': done ? 'done' : 'pending',
      'due_date': d == null
          ? null
          : hasDueTime
          ? d.toUtc().toIso8601String()
          : writeDateOnly(d),
      'has_due_time': hasDueTime,
      'estimated_minutes': estimatedMinutes,
      'recurrence_rule': recurrence?.toJson(),
      'subtasks': [for (final s in subtasks) s.toJson()],
      'completed_at': completedAt?.toUtc().toIso8601String(),
      'remind': remind,
      'alarm': alarm,
      'paused': paused,
      ...look.toRow(),
    };
  }

  factory Task.fromRow(Map<String, Object?> row) {
    final hasTime = row['has_due_time'] == true;
    return Task(
      id: row['id'] as String,
      title: row['title'] as String? ?? '',
      notes: row['description'] as String?,
      priority: TaskPriority.fromDb(row['priority']),
      due: hasTime
          ? readInstant(row['due_date'])
          : readDateOnly(row['due_date']),
      hasDueTime: hasTime,
      recurrence: TaskRecurrence.fromJson(row['recurrence_rule']),
      estimatedMinutes: (row['estimated_minutes'] as num?)?.toInt(),
      subtasks: [
        for (final s in (row['subtasks'] as List?) ?? const [])
          ?Subtask.fromJson(s),
      ],
      completedAt: readInstant(row['completed_at']),
      remind: row['remind'] != false,
      alarm: row['alarm'] == true,
      look: ItemLook.fromRow(row),
      paused: row['paused'] == true,
    );
  }
}
