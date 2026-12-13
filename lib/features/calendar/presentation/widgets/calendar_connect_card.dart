import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../calendar_sync_controller.dart';

/// Connect outside calendars: the phone's calendars on Android, Outlook /
/// Windows Calendar (Microsoft account) on Windows.
class CalendarConnectCard extends ConsumerWidget {
  const CalendarConnectCard({super.key});

  Future<void> _toggleDevice(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(calendarSyncProvider.notifier);
    try {
      final ok = await controller.setDeviceEnabled(enabled);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(
            content: const Text(
              'Zynk necesita permiso para leer tu calendario.',
            ),
            action: SnackBarAction(
              label: 'Ajustes',
              onPressed: controller.openPermissionSettings,
            ),
          ),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo acceder al calendario.')),
      );
    }
  }

  Future<void> _connectMicrosoft(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final account = await ref
          .read(calendarSyncProvider.notifier)
          .connectMicrosoft();
      messenger.showSnackBar(
        SnackBar(content: Text('Calendario de $account conectado.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('No se pudo conectar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(calendarSyncProvider);
    final controller = ref.read(calendarSyncProvider.notifier);
    final theme = Theme.of(context);

    return Card(
      child: Column(
        children: [
          if (sync.deviceSupported)
            SwitchListTile(
              secondary: const Icon(Icons.phone_android),
              title: const Text('Calendarios del teléfono'),
              subtitle: const Text(
                'Muestra en Zynk los eventos de Google Calendar, Outlook y '
                'otras cuentas de este teléfono.',
              ),
              value: sync.deviceEnabled,
              onChanged: sync.busy
                  ? null
                  : (v) => _toggleDevice(context, ref, v),
            ),
          if (sync.microsoftSupported)
            ListTile(
              leading: const Icon(Icons.desktop_windows_outlined),
              title: const Text('Outlook / Calendario de Windows'),
              subtitle: Text(
                !sync.microsoftConfigured
                    ? 'Falta MS_CLIENT_ID en config/dev.json.'
                    : sync.microsoftAccount != null
                    ? 'Conectado como ${sync.microsoftAccount}'
                    : 'Inicia sesión con tu cuenta Microsoft para ver tus '
                          'eventos aquí.',
              ),
              trailing: !sync.microsoftConfigured
                  ? null
                  : sync.busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : sync.microsoftAccount == null
                  ? FilledButton.tonal(
                      onPressed: () => _connectMicrosoft(context, ref),
                      child: const Text('Conectar'),
                    )
                  : TextButton(
                      onPressed: controller.disconnectMicrosoft,
                      child: const Text('Desconectar'),
                    ),
            ),
          if (!sync.deviceSupported && !sync.microsoftSupported)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Los calendarios externos están disponibles en Android y '
                'Windows.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
