import 'package:flutter_test/flutter_test.dart';
import 'package:zynk/core/attachments/item_style.dart';
import 'package:zynk/features/tasks/domain/task.dart';

void main() {
  test('a task round-trips through its row, look included', () {
    final task = Task(
      id: 'id-1',
      title: 'Pagar luz',
      notes: 'Boleta en el correo',
      priority: TaskPriority.high,
      due: DateTime(2026, 12, 20),
      subtasks: const [Subtask(title: 'Revisar monto', done: true)],
      look: const ItemLook(
        icon: 'emoji:💡',
        color: '#FFF9A825',
        photoPath: 'u/p.png',
      ),
    );
    final back = Task.fromRow(task.toRow());
    expect(back.title, 'Pagar luz');
    expect(back.notes, 'Boleta en el correo');
    expect(back.priority, TaskPriority.high);
    expect(back.due, DateTime(2026, 12, 20));
    expect(back.hasDueTime, isFalse);
    expect(back.subtasks.single.done, isTrue);
    expect(back.look, task.look);
    // Date-only due dates are stored as UTC midnight of that date.
    expect(task.toRow()['due_date'], '2026-12-20T00:00:00.000Z');
  });

  test('recurring tasks are due on their days and reset every day', () {
    final task = Task(
      id: 'r',
      title: 'Regar',
      recurrence: const TaskRecurrence.weekly([1, 3]),
      completedAt: DateTime(2026, 12, 14, 8),
    );
    expect(task.isDueOn(DateTime(2026, 12, 14)), isTrue); // Monday
    expect(task.isDueOn(DateTime(2026, 12, 15)), isFalse);
    expect(task.isDoneOn(DateTime(2026, 12, 14)), isTrue);
    expect(task.isDoneOn(DateTime(2026, 12, 16)), isFalse);
    expect(Task.fromRow(task.toRow()).recurrence, task.recurrence);
  });

  test('one-off tasks become overdue after their day', () {
    final task = Task(id: 't', title: 'Entregar', due: DateTime(2026, 12, 10));
    expect(task.isOverdueOn(DateTime(2026, 12, 11)), isTrue);
    expect(
      task
          .copyWith(completedAt: DateTime(2026, 12, 11))
          .isOverdueOn(DateTime(2026, 12, 12)),
      isFalse,
    );
  });
}
