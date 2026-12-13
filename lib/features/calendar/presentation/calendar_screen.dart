import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/routes.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/adaptive_shell.dart';
import '../../../core/widgets/entrance.dart';
import '../../dashboard/presentation/widgets/dashboard_card.dart';
import '../domain/external_event.dart';
import '../domain/month_grid.dart';
import 'calendar_sync_controller.dart';
import 'calendar_view_controller.dart';
import 'zynk_calendar_items.dart';
import 'widgets/calendar_connect_card.dart';
import 'widgets/month_view.dart';

/// Full month calendar with time navigation and the selected day's events.
/// Phone: month on top, day list below. Desktop: month and day side by side.
/// Shows Zynk's own events, dated tasks and evaluations together with the
/// connected outside calendars.
class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  Future<void> _refresh(WidgetRef ref, DateTimeRange range) {
    ref.invalidate(phoneMirrorSyncProvider);
    return ref.refresh(externalEventsInRangeProvider(range).future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(calendarViewProvider);
    final controller = ref.read(calendarViewProvider.notifier);
    final sync = ref.watch(calendarSyncProvider);
    final range = MonthGrid.gridRange(view.month);
    final result = ref.watch(externalEventsInRangeProvider(range));
    final events = [
      ...?result.value?.events,
      ...ref.watch(zynkCalendarItemsProvider(range)),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final failures = result.value?.failures ?? const <String>[];
    final days = MonthGrid.gridDays(view.month);
    final byDay = eventsByDay(events, days);
    final today = MonthGrid.dateOnly(DateTime.now());

    final header = MonthHeader(
      month: view.month,
      loading: result.isLoading,
      onPrevious: controller.previousMonth,
      onNext: controller.nextMonth,
      onToday: controller.goToday,
    );

    Widget grid({double? cellHeight}) => _SwipeMonths(
      onPrevious: controller.previousMonth,
      onNext: controller.nextMonth,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        child: MonthGridView(
          key: ValueKey(view.month),
          month: view.month,
          selected: view.selected,
          today: today,
          byDay: byDay,
          onSelect: controller.select,
          cellHeight: cellHeight,
        ),
      ),
    );

    final dayPanel = _DayPanel(
      day: view.selected,
      events: byDay[view.selected] ?? _eventsOn(events, view.selected),
      connected: sync.anyConnected,
      failures: failures,
      error: result.hasError && !result.hasValue,
      onRefresh: () => _refresh(ref, range),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario'),
        actions: [
          IconButton(
            tooltip: 'Calendarios conectados',
            icon: const Icon(Icons.sync_alt),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.pageUp):
                controller.previousMonth,
            const SingleActivator(LogicalKeyboardKey.pageDown):
                controller.nextMonth,
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                controller.moveSelection(-1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                controller.moveSelection(1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                controller.moveSelection(-7),
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                controller.moveSelection(7),
            const SingleActivator(LogicalKeyboardKey.home): controller.goToday,
          },
          child: Focus(
            autofocus: true,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= Breakpoints.expanded) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              header,
                              const SizedBox(height: 8),
                              Expanded(child: grid()),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        SizedBox(
                          width: 340,
                          child: Card(margin: EdgeInsets.zero, child: dayPanel),
                        ),
                      ],
                    ),
                  );
                }
                // Phone: compact rows so the day's list keeps enough room.
                final cell = constraints.maxHeight < 640 ? 44.0 : 52.0;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                      child: header,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: grid(cellHeight: cell),
                    ),
                    const Divider(height: 16),
                    Expanded(child: dayPanel),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  static List<ExternalEvent> _eventsOn(
    List<ExternalEvent> events,
    DateTime day,
  ) => [
    for (final e in events)
      if (e.occursOn(day)) e,
  ];
}

/// Horizontal swipe changes the month (phone and touch screens).
class _SwipeMonths extends StatelessWidget {
  const _SwipeMonths({
    required this.child,
    required this.onPrevious,
    required this.onNext,
  });

  final Widget child;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v > 250) onPrevious();
        if (v < -250) onNext();
      },
      child: child,
    );
  }
}

/// The selected day's events, or how to connect a calendar.
class _DayPanel extends StatelessWidget {
  const _DayPanel({
    required this.day,
    required this.events,
    required this.connected,
    required this.failures,
    required this.error,
    required this.onRefresh,
  });

  final DateTime day;
  final List<ExternalEvent> events;
  final bool connected;
  final List<String> failures;
  final bool error;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();

    final children = <Widget>[
      Text(
        EsDate.relativeDay(day, now) == 'Hoy' ||
                EsDate.relativeDay(day, now) == 'Mañana'
            ? '${EsDate.relativeDay(day, now)} · ${EsDate.weekdayLong(day)}'
            : EsDate.weekdayLong(day),
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      if (error || failures.isNotEmpty)
        _FailureNote(
          text: error
              ? 'No se pudo leer el calendario.'
              : 'No se pudo leer: ${failures.join(', ')}.',
          onRetry: onRefresh,
        ),
      if (events.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: DashboardEmpty(text: 'Sin eventos este día.'),
        )
      else
        for (final (i, e) in events.indexed)
          Entrance(
            index: i,
            child: EventRow(event: e),
          ),
      if (!connected) ...[
        const SizedBox(height: 12),
        const DashboardEmpty(
          text:
              'Conecta tus calendarios para ver tus citas junto a tus tareas, '
              'suplementos y eventos de Zynk.',
        ),
        const SizedBox(height: 12),
        const CalendarConnectCard(),
      ],
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: children,
      ),
    );
  }
}

class _FailureNote extends StatelessWidget {
  const _FailureNote({required this.text, required this.onRetry});

  final String text;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        leading: Icon(Icons.error_outline, color: scheme.onErrorContainer),
        title: Text(text, style: TextStyle(color: scheme.onErrorContainer)),
        trailing: TextButton(
          onPressed: onRetry,
          child: const Text('Reintentar'),
        ),
      ),
    );
  }
}
