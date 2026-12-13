import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/reminders/reminder_scheduler.dart';
import '../../../../core/reminders/reminder_sound.dart';
import '../../../../core/services/platform_info.dart';
import '../../../../core/widgets/adaptive_form.dart';
import '../../../../core/widgets/toast.dart';

/// Settings row for how reminders sound: notification or alarm, and which
/// sound. Opens [ReminderSoundSheet].
class ReminderSoundTile extends ConsumerWidget {
  const ReminderSoundTile({super.key, required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = ref.watch(reminderSoundProvider);
    final windows = ref.watch(deviceOriginProvider) == 'windows';
    final soundLabel = windows
        ? sound.windowsSound.label
        : sound.androidSound.label;
    return ListTile(
      enabled: enabled,
      leading: Icon(
        sound.isAlarm ? Icons.alarm : Icons.notifications_active_outlined,
      ),
      title: const Text('Sonido de los avisos'),
      subtitle: Text('${sound.style.label} · $soundLabel'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showAdaptiveForm<void>(
        context,
        builder: (_) => const ReminderSoundSheet(),
      ),
    );
  }
}

/// Picks notification vs. alarm and the sound, with live tests.
class ReminderSoundSheet extends ConsumerWidget {
  const ReminderSoundSheet({super.key});

  Future<void> _test(WidgetRef ref, Duration delay) async {
    final service = ref.read(notificationServiceProvider);
    if (!service.isReady) await service.init();
    final allowed = await service.requestPermissions();
    if (!allowed) {
      ref.toast.warning(
        'Notificaciones bloqueadas: actívalas en los ajustes del sistema.',
      );
      return;
    }
    await service.pruneChannels();
    await service.showTest(delay: delay);
    if (delay == Duration.zero) {
      ref.toast.success('Aviso de prueba enviado');
      return;
    }
    final exact = await service.canUseExactAlarms();
    if (exact) {
      ref.toast.success(
        'Te avisaremos en ${delay.inMinutes} min. Puedes cerrar Zynk.',
      );
    } else {
      ref.toast.warning(
        'Programado, pero sin el permiso "Alarmas y recordatorios" puede '
        'llegar con retraso.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = ref.watch(reminderSoundProvider);
    final controller = ref.read(reminderSoundProvider.notifier);
    final windows = ref.watch(deviceOriginProvider) == 'windows';
    final theme = Theme.of(context);

    return FormScaffold(
      title: 'Sonido de los avisos',
      saveLabel: 'Listo',
      onSave: () => Navigator.of(context).pop(),
      children: [
        const FieldLabel('Tipo de aviso'),
        SegmentedButton<ReminderStyle>(
          segments: [
            for (final s in ReminderStyle.values)
              ButtonSegment(
                value: s,
                label: Text(s.label),
                icon: Icon(
                  s == ReminderStyle.alarm
                      ? Icons.alarm
                      : Icons.notifications_outlined,
                ),
              ),
          ],
          selected: {sound.style},
          onSelectionChanged: (v) =>
              controller.set(sound.copyWith(style: v.first)),
        ),
        const SizedBox(height: 6),
        Text(
          sound.style.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        const FieldLabel('Sonido'),
        RadioGroup<String>(
          groupValue: windows
              ? sound.windowsSound.name
              : sound.androidSound.name,
          onChanged: (v) => controller.set(
            windows
                ? sound.copyWith(windowsSound: WindowsReminderSound.byName(v))
                : sound.copyWith(androidSound: AndroidReminderSound.byName(v)),
          ),
          child: Column(
            children: [
              if (windows)
                for (final s in WindowsReminderSound.values)
                  RadioListTile<String>(
                    value: s.name,
                    title: Text(s.label),
                    subtitle: s.loops && !sound.isAlarm
                        ? const Text('Suena completo solo en modo alarma')
                        : null,
                    dense: true,
                  )
              else
                for (final s in AndroidReminderSound.values)
                  RadioListTile<String>(
                    value: s.name,
                    title: Text(s.label),
                    dense: true,
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Probar ahora'),
              onPressed: () => _test(ref, Duration.zero),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: const Text('Probar en 1 minuto'),
              onPressed: () => _test(ref, const Duration(minutes: 1)),
            ),
          ],
        ),
        if (!windows) ...[
          const SizedBox(height: 12),
          Text(
            'Si no suena: revisa que el modo No molestar permita alarmas, y en '
            'Xiaomi/Redmi activa "Inicio automático" y batería "Sin '
            'restricciones" para Zynk.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
