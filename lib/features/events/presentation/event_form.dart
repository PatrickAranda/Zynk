import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/attachments/attachment_fields.dart';
import '../../../core/attachments/attachment_store.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/toast.dart';
import '../../profile/domain/user_profile.dart';
import '../data/events_controller.dart';
import '../domain/planned_event.dart';
import '../../../core/reminders/alarm_switch.dart';

Future<void> showEventForm(
  BuildContext context, {
  PlannedEvent? event,
  DateTime? initialDay,
  EventKind? kind,
}) => showAdaptiveForm<void>(
  context,
  builder: (_) => EventForm(event: event, initialDay: initialDay, kind: kind),
);

class EventForm extends ConsumerStatefulWidget {
  const EventForm({super.key, this.event, this.initialDay, this.kind});

  final PlannedEvent? event;
  final DateTime? initialDay;
  final EventKind? kind;

  @override
  ConsumerState<EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<EventForm> {
  late final PlannedEvent? _original = widget.event;
  late final _title = TextEditingController(text: _original?.title);
  late final _location = TextEditingController(text: _original?.location);
  late final _notes = TextEditingController(text: _original?.notes);
  final _checkInput = TextEditingController();

  late DateTime _day = () {
    final base = _original?.start ?? widget.initialDay ?? DateTime.now();
    return DateTime(base.year, base.month, base.day);
  }();
  late bool _allDay = _original?.allDay ?? false;
  late TimeOfDay _start = _original == null || _original.allDay
      ? _defaultStart()
      : TimeOfDay.fromDateTime(_original.start);
  late TimeOfDay? _end = _original?.end == null || _original!.allDay
      ? null
      : TimeOfDay.fromDateTime(_original.end!);
  late EventKind? _kind = _original?.kind ?? widget.kind;
  late Set<int> _reminders = {
    ...(_original?.reminders ?? const [60]),
  };
  late List<ChecklistItem> _checklist = [...?_original?.checklist];
  late bool _countdown = _original?.countdown ?? false;
  late bool _alarm = _original?.alarm ?? false;
  late ItemLook _look = _original?.look ?? const ItemLook();

  static TimeOfDay _defaultStart() {
    final now = DateTime.now();
    return TimeOfDay(hour: (now.hour + 1).clamp(0, 23), minute: 0);
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    _checkInput.dispose();
    super.dispose();
  }

  void _addCheck() {
    final text = _checkInput.text.trim();
    if (text.isEmpty) return;
    setState(() => _checklist = [..._checklist, ChecklistItem(title: text)]);
    _checkInput.clear();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      ref.toast.error('Ponle un nombre al evento.');
      return;
    }
    final start = _allDay
        ? _day
        : DateTime(_day.year, _day.month, _day.day, _start.hour, _start.minute);
    DateTime? end;
    final e = _end;
    if (!_allDay && e != null) {
      end = DateTime(_day.year, _day.month, _day.day, e.hour, e.minute);
      if (!end.isAfter(start)) end = end.add(const Duration(days: 1));
    }
    final previousPhoto = _original?.look.photoPath;
    final event = PlannedEvent(
      id: _original?.id ?? newUuid(),
      title: title,
      start: start,
      end: end,
      allDay: _allDay,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      kind: _kind,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      reminders: _reminders.toList()..sort(),
      checklist: _checklist,
      countdown: _countdown,
      alarm: _alarm,
      look: _look,
    );
    await ref.read(eventsProvider.notifier).put(event);
    if (previousPhoto != null && previousPhoto != _look.photoPath) {
      await ref.read(attachmentStoreProvider).remove(previousPhoto);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ref.toast.success(
      _original == null ? 'Evento creado' : 'Evento actualizado',
    );
  }

  Future<void> _delete() async {
    final event = _original!;
    Navigator.pop(context);
    await ref.read(eventsProvider.notifier).delete(event.id);
    ref.toast.success(
      'Evento eliminado',
      actionLabel: 'Deshacer',
      onAction: () => ref.read(eventsProvider.notifier).put(event),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(ZynkModule.events);
    return FormScaffold(
      title: _original == null ? 'Nuevo evento' : 'Editar evento',
      onSave: _save,
      onDelete: _original == null ? null : _delete,
      children: [
        TextField(
          controller: _title,
          autofocus: _original == null,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Nombre del evento',
            prefixIcon: Icon(Icons.event_outlined),
          ),
        ),
        const FieldLabel('Icono y color'),
        ItemLookPicker(
          look: _look,
          fallbackIcon: _kind?.icon ?? Icons.event,
          fallbackColor: colors.accent,
          onChanged: (l) => setState(() => _look = l),
        ),
        const FieldLabel('Tipo'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in EventKind.values)
              ChoiceChip(
                avatar: Icon(k.icon, size: 18),
                label: Text(k.label),
                selected: _kind == k,
                onSelected: (on) => setState(() => _kind = on ? k : null),
              ),
          ],
        ),
        const FieldLabel('Fecha y hora'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Todo el día'),
          value: _allDay,
          onChanged: (v) => setState(() => _allDay = v),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DateButton(value: _day, onChanged: (d) => setState(() => _day = d)),
            if (!_allDay) ...[
              TimeButton(
                value: _start,
                onChanged: (t) => setState(() => _start = t),
              ),
              const Text('a'),
              TimeButton(
                value: _end,
                placeholder: 'Fin (opcional)',
                onChanged: (t) => setState(() => _end = t),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _location,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Lugar (opcional)',
            prefixIcon: Icon(Icons.place_outlined),
          ),
        ),
        const FieldLabel('Recordatorios'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in eventReminderOptions.entries)
              FilterChip(
                label: Text(e.value),
                selected: _reminders.contains(e.key),
                onSelected: (on) => setState(() {
                  _reminders = {..._reminders};
                  on ? _reminders.add(e.key) : _reminders.remove(e.key);
                }),
              ),
          ],
        ),
        if (_allDay)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'En eventos de todo el día contamos desde las 09:00.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        AlarmSwitch(
          value: _alarm,
          enabled: _reminders.isNotEmpty,
          onChanged: (v) => setState(() => _alarm = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.hourglass_bottom),
          title: const Text('Cuenta regresiva'),
          subtitle: const Text('Muestra los días que faltan en Hoy'),
          value: _countdown,
          onChanged: (v) => setState(() => _countdown = v),
        ),
        const FieldLabel('Checklist para prepararte'),
        Column(
          children: [
            for (final (i, c) in _checklist.indexed)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: c.done,
                title: Text(c.title),
                onChanged: (v) => setState(() {
                  _checklist = [..._checklist]
                    ..[i] = ChecklistItem(title: c.title, done: v ?? false);
                }),
                secondary: IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () =>
                      setState(() => _checklist = [..._checklist]..removeAt(i)),
                ),
              ),
            TextField(
              controller: _checkInput,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Ej.: llevar carnet, imprimir entrada',
                prefixIcon: const Icon(Icons.checklist),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _addCheck,
                ),
              ),
              onSubmitted: (_) => _addCheck(),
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
            hintText: 'Detalles del evento',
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
      ],
    );
  }
}
