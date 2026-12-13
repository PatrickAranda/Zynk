import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/reminders/reminder_scheduler.dart';
import '../../../../core/reminders/reminder_sound.dart';
import '../../../../core/services/platform_info.dart';
import '../../../../core/widgets/adaptive_form.dart';
import '../../../../core/widgets/toast.dart';

/// Settings row for the sounds of reminders and alarms. Each task, event or
/// supplement chooses whether it rings as an alarm in its own form.
class ReminderSoundTile extends ConsumerWidget {
  const ReminderSoundTile({super.key, required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sound = ref.watch(reminderSoundProvider);
    final windows = ref.watch(deviceOriginProvider) == 'windows';
    final (normal, alarm) = windows
        ? (sound.windowsSound.label, sound.windowsAlarmSound.label)
        : (sound.androidSound.label, sound.androidAlarmSound.label);
    return ListTile(
      enabled: enabled,
      leading: const Icon(Icons.music_note_outlined),
      title: const Text('Sonidos'),
      subtitle: Text('Avisos: $normal · Alarmas: $alarm'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showAdaptiveForm<void>(
        context,
        builder: (_) => const ReminderSoundSheet(),
      ),
    );
  }
}

/// Picks the notification and alarm sounds, with live tests.
class ReminderSoundSheet extends ConsumerWidget {
  const ReminderSoundSheet({super.key});

  Future<void> _test(
    WidgetRef ref, {
    required bool alarm,
    required Duration delay,
  }) async {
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
    await service.showTest(delay: delay, alarm: alarm);
    if (delay == Duration.zero) {
      ref.toast.success(alarm ? 'Alarma de prueba' : 'Aviso de prueba enviado');
      return;
    }
    if (await service.canUseExactAlarms()) {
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
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    Widget picker({required bool alarm}) {
      if (windows) {
        return _SoundList(
          value: (alarm ? sound.windowsAlarmSound : sound.windowsSound).name,
          options: {
            for (final s in WindowsReminderSound.values)
              if (alarm || !s.loops) s.name: s.label,
          },
          onChanged: (v) => controller.set(
            alarm
                ? sound.copyWith(
                    windowsAlarmSound: WindowsReminderSound.byName(v),
                  )
                : sound.copyWith(windowsSound: WindowsReminderSound.byName(v)),
          ),
        );
      }
      return _SoundList(
        value: (alarm ? sound.androidAlarmSound : sound.androidSound).name,
        options: {for (final s in AndroidReminderSound.values) s.name: s.label},
        onChanged: (v) => controller.set(
          alarm
              ? sound.copyWith(
                  androidAlarmSound: AndroidReminderSound.byName(v),
                )
              : sound.copyWith(androidSound: AndroidReminderSound.byName(v)),
        ),
      );
    }

    Widget tests({required bool alarm}) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: const Text('Probar ahora'),
          onPressed: () => _test(ref, alarm: alarm, delay: Duration.zero),
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.schedule),
          label: const Text('Probar en 1 minuto'),
          onPressed: () =>
              _test(ref, alarm: alarm, delay: const Duration(minutes: 1)),
        ),
      ],
    );

    return FormScaffold(
      title: 'Sonidos',
      saveLabel: 'Listo',
      onSave: () => Navigator.of(context).pop(),
      children: [
        Text(
          'Cada tarea, evento o suplemento elige en su formulario si suena '
          'como alarma. El resto llega como notificación.',
          style: hint,
        ),
        const FieldLabel('Notificaciones'),
        picker(alarm: false),
        tests(alarm: false),
        const FieldLabel('Alarmas'),
        Text(
          'Suenan en bucle hasta que respondas, también en silencio y sobre '
          'la pantalla bloqueada.',
          style: hint,
        ),
        picker(alarm: true),
        tests(alarm: true),
        if (!windows) ...[
          const SizedBox(height: 12),
          Text(
            'Si no suena: revisa que el modo No molestar permita alarmas, y en '
            'Xiaomi/Redmi activa "Inicio automático" y batería "Sin '
            'restricciones" para Zynk.',
            style: hint,
          ),
        ],
      ],
    );
  }
}

class _SoundList extends StatelessWidget {
  const _SoundList({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => RadioGroup<String>(
    groupValue: value,
    onChanged: onChanged,
    child: Column(
      children: [
        for (final e in options.entries)
          RadioListTile<String>(
            value: e.key,
            title: Text(e.value),
            dense: true,
          ),
      ],
    ),
  );
}
