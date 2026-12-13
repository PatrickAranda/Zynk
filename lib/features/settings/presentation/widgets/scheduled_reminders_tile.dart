import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/reminders/notification_service.dart';
import '../../../../core/reminders/reminder_scheduler.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/adaptive_form.dart';

/// Reminders this device has scheduled. Each device schedules its own from
/// the synced data, so this shows whether the PC or phone is actually ready
/// to ring, and why not.
final reminderDiagnosticsProvider =
    FutureProvider.autoDispose<ReminderDiagnostics>((ref) async {
      ref.watch(reminderClockProvider);
      final service = ref.watch(notificationServiceProvider);
      return service.diagnostics();
    });

class ScheduledRemindersTile extends ConsumerWidget {
  const ScheduledRemindersTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diag = ref.watch(reminderDiagnosticsProvider);
    final subtitle = switch (diag) {
      AsyncData(:final value) when value.lastError != null =>
        'Hubo un problema al programar avisos',
      AsyncData(:final value) when value.upcoming.isNotEmpty =>
        '${value.scheduledCount} programados · el próximo '
            '${_when(value.upcoming.first.at)}',
      AsyncData(:final value) when value.scheduledCount > 0 =>
        '${value.scheduledCount} programados',
      AsyncData() => 'Nada programado en los próximos 7 días',
      AsyncError() => 'No se pudo revisar',
      _ => 'Revisando…',
    };
    return ListTile(
      leading: Icon(
        diag.value?.lastError != null
            ? Icons.notification_important_outlined
            : Icons.event_available_outlined,
        color: diag.value?.lastError != null
            ? Theme.of(context).colorScheme.error
            : null,
      ),
      title: const Text('Avisos en este dispositivo'),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        ref.invalidate(reminderDiagnosticsProvider);
        showAdaptiveForm<void>(
          context,
          builder: (_) => const _DiagnosticsSheet(),
        );
      },
    );
  }

  static String _when(DateTime at) =>
      '${EsDate.relativeDay(at, DateTime.now()).toLowerCase()} a las '
      '${EsDate.clock(at)}';
}

class _DiagnosticsSheet extends ConsumerWidget {
  const _DiagnosticsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diag = ref.watch(reminderDiagnosticsProvider);
    final theme = Theme.of(context);
    final hint = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return FormScaffold(
      title: 'Avisos en este dispositivo',
      saveLabel: 'Actualizar',
      onSave: () {
        ref.read(reminderClockProvider.notifier).tick();
        ref.invalidate(reminderDiagnosticsProvider);
      },
      children: [
        Text(
          'Cada dispositivo programa sus propios avisos con lo que se '
          'sincroniza. En el PC, abre Zynk al menos una vez después de crear '
          'algo en el teléfono: desde ahí suena aunque cierres la app.',
          style: hint,
        ),
        const SizedBox(height: 12),
        switch (diag) {
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Row(
                icon: value.ready ? Icons.check_circle_outline : Icons.error,
                text: value.ready
                    ? 'Notificaciones iniciadas'
                    : 'Notificaciones sin iniciar',
              ),
              _Row(
                icon: Icons.schedule,
                text:
                    '${value.scheduledCount} avisos programados'
                    '${value.systemCount == null ? '' : ' (el sistema reporta ${value.systemCount})'}',
              ),
              if (!value.exactAlarms)
                const _Row(
                  icon: Icons.warning_amber,
                  text: 'Sin permiso de alarmas exactas: pueden llegar tarde.',
                ),
              if (value.lastError != null)
                _Row(
                  icon: Icons.error_outline,
                  text: 'Último error: ${value.lastError}',
                  error: true,
                ),
              const FieldLabel('Próximos'),
              if (value.upcoming.isEmpty)
                Text('Nada en los próximos 7 días.', style: hint)
              else
                for (final u in value.upcoming)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      u.alarm ? Icons.alarm : Icons.notifications_outlined,
                    ),
                    title: Text(u.title),
                    subtitle: Text(ScheduledRemindersTile._when(u.at)),
                  ),
            ],
          ),
          AsyncError(:final error) => Text('No se pudo revisar: $error'),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text, this.error = false});

  final IconData icon;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? Theme.of(context).colorScheme.error : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: SelectableText(text, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
