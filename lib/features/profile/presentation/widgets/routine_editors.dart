import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/module_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/widgets/adaptive_form.dart';
import '../../../../core/widgets/toast.dart';
import '../../data/places_client.dart';
import '../../domain/routine.dart';
import 'form_controls.dart';

// --- Training plan ---------------------------------------------------------------

/// Routine for each training day ("Lunes: Pecho").
class TrainingPlanEditor extends StatelessWidget {
  const TrainingPlanEditor({
    super.key,
    required this.days,
    required this.plan,
    required this.onChanged,
  });

  final List<int> days;
  final Map<int, String> plan;
  final ValueChanged<Map<int, String>> onChanged;

  Future<void> _pick(BuildContext context, int day) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _RoutineSheet(weekday: day, current: plan[day]),
    );
    if (picked == null) return;
    final next = {...plan};
    picked.trim().isEmpty ? next.remove(day) : next[day] = picked.trim();
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return Text(
        'Elige primero tus días de entreno.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }
    return Column(
      children: [
        for (final d in [...days]..sort())
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: CircleAvatar(child: Text(EsDate.weekdayShort[d - 1])),
              title: Text(
                EsDate.weekdays[d - 1][0].toUpperCase() +
                    EsDate.weekdays[d - 1].substring(1),
              ),
              subtitle: Text(plan[d] ?? 'Toca para elegir la rutina'),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _pick(context, d),
            ),
          ),
      ],
    );
  }
}

class _RoutineSheet extends StatefulWidget {
  const _RoutineSheet({required this.weekday, this.current});

  final int weekday;
  final String? current;

  @override
  State<_RoutineSheet> createState() => _RoutineSheetState();
}

class _RoutineSheetState extends State<_RoutineSheet> {
  late final _custom = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '¿Qué entrenas el ${EsDate.weekdays[widget.weekday - 1]}?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in suggestedRoutines)
                  ChoiceChip(
                    label: Text(r),
                    selected: widget.current == r,
                    onSelected: (_) => Navigator.pop(context, r),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _custom,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: InputDecoration(
                labelText: 'O escribe tu rutina',
                hintText: 'Ej.: Pierna + abdomen',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.check),
                  onPressed: () => Navigator.pop(context, _custom.text),
                ),
              ),
              onSubmitted: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Gym -----------------------------------------------------------------------

/// Shows the chosen gym and lets the user search it on Google Maps.
class GymPicker extends ConsumerWidget {
  const GymPicker({super.key, required this.gym, required this.onChanged});

  final GymPlace? gym;
  final ValueChanged<GymPlace?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = gym;
    Future<void> search() async {
      final picked = await showAdaptiveForm<GymPlace>(
        context,
        builder: (_) => PlaceSearch.gym(initial: g?.name),
      );
      if (picked != null) {
        onChanged(picked);
        ref.toast.success('Gimnasio: ${picked.name}');
      }
    }

    if (g == null) {
      return OutlinedButton.icon(
        onPressed: search,
        icon: const Icon(Icons.search),
        label: const Text('Buscar mi gimnasio'),
      );
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.location_on_outlined),
        title: Text(g.name),
        subtitle: g.address == null ? null : Text(g.address!),
        onTap: search,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Abrir en Google Maps',
              icon: const Icon(Icons.map_outlined),
              onPressed: () async {
                final ok = await launchUrl(
                  g.mapsUrl,
                  mode: LaunchMode.externalApplication,
                );
                if (!ok) ref.toast.error('No se pudo abrir Google Maps.');
              },
            ),
            IconButton(
              tooltip: 'Quitar',
              icon: const Icon(Icons.close),
              onPressed: () => onChanged(null),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search box over the Places API; also accepts a typed name.
/// Google Maps place search (Places API New), with a typed-name fallback
/// when no API key is configured.
class PlaceSearch extends ConsumerStatefulWidget {
  const PlaceSearch({
    super.key,
    this.initial,
    required this.title,
    required this.hintText,
    required this.resultIcon,
    this.includedType,
  });

  /// Gym search ("Smart Fit Providencia").
  const PlaceSearch.gym({super.key, this.initial})
    : title = 'Tu gimnasio',
      hintText = 'Ej.: Smart Fit Providencia',
      resultIcon = Icons.fitness_center,
      includedType = 'gym';

  /// School, university or institute search.
  const PlaceSearch.school({super.key, this.initial})
    : title = 'Institución',
      hintText = 'Ej.: INACAP Santiago Centro, Universidad de Chile',
      resultIcon = Icons.school_outlined,
      includedType = null;

  final String? initial;
  final String title;
  final String hintText;
  final IconData resultIcon;

  /// Google Maps place type to restrict to, if any.
  final String? includedType;

  @override
  ConsumerState<PlaceSearch> createState() => _PlaceSearchState();
}

class _PlaceSearchState extends ConsumerState<PlaceSearch> {
  late final _query = TextEditingController(text: widget.initial);
  Timer? _debounce;
  List<GymPlace> _results = const [];
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(value));
  }

  Future<void> _search(String value) async {
    final client = ref.read(placesClientProvider);
    if (!client.enabled) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await client.searchPlaces(
        value,
        includedType: widget.includedType,
      );
      if (!mounted || _query.text != value) return;
      setState(() => _results = results);
    } catch (e) {
      debugPrint('Place search failed: $e');
      if (mounted) {
        setState(() => _error = 'No pudimos buscar en Google Maps.');
        ref.toast.error('Búsqueda en Google Maps no disponible.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _useTyped() {
    final name = _query.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, GymPlace(name: name));
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(placesClientProvider).enabled;
    final typed = _query.text.trim();
    return FormScaffold(
      title: widget.title,
      saveLabel: 'Usar “${typed.isEmpty ? '…' : typed}”',
      onSave: typed.isEmpty ? null : _useTyped,
      children: [
        TextField(
          controller: _query,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Nombre y comuna',
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
          onChanged: (v) {
            setState(() {});
            _onChanged(v);
          },
          onSubmitted: _search,
        ),
        const SizedBox(height: 12),
        if (!enabled)
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Búsqueda con Google Maps sin configurar'),
              subtitle: const Text(
                'Escribe el nombre y guárdalo, o búscalo en Google Maps.',
              ),
              trailing: IconButton(
                tooltip: 'Buscar en Google Maps',
                icon: const Icon(Icons.open_in_new),
                onPressed: typed.isEmpty
                    ? null
                    : () => launchUrl(
                        GymPlace(name: typed).mapsUrl,
                        mode: LaunchMode.externalApplication,
                      ),
              ),
            ),
          ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        for (final g in _results)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: Icon(widget.resultIcon),
              title: Text(g.name),
              subtitle: g.address == null ? null : Text(g.address!),
              onTap: () => Navigator.pop(context, g),
            ),
          ),
        if (enabled && _results.isEmpty && typed.length >= 2 && !_loading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Sin resultados aún. Prueba con el nombre y la comuna.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

// --- Weekly slots (classes, work hours) ------------------------------------------

/// List of weekly time slots with add / edit / remove.
class WeeklySlotsEditor extends StatelessWidget {
  const WeeklySlotsEditor({
    super.key,
    required this.slots,
    required this.onChanged,
    required this.addLabel,
    this.labelHint,
    this.defaultStart = const TimeOfDay(hour: 9, minute: 0),
    this.defaultEnd = const TimeOfDay(hour: 18, minute: 0),
  });

  final List<WeeklySlot> slots;
  final ValueChanged<List<WeeklySlot>> onChanged;
  final String addLabel;

  /// When set, each slot asks for a label (e.g. the subject).
  final String? labelHint;
  final TimeOfDay defaultStart;
  final TimeOfDay defaultEnd;

  Future<void> _edit(BuildContext context, {int? index}) async {
    final current = index == null ? null : slots[index];
    final result = await showSlotForm(
      context,
      initial: current,
      labelHint: labelHint,
      defaultPlace: [
        for (final s in slots)
          if (s.place != null) s.place!,
      ].lastOrNull,
      defaultStart: defaultStart,
      defaultEnd: defaultEnd,
    );
    if (result == null) return;
    final next = [...slots];
    if (index != null) next.removeAt(index);
    next.addAll(result);
    onChanged(next..sort(WeeklySlot.compare));
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...slots]..sort(WeeklySlot.compare);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in sorted)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 3),
            child: ListTile(
              leading: CircleAvatar(
                child: Text(EsDate.weekdayShort[s.weekday - 1]),
              ),
              title: Text(
                labelHint == null
                    ? s.range
                    : (s.label?.isNotEmpty == true ? s.label! : 'Clase'),
              ),
              subtitle: labelHint == null
                  ? null
                  : Text([s.range, ?s.whereLabel].join(' · ')),
              onTap: () => _edit(context, index: slots.indexOf(s)),
              trailing: IconButton(
                tooltip: 'Quitar',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => onChanged([...slots]..remove(s)),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add),
            label: Text(addLabel),
          ),
        ),
      ],
    );
  }
}

/// Opens the form for a class ([labelHint] set) or a work slot. Returns one
/// slot per chosen day, or null when cancelled.
Future<List<WeeklySlot>?> showSlotForm(
  BuildContext context, {
  WeeklySlot? initial,
  String? labelHint,
  GymPlace? defaultPlace,
  TimeOfDay defaultStart = const TimeOfDay(hour: 9, minute: 0),
  TimeOfDay defaultEnd = const TimeOfDay(hour: 18, minute: 0),
}) => showAdaptiveForm<List<WeeklySlot>>(
  context,
  builder: (_) => _SlotForm(
    initial: initial,
    labelHint: labelHint,
    defaultPlace: defaultPlace,
    defaultStart: defaultStart,
    defaultEnd: defaultEnd,
  ),
);

class _SlotForm extends StatefulWidget {
  const _SlotForm({
    this.initial,
    this.labelHint,
    this.defaultPlace,
    required this.defaultStart,
    required this.defaultEnd,
  });

  final WeeklySlot? initial;
  final String? labelHint;

  /// Institution of the other classes, offered for new ones.
  final GymPlace? defaultPlace;
  final TimeOfDay defaultStart;
  final TimeOfDay defaultEnd;

  @override
  State<_SlotForm> createState() => _SlotFormState();
}

class _SlotFormState extends State<_SlotForm> {
  late List<int> _days = widget.initial == null
      ? const [1, 2, 3, 4, 5]
      : [widget.initial!.weekday];
  late TimeOfDay _start = widget.initial?.start ?? widget.defaultStart;
  late TimeOfDay _end = widget.initial?.end ?? widget.defaultEnd;
  late final _label = TextEditingController(text: widget.initial?.label);
  late final _room = TextEditingController(text: widget.initial?.room);
  late GymPlace? _place = widget.initial == null
      ? widget.defaultPlace
      : widget.initial!.place;

  @override
  void dispose() {
    _label.dispose();
    _room.dispose();
    super.dispose();
  }

  Future<void> _pickPlace() async {
    final picked = await showAdaptiveForm<GymPlace>(
      context,
      builder: (_) => PlaceSearch.school(initial: _place?.name),
    );
    if (picked != null && mounted) setState(() => _place = picked);
  }

  void _save() {
    if (_days.isEmpty) return;
    Navigator.pop(context, [
      for (final d in _days)
        WeeklySlot(
          weekday: d,
          start: _start,
          end: _end,
          label: _label.text.trim().isEmpty ? null : _label.text.trim(),
          room: _room.text.trim().isEmpty ? null : _room.text.trim(),
          place: _place,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FormScaffold(
      title: widget.labelHint == null ? 'Horario' : 'Clase',
      onSave: _days.isEmpty ? null : _save,
      children: [
        if (widget.labelHint != null)
          TextField(
            controller: _label,
            autofocus: widget.initial == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: widget.labelHint,
              prefixIcon: const Icon(Icons.menu_book_outlined),
            ),
          ),
        FieldLabel(
          widget.initial == null ? 'Días (puedes elegir varios)' : 'Día',
        ),
        WeekdaySelector(
          selected: _days,
          onChanged: (d) => setState(() => _days = d),
        ),
        const FieldLabel('Horario'),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TimeButton(
              value: _start,
              onChanged: (t) => setState(() => _start = t),
            ),
            const Text('a'),
            TimeButton(value: _end, onChanged: (t) => setState(() => _end = t)),
          ],
        ),
        if (widget.labelHint != null) ...[
          const FieldLabel('Dónde'),
          TextField(
            controller: _room,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Sala o ubicación (opcional)',
              hintText: 'Ej.: Sala 402, edificio B',
              prefixIcon: Icon(Icons.meeting_room_outlined),
            ),
          ),
          const SizedBox(height: 8),
          _PlaceField(
            place: _place,
            onPick: _pickPlace,
            onClear: () => setState(() => _place = null),
          ),
        ],
      ],
    );
  }
}

/// The class's institution, with search and "open in Maps".
class _PlaceField extends StatelessWidget {
  const _PlaceField({
    required this.place,
    required this.onPick,
    required this.onClear,
  });

  final GymPlace? place;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = place;
    if (p == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.school_outlined),
          label: const Text('Buscar institución en Google Maps'),
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.school_outlined),
        title: Text(p.name),
        subtitle: p.address == null ? null : Text(p.address!),
        onTap: onPick,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Abrir en Google Maps',
              icon: const Icon(Icons.map_outlined),
              onPressed: () =>
                  launchUrl(p.mapsUrl, mode: LaunchMode.externalApplication),
            ),
            IconButton(
              tooltip: 'Quitar',
              icon: const Icon(Icons.close),
              onPressed: onClear,
            ),
          ],
        ),
      ),
    );
  }
}

// --- Evaluations ---------------------------------------------------------------

/// Opens the add / edit form for an evaluation.
Future<SchoolEvaluation?> showEvaluationForm(
  BuildContext context, {
  SchoolEvaluation? initial,
  String? subject,
  List<String> subjects = const [],
}) => showAdaptiveForm<SchoolEvaluation>(
  context,
  builder: (_) =>
      _EvaluationForm(initial: initial, subject: subject, subjects: subjects),
);

/// Upcoming tests and assignments with date and optional time.
class EvaluationsEditor extends StatelessWidget {
  const EvaluationsEditor({
    super.key,
    required this.evaluations,
    required this.onChanged,
    this.subjects = const [],
  });

  final List<SchoolEvaluation> evaluations;
  final ValueChanged<List<SchoolEvaluation>> onChanged;

  /// Subjects of the class schedule, offered as quick picks.
  final List<String> subjects;

  Future<void> _edit(BuildContext context, {SchoolEvaluation? current}) async {
    final result = await showEvaluationForm(
      context,
      initial: current,
      subjects: subjects,
    );
    if (result == null) return;
    onChanged(
      [
        for (final e in evaluations)
          if (e.id != result.id) e,
        result,
      ]..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final upcoming = [
      for (final e in evaluations)
        if (!e.date.isBefore(today)) e,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in upcoming)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 3),
            child: ListTile(
              leading: EvaluationTypeBadge(type: e.type, done: e.done),
              title: Text(e.displayTitle),
              subtitle: Text(
                '${EsDate.relativeDay(e.date, now)}${e.time == null ? '' : ' · ${EsDate.time(e.time!)}'}',
              ),
              onTap: () => _edit(context, current: e),
              trailing: IconButton(
                tooltip: 'Quitar',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => onChanged([
                  for (final x in evaluations)
                    if (x.id != e.id) x,
                ]),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add),
            label: const Text('Agregar evaluación'),
          ),
        ),
      ],
    );
  }
}

/// Rounded tile with the icon of an evaluation type (exam, presentation...).
class EvaluationTypeBadge extends StatelessWidget {
  const EvaluationTypeBadge({
    super.key,
    required this.type,
    this.size = 40,
    this.done = false,
    this.color,
  });

  final EvaluationType type;
  final double size;
  final bool done;

  /// Accent; defaults to the events (amber / coral) module colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.moduleColor(ZynkModule.events).accent;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: done ? 0.45 : 1,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: Icon(
          done ? Icons.task_alt : type.icon,
          color: c,
          size: size * 0.55,
        ),
      ),
    );
  }
}

class _EvaluationForm extends ConsumerStatefulWidget {
  const _EvaluationForm({this.initial, this.subject, this.subjects = const []});

  final SchoolEvaluation? initial;
  final String? subject;
  final List<String> subjects;

  @override
  ConsumerState<_EvaluationForm> createState() => _EvaluationFormState();
}

class _EvaluationFormState extends ConsumerState<_EvaluationForm> {
  late final _title = TextEditingController(
    text: widget.initial?.title ?? EvaluationType.test.label,
  );
  late final _subject = TextEditingController(
    text: widget.initial?.subject ?? widget.subject,
  );
  late final _notes = TextEditingController(text: widget.initial?.notes);
  late DateTime? _date = widget.initial?.date;
  late TimeOfDay? _time = widget.initial?.time;
  late bool _done = widget.initial?.done ?? false;

  @override
  void dispose() {
    _title.dispose();
    _subject.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final date = _date;
    if (_title.text.trim().isEmpty || date == null) {
      ref.toast.error('Indica qué evaluación es y su fecha.');
      return;
    }
    Navigator.pop(
      context,
      SchoolEvaluation(
        id: widget.initial?.id ?? newUuid(),
        title: _title.text.trim(),
        subject: _subject.text.trim().isEmpty ? null : _subject.text.trim(),
        date: DateTime(date.year, date.month, date.day),
        time: _time,
        done: _done,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = EvaluationType.fromTitle(_title.text);
    final subjects = {
      for (final s in widget.subjects)
        if (s.trim().isNotEmpty) s.trim(),
    }.toList()..sort();
    return FormScaffold(
      title: widget.initial == null ? 'Nueva evaluación' : 'Editar evaluación',
      onSave: _save,
      children: [
        const FieldLabel('Tipo'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in EvaluationType.picks)
              ChoiceChip(
                avatar: Icon(t.icon, size: 18),
                label: Text(t.label),
                showCheckmark: false,
                selected: type == t,
                onSelected: (_) => setState(() => _title.text = t.label),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nombre',
            hintText: 'Ej.: Examen final, Entrega informe 2',
            prefixIcon: Icon(type.icon),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _subject,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Asignatura',
            prefixIcon: Icon(Icons.menu_book_outlined),
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (subjects.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in subjects)
                ChoiceChip(
                  label: Text(s),
                  selected: _subject.text.trim() == s,
                  onSelected: (_) => setState(() => _subject.text = s),
                ),
            ],
          ),
        ],
        const FieldLabel('Fecha y hora'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            DateButton(
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            TimeButton(
              value: _time,
              placeholder: 'Hora (opcional)',
              onChanged: (t) => setState(() => _time = t),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Te avisamos la noche anterior y el mismo día.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const FieldLabel('Notas'),
        TextField(
          controller: _notes,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Contenidos, sala, ponderación...',
            prefixIcon: Icon(Icons.sticky_note_2_outlined),
          ),
        ),
        if (widget.initial != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Lista / descartada'),
            subtitle: const Text('Ya no aparece en tus avisos'),
            value: _done,
            onChanged: (v) => setState(() => _done = v),
          ),
      ],
    );
  }
}
