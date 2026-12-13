import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../calendar_sync_controller.dart';

/// Connect outside calendars: the phone's calendars on Android, an `.ics`
/// export (Windows Calendar, Outlook, Google) everywhere.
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

  Future<void> _importIcs(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref.read(calendarSyncProvider.notifier).importIcs();
      if (result == null) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${result.count} eventos importados de "${result.name}".',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Ese archivo no parece un calendario .ics.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(calendarSyncProvider);
    final textTheme = Theme.of(context).textTheme;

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
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: Text(
              sync.icsName == null
                  ? 'Importar calendario (.ics)'
                  : 'Calendario importado: ${sync.icsName}',
            ),
            subtitle: Text(
              sync.deviceSupported
                  ? 'Un archivo exportado de otro calendario.'
                  : 'Exporta tu calendario de Windows u Outlook como .ics '
                        'y elígelo aquí.',
            ),
            trailing: sync.icsName == null
                ? FilledButton.tonal(
                    onPressed: sync.busy
                        ? null
                        : () => _importIcs(context, ref),
                    child: const Text('Elegir'),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Actualizar',
                        onPressed: sync.busy
                            ? null
                            : () => _importIcs(context, ref),
                        icon: const Icon(Icons.refresh),
                      ),
                      IconButton(
                        tooltip: 'Quitar',
                        onPressed: ref
                            .read(calendarSyncProvider.notifier)
                            .removeIcs,
                        icon: const Icon(Icons.link_off),
                      ),
                    ],
                  ),
          ),
          if (!sync.deviceSupported)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'La conexión directa con Outlook / Microsoft To Do y Google '
                'Calendar llega en la siguiente fase.',
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
