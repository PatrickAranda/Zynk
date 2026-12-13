import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/synced_collection.dart';
import '../domain/task.dart';

/// The user's tasks: cached on the device and synced through Supabase
/// (`tasks` table + Realtime) between Android and Windows.
class TasksController extends SyncedCollection<Task> {
  @override
  String get table => 'tasks';

  @override
  Task fromRow(Map<String, Object?> row) => Task.fromRow(row);

  @override
  int compare(Task a, Task b) {
    final doneA = a.completedAt != null && !a.isRecurring;
    final doneB = b.completedAt != null && !b.isRecurring;
    if (doneA != doneB) return doneA ? 1 : -1;
    final da = a.due;
    final db = b.due;
    if (da != null && db != null && da != db) return da.compareTo(db);
    if ((da == null) != (db == null)) return da == null ? 1 : -1;
    final byPriority = b.priority.index.compareTo(a.priority.index);
    return byPriority != 0
        ? byPriority
        : a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  /// Marks [task] done (or not) for [day]; recurring tasks only for that day.
  Future<Task> setDone(Task task, bool done, {DateTime? day}) async {
    final now = DateTime.now();
    final at = day == null
        ? now
        : DateTime(day.year, day.month, day.day, now.hour, now.minute);
    final next = done
        ? task.copyWith(completedAt: at)
        : task.copyWith(clearCompleted: true);
    await put(next);
    return next;
  }

  Future<void> toggleSubtask(Task task, int index) {
    final subtasks = [...task.subtasks];
    final s = subtasks[index];
    subtasks[index] = Subtask(title: s.title, done: !s.done);
    return put(task.copyWith(subtasks: subtasks));
  }

  /// Moves a task to another day, keeping its time if it has one.
  Future<void> reschedule(Task task, DateTime day) {
    final d = task.due;
    final next = task.hasDueTime && d != null
        ? DateTime(day.year, day.month, day.day, d.hour, d.minute)
        : DateTime(day.year, day.month, day.day);
    return put(task.copyWith(due: next));
  }
}

final tasksProvider = NotifierProvider<TasksController, List<Task>>(
  TasksController.new,
);
