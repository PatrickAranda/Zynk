import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/toast.dart';

import '../../../app/router/routes.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/entrance.dart';
import '../../auth/data/auth_repository.dart';
import '../domain/routine.dart';
import '../domain/user_profile.dart';
import 'profile_controller.dart';
import 'widgets/avatar_picker.dart';
import 'widgets/birth_date_field.dart';
import 'widgets/temp_mode_selector.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileControllerProvider);
    final auth = ref.watch(authRepositoryProvider);
    final p = state.profile;

    final sections = <Widget>[
      _Header(state: state),
      const SizedBox(height: 24),
      const SectionHeader(title: 'Modo de hoy'),
      const TempModeSelector(),
      const SizedBox(height: 24),
      SectionHeader(
        title: 'Estilo de vida',
        trailing: TextButton.icon(
          onPressed: () => context.push('${Routes.onboarding}?edit=1'),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Editar'),
        ),
      ),
      _LifestyleCard(profile: p),
      const SizedBox(height: 24),
      const SectionHeader(title: 'Cuenta'),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Ajustes'),
              subtitle: const Text(
                'Tema, colores, recordatorios y calendarios',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(Routes.settings),
            ),
            ListTile(
              leading: Icon(
                auth.isEnabled ? Icons.cloud_done_outlined : Icons.cloud_off,
              ),
              title: Text(
                auth.isEnabled
                    ? (state.syncError
                          ? 'Cambios pendientes de sincronizar'
                          : 'Sincronizado')
                    : 'Modo local (sin cuenta)',
              ),
              subtitle: Text(
                auth.isEnabled
                    ? 'Tus datos se comparten entre Android y Windows'
                    : 'Abre la app con config/dev.json (en VS Code, la '
                          'configuración "Zynk") para iniciar sesión',
              ),
            ),
            if (auth.currentSession != null)
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Cerrar sesión'),
                onTap: auth.signOut,
              ),
          ],
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              for (final (i, w) in sections.indexed)
                Entrance(index: i ~/ 2, child: w),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.state});

  final ProfileState state;

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: state.profile.fullName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nombre completo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    await ref
        .read(profileControllerProvider.notifier)
        .update((p) => p.copyWith(fullName: name.trim()));
    ref.toast.success('Nombre actualizado');
  }

  Future<void> _editBirthday(BuildContext context, WidgetRef ref) async {
    DateTime? picked = state.profile.birthDate;
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fecha de nacimiento'),
        content: SizedBox(
          width: 360,
          child: BirthDateField(
            value: picked,
            autofocus: true,
            onChanged: (d) => picked = d,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final date = picked;
    if (save != true || date == null) return;
    await ref
        .read(profileControllerProvider.notifier)
        .update((p) => p.copyWith(birthDate: date));
    ref.toast.success('Fecha de nacimiento guardada');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = state.profile;
    final age = p.ageAt(DateTime.now());
    final identity = state.identity;

    return Card(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primaryContainer.withValues(alpha: 0.7),
              scheme.surfaceContainerLow,
            ],
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const AvatarPicker(radius: 52),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _editName(context, ref),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        state.displayName.isEmpty
                            ? 'Añade tu nombre'
                            : state.displayName,
                        style: theme.textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.edit_outlined, size: 18, color: scheme.outline),
                  ],
                ),
              ),
            ),
            if (identity?.email != null) ...[
              const SizedBox(height: 4),
              Text(
                identity!.email!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.cake_outlined, size: 18),
                  label: Text(
                    p.birthDate == null
                        ? 'Añadir cumpleaños'
                        : '${EsDate.long(p.birthDate!)} · $age años',
                  ),
                  onPressed: () => _editBirthday(context, ref),
                ),
                if (identity?.isGoogle == true)
                  const Chip(
                    avatar: Icon(Icons.verified_user_outlined, size: 18),
                    label: Text('Cuenta de Google'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LifestyleCard extends StatelessWidget {
  const _LifestyleCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final rows = <(IconData, String, String)>[
      (
        p.occupation?.icon ?? Icons.person_outline,
        'Actividad principal',
        [
          p.occupation?.label ?? 'Sin definir',
          if (p.workSchedule != null) p.workSchedule!.label,
        ].join(' · '),
      ),
      (
        Icons.fitness_center,
        'Entrenamiento',
        p.trains
            ? [
                p.trainingDays
                    .map((d) => EsDate.weekdays[d - 1].substring(0, 3))
                    .join(', '),
                if (p.trainingTime != null) EsDate.time(p.trainingTime!),
                if (p.gym != null) p.gym!.name,
                if (p.sports.isNotEmpty) p.sports.join(', '),
              ].join(' · ')
            : 'No entrenas por ahora',
      ),
      if (p.trains && p.trainingPlan.isNotEmpty)
        (
          Icons.event_repeat,
          'Rutina',
          [
            for (final d in [...p.trainingDays]..sort())
              if (p.trainingPlan[d] != null)
                '${EsDate.weekdayShort[d - 1]}: ${p.trainingPlan[d]}',
          ].join(' · '),
        ),
      if (p.studies)
        (
          Icons.school_outlined,
          'Clases y evaluaciones',
          [
            p.classSchedule.isEmpty
                ? 'Sin clases cargadas'
                : 'Clases: ${{for (final c in p.classSchedule) c.weekday}.map((d) => EsDate.weekdayShort[d - 1]).join(' ')}',
            '${p.evaluations.length} evaluaciones',
          ].join(' · '),
        ),
      if (p.works)
        (
          Icons.work_history_outlined,
          'Horario laboral',
          p.workHours.isEmpty
              ? 'Sin definir'
              : [
                  for (final w in [...p.workHours]..sort(WeeklySlot.compare))
                    '${EsDate.weekdayShort[w.weekday - 1]} ${w.range}',
                ].join(' · '),
        ),
      (
        Icons.medication_outlined,
        'Suplementos',
        p.takesSupplements ? 'Seguimiento activado' : 'No tomas',
      ),
      (
        Icons.bedtime_outlined,
        'Horario',
        'De ${EsDate.time(p.wakeTime)} a ${EsDate.time(p.sleepTime)}',
      ),
      (
        Icons.star_outline,
        'Prioridades',
        p.focusPriorities.isEmpty
            ? 'Sin definir'
            : p.focusPriorities.map((f) => f.label).join(' › '),
      ),
      (
        Icons.checklist,
        'Organizas',
        [
          ...p.taskKinds.map((k) => k.label),
          ...p.eventKinds.map((k) => k.label),
        ].join(', '),
      ),
    ];
    return Card(
      child: Column(
        children: [
          for (final (icon, title, value) in rows)
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(value.isEmpty ? 'Sin definir' : value),
            ),
        ],
      ),
    );
  }
}
