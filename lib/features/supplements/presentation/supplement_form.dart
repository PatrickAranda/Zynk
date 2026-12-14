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
import '../../profile/domain/user_profile.dart';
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
  late final _amount = TextEditingController(
    text: _original == null ? '1' : _num(_original.amount),
  );
  late final _unit = TextEditingController(text: _original?.unit);
  late final _strength = TextEditingController(text: _original?.strength);
  late DateTime? _endsOn = _original?.endsOn;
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
    _strength.dispose();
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
      strength: _strength.text.trim().isEmpty ? null : _strength.text.trim(),
      endsOn: _endsOn,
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

  /// "Tomarás 2 cáps. (500 mg) con el desayuno (07:45), todos los días."
  String _summary(UserProfile profile) {
    final draft = Supplement(
      id: '',
      name: _name.text.trim(),
      amount: _parse(_amount),
      unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
      format: _format,
      strength: _strength.text.trim().isEmpty ? null : _strength.text.trim(),
    );
    final when = _routine
        ? '${_moment.label.toLowerCase()} (${EsDate.time(_moment.timeFor(profile))})'
        : _times.isEmpty
        ? 'sin hora definida'
        : 'a las ${_times.map(EsDate.time).join(', ')}';
    final days = switch (_rule) {
      ScheduleRule.weekdays =>
        _days.isEmpty
            ? 'elige los días'
            : 'los ${([..._days]..sort()).map((d) => EsDate.weekdayShort[d - 1]).join(', ')}',
      final r => r.label.toLowerCase(),
    };
    final until = _endsOn == null ? '' : ' hasta el ${EsDate.short(_endsOn!)}';
    return 'Tomarás ${draft.doseLabel} $when, $days$until.';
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
        const FieldLabel('Formato'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in DoseFormat.values)
              ChoiceChip(
                avatar: Icon(f.icon, size: 18),
                showCheckmark: false,
                label: Text(f.label),
                selected: _format == f,
                onSelected: (_) => setState(() {
                  final keepUnit =
                      _unit.text.trim().isNotEmpty &&
                      !_format.units.contains(_unit.text.trim());
                  _format = f;
                  if (!keepUnit) _unit.text = f.defaultUnit;
                }),
              ),
          ],
        ),
        const FieldLabel('Dosis por toma'),
        _DoseEditor(
          amount: _amount,
          unit: _unit,
          format: _format,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _strength,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: _format.countsUnits
                ? 'Contenido de cada ${_format.label.toLowerCase()} (opcional)'
                : 'Concentración o contenido (opcional)',
            hintText: switch (_format) {
              DoseFormat.powder => 'Ej.: 15 g por scoop',
              DoseFormat.liquid ||
              DoseFormat.drops ||
              DoseFormat.injection => 'Ej.: 100 mg/ml',
              _ => 'Ej.: 500 mg',
            },
            prefixIcon: const Icon(Icons.science_outlined),
          ),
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
        if (medication || _endsOn != null) ...[
          const FieldLabel('Duración del tratamiento'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DateButton(
                value: _endsOn,
                placeholder: 'Sin fecha de término',
                icon: Icons.event_available_outlined,
                onChanged: (d) => setState(() => _endsOn = d),
              ),
              if (_endsOn != null)
                TextButton(
                  onPressed: () => setState(() => _endsOn = null),
                  child: const Text('Quitar'),
                ),
            ],
          ),
          if (_endsOn != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Hasta el ${EsDate.short(_endsOn!)} inclusive; después deja de avisarte.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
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
        const SizedBox(height: 8),
        _Summary(text: _summary(profile)),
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

/// Amount with − / + buttons and the unit as quick picks (plus "otra").
class _DoseEditor extends StatefulWidget {
  const _DoseEditor({
    required this.amount,
    required this.unit,
    required this.format,
    required this.onChanged,
  });

  final TextEditingController amount;
  final TextEditingController unit;
  final DoseFormat format;
  final VoidCallback onChanged;

  @override
  State<_DoseEditor> createState() => _DoseEditorState();
}

class _DoseEditorState extends State<_DoseEditor> {
  late bool _custom =
      widget.unit.text.trim().isNotEmpty &&
      !widget.format.units.contains(widget.unit.text.trim());

  double get _value =>
      double.tryParse(widget.amount.text.trim().replaceAll(',', '.')) ?? 0;

  void _step(double delta) {
    final step = _value < 1 && delta.abs() == 1 ? delta / 2 : delta;
    final next = (_value + step).clamp(0.5, 9999.0);
    widget.amount.text = Supplement.formatAmount(next.toDouble());
    widget.onChanged();
  }

  void _pick(String u) {
    setState(() => _custom = false);
    widget.unit.text = u;
    widget.onChanged();
  }

  @override
  void didUpdateWidget(_DoseEditor old) {
    super.didUpdateWidget(old);
    if (old.format != widget.format &&
        widget.format.units.contains(widget.unit.text.trim())) {
      _custom = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.unit.text.trim();
    final units = widget.format.units;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Menos',
              onPressed: () => _step(-1),
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 96,
              child: TextField(
                controller: widget.amount,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => widget.onChanged(),
                decoration: const InputDecoration(labelText: 'Cantidad'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Más',
              onPressed: () => _step(1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final u in units)
              ChoiceChip(
                label: Text(u),
                selected:
                    !_custom &&
                    (current == u ||
                        (!units.contains(current) &&
                            u == widget.format.defaultUnit)),
                onSelected: (_) => _pick(u),
              ),
            ChoiceChip(
              label: const Text('Otra'),
              selected: _custom,
              onSelected: (_) {
                setState(() => _custom = true);
                if (units.contains(current)) widget.unit.clear();
                widget.onChanged();
              },
            ),
          ],
        ),
        if (_custom) ...[
          const SizedBox(height: 10),
          TextField(
            controller: widget.unit,
            autofocus: current.isEmpty,
            onChanged: (_) => widget.onChanged(),
            decoration: const InputDecoration(
              labelText: 'Unidad',
              hintText: 'Ej.: sobre, cucharada, puff',
            ),
          ),
        ],
      ],
    );
  }
}

/// Plain-language recap of what was entered.
class _Summary extends StatelessWidget {
  const _Summary({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.moduleColor(ZynkModule.supplements);
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.container,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_outlined, color: colors.onContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
