import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../core/reminders/notification_service.dart';
import '../../../core/reminders/reminder_scheduler.dart';
import '../../../core/services/background_reliability.dart';
import '../../../core/services/platform_info.dart';
import '../../../core/widgets/entrance.dart';
import '../../../core/widgets/toast.dart';
import '../../calendar/presentation/widgets/calendar_connect_card.dart';
import '../../profile/domain/user_profile.dart';
import '../../profile/presentation/profile_controller.dart';
import 'appearance_controller.dart';
import 'widgets/appearance_pickers.dart';
import 'widgets/background_tile.dart';
import 'widgets/reminder_sound_tile.dart';
import 'widgets/routines_card.dart';
import 'widgets/scheduled_reminders_tile.dart';
import 'widgets/sync_status_card.dart';

/// App settings: appearance, reminders, calendars and account shortcuts.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(appearanceProvider);
    final appearance = ref.read(appearanceProvider.notifier);
    final profile = ref.watch(
      profileControllerProvider.select((s) => s.profile),
    );
    final profiles = ref.read(profileControllerProvider.notifier);

    final sections = <Widget>[
      const SectionHeader(title: 'Tema'),
      const ThemeModePicker(),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Color'),
      const PalettePicker(),
      const SizedBox(height: 12),
      Card(
        child: Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.density_medium),
              title: const Text('Vista compacta'),
              subtitle: const Text('Más contenido en pantalla'),
              value: look.compact,
              onChanged: appearance.setCompact,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.motion_photos_off_outlined),
              title: const Text('Reducir animaciones'),
              subtitle: const Text('Transiciones mínimas'),
              value: look.reduceMotion,
              onChanged: appearance.setReduceMotion,
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Sincronización'),
      const SyncStatusCard(),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Recordatorios'),
      Card(
        child: Column(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Activar recordatorios'),
              subtitle: const Text('Tareas, suplementos y eventos'),
              value: profile.remindersEnabled,
              onChanged: (v) async {
                await profiles.update((p) => p.copyWith(remindersEnabled: v));
                ref.toast.success(
                  v ? 'Recordatorios activados' : 'Recordatorios desactivados',
                );
              },
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState: profile.remindersEnabled
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _ToneSelector(
                  value: profile.notificationTone,
                  onChanged: (t) async {
                    await profiles.update(
                      (p) => p.copyWith(notificationTone: t),
                    );
                    ref.toast.info('Avisos en modo ${t.label.toLowerCase()}');
                  },
                ),
              ),
              secondChild: const SizedBox(width: double.infinity),
            ),
            if (ref.watch(supportsOngoingNotificationProvider))
              SwitchListTile(
                secondary: const Icon(Icons.checklist),
                title: const Text('Checklist fija en notificaciones'),
                subtitle: const Text(
                  'Muestra lo que te queda hoy en la barra de notificaciones',
                ),
                value: profile.checklistNotification,
                onChanged: profile.remindersEnabled
                    ? (v) async {
                        await profiles.update(
                          (p) => p.copyWith(checklistNotification: v),
                        );
                        ref.toast.success(
                          v
                              ? 'Checklist fija activada'
                              : 'Checklist fija desactivada',
                        );
                      }
                    : null,
              ),
            if (NotificationService.supported)
              ReminderSoundTile(enabled: profile.remindersEnabled),
            if (NotificationService.supported) const ScheduledRemindersTile(),
            const BackgroundReliabilityTile(),
            if (NotificationService.supported)
              ListTile(
                leading: const Icon(Icons.notification_add_outlined),
                title: const Text('Probar recordatorios'),
                subtitle: const Text(
                  'Pide permiso si falta y muestra una notificación de prueba',
                ),
                onTap: () async {
                  final service = ref.read(notificationServiceProvider);
                  if (!service.isReady) await service.init();
                  final allowed = await service.requestPermissions();
                  if (!allowed) {
                    ref.toast.warning(
                      'Notificaciones bloqueadas: actívalas en los ajustes del sistema.',
                    );
                    return;
                  }
                  final background = ref.read(backgroundReliabilityProvider);
                  if (!await background.isUnrestricted()) {
                    await background.requestUnrestricted();
                  }
                  await service.showTest();
                  ref.read(reminderClockProvider.notifier).tick();
                  ref.toast.success('Notificación de prueba enviada');
                },
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Rutinas diarias'),
      const RoutinesCard(),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Calendarios externos'),
      const CalendarConnectCard(),
      const SizedBox(height: 20),
      const SectionHeader(title: 'Personalización'),
      Card(
        child: ListTile(
          leading: const Icon(Icons.auto_awesome_outlined),
          title: const Text('Repetir el cuestionario de bienvenida'),
          subtitle: const Text('Vuelve a adaptar Zynk a tu rutina'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('${Routes.onboarding}?edit=1'),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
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

class _ToneSelector extends StatelessWidget {
  const _ToneSelector({required this.value, required this.onChanged});

  final NotificationTone value;
  final ValueChanged<NotificationTone> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<NotificationTone>(
            showSelectedIcon: false,
            segments: [
              for (final t in NotificationTone.values)
                ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ),
        const SizedBox(height: 8),
        Text(value.hint, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
