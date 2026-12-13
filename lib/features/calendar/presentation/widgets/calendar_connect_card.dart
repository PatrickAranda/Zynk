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

    return Card(
      child: Column(
        children: [
          if (sync.deviceSupported)
            SwitchListTile(
              secondary: const Icon(Icons.phone_android),
              title: const Text('Calendarios del teléfono'),
              subtitle: Text(
                sync.mirrorAvailable
                    ? 'Muestra en Zynk los eventos de Google Calendar, Outlook '
                          'y otras cuentas de este teléfono, también en tus '
                          'otros dispositivos (Windows).'
                    : 'Muestra en Zynk los eventos de Google Calendar, Outlook '
                          'y otras cuentas de este teléfono.',
              ),
              value: sync.deviceEnabled,
              onChanged: sync.busy
                  ? null
                  : (v) => _toggleDevice(context, ref, v),
            ),
          if (!sync.deviceSupported) const _PhoneMirrorTile(),
          if (sync.microsoftSupported && sync.microsoftConfigured)
            ListTile(
              leading: const Icon(Icons.desktop_windows_outlined),
              title: const Text('Outlook / Calendario de Windows'),
              subtitle: Text(
                sync.microsoftAccount != null
                    ? 'Conectado como ${sync.microsoftAccount}'
                    : 'Inicia sesión con tu cuenta Microsoft para ver tus '
                          'eventos aquí.',
              ),
              trailing: sync.busy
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
        ],
      ),
    );
  }
}

/// On devices without their own calendar access (Windows): the phone's
/// events, synced through the account by Zynk for Android.
class _PhoneMirrorTile extends ConsumerWidget {
  const _PhoneMirrorTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = ref.watch(
      calendarSyncProvider.select((s) => s.mirrorAvailable),
    );
    final mirrored = ref.watch(mirroredEventsProvider);
    final count = mirrored.value?.length ?? 0;

    final String subtitle;
    if (!available) {
      subtitle =
          'Inicia sesión para ver aquí los calendarios de tu teléfono '
          'Android.';
    } else if (mirrored.isLoading && !mirrored.hasValue) {
      subtitle = 'Buscando eventos de tu teléfono…';
    } else if (mirrored.hasError && !mirrored.hasValue) {
      subtitle = 'No se pudieron cargar. Revisa tu conexión.';
    } else if (count == 0) {
      subtitle =
          'En Zynk para Android, activa "Calendarios del teléfono" en '
          'Ajustes y sus eventos aparecerán aquí.';
    } else {
      subtitle =
          '$count ${count == 1 ? 'evento sincronizado' : 'eventos sincronizados'} '
          'desde tu teléfono. Se actualiza solo.';
    }

    return ListTile(
      leading: const Icon(Icons.phone_android),
      title: const Text('Calendarios de tu teléfono'),
      subtitle: Text(subtitle),
      trailing: available && count > 0
          ? Icon(
              Icons.check_circle,
              color: Theme.of(context).colorScheme.primary,
            )
          : null,
    );
  }
}
