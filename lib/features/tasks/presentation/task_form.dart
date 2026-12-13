import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/attachments/attachment_fields.dart';
import '../../../core/attachments/attachment_store.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/toast.dart';
import '../../profile/presentation/widgets/form_controls.dart';
import '../data/tasks_controller.dart';
import '../domain/task.dart';
import '../../../core/reminders/alarm_switch.dart';

/// Opens the add/edit task form.
Future<void> showTaskForm(
  BuildContext context, {
  Task? task,
  DateTime? initialDay,
}) => showAdaptiveForm<void>(
  context,
  builder: (_) => TaskForm(task: task, initialDay: initialDay),
);

enum _Repeat { none, daily, weekly }

class TaskForm extends ConsumerStatefulWidget {
  const TaskForm({super.key, this.task, this.initialDay});

  final Task? task;
  final DateTime? initialDay;

  @override
  ConsumerState<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<TaskForm> {
  late final Task? _original = widget.task;
  late final _title = TextEditingController(text: _original?.title);
  late final _notes = TextEditingController(text: _original?.notes);
  final _subtaskInput = TextEditingController();

  late TaskPriority _priority = _original?.priority ?? TaskPriority.normal;
  late DateTime? _date = _original?.due ?? widget.initialDay;
  late TimeOfDay? _time =
      _original != null && _original.hasDueTime && _original.due != null
      ? TimeOfDay.fromDateTime(_original.due!)
      : null;
  late _Repeat _repeat = switch (_original?.recurrence) {
    null => _Repeat.none,
    final r when r.isDaily => _Repeat.daily,
    _ => _Repeat.weekly,
  };
  late List<int> _weekdays =
      _original?.recurrence?.weekdays ?? [DateTime.now().weekday];
  late List<Subtask> _subtasks = [...?_original?.subtasks];
  late bool _remind = _original?.remind ?? true;
  late bool _alarm = _original?.alarm ?? false;
  late ItemLook _look = _original?.look ?? const ItemLook();

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _subtaskInput.dispose();
    super.dispose();
  }

  void _addSubtask() {
    final text = _subtaskInput.text.trim();
    if (text.isEmpty) return;
    setState(() => _subtasks = [..._subtasks, Subtask(title: text)]);
    _subtaskInput.clear();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ref.toast.error('Ponle un título a la tarea.');
      return;
    }
    final date = _date;
    final time = _time;
    final due = date == null
        ? null
        : DateTime(
            date.year,
            date.month,
            date.day,
            time?.hour ?? 0,
            time?.minute ?? 0,
          );
    final recurrence = switch (_repeat) {
      _Repeat.none => null,
      _Repeat.daily => const TaskRecurrence.daily(),
      _Repeat.weekly =>
        _weekdays.isEmpty
            ? null
            : TaskRecurrence.weekly([..._weekdays]..sort()),
    };
    final previousPhoto = _original?.look.photoPath;
    final task = Task(
      id: _original?.id ?? newUuid(),
      title: title,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      priority: _priority,
      due: due,
      hasDueTime: due != null && time != null,
      recurrence: recurrence,
      estimatedMinutes: _original?.estimatedMinutes,
      subtasks: _subtasks,
      completedAt: _original?.completedAt,
      remind: _remind,
      alarm: _alarm,
      look: _look,
    );
    await ref.read(tasksProvider.notifier).put(task);
    if (previousPhoto != null && previousPhoto != _look.photoPath) {
      await ref.read(attachmentStoreProvider).remove(previousPhoto);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ref.toast.success(_original == null ? 'Tarea creada' : 'Tarea actualizada');
  }

  Future<void> _delete() async {
    final task = _original!;
    Navigator.pop(context);
    await ref.read(tasksProvider.notifier).delete(task.id);
    ref.toast.success(
      'Tarea eliminada',
      actionLabel: 'Deshacer',
      onAction: () => ref.read(tasksProvider.notifier).put(task),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(ZynkModule.tasks);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    bool isDay(DateTime? d, DateTime ref) =>
        d != null &&
        d.year == ref.year &&
        d.month == ref.month &&
        d.day == ref.day;
    final tomorrow = today.add(const Duration(days: 1));

    return FormScaffold(
      title: _original == null ? 'Nueva tarea' : 'Editar tarea',
      onSave: _save,
      onDelete: _original == null ? null : _delete,
      children: [
        TextField(
          controller: _title,
          autofocus: _original == null,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: '¿Qué tienes que hacer?',
            prefixIcon: Icon(Icons.edit_outlined),
          ),
          onSubmitted: (_) => _save(),
        ),
        const FieldLabel('Icono y color'),
        ItemLookPicker(
          look: _look,
          fallbackIcon: Icons.task_alt,
          fallbackColor: colors.accent,
          onChanged: (l) => setState(() => _look = l),
        ),
        const FieldLabel('Prioridad'),
        SegmentedButton<TaskPriority>(
          segments: [
            for (final p in TaskPriority.values)
              ButtonSegment(value: p, label: Text(p.label)),
          ],
          selected: {_priority},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _priority = s.first),
        ),
        const FieldLabel('Cuándo'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Sin fecha'),
              selected: _date == null,
              onSelected: (_) => setState(() {
                _date = null;
                _time = null;
              }),
            ),
            ChoiceChip(
              label: const Text('Hoy'),
              selected: isDay(_date, today),
              onSelected: (_) => setState(() => _date = today),
            ),
            ChoiceChip(
              label: const Text('Mañana'),
              selected: isDay(_date, tomorrow),
              onSelected: (_) => setState(() => _date = tomorrow),
            ),
            DateButton(
              value:
                  _date != null &&
                      !isDay(_date, today) &&
                      !isDay(_date, tomorrow)
                  ? _date
                  : null,
              placeholder: 'Otro día',
              onChanged: (d) => setState(() => _date = d),
            ),
            if (_date != null)
              TimeButton(
                value: _time,
                placeholder: 'Agregar hora',
                onChanged: (t) => setState(() => _time = t),
              ),
            if (_time != null)
              IconButton(
                tooltip: 'Quitar hora',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _time = null),
              ),
          ],
        ),
        const FieldLabel('Repetir'),
        SegmentedButton<_Repeat>(
          segments: const [
            ButtonSegment(value: _Repeat.none, label: Text('No')),
            ButtonSegment(value: _Repeat.daily, label: Text('Diaria')),
            ButtonSegment(value: _Repeat.weekly, label: Text('Semanal')),
          ],
          selected: {_repeat},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _repeat = s.first),
        ),
        Reveal(
          visible: _repeat == _Repeat.weekly,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WeekdaySelector(
              selected: _weekdays,
              onChanged: (d) => setState(() => _weekdays = d),
            ),
          ),
        ),
        const FieldLabel('Subtareas'),
        Column(
          children: [
            for (final (i, s) in _subtasks.indexed)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: s.done,
                title: Text(s.title),
                onChanged: (v) => setState(() {
                  _subtasks = [..._subtasks]
                    ..[i] = Subtask(title: s.title, done: v ?? false);
                }),
                secondary: IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () =>
                      setState(() => _subtasks = [..._subtasks]..removeAt(i)),
                ),
              ),
            TextField(
              controller: _subtaskInput,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Agregar un paso',
                prefixIcon: const Icon(Icons.subdirectory_arrow_right),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _addSubtask,
                ),
              ),
              onSubmitted: (_) => _addSubtask(),
            ),
          ],
        ),
        const FieldLabel('Nota'),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 6,
          maxLength: 5000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Detalles, enlaces, lo que necesites recordar',
            prefixIcon: Icon(Icons.sticky_note_2_outlined),
          ),
        ),
        const FieldLabel('Foto'),
        PhotoAttachmentField(
          path: _look.photoPath,
          onChanged: (p) => setState(
            () => _look = p == null
                ? _look.copyWith(clearPhoto: true)
                : _look.copyWith(photoPath: p),
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.notifications_active_outlined),
          title: const Text('Recordármela'),
          subtitle: Text(
            _time == null
                ? 'Te avisamos una hora después de despertar'
                : 'Te avisamos a la hora indicada',
          ),
          value: _remind,
          onChanged: (v) => setState(() => _remind = v),
        ),
        AlarmSwitch(
          value: _alarm,
          enabled: _remind,
          onChanged: (v) => setState(() => _alarm = v),
        ),
      ],
    );
  }
}
