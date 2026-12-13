import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../app/theme/module_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/entrance.dart';
import '../../dashboard/presentation/widgets/dashboard_card.dart';
import '../../profile/presentation/widgets/profile_avatar_button.dart';
import '../domain/external_event.dart';
import 'calendar_sync_controller.dart';
import 'widgets/calendar_connect_card.dart';

/// Agenda of the next days. For now it shows the connected outside
/// calendars; Zynk's own blocks, tasks and supplements join it later.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(calendarSyncProvider);
    final events = ref.watch(upcomingExternalEventsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario'),
        actions: [
          IconButton(
            tooltip: 'Calendarios conectados',
            icon: const Icon(Icons.sync_alt),
            onPressed: () => context.push(Routes.settings),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: ProfileAvatarButton(),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: !sync.anyConnected
              ? const _ConnectPrompt()
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.refresh(upcomingExternalEventsProvider.future),
                  child: events.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => const Center(
                      child: Text('No se pudo leer el calendario.'),
                    ),
                    data: (list) => _Agenda(events: list),
                  ),
                ),
        ),
      ),
    );
  }
}

class _ConnectPrompt extends StatelessWidget {
  const _ConnectPrompt();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.moduleColor(ZynkModule.calendar);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Entrance(
          child: Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: colors.container,
              child: Icon(
                Icons.calendar_month_outlined,
                size: 40,
                color: colors.onContainer,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Entrance(
          index: 1,
          child: Text(
            'Todo tu tiempo en un solo lugar',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        Entrance(
          index: 2,
          child: Text(
            'Conecta tus calendarios para ver tus citas junto a tus tareas, '
            'suplementos y eventos de Zynk.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Entrance(index: 3, child: CalendarConnectCard()),
      ],
    );
  }
}

class _Agenda extends StatelessWidget {
  const _Agenda({required this.events});

  final List<ExternalEvent> events;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // One group per day that has events (multi-day events repeat per day).
    final days = <DateTime, List<ExternalEvent>>{};
    for (var i = 0; i < upcomingDays; i++) {
      final day = today.add(Duration(days: i));
      final list = [
        for (final e in events)
          if (e.occursOn(day)) e,
      ];
      if (list.isNotEmpty) days[day] = list;
    }

    if (days.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 48),
          DashboardEmpty(text: 'No hay eventos en los próximos 30 días.'),
        ],
      );
    }

    final theme = Theme.of(context);
    final entries = days.entries.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final MapEntry(key: day, value: list) = entries[i];
        final isToday = day == today;
        return Entrance(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      EsDate.relativeDay(day, now),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: isToday ? theme.colorScheme.primary : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (final e in list) EventRow(event: e),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
