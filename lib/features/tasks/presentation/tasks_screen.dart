import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/attachments/attachment_fields.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/value_notifier_provider.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/adaptive_shell.dart';
import '../../../core/widgets/toast.dart';
import '../data/tasks_controller.dart';
import '../domain/task.dart';
import 'task_form.dart';

enum TaskFilter {
  today('Hoy'),
  upcoming('Próximas'),
  all('Todas'),
  done('Hechas');

  const TaskFilter(this.label);

  final String label;
}

/// Tasks visible under [filter] on [now].
List<Task> filterTasks(List<Task> tasks, TaskFilter filter, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  bool open(Task t) => !t.isDoneOn(now);
  return switch (filter) {
    TaskFilter.today => [
      for (final t in tasks)
        if (t.isDueOn(today) ||
            t.isOverdueOn(today) ||
            (t.due == null && !t.isRecurring && open(t)))
          t,
    ],
    TaskFilter.upcoming => [
      for (final t in tasks)
        if (!t.isRecurring &&
            t.due != null &&
            t.due!.isAfter(today.add(const Duration(days: 1))) &&
            open(t))
          t,
    ],
    TaskFilter.all => [
      for (final t in tasks)
        if (t.isRecurring || t.completedAt == null) t,
    ],
    TaskFilter.done => [
      for (final t in tasks)
        if (!t.isRecurring && t.completedAt != null) t,
    ],
  };
}

final _taskFilterProvider = valueProvider<TaskFilter>(TaskFilter.today);
final _selectedTaskProvider = valueProvider<String?>(null);

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    final filter = ref.watch(_taskFilterProvider);
    final now = DateTime.now();
    final visible = filterTasks(tasks, filter, now);
    final selectedId = ref.watch(_selectedTaskProvider);

    return ModuleScaffold(
      title: 'Tareas',
      module: ZynkModule.tasks,
      addLabel: 'Nueva tarea',
      onAdd: () => showTaskForm(
        context,
        initialDay: filter == TaskFilter.today ? now : null,
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<TaskFilter>(
              segments: [
                for (final f in TaskFilter.values)
                  ButtonSegment(value: f, label: Text(f.label)),
              ],
              selected: {filter},
              showSelectedIcon: false,
              onSelectionChanged: (s) =>
                  ref.read(_taskFilterProvider.notifier).set(s.first),
            ),
          ),
        ),
      ),
      body: tasks.isEmpty
          ? EmptyModule(
              module: ZynkModule.tasks,
              icon: Icons.task_alt,
              title: 'Sin tareas aún',
              text: 'Agrega pendientes con fecha, prioridad, subtareas, nota, foto e icono. Se sincronizan entre tu teléfono y tu PC.',
              actionLabel: 'Crear mi primera tarea',
              onAction: () => showTaskForm(context, initialDay: now),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final list = _TaskList(tasks: visible, filter: filter);
                if (constraints.maxWidth < Breakpoints.expanded) return list;
                final selected = selectedId == null
                    ? null
                    : ref.read(tasksProvider.notifier).byId(selectedId);
                return Row(
                  children: [
                    Expanded(flex: 5, child: list),
                    const VerticalDivider(width: 1),
                    Expanded(
                      flex: 4,
                      child: selected == null
                          ? const _DetailPlaceholder()
                          : TaskDetail(task: selected),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _DetailPlaceholder extends StatelessWidget {
  const _DetailPlaceholder();

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Selecciona una tarea para ver su detalle',
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.tasks, required this.filter});

  final List<Task> tasks;
  final TaskFilter filter;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(switch (filter) {
            TaskFilter.today => 'Nada pendiente para hoy. ¡Bien!',
            TaskFilter.upcoming => 'No hay tareas programadas más adelante.',
            TaskFilter.all => 'No tienes tareas pendientes.',
            TaskFilter.done => 'Aún no completas tareas.',
          }, style: Theme.of(context).textTheme.bodyLarge),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 160),
      itemCount: tasks.length,
      itemBuilder: (context, i) => TaskTile(task: tasks[i]),
    );
  }
}

/// One task row: tick, badge, title, due date and extras. Swipe right to
/// complete, left to move it to tomorrow.
class TaskTile extends ConsumerWidget {
  const TaskTile({super.key, required this.task});

  final Task task;

  Future<void> _toggle(WidgetRef ref, bool done) async {
    final controller = ref.read(tasksProvider.notifier);
    await controller.setDone(task, done);
    ref.toast.success(
      done ? '“${task.title}” completada' : 'Tarea pendiente otra vez',
      actionLabel: done ? 'Deshacer' : null,
      onAction: done ? () => controller.setDone(task, false) : null,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final done = task.isDoneOn(now);
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.tasks);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
    final d = task.due;
    final overdue = task.isOverdueOn(now);
    final meta = <String>[
      if (task.isRecurring) task.recurrence!.label,
      if (d != null && !task.isRecurring)
        '${EsDate.relativeDay(d, now)}${task.hasDueTime ? ' · ${EsDate.clock(d)}' : ''}',
      if (task.isRecurring && task.hasDueTime && d != null) EsDate.clock(d),
      if (task.subtasks.isNotEmpty)
        '${task.subtasks.where((s) => s.done).length}/${task.subtasks.length} pasos',
    ];

    final tile = Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        onTap: () {
          if (wide) {
            ref.read(_selectedTaskProvider.notifier).set(task.id);
          } else {
            showAdaptiveForm<void>(
              context,
              builder: (_) => TaskDetailSheet(taskId: task.id),
            );
          }
        },
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: done,
              shape: const CircleBorder(),
              activeColor: colors.accent,
              onChanged: (v) => _toggle(ref, v ?? false),
            ),
            ItemBadge(
              look: task.look,
              fallbackIcon: Icons.task_alt,
              fallbackColor: colors.accent,
              size: 36,
              done: done,
            ),
          ],
        ),
        title: Text(
          task.title,
          style: theme.textTheme.titleMedium?.copyWith(
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? theme.colorScheme.onSurfaceVariant : null,
          ),
        ),
        subtitle: meta.isEmpty && task.notes == null
            ? null
            : Text(
                [
                  ...meta,
                  if (task.notes != null) task.notes!.split('\n').first,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: overdue ? theme.colorScheme.error : null,
                ),
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (task.look.photoPath != null)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(Icons.photo_outlined, size: 18),
              ),
            if (task.priority.index >= TaskPriority.high.index)
              Icon(
                task.priority.icon,
                color: task.priority == TaskPriority.urgent
                    ? theme.colorScheme.error
                    : colors.accent,
              ),
          ],
        ),
      ),
    );

    return Dismissible(
      key: ValueKey('task-${task.id}'),
      background: _SwipeBackground(
        color: colors.container,
        icon: done ? Icons.undo : Icons.check,
        label: done ? 'Pendiente' : 'Hecha',
        alignment: Alignment.centerLeft,
      ),
      secondaryBackground: _SwipeBackground(
        color: theme.colorScheme.tertiaryContainer,
        icon: Icons.next_plan_outlined,
        label: 'Mañana',
        alignment: Alignment.centerRight,
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          await _toggle(ref, !done);
        } else if (task.isRecurring) {
          ref.toast.info('Las tareas recurrentes se repiten solas.');
        } else {
          final tomorrow = DateTime(now.year, now.month, now.day + 1);
          await ref.read(tasksProvider.notifier).reschedule(task, tomorrow);
          ref.toast.success(
            'Movida a mañana',
            actionLabel: 'Deshacer',
            onAction: () => ref.read(tasksProvider.notifier).put(task),
          );
        }
        return false;
      },
      child: tile,
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.color,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  final Color color;
  final IconData icon;
  final String label;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 4),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    alignment: alignment,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon), const SizedBox(width: 8), Text(label)],
    ),
  );
}

/// Side panel with everything about one task (desktop).
/// Task details on phones (bottom sheet), following live changes such as
/// a subtask checked or the task edited from the pencil button.
class TaskDetailSheet extends ConsumerWidget {
  const TaskDetailSheet({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(tasksProvider);
    final task = ref.read(tasksProvider.notifier).byId(taskId);
    if (task == null) {
      return const Center(child: Text('Esta tarea ya no existe.'));
    }
    return TaskDetail(task: task);
  }
}

class TaskDetail extends ConsumerWidget {
  const TaskDetail({super.key, required this.task});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.tasks);
    final now = DateTime.now();
    final d = task.due;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            ItemBadge(
              look: task.look,
              fallbackIcon: Icons.task_alt,
              fallbackColor: colors.accent,
              size: 52,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(task.title, style: theme.textTheme.headlineSmall),
            ),
            IconButton.filledTonal(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showTaskForm(context, task: task),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(
              avatar: Icon(task.priority.icon, size: 18),
              label: Text('Prioridad ${task.priority.label.toLowerCase()}'),
            ),
            if (d != null)
              Chip(
                avatar: const Icon(Icons.event, size: 18),
                label: Text(
                  '${EsDate.relativeDay(d, now)}${task.hasDueTime ? ' · ${EsDate.clock(d)}' : ''}',
                ),
              ),
            if (task.isRecurring)
              Chip(
                avatar: const Icon(Icons.repeat, size: 18),
                label: Text(task.recurrence!.label),
              ),
            if (task.remind)
              Chip(
                avatar: Icon(
                  task.alarm ? Icons.alarm : Icons.notifications_outlined,
                  size: 18,
                ),
                label: Text(task.alarm ? 'Suena como alarma' : 'Notificación'),
              ),
          ],
        ),
        if (task.subtasks.isNotEmpty) ...[
          const FieldLabel('Subtareas'),
          for (final (i, s) in task.subtasks.indexed)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: s.done,
              title: Text(s.title),
              onChanged: (_) =>
                  ref.read(tasksProvider.notifier).toggleSubtask(task, i),
            ),
        ],
        if (task.notes != null) ...[
          const FieldLabel('Nota'),
          SelectableText(task.notes!, style: theme.textTheme.bodyLarge),
        ],
        if (task.look.photoPath != null) ...[
          const FieldLabel('Foto'),
          ItemPhoto(path: task.look.photoPath!, height: 240),
        ],
      ],
    );
  }
}
