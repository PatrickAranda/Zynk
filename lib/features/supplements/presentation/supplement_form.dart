import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/attachments/attachment_fields.dart';
import '../../../core/attachments/attachment_store.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/ids.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/toast.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../profile/presentation/widgets/form_controls.dart';
import '../data/supplements_controller.dart';
import '../domain/supplement.dart';
import '../../../core/reminders/alarm_switch.dart';

Future<void> showSupplementForm(
  BuildContext context, {
  Supplement? supplement,
  SupplementKind? kind,
}) => showAdaptiveForm<void>(
  context,
  builder: (_) => SupplementForm(supplement: supplement, kind: kind),
);

class SupplementForm extends ConsumerStatefulWidget {
  const SupplementForm({super.key, this.supplement, this.kind});

  final Supplement? supplement;
  final SupplementKind? kind;

  @override
  ConsumerState<SupplementForm> createState() => _SupplementFormState();
}

class _SupplementFormState extends ConsumerState<SupplementForm> {
  late final Supplement? _original = widget.supplement;
  late final _name = TextEditingController(text: _original?.name);
  late final _amount = TextEditingController(text: _num(_original?.amount));
  late final _unit = TextEditingController(text: _original?.unit);
  late final _stock = TextEditingController(text: _num(_original?.stock));
  late final _notes = TextEditingController(text: _original?.notes);
  late bool _alarm = _original?.alarm ?? false;

  late SupplementKind _kind =
      _original?.kind ?? widget.kind ?? SupplementKind.supplement;
  late DoseFormat _format = _original?.format ?? DoseFormat.capsule;
  late bool _routine = _original?.moment != null;
  late RoutineMoment _moment = _original?.moment ?? RoutineMoment.breakfast;
  late List<TimeOfDay> _times = [
    ...(_original?.doseTimes ?? const [TimeOfDay(hour: 9, minute: 0)]),
  ];
  late ScheduleRule _rule = _original?.rule ?? ScheduleRule.daily;
  late List<int> _days = [...?_original?.activeDays];
  late ItemLook _look = _original?.look ?? const ItemLook();

  static String? _num(double? v) => v == null
      ? null
      : v == v.roundToDouble()
      ? v.toInt().toString()
      : '$v';

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _unit.dispose();
    _stock.dispose();
    _notes.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ref.toast.error('Escribe el nombre.');
      return;
    }
    if (!_routine && _times.isEmpty) {
      ref.toast.error('Agrega al menos una hora de toma.');
      return;
    }
    if (_rule == ScheduleRule.weekdays && _days.isEmpty) {
      ref.toast.error('Elige qué días lo tomas.');
      return;
    }
    final previousPhoto = _original?.look.photoPath;
    final supplement = Supplement(
      id: _original?.id ?? newUuid(),
      name: name,
      kind: _kind,
      amount: _parse(_amount),
      unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
      format: _format,
      moment: _routine ? _moment : null,
      doseTimes: _times,
      rule: _rule,
      activeDays: _days,
      stock: _parse(_stock),
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      look: _look,
      archived: _original?.archived ?? false,
      alarm: _alarm,
    );
    await ref.read(supplementsProvider.notifier).put(supplement);
    if (previousPhoto != null && previousPhoto != _look.photoPath) {
      await ref.read(attachmentStoreProvider).remove(previousPhoto);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ref.toast.success(
      _original == null ? '$name agregado' : '$name actualizado',
    );
  }

  Future<void> _delete() async {
    final s = _original!;
    Navigator.pop(context);
    await ref.read(supplementsProvider.notifier).delete(s.id);
    ref.toast.success(
      '${s.name} eliminado',
      actionLabel: 'Deshacer',
      onAction: () => ref.read(supplementsProvider.notifier).put(s),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(ZynkModule.supplements);
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final medication = _kind == SupplementKind.medication;

    return FormScaffold(
      title: _original == null
          ? (medication ? 'Nuevo medicamento' : 'Nuevo suplemento')
          : 'Editar ${_original.name}',
      onSave: _save,
      onDelete: _original == null ? null : _delete,
      children: [
        SegmentedButton<SupplementKind>(
          segments: [
            for (final k in SupplementKind.values)
              ButtonSegment(value: k, icon: Icon(k.icon), label: Text(k.label)),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          autofocus: _original == null,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: medication
                ? 'Nombre del medicamento'
                : 'Nombre (ej.: Creatina, Vitamina D)',
            prefixIcon: const Icon(Icons.medication_outlined),
          ),
        ),
        const FieldLabel('Icono y color'),
        ItemLookPicker(
          look: _look,
          fallbackIcon: _kind.icon,
          fallbackColor: colors.accent,
          onChanged: (l) => setState(() => _look = l),
        ),
        const FieldLabel('Formato y dosis'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in DoseFormat.values)
              ChoiceChip(
                label: Text(f.label),
                selected: _format == f,
                onSelected: (_) => setState(() => _format = f),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Cantidad'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _unit,
                decoration: InputDecoration(
                  labelText: 'Unidad',
                  hintText: _format.defaultUnit,
                ),
              ),
            ),
          ],
        ),
        const FieldLabel('¿Cuándo lo tomas?'),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Hora fija')),
            ButtonSegment(value: true, label: Text('Según mi rutina')),
          ],
          selected: {_routine},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _routine = s.first),
        ),
        const SizedBox(height: 12),
        if (_routine)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in RoutineMoment.values)
                ChoiceChip(
                  label: Text(
                    '${m.label} · ${EsDate.time(m.timeFor(profile))}',
                  ),
                  selected: _moment == m,
                  onSelected: (_) => setState(() => _moment = m),
                ),
            ],
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, t) in _times.indexed)
                InputChip(
                  label: Text(EsDate.time(t)),
                  onPressed: () async {
                    final picked = await pickTime24(context, t);
                    if (picked != null) {
                      setState(() => _times = [..._times]..[i] = picked);
                    }
                  },
                  onDeleted: () =>
                      setState(() => _times = [..._times]..removeAt(i)),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Otra toma'),
                onPressed: () async {
                  final picked = await pickTime24(
                    context,
                    const TimeOfDay(hour: 21, minute: 0),
                  );
                  if (picked != null) {
                    setState(() => _times = [..._times, picked]);
                  }
                },
              ),
            ],
          ),
        const FieldLabel('Días'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in ScheduleRule.values)
              ChoiceChip(
                label: Text(r.label),
                selected: _rule == r,
                onSelected: (_) => setState(() => _rule = r),
              ),
          ],
        ),
        if ((_rule == ScheduleRule.trainingOnly ||
                _rule == ScheduleRule.restOnly) &&
            profile.trainingDays.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Configura tus días de entreno en tu perfil para que esto funcione.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Reveal(
          visible: _rule == ScheduleRule.weekdays,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WeekdaySelector(
              selected: _days,
              onChanged: (d) => setState(() => _days = d),
            ),
          ),
        ),
        const FieldLabel('Stock (opcional)'),
        TextField(
          controller: _stock,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Cuánto te queda',
            helperText:
                'Se descuenta en cada toma y te avisamos cuando quede poco',
            prefixIcon: Icon(Icons.inventory_2_outlined),
          ),
        ),
        AlarmSwitch(
          value: _alarm,
          onChanged: (v) => setState(() => _alarm = v),
        ),
        const FieldLabel('Nota'),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 6,
          maxLength: 5000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: medication
                ? 'Indicaciones del médico, con o sin comida...'
                : 'Marca, para qué lo tomas...',
            prefixIcon: const Icon(Icons.sticky_note_2_outlined),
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
