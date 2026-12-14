import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/module_colors.dart';
import '../../../core/adaptive/dashboard_rules.dart';
import '../../../core/agenda/agenda_providers.dart';
import '../../../core/agenda/daily_agenda.dart';
import '../../../core/attachments/item_style.dart';
import '../../../core/widgets/adaptive_form.dart';
import '../../../core/widgets/toast.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/adaptive_shell.dart';
import '../../../core/widgets/entrance.dart';
import '../../calendar/domain/external_event.dart';
import '../../calendar/presentation/calendar_sync_controller.dart';
import '../../calendar/presentation/zynk_calendar_items.dart';
import '../../events/data/events_controller.dart';
import '../../events/presentation/event_form.dart';
import '../../events/presentation/events_screen.dart';
import '../../profile/domain/routine.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../profile/presentation/widgets/temp_mode_selector.dart';
import '../../supplements/presentation/supplement_form.dart';
import '../../tasks/presentation/task_form.dart';
import 'widgets/dashboard_card.dart';

/// "Hoy": adaptive summary of the day, ordered by the user's profile.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  late DateTime _now = DateTime.now();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Keeps the greeting, progress and card order current.
    _ticker = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => _now = DateTime.now()),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileControllerProvider);
    final profile = state.profile;
    final sections = dashboardSections(profile, _now);
    final name = profile.firstName ?? state.displayName.split(' ').first;
    final greeting = name.isEmpty
        ? greetingFor(_now)
        : '${greetingFor(_now)}, $name';
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final cards = [
      for (final s in sections)
        switch (s) {
          DashboardSection.agenda => _AgendaCard(now: _now),
          DashboardSection.tasks => _TasksCard(profile: profile, now: _now),
          DashboardSection.supplements => _SupplementsCard(now: _now),
          DashboardSection.training => _TrainingCard(
            profile: profile,
            now: _now,
          ),
          DashboardSection.studies => _StudiesCard(profile: profile, now: _now),
        },
    ];

    return Scaffold(
      body: SafeArea(
        // The floating nav bar overlaps the bottom; the list pads for it.
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Breakpoints.expanded;
            return RefreshIndicator(
              onRefresh: () {
                ref.invalidate(phoneMirrorSyncProvider);
                return ref.refresh(upcomingExternalEventsProvider.future);
              },
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  wide ? 32 : 16,
                  16,
                  wide ? 32 : 16,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  Entrance(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                EsDate.weekdayLong(_now),
                                style: textTheme.labelLarge?.copyWith(
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                greeting,
                                style: wide
                                    ? textTheme.displaySmall
                                    : textTheme.headlineMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Entrance(index: 1, child: TempModeSelector()),
                  const SizedBox(height: 16),
                  Entrance(
                    index: 2,
                    child: _DayHero(profile: profile, now: _now),
                  ),
                  _CountdownStrip(now: _now),
                  const SizedBox(height: 16),
                  Entrance(index: 3, child: _QuickAdd(now: _now)),
                  const SizedBox(height: 16),
                  Entrance(index: 4, child: _ChecklistCard(now: _now)),
                  const SizedBox(height: 16),
                  _CardGrid(columns: wide ? 2 : 1, children: cards),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, c) in children.indexed)
              SizedBox(
                width: width,
                child: Entrance(index: 3 + i, child: c),
              ),
          ],
        );
      },
    );
  }
}

/// Gradient card with the kind of day and how much of it is left.
class _DayHero extends StatelessWidget {
  const _DayHero({required this.profile, required this.now});

  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mode = profile.activeTempMode;
    final weekend = now.weekday >= 6;

    final (IconData icon, String title) = switch (mode) {
      TempMode.restDay => (Icons.weekend_outlined, 'Día de descanso'),
      TempMode.focus => (Icons.center_focus_strong, 'Modo enfoque activo'),
      TempMode.travel => (Icons.luggage_outlined, 'Estás de viaje'),
      null when profile.isTrainingDay(now) => (
        Icons.fitness_center,
        'Hoy toca entrenar',
      ),
      null when weekend => (Icons.wb_sunny_outlined, 'Fin de semana'),
      null => (
        Icons.bolt_outlined,
        switch (profile.occupation) {
          Occupation.student => 'Día de estudio',
          Occupation.worker || Occupation.studentWorker => 'Día de trabajo',
          _ => 'Tu día',
        },
      ),
    };

    final progress = dayProgress(profile.wakeTime, profile.sleepTime, now);
    final sleep = profile.sleepTime;
    var minutesLeft =
        sleep.hour * 60 + sleep.minute - (now.hour * 60 + now.minute);
    if (minutesLeft < 0) minutesLeft += 24 * 60;
    final wake = profile.wakeTime;
    final nowMinutes = now.hour * 60 + now.minute;
    final beforeWake =
        progress == 0 && nowMinutes < wake.hour * 60 + wake.minute;
    final left = beforeWake
        ? 'Tu día empieza a las ${EsDate.time(wake)}'
        : progress >= 1
        ? 'Hora de descansar'
        : 'Quedan ${minutesLeft ~/ 60} h ${minutesLeft % 60} min hasta las '
              '${EsDate.time(sleep)}';

    final onHero = scheme.onPrimary;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, scheme.tertiary, 0.8)!,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: onHero.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: onHero),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, ?current],
                  ),
                  child: Text(
                    title,
                    key: ValueKey(title),
                    style: theme.textTheme.titleLarge?.copyWith(color: onHero),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: onHero,
                backgroundColor: onHero.withValues(alpha: 0.2),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            left,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: onHero.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _AgendaCard extends ConsumerWidget {
  const _AgendaCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(calendarSyncProvider);
    final events = ref.watch(upcomingExternalEventsProvider);
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final day = DateTime(now.year, now.month, now.day);
    // Classes and evaluations show up even without a connected calendar.
    final school = schoolCalendarItems(
      profile,
      DateTimeRange(start: day, end: day.add(const Duration(days: 1))),
      respectTempMode: true,
    );
    final today = [
      for (final e in events.value ?? const <ExternalEvent>[])
        if (e.occursOn(now)) e,
      ...school,
    ]..sort(_byStart);

    Widget body;
    if (!sync.anyConnected && today.isEmpty) {
      body = DashboardEmpty(
        text: 'Conecta tu calendario para ver aquí tus citas de hoy.',
        action: 'Conectar',
        onAction: () => context.push(Routes.settings),
      );
    } else if (sync.anyConnected && events.isLoading && !events.hasValue) {
      body = const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(),
      );
    } else if (today.isEmpty) {
      body = const DashboardEmpty(text: 'Nada agendado para hoy.');
    } else {
      body = Column(
        children: [for (final e in today.take(5)) EventRow(event: e)],
      );
    }

    return DashboardCard(
      module: ZynkModule.calendar,
      icon: Icons.event_note_outlined,
      title: 'Agenda de hoy',
      badge: today.isEmpty ? null : '${today.length}',
      onTap: () => context.go(Routes.calendar),
      child: body,
    );
  }
}

/// All-day items first, then by start time.
int _byStart(ExternalEvent a, ExternalEvent b) {
  if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
  return a.start.compareTo(b.start);
}

/// Students: today's classes and the evaluations coming up.
class _StudiesCard extends StatelessWidget {
  const _StudiesCard({required this.profile, required this.now});

  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final day = DateTime(now.year, now.month, now.day);
    final mode = profile.activeTempMode;
    final offRoutine = mode == TempMode.restDay || mode == TempMode.travel;
    final classes = [
      for (final e in schoolCalendarItems(
        profile,
        DateTimeRange(start: day, end: day.add(const Duration(days: 1))),
        respectTempMode: true,
      ))
        if (e.id.startsWith('zynk:class:')) e,
    ];
    final evaluations = profile.upcomingEvaluations(now);
    final textTheme = Theme.of(context).textTheme;

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Text(text, style: textTheme.labelLarge),
    );

    final empty = classes.isEmpty && evaluations.isEmpty;
    return DashboardCard(
      module: ZynkModule.tasks,
      icon: Icons.school_outlined,
      title: 'Estudios',
      badge: evaluations.isEmpty ? null : '${evaluations.length}',
      onTap: () => context.go(Routes.calendar),
      child: empty
          ? DashboardEmpty(
              text: profile.studies && profile.classSchedule.isEmpty
                  ? 'Carga tu horario de clases y tus evaluaciones para verlas aquí y en el calendario.'
                  : offRoutine && profile.classesOn(now).isNotEmpty
                  ? 'Hoy no hay clases en tu agenda por el modo activo, y no tienes evaluaciones próximas.'
                  : 'Hoy no tienes clases ni evaluaciones próximas.',
              action: profile.classSchedule.isEmpty ? 'Ir a mi perfil' : null,
              onAction: () => context.go(Routes.profile),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (classes.isNotEmpty) ...[
                  label('Clases de hoy'),
                  for (final c in classes) EventRow(event: c),
                ],
                if (evaluations.isNotEmpty) ...[
                  if (classes.isNotEmpty) const SizedBox(height: 8),
                  label('Próximas evaluaciones'),
                  for (final e in evaluations.take(4))
                    _EvaluationRow(evaluation: e, now: now),
                ],
              ],
            ),
    );
  }
}

/// One upcoming evaluation: date, title and "en 3 días".
class _EvaluationRow extends StatelessWidget {
  const _EvaluationRow({required this.evaluation, required this.now});

  final SchoolEvaluation evaluation;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.events);
    final e = evaluation;
    final when = [
      EsDate.short(e.date),
      if (e.time != null) EsDate.time(e.time!),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(Icons.quiz_outlined, color: colors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.displayTitle,
                  style: theme.textTheme.bodyLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  when,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: colors.container,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              countdownLabel(e.date, now),
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TasksCard extends ConsumerWidget {
  const _TasksCard({required this.profile, required this.now});

  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime(now.year, now.month, now.day);
    final tasks = [
      for (final e in ref.watch(agendaForDayProvider(today)))
        if (e.kind == AgendaKind.task) e,
    ];
    final pending = tasks.where((t) => !t.done).toList();
    return DashboardCard(
      module: ZynkModule.tasks,
      icon: Icons.task_alt,
      title: 'Tareas',
      badge: pending.isEmpty ? null : '${pending.length}',
      onTap: () => context.go(Routes.tasks),
      child: tasks.isEmpty
          ? DashboardEmpty(
              text: profile.activeTempMode == TempMode.focus
                  ? 'Modo enfoque: solo lo importante aparecerá aquí.'
                  : 'Nada para hoy. Agrega tus ${profile.taskKinds.map((k) => k.label.toLowerCase()).join(', ')}.',
              action: 'Nueva tarea',
              onAction: () => showTaskForm(context, initialDay: now),
            )
          : Column(
              children: [
                for (final e in pending.take(4)) AgendaCheckRow(entry: e),
                if (pending.isEmpty)
                  const DashboardEmpty(
                    text: '¡Todas las tareas de hoy listas!',
                  ),
              ],
            ),
    );
  }
}

class _SupplementsCard extends ConsumerWidget {
  const _SupplementsCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime(now.year, now.month, now.day);
    final doses = [
      for (final e in ref.watch(agendaForDayProvider(today)))
        if (e.kind == AgendaKind.supplement) e,
    ];
    final taken = doses.where((d) => d.done).length;
    return DashboardCard(
      module: ZynkModule.supplements,
      icon: Icons.medication_outlined,
      title: 'Suplementos',
      badge: doses.isEmpty ? null : '$taken/${doses.length}',
      onTap: () => context.go(Routes.supplements),
      child: doses.isEmpty
          ? DashboardEmpty(
              text: 'Registra tus suplementos o medicamentos para recibir avisos en el momento justo.',
              action: 'Agregar',
              onAction: () => showSupplementForm(context),
            )
          : Column(
              children: [
                for (final d in doses.where((d) => !d.done).take(4))
                  AgendaCheckRow(entry: d),
                if (taken == doses.length)
                  const DashboardEmpty(
                    text: 'Todas las tomas de hoy registradas.',
                  ),
              ],
            ),
    );
  }
}

class _TrainingCard extends ConsumerWidget {
  const _TrainingCard({required this.profile, required this.now});

  final UserProfile profile;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = profile.trainingMessage(now) ?? 'Hoy toca entrenar';
    final gym = profile.gym;
    final time = profile.trainingTime;
    return DashboardCard(
      module: ZynkModule.today,
      icon: Icons.fitness_center,
      title: 'Entrenamiento',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (time != null)
                Chip(
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(EsDate.time(time)),
                ),
              for (final s in profile.sports)
                Chip(
                  avatar: const Icon(Icons.sports, size: 18),
                  label: Text(s),
                ),
              if (gym != null)
                ActionChip(
                  avatar: const Icon(Icons.map_outlined, size: 18),
                  label: Text(gym.name),
                  tooltip: 'Abrir en Google Maps',
                  onPressed: () async {
                    final ok = await launchUrl(
                      gym.mapsUrl,
                      mode: LaunchMode.externalApplication,
                    );
                    if (!ok) ref.toast.error('No se pudo abrir Google Maps.');
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Today's checklist: everything due today in time order, tickable.
class _ChecklistCard extends ConsumerWidget {
  const _ChecklistCard({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime(now.year, now.month, now.day);
    final agenda = ref.watch(agendaForDayProvider(today));
    final done = agenda.where((e) => e.done).length;
    return DashboardCard(
      module: ZynkModule.today,
      icon: Icons.checklist,
      title: 'Checklist de hoy',
      badge: agenda.isEmpty ? null : '$done/${agenda.length}',
      child: agenda.isEmpty
          ? const DashboardEmpty(
              text: 'Tu día está libre. Agrega una tarea, un evento o un suplemento con los botones de arriba.',
            )
          : Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: agenda.isEmpty ? 0 : done / agenda.length,
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 8),
                for (final e in agenda) AgendaCheckRow(entry: e),
              ],
            ),
    );
  }
}

/// One agenda line with a checkbox for tasks and doses.
class AgendaCheckRow extends ConsumerWidget {
  const AgendaCheckRow({super.key, required this.entry});

  final AgendaEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final e = entry;
    final module = switch (e.kind) {
      AgendaKind.task => ZynkModule.tasks,
      AgendaKind.supplement => ZynkModule.supplements,
      AgendaKind.event || AgendaKind.evaluation => ZynkModule.events,
      _ => ZynkModule.today,
    };
    final color = context.moduleColor(module).accent;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: e.checkable
          ? () => ref.read(agendaActionsProvider).setDone(e, !e.done)
          : switch (e.kind) {
              AgendaKind.event => () => showAdaptiveForm<void>(
                context,
                builder: (_) => EventDetail(eventId: e.event!.id),
              ),
              _ => null,
            },
      leading: e.checkable
          ? Checkbox(
              value: e.done,
              shape: const CircleBorder(),
              activeColor: color,
              onChanged: (v) =>
                  ref.read(agendaActionsProvider).setDone(e, v ?? false),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ItemBadge(
                look: e.look,
                fallbackIcon: agendaIcon(e.kind),
                fallbackColor: color,
                size: 32,
                done: e.done,
              ),
            ),
      title: Text(
        e.title,
        style: theme.textTheme.bodyLarge?.copyWith(
          decoration: e.done && e.checkable ? TextDecoration.lineThrough : null,
          color: e.done ? theme.colorScheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: e.subtitle == null || e.subtitle!.isEmpty
          ? null
          : Text(
              e.subtitle!,
              style: TextStyle(
                color: e.overdue ? theme.colorScheme.error : null,
              ),
            ),
      trailing: Text(
        e.time == null ? '' : EsDate.clock(e.time!),
        style: theme.textTheme.labelLarge?.copyWith(color: color),
      ),
    );
  }
}

/// Quick add buttons for the three kinds of items.
class _QuickAdd extends StatelessWidget {
  const _QuickAdd({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    Widget button(
      ZynkModule m,
      IconData icon,
      String label,
      VoidCallback onTap,
    ) {
      final c = context.moduleColor(m);
      return FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
          backgroundColor: c.container,
          foregroundColor: c.onContainer,
        ),
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        button(
          ZynkModule.tasks,
          Icons.add_task,
          'Tarea',
          () => showTaskForm(context, initialDay: now),
        ),
        button(
          ZynkModule.events,
          Icons.event_available_outlined,
          'Evento',
          () => showEventForm(context, initialDay: now),
        ),
        button(
          ZynkModule.supplements,
          Icons.medication_outlined,
          'Suplemento',
          () => showSupplementForm(context),
        ),
      ],
    );
  }
}

/// Events with a countdown, soonest first.
class _CountdownStrip extends ConsumerWidget {
  const _CountdownStrip({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = [
      for (final e in ref.watch(eventsProvider))
        if (e.countdown && !e.effectiveEnd.isBefore(now)) e,
    ];
    if (events.isEmpty) return const SizedBox.shrink();
    final colors = context.moduleColor(ZynkModule.events);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in events.take(4))
            ActionChip(
              backgroundColor: colors.container,
              avatar: Icon(Icons.hourglass_bottom, color: colors.onContainer),
              label: Text('${e.title} ${countdownLabel(e.start, now)}'),
              onPressed: () => showAdaptiveForm<void>(
                context,
                builder: (_) => EventDetail(eventId: e.id),
              ),
            ),
        ],
      ),
    );
  }
}
