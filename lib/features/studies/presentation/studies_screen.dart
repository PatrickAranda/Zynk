import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/module_colors.dart';
import '../../../core/agenda/agenda_providers.dart';
import '../../../core/agenda/daily_agenda.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/adaptive_shell.dart';
import '../../../core/widgets/entrance.dart';
import '../../../core/widgets/toast.dart';
import '../../dashboard/presentation/widgets/agenda_rows.dart';
import '../../events/presentation/events_screen.dart' show countdownLabel;
import '../../profile/domain/routine.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../profile/presentation/widgets/routine_editors.dart';
import '../data/studies_actions.dart';

/// "Estudios": today's classes with attendance, streaks, evaluations
/// (upcoming and done) and the weekly class schedule.
class StudiesScreen extends ConsumerWidget {
  const StudiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );

    if (!profile.studies) {
      return ModuleScaffold(
        title: 'Estudios',
        module: ZynkModule.tasks,
        addLabel: 'Evaluación',
        onAdd: () => addEvaluation(context, ref),
        body: EmptyModule(
          module: ZynkModule.tasks,
          icon: Icons.school_outlined,
          title: 'Tus estudios',
          text: 'Activa esta sección para cargar tu horario de clases, marcar tu asistencia y no olvidar ninguna evaluación.',
          actionLabel: 'Estoy estudiando',
          onAction: () => ref.read(studiesActionsProvider).enableStudies(),
        ),
      );
    }

    return ModuleScaffold(
      title: 'Estudios',
      module: ZynkModule.tasks,
      addLabel: 'Evaluación',
      onAdd: () => addEvaluation(context, ref),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= Breakpoints.expanded;
          final left = [
            _TodayClasses(profile: profile),
            const SizedBox(height: 16),
            _EvaluationsSection(profile: profile),
          ];
          final right = [_ScheduleSection(profile: profile)];
          if (wide) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, w) in left.indexed)
                          Entrance(index: i, child: w),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, w) in right.indexed)
                          Entrance(index: 1 + i, child: w),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
            children: [
              for (final (i, w) in [
                ...left,
                const SizedBox(height: 16),
                ...right,
              ].indexed)
                Entrance(index: i, child: w),
            ],
          );
        },
      ),
    );
  }
}

/// Opens the evaluation form and saves the result.
Future<void> addEvaluation(
  BuildContext context,
  WidgetRef ref, {
  SchoolEvaluation? initial,
}) async {
  final profile = ref.read(profileControllerProvider).profile;
  final result = await showEvaluationForm(
    context,
    initial: initial,
    subjects: [for (final c in profile.classSchedule) ?c.label],
  );
  if (result == null) return;
  await ref.read(studiesActionsProvider).saveEvaluation(result);
  ref.toast.success(
    initial == null ? '${result.displayTitle} agregada' : 'Evaluación guardada',
  );
}

/// Today's classes with "asistí / no asistí" and the streaks.
class _TodayClasses extends ConsumerWidget {
  const _TodayClasses({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entries = [
      for (final e in ref.watch(agendaForDayProvider(today)))
        if (e.kind == AgendaKind.classSlot ||
            e.kind == AgendaKind.training ||
            e.kind == AgendaKind.evaluation)
          e,
    ];
    final theme = Theme.of(context);
    final paused = profile.isPaused(RoutineKind.classes);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hoy, ${EsDate.short(now)}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const StreakChips(alwaysShow: true),
            if (paused)
              const _Hint(
                icon: Icons.pause_circle_outline,
                text: 'Tus clases están en pausa. Retómalas en Ajustes → Rutinas diarias.',
              )
            else if (entries.isEmpty)
              const _Hint(
                icon: Icons.free_breakfast_outlined,
                text: 'Hoy no tienes clases ni evaluaciones.',
              )
            else
              for (final e in entries) AgendaCheckRow(entry: e),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _EvalFilter { upcoming, done }

/// Upcoming evaluations, and the ones already done or past.
class _EvaluationsSection extends ConsumerStatefulWidget {
  const _EvaluationsSection({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_EvaluationsSection> createState() =>
      _EvaluationsSectionState();
}

class _EvaluationsSectionState extends ConsumerState<_EvaluationsSection> {
  var _filter = _EvalFilter.upcoming;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final all = widget.profile.evaluations;
    final upcoming = [
      for (final e in all)
        if (!e.done && !e.date.isBefore(today)) e,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final past = [
      for (final e in all)
        if (e.done || e.date.isBefore(today)) e,
    ]..sort((a, b) => b.startsAt.compareTo(a.startsAt));
    final shown = _filter == _EvalFilter.upcoming ? upcoming : past;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionHeader(title: 'Evaluaciones')),
            TextButton.icon(
              onPressed: () => addEvaluation(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Agregar'),
            ),
          ],
        ),
        SegmentedButton<_EvalFilter>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: _EvalFilter.upcoming,
              label: Text('Próximas (${upcoming.length})'),
            ),
            ButtonSegment(
              value: _EvalFilter.done,
              label: Text('Hechas (${past.length})'),
            ),
          ],
          selected: {_filter},
          onSelectionChanged: (s) => setState(() => _filter = s.first),
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          _Hint(
            icon: Icons.celebration_outlined,
            text: _filter == _EvalFilter.upcoming
                ? 'Sin evaluaciones pendientes. Agrega pruebas, entregas o presentaciones para recibir avisos.'
                : 'Aquí verás las evaluaciones que ya pasaron o marcaste como listas.',
          )
        else
          for (final e in shown) EvaluationCard(evaluation: e, now: now),
      ],
    );
  }
}

/// One evaluation: type icon, title, date, countdown and a check to mark
/// it done. Tap to edit, menu to delete.
class EvaluationCard extends ConsumerWidget {
  const EvaluationCard({
    super.key,
    required this.evaluation,
    required this.now,
  });

  final SchoolEvaluation evaluation;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.events);
    final e = evaluation;
    final today = DateTime(now.year, now.month, now.day);
    final past = e.date.isBefore(today);
    final days = e.date.difference(today).inDays;
    final soon = !e.done && !past && days <= 3;
    final when = [
      EsDate.relativeDay(e.date, now),
      if (e.time != null) EsDate.time(e.time!),
    ].join(' · ');
    final actions = ref.read(studiesActionsProvider);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => addEvaluation(context, ref, initial: e),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              EvaluationTypeBadge(type: e.type, done: e.done || past),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        decoration: e.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (e.subject != null && e.subject!.trim().isNotEmpty)
                      Text(
                        e.subject!,
                        style: theme.textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        when,
                        if (e.notes?.trim().isNotEmpty == true) e.notes!.trim(),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (!e.done && !past)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: soon
                        ? colors.container
                        : theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    countdownLabel(e.date, now),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: soon ? colors.onContainer : null,
                    ),
                  ),
                ),
              Checkbox(
                value: e.done,
                shape: const CircleBorder(),
                activeColor: colors.accent,
                onChanged: (v) => actions.setEvaluationDone(e, v ?? false),
              ),
              PopupMenuButton<String>(
                tooltip: 'Opciones',
                onSelected: (v) async {
                  if (v == 'delete') {
                    await actions.deleteEvaluation(e);
                    ref.toast.success(
                      'Evaluación eliminada',
                      actionLabel: 'Deshacer',
                      onAction: () => actions.saveEvaluation(e),
                    );
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The weekly class schedule grouped by day, with add / edit / delete.
class _ScheduleSection extends ConsumerWidget {
  const _ScheduleSection({required this.profile});

  final UserProfile profile;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    WeeklySlot? slot,
    int? weekday,
  }) async {
    final result = await showSlotForm(
      context,
      initial:
          slot ??
          (weekday == null
              ? null
              : WeeklySlot(
                  weekday: weekday,
                  start: const TimeOfDay(hour: 8, minute: 30),
                  end: const TimeOfDay(hour: 10, minute: 0),
                  place: [for (final c in profile.classSchedule) ?c.place]
                      .lastOrNull,
                )),
      labelHint: 'Asignatura',
      defaultPlace: [for (final c in profile.classSchedule) ?c.place]
          .lastOrNull,
      defaultStart: const TimeOfDay(hour: 8, minute: 30),
      defaultEnd: const TimeOfDay(hour: 10, minute: 0),
    );
    if (result == null) return;
    await ref.read(studiesActionsProvider).saveClasses(slot, result);
    ref.toast.success(slot == null ? 'Clase agregada' : 'Horario actualizado');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final today = DateTime.now().weekday;
    final byDay = <int, List<WeeklySlot>>{};
    for (final c in [...profile.classSchedule]..sort(WeeklySlot.compare)) {
      byDay.putIfAbsent(c.weekday, () => []).add(c);
    }
    final colors = context.moduleColor(ZynkModule.tasks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionHeader(title: 'Horario de clases')),
            TextButton.icon(
              onPressed: () => _edit(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Clase'),
            ),
          ],
        ),
        if (byDay.isEmpty)
          const _Hint(
            icon: Icons.calendar_view_week_outlined,
            text: 'Agrega tus clases: asignatura, días, horario y sala. Las verás en Hoy, en el calendario y te avisamos 15 minutos antes.',
          ),
        for (final day in byDay.keys.toList()..sort())
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        EsDate.weekdays[day - 1],
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: day == today ? colors.accent : null,
                        ),
                      ),
                      if (day == today) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.container,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'hoy',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onContainer,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      IconButton(
                        tooltip:
                            'Agregar clase el ${EsDate.weekdays[day - 1].toLowerCase()}',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add),
                        onPressed: () => _edit(context, ref, weekday: day),
                      ),
                    ],
                  ),
                  for (final c in byDay[day]!)
                    _ClassRow(
                      slot: c,
                      onTap: () => _edit(context, ref, slot: c),
                      onDelete: () async {
                        final actions = ref.read(studiesActionsProvider);
                        await actions.deleteClass(c);
                        ref.toast.success(
                          'Clase eliminada',
                          actionLabel: 'Deshacer',
                          onAction: () => actions.saveClasses(null, [c]),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.slot,
    required this.onTap,
    required this.onDelete,
  });

  final WeeklySlot slot;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.tasks);
    final subject = slot.label?.trim();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              child: Text(slot.range, style: theme.textTheme.labelLarge),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject == null || subject.isEmpty ? 'Clase' : subject,
                    style: theme.textTheme.bodyLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (slot.whereLabel != null)
                    Text(
                      slot.whereLabel!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Quitar',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
