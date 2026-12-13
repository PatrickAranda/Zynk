import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/sync_bootstrap.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/sync/sync_status.dart';
import '../../../../core/widgets/toast.dart';

/// Shows whether tasks, events and supplements are in sync with the other
/// devices, explains a failure in plain words and offers "sync now".
class SyncStatusCard extends ConsumerStatefulWidget {
  const SyncStatusCard({super.key});

  @override
  ConsumerState<SyncStatusCard> createState() => _SyncStatusCardState();
}

class _SyncStatusCardState extends ConsumerState<SyncStatusCard> {
  bool _busy = false;

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      await ref.read(syncNowProvider)();
      // Give the first push and the reload a moment to report back.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      final statuses = ref.read(syncStatusProvider).values;
      if (statuses.any((s) => s.problem != null)) {
        ref.toast.warning('Aún hay datos sin sincronizar');
      } else {
        ref.toast.success('Sincronizado con tus otros dispositivos');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(supabaseEnabledProvider)) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.cloud_off_outlined),
          title: Text('Modo local'),
          subtitle: Text(
            'Sin config/dev.json los datos se guardan solo en este dispositivo.',
          ),
        ),
      );
    }
    final statuses = ref.watch(syncStatusProvider);
    final scheme = Theme.of(context).colorScheme;
    final problems = [
      for (final e in statuses.entries)
        if (e.value.problem != null) e,
    ];
    final pending = statuses.values.fold<int>(0, (a, s) => a + s.pending);
    final live = statuses.isNotEmpty && statuses.values.every((s) => s.live);

    final (icon, color, title, subtitle) = switch (problems) {
      [final first, ...] => (
        Icons.sync_problem,
        scheme.error,
        _problemTitle(first.value.problem!),
        _problemHelp(first.value.problem!),
      ),
      _ when pending > 0 => (
        Icons.cloud_upload_outlined,
        scheme.tertiary,
        '$pending cambio${pending == 1 ? '' : 's'} por subir',
        'Se enviarán en cuanto haya conexión.',
      ),
      _ when live => (
        Icons.cloud_done_outlined,
        scheme.primary,
        'Todo sincronizado',
        'Los cambios llegan al instante a tu teléfono y a tu PC.',
      ),
      _ => (
        Icons.cloud_sync_outlined,
        scheme.onSurfaceVariant,
        'Conectando…',
        'Abre Tareas, Eventos o Suplementos si no avanza.',
      ),
    };

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(icon, color: color),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: 'Sincronizar ahora',
                    icon: const Icon(Icons.sync),
                    onPressed: _syncNow,
                  ),
          ),
          for (final e in problems)
            Padding(
              padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
              child: SelectableText(
                '${syncTableLabel(e.key)}: ${e.value.detail ?? ''}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }

  static String _problemTitle(SyncProblem p) => switch (p) {
    SyncProblem.offline => 'Sin conexión con Supabase',
    SyncProblem.schema => 'Falta actualizar la base de datos',
    SyncProblem.rejected => 'Supabase rechazó cambios',
  };

  static String _problemHelp(SyncProblem p) => switch (p) {
    SyncProblem.offline =>
      'Tus cambios quedan guardados aquí y se suben solos al volver la red.',
    SyncProblem.schema =>
      'Aplica las migraciones de supabase/migrations en el SQL Editor de '
          'Supabase (la última es 20261216000000_planner_items.sql).',
    SyncProblem.rejected =>
      'Revisa el detalle de abajo; se reintentará automáticamente.',
  };
}
