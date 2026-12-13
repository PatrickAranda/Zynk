import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/module_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../domain/external_event.dart';
import '../../domain/month_grid.dart';

/// Groups [events] by each grid day they touch (multi-day events repeat).
Map<DateTime, List<ExternalEvent>> eventsByDay(
  List<ExternalEvent> events,
  List<DateTime> days,
) => {
  for (final day in days)
    day: [
      for (final e in events)
        if (e.occursOn(day)) e,
    ],
};

/// "Diciembre 2026" with previous / today / next controls.
class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.loading = false,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            child: Text(
              EsDate.monthYear(month),
              key: ValueKey(month),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        TextButton(onPressed: onToday, child: const Text('Hoy')),
        IconButton(
          tooltip: 'Mes anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: onPrevious,
        ),
        IconButton(
          tooltip: 'Mes siguiente',
          icon: const Icon(Icons.chevron_right),
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Six-week month grid. Each cell shows its events as colored dots, or as
/// short titles when the cells are tall enough (desktop).
class MonthGridView extends StatelessWidget {
  const MonthGridView({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.byDay,
    required this.onSelect,
    this.cellHeight,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final Map<DateTime, List<ExternalEvent>> byDay;
  final ValueChanged<DateTime> onSelect;

  /// Fixed row height (phone). Null fills the available height (desktop).
  final double? cellHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = MonthGrid.gridDays(month);

    Widget week(int w) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var d = 0; d < 7; d++)
          Expanded(
            child: DayCell(
              day: days[w * 7 + d],
              inMonth: days[w * 7 + d].month == month.month,
              isToday: days[w * 7 + d] == today,
              isSelected: days[w * 7 + d] == selected,
              events: byDay[days[w * 7 + d]] ?? const [],
              onTap: () => onSelect(days[w * 7 + d]),
            ),
          ),
      ],
    );

    return Column(
      children: [
        Row(
          children: [
            for (final label in EsDate.weekdayShort)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        for (var w = 0; w < MonthGrid.weeks; w++)
          if (cellHeight != null)
            SizedBox(height: cellHeight, child: week(w))
          else
            Expanded(child: week(w)),
      ],
    );
  }
}

class DayCell extends StatelessWidget {
  const DayCell({
    super.key,
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.events,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<ExternalEvent> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = context.moduleColor(ZynkModule.calendar).accent;

    final numberColor = isToday
        ? scheme.onPrimary
        : inMonth
        ? scheme.onSurface
        : scheme.onSurface.withValues(alpha: 0.38);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: isSelected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            selected: isSelected,
            label:
                '${EsDate.weekdayLong(day)}, '
                '${events.isEmpty ? 'sin eventos' : '${events.length} eventos'}',
            excludeSemantics: true,
            child: LayoutBuilder(
              builder: (context, box) {
                final showTitles = box.maxHeight >= 72 && box.maxWidth >= 72;
                return Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    crossAxisAlignment: showTitles
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isToday ? scheme.primary : null,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${day.day}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: numberColor,
                            fontWeight: isToday || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (events.isNotEmpty)
                        Expanded(
                          child: showTitles
                              ? _EventTitles(
                                  events: events,
                                  fallback: accent,
                                  maxHeight: box.maxHeight - 36,
                                )
                              : _EventDots(events: events, fallback: accent),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _EventDots extends StatelessWidget {
  const _EventDots({required this.events, required this.fallback});

  final List<ExternalEvent> events;
  final Color fallback;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final e in events.take(3))
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: e.color ?? fallback,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

class _EventTitles extends StatelessWidget {
  const _EventTitles({
    required this.events,
    required this.fallback,
    required this.maxHeight,
  });

  final List<ExternalEvent> events;
  final Color fallback;
  final double maxHeight;

  static const _rowHeight = 18.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fit = (maxHeight / _rowHeight).floor().clamp(1, 4);
    final shown = events.length > fit ? fit - 1 : events.length;
    final hidden = events.length - shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in events.take(shown))
          Container(
            height: _rowHeight - 2,
            margin: const EdgeInsets.only(bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: (e.color ?? fallback).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              e.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall,
            ),
          ),
        if (hidden > 0)
          Text(
            '+$hidden más',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
