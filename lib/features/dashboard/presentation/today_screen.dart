import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/module_colors.dart';
import '../../../core/adaptive/dashboard_rules.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/adaptive_shell.dart';
import '../../../core/widgets/entrance.dart';
import '../../calendar/domain/external_event.dart';
import '../../calendar/presentation/calendar_sync_controller.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import '../../profile/presentation/widgets/profile_avatar_button.dart';
import '../../profile/presentation/widgets/temp_mode_selector.dart';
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
          DashboardSection.tasks => _TasksCard(profile: profile),
          DashboardSection.supplements => const _SupplementsCard(),
          DashboardSection.training => _TrainingCard(profile: profile),
        },
    ];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Breakpoints.expanded;
            final compact = constraints.maxWidth < Breakpoints.compact;
            return RefreshIndicator(
              onRefresh: () =>
                  ref.refresh(upcomingExternalEventsProvider.future),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  wide ? 32 : 16,
                  16,
                  wide ? 32 : 16,
                  32,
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
                        if (compact) const ProfileAvatarButton(radius: 22),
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
    final today = [
      for (final e in events.value ?? const <ExternalEvent>[])
        if (e.occursOn(now)) e,
    ];

    Widget body;
    if (!sync.anyConnected) {
      body = DashboardEmpty(
        text: 'Conecta tu calendario para ver aquí tus citas de hoy.',
        action: 'Conectar',
        onAction: () => context.push(Routes.settings),
      );
    } else if (events.isLoading && !events.hasValue) {
      body = const Padding(
        padding: EdgeInsets.all(12),
        child: LinearProgressIndicator(),
      );
    } else if (today.isEmpty) {
      body = const DashboardEmpty(text: 'Nada agendado para hoy.');
    } else {
      body = Column(
        children: [for (final e in today.take(4)) EventRow(event: e)],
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

class _TasksCard extends StatelessWidget {
  const _TasksCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      module: ZynkModule.tasks,
      icon: Icons.task_alt,
      title: 'Tareas',
      onTap: () => context.go(Routes.tasks),
      child: DashboardEmpty(
        text: profile.activeTempMode == TempMode.focus
            ? 'Modo enfoque: solo lo importante aparecerá aquí.'
            : 'Aún no tienes tareas. Tus ${profile.taskKinds.map((k) => k.label.toLowerCase()).join(', ')} aparecerán aquí.',
      ),
    );
  }
}

class _SupplementsCard extends StatelessWidget {
  const _SupplementsCard();

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      module: ZynkModule.supplements,
      icon: Icons.medication_outlined,
      title: 'Suplementos',
      onTap: () => context.go(Routes.supplements),
      child: const DashboardEmpty(
        text:
            'Registra tus suplementos para recibir avisos en el momento justo.',
      ),
    );
  }
}

class _TrainingCard extends StatelessWidget {
  const _TrainingCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final sports = profile.sports;
    return DashboardCard(
      module: ZynkModule.today,
      icon: Icons.fitness_center,
      title: 'Entrenamiento',
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: sports.isEmpty
            ? const DashboardEmpty(text: 'Hoy es uno de tus días de entreno.')
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in sports)
                    Chip(
                      avatar: const Icon(Icons.sports, size: 18),
                      label: Text(s),
                    ),
                ],
              ),
      ),
    );
  }
}
