import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../calendar/presentation/widgets/calendar_connect_card.dart';
import '../../../settings/presentation/widgets/appearance_pickers.dart';
import '../../domain/user_profile.dart';
import '../profile_controller.dart';
import '../widgets/avatar_picker.dart';
import '../widgets/birth_date_field.dart';
import '../widgets/form_controls.dart';
import '../widgets/routine_editors.dart';
import 'onboarding_controller.dart';

/// Body of one onboarding step.
class OnboardingStepView extends ConsumerWidget {
  const OnboardingStepView({super.key, required this.step});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answers = ref.watch(
      onboardingControllerProvider.select((s) => s.answers),
    );
    final edit = ref.read(onboardingControllerProvider.notifier).edit;

    final (title, subtitle, children) = switch (step) {
      OnboardingStep.about => (
        'Hola${answers.firstName == null ? '' : ', ${answers.firstName}'}',
        'Cuéntanos un poco de ti para que Zynk se adapte a tu día.',
        _aboutStep(context, ref, answers, edit),
      ),
      OnboardingStep.week => (
        '¿Cómo es tu semana?',
        'Así ordenamos tu día y elegimos cuándo avisarte.',
        _weekStep(answers, edit),
      ),
      OnboardingStep.activity => (
        'Actividad y bienestar',
        'Activamos el seguimiento de entrenos y suplementos solo si lo usas.',
        _activityStep(context, answers, edit),
      ),
      OnboardingStep.rhythm => (
        'Tu ritmo diario',
        'Los recordatorios respetan tus horas de sueño.',
        _rhythmStep(answers, edit),
      ),
      OnboardingStep.organize => (
        '¿Qué quieres organizar?',
        'Elige los tipos de tareas y fechas que más usas.',
        _organizeStep(answers, edit),
      ),
      OnboardingStep.reminders => (
        'Recordatorios',
        'Decide cuánto quieres que Zynk te avise.',
        _remindersStep(context, answers, edit),
      ),
      OnboardingStep.look => (
        'Hazla tuya',
        'Elige tema y color. Puedes cambiarlos cuando quieras en Ajustes.',
        _lookStep(context),
      ),
      OnboardingStep.ready => (
        'Todo listo${answers.firstName == null ? '' : ', ${answers.firstName}'}',
        'Esto es lo que Zynk sabe de tu rutina.',
        _readyStep(context, answers),
      ),
    };

    final textTheme = Theme.of(context).textTheme;
    final items = <Widget>[
      Text(title, style: textTheme.headlineMedium),
      const SizedBox(height: 8),
      Text(
        subtitle,
        style: textTheme.bodyLarge?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 28),
      ...children,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in items.indexed) Entrance(index: i, child: w),
      ],
    );
  }

  // --- Steps -----------------------------------------------------------------

  List<Widget> _aboutStep(
    BuildContext context,
    WidgetRef ref,
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    final fromGoogle =
        ref.watch(
          profileControllerProvider.select((s) => s.identity?.isGoogle),
        ) ==
        true;
    return [
      Center(child: AvatarPicker(radius: 52, nameOverride: a.fullName)),
      const SizedBox(height: 8),
      Center(
        child: Text(
          'Toca para elegir tu foto',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      const SizedBox(height: 24),
      _NameField(
        initial: a.fullName ?? '',
        onChanged: (v) => edit((p) => p.copyWith(fullName: v)),
      ),
      const SizedBox(height: 16),
      BirthDateField(
        value: a.birthDate,
        onChanged: (d) {
          if (d != null) edit((p) => p.copyWith(birthDate: d));
        },
      ),
      if (fromGoogle) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              Icons.verified_outlined,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Completamos lo que tu cuenta de Google comparte. Revísalo.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _weekStep(
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    final works =
        a.occupation == Occupation.worker ||
        a.occupation == Occupation.studentWorker;
    return [
      for (final o in Occupation.values) ...[
        ChoiceCard(
          icon: o.icon,
          title: o.label,
          selected: a.occupation == o,
          onTap: () => edit((p) => p.copyWith(occupation: o)),
        ),
        const SizedBox(height: 10),
      ],
      Reveal(
        visible: a.studies,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            const SectionHeader(title: '¿Qué días tienes clases?'),
            WeeklySlotsEditor(
              slots: a.classSchedule,
              labelHint: 'Asignatura',
              addLabel: 'Agregar clase',
              defaultStart: const TimeOfDay(hour: 8, minute: 30),
              defaultEnd: const TimeOfDay(hour: 10, minute: 0),
              onChanged: (v) => edit((p) => p.copyWith(classSchedule: v)),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Evaluaciones próximas'),
            EvaluationsEditor(
              evaluations: a.evaluations,
              subjects: [for (final c in a.classSchedule) ?c.label],
              onChanged: (v) => edit((p) => p.copyWith(evaluations: v)),
            ),
          ],
        ),
      ),
      Reveal(
        visible: works,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            const SectionHeader(title: 'Tu jornada'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in WorkSchedule.values)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: a.workSchedule == s,
                    onSelected: (_) => edit((p) => p.copyWith(workSchedule: s)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Tu horario laboral exacto'),
            WeeklySlotsEditor(
              slots: a.workHours,
              addLabel: 'Agregar horario',
              onChanged: (v) => edit((p) => p.copyWith(workHours: v)),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _activityStep(
    BuildContext context,
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    return [
      const SectionHeader(title: '¿Entrenas o practicas deporte?'),
      YesNoQuestion(
        value: a.trains,
        yesIcon: Icons.fitness_center,
        yesLabel: 'Sí, entreno',
        noLabel: 'Por ahora no',
        onChanged: (v) => edit((p) => p.copyWith(trains: v)),
      ),
      Reveal(
        visible: a.trains,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const SectionHeader(title: '¿Qué días?'),
            WeekdaySelector(
              selected: a.trainingDays,
              onChanged: (d) => edit((p) => p.copyWith(trainingDays: d)),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: '¿Qué rutina haces cada día?'),
            TrainingPlanEditor(
              days: a.trainingDays,
              plan: a.trainingPlan,
              onChanged: (v) => edit((p) => p.copyWith(trainingPlan: v)),
            ),
            const SizedBox(height: 16),
            TimeTile(
              icon: Icons.schedule,
              label: '¿A qué hora entrenas?',
              value: a.trainingTime ?? const TimeOfDay(hour: 19, minute: 0),
              onChanged: (t) => edit((p) => p.copyWith(trainingTime: t)),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: '¿Dónde entrenas?'),
            GymPicker(
              gym: a.gym,
              onChanged: (g) => edit(
                (p) =>
                    g == null ? p.copyWith(clearGym: true) : p.copyWith(gym: g),
              ),
            ),
            if (a.trainingMessage(_nextTrainingDay(a)) case final String m)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Te avisaremos así: “$m”',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            const SectionHeader(title: '¿Qué practicas?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in suggestedSports)
                  FilterChip(
                    label: Text(s),
                    selected: a.sports.contains(s),
                    onSelected: (on) => edit(
                      (p) => p.copyWith(
                        sports: on
                            ? [...p.sports, s]
                            : [...p.sports.where((x) => x != s)],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const SectionHeader(title: '¿Tomas suplementos o medicación?'),
      YesNoQuestion(
        value: a.takesSupplements,
        yesIcon: Icons.medication_outlined,
        yesLabel: 'Sí, a diario',
        noLabel: 'No',
        onChanged: (v) => edit((p) => p.copyWith(takesSupplements: v)),
      ),
    ];
  }

  List<Widget> _rhythmStep(
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    return [
      TimeTile(
        icon: Icons.wb_twilight,
        label: 'Me despierto',
        value: a.wakeTime,
        onChanged: (t) => edit((p) => p.copyWith(wakeTime: t)),
      ),
      const SizedBox(height: 10),
      TimeTile(
        icon: Icons.bedtime_outlined,
        label: 'Me acuesto',
        value: a.sleepTime,
        onChanged: (t) => edit((p) => p.copyWith(sleepTime: t)),
      ),
      const SizedBox(height: 24),
      const SectionHeader(title: 'Tus prioridades (hasta 3, en orden)'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in FocusPriority.values)
            FilterChip(
              avatar: a.focusPriorities.contains(f)
                  ? CircleAvatar(
                      child: Text('${a.focusPriorities.indexOf(f) + 1}'),
                    )
                  : Icon(f.icon, size: 18),
              showCheckmark: false,
              label: Text(f.label),
              selected: a.focusPriorities.contains(f),
              onSelected: (on) => edit((p) {
                final list = [...p.focusPriorities];
                if (on && list.length < 3) list.add(f);
                if (!on) list.remove(f);
                return p.copyWith(focusPriorities: list);
              }),
            ),
        ],
      ),
    ];
  }

  List<Widget> _organizeStep(
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    return [
      for (final k in TaskKind.values) ...[
        ChoiceCard(
          icon: k.icon,
          title: k.label,
          subtitle: k.hint,
          multi: true,
          selected: a.taskKinds.contains(k),
          onTap: () => edit((p) {
            final set = {...p.taskKinds};
            set.contains(k) ? set.remove(k) : set.add(k);
            return p.copyWith(taskKinds: set);
          }),
        ),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 14),
      const SectionHeader(title: 'Fechas que quieres recordar'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final k in EventKind.values)
            FilterChip(
              avatar: Icon(k.icon, size: 18),
              label: Text(k.label),
              selected: a.eventKinds.contains(k),
              onSelected: (on) => edit((p) {
                final set = {...p.eventKinds};
                on ? set.add(k) : set.remove(k);
                return p.copyWith(eventKinds: set);
              }),
            ),
        ],
      ),
    ];
  }

  List<Widget> _remindersStep(
    BuildContext context,
    UserProfile a,
    void Function(UserProfile Function(UserProfile)) edit,
  ) {
    return [
      Card(
        child: SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined),
          title: const Text('Activar recordatorios'),
          subtitle: const Text('Tareas, suplementos y eventos'),
          value: a.remindersEnabled,
          onChanged: (v) => edit((p) => p.copyWith(remindersEnabled: v)),
        ),
      ),
      Reveal(
        visible: a.remindersEnabled,
        child: Column(
          children: [
            const SizedBox(height: 16),
            for (final t in NotificationTone.values) ...[
              ChoiceCard(
                icon: switch (t) {
                  NotificationTone.gentle => Icons.spa_outlined,
                  NotificationTone.balanced => Icons.tune,
                  NotificationTone.firm => Icons.campaign_outlined,
                },
                title: t.label,
                subtitle: t.hint,
                selected: a.notificationTone == t,
                onTap: () => edit((p) => p.copyWith(notificationTone: t)),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      const SectionHeader(title: 'Trae tus otros calendarios (opcional)'),
      const CalendarConnectCard(),
    ];
  }

  List<Widget> _lookStep(BuildContext context) {
    return [
      const SectionHeader(title: 'Tema'),
      const ThemeModePicker(),
      const SizedBox(height: 24),
      const SectionHeader(title: 'Color'),
      const PalettePicker(),
      const SizedBox(height: 24),
      const _ThemePreview(),
    ];
  }

  List<Widget> _readyStep(BuildContext context, UserProfile a) {
    final chips = <(IconData, String)>[
      if (a.occupation != null) (a.occupation!.icon, a.occupation!.label),
      if (a.workSchedule != null) (Icons.schedule, a.workSchedule!.label),
      if (a.trains)
        (
          Icons.fitness_center,
          'Entrenas ${a.trainingDays.map((d) => EsDate.weekdayShort[d - 1]).join(' ')}',
        ),
      for (final e in a.trainingPlan.entries)
        if (a.trainingDays.contains(e.key))
          (Icons.event_repeat, '${EsDate.weekdayShort[e.key - 1]}: ${e.value}'),
      if (a.gym != null) (Icons.location_on_outlined, a.gym!.name),
      for (final s in a.sports) (Icons.sports, s),
      if (a.studies && a.classSchedule.isNotEmpty)
        (Icons.school_outlined, '${a.classSchedule.length} clases a la semana'),
      if (a.studies && a.evaluations.isNotEmpty)
        (Icons.quiz_outlined, '${a.evaluations.length} evaluaciones'),
      if (a.works && a.workHours.isNotEmpty)
        (
          Icons.work_history_outlined,
          'Horario laboral: ${a.workHours.length} bloques',
        ),
      if (a.takesSupplements) (Icons.medication_outlined, 'Suplementos'),
      (
        Icons.bedtime_outlined,
        '${EsDate.time(a.wakeTime)} – ${EsDate.time(a.sleepTime)}',
      ),
      for (final f in a.focusPriorities) (f.icon, f.label),
      for (final k in a.taskKinds) (k.icon, k.label),
      for (final k in a.eventKinds) (k.icon, k.label),
      (
        a.remindersEnabled
            ? Icons.notifications_active_outlined
            : Icons.notifications_off_outlined,
        a.remindersEnabled
            ? 'Avisos: ${a.notificationTone.label.toLowerCase()}'
            : 'Sin recordatorios',
      ),
    ];
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (i, (icon, label)) in chips.indexed)
            Entrance(
              index: i,
              offset: const Offset(0, 0.3),
              child: Chip(avatar: Icon(icon, size: 18), label: Text(label)),
            ),
        ],
      ),
      const SizedBox(height: 24),
      Text(
        'Puedes cambiar cualquier respuesta luego desde tu perfil.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }
}

/// Next training day from today, to preview the reminder.
DateTime _nextTrainingDay(UserProfile a) {
  final now = DateTime.now();
  for (var i = 0; i < 7; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    if (a.trainingDays.contains(d.weekday)) return d;
  }
  return now;
}

class _NameField extends StatefulWidget {
  const _NameField({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.name],
      decoration: const InputDecoration(
        labelText: 'Nombre completo',
        prefixIcon: Icon(Icons.badge_outlined),
      ),
      onChanged: widget.onChanged,
    );
  }
}

/// Mini mock of the app so the theme choice is visible right away.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget bar(double w, Color c) => Container(
      width: w,
      height: 10,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(5),
      ),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 14, backgroundColor: scheme.primary),
              const SizedBox(width: 10),
              bar(110, scheme.onSurface.withValues(alpha: 0.7)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 64,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [scheme.primary, scheme.tertiary],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () {},
              child: const Text('Vista previa'),
            ),
          ),
        ],
      ),
    );
  }
}
